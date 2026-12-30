vim9script
# Space ct / Space cT: the test at the cursor, or the file's, run by what the project tests with (pytest or
# unittest, cargo, go, ctest, vitest, jest, mocha, node --test), and where each one failed as problems (see s:Test in the vimrc)

const Calls = '\%(it\|test\|describe\|context\|suite\|specify\)\>'
# (the title on the next line)
const Open = '\%(\%(^\|[^.[:alnum:]_$]\)\|\<t\.\)' .. Calls .. '\%([^(]*\|\.each\>.*)\)(\s*$\|^\s*[]})]*)(\s*$\|^\s*`(\s*$'
const Heads = {
  python: '^\s*\%(async\s\+def\|def\|class\)\s\+\w',
  rust: '^\s*\%(#\[.\{-}\]\s*\)*\%(pub\%((.\{-})\)\?\s\+\)\?\%(\%(async\|const\|unsafe\)\s\+\)*\%(fn\|mod\)\s\+\w',
  go: '^func\>\|\<[tb]\.Run(',
  c: '^\s*\%(TYPED_TEST\%(_P\)\?\|TEST\%(_[FP]\)\?\|\%(TEMPLATE_\)\?TEST_CASE\w*\|SCENARIO\w*\)\s*(',
  # (not a method of something: z.string().describe("..."), /x/.test("..."); node's t.test() is one)
  other: '\%(\%(^\|[^.[:alnum:]_$]\)\|\<t\.\)' .. Calls .. '\%([^(]*(\s*[''"`]\|\.each\>.*)(\s*[''"`]\)\|^\s*\%(\]\s*)\|`\)(\s*[''"`]',
}
# (what is above a header and of it: decorators, attributes, comments)
const Above = {python: '^\s*[@#]', rust: '^\s*\%(#!\?\[\|//\)', go: '^\s*//', c: '^\s*//', other: '^\s*//\|^\s*' .. Calls .. '[[:alnum:].]*\.each\>'}
# (what is indented less than the lines around it, and holds none of them; a label in Go or C as well)
const Passed = '^\s*[])}{]\|^\s*where\>\|^\s*/[/*]\|^\s*#!\?\%([^\[!]\|$\)'

def Kind(): string
  return &filetype =~# '^\%(python\|rust\|go\)$' ? &filetype : &filetype =~# '^\%(c\|cpp\|cuda\)$' ? 'c' : 'other'
enddef

def Head(l: number, kind: string): bool
  return getline(l) =~ Heads[kind]
    || kind ==# 'other' && getline(l) =~ Open && getline(nextnonblank(l + 1)) =~ '^\s*[''"`]'
enddef
# is the line's start in a string of several lines (its end too, and an escape or a {} there)?
def String(n: number): bool
  return synstack(n, 1)->indexof((_, i) => synIDattr(i, 'name') =~? 'string\|quotes\|template') >= 0
enddef

# the header a decorator, an attribute or a comment at l is above of, or 0
def Below(l: number, kind: string): number
  if getline(l) !~ Above[kind] || Head(l, kind)
    return 0
  endif
  for n in range(l + 1, min([line('$'), l + 1000]))
    var text = getline(n)
    if text =~ '^\s*$' || indent(n) < indent(l)
      if String(n)
        continue
      endif
      return 0
    elseif Head(n, kind)
      return n
    elseif indent(n) == indent(l) && text !~ Above[kind] && text !~ '^\s*[])}]' && !String(n)
      return 0
    endif
  endfor
  return 0
enddef
# the headers the line is in, by indentation, the outermost first
def Chain(at: number, kind: string): list<number>
  var l = prevnonblank(at)
  l = Below(l, kind) ?? l
  if l == 0
    return []
  endif
  var out = Head(l, kind) ? [l] : []
  var cur = String(l) ? 9999 : indent(l) + (getline(l) =~ '^\s*[])}{]' ? 1 : 0)
  for n in range(l - 1, 1, -1)
    if cur == 0
      break
    endif
    var text = getline(n)
    if text =~ '^\s*$' || indent(n) >= cur || (text =~ Passed && !Head(n, kind)) || (text =~ '^\h\w*:\s*$' && kind !=# 'python') || (String(n) && text !~ '^\s*`(')
      continue
    endif
    cur = indent(n)
    var h = Below(n, kind) ?? n
    if Head(h, kind) && index(out, h) < 0
      insert(out, h)
    endif
  endfor
  return out
enddef

# ─── where the project is ────────────────────────────────────────────────────────────────────────
def GitTop(dir: string): string
  var up = vimzip#file#Up(dir)
  var git = finddir('.git', up) ?? findfile('.git', up)
  return git ==# '' ? '' : fnamemodify(git, ':p:s?/$??:h')
enddef
# the nearest folder with one of these, no further up than the git repository's
def Nearest(dir: string, names: list<string>): string
  var top = GitTop(dir)
  var d = dir
  while true
    for name in names
      if filereadable(d .. '/' .. name) || name[0] ==# '*' && !empty(globpath(escape(d, ',\'), name, true, true))
        return d
      endif
    endfor
    if d ==# top || d ==# fnamemodify(d, ':h')
      return ''
    endif
    d = fnamemodify(d, ':h')
  endwhile
  return ''
enddef
def Under(file: string, dir: string): string
  return stridx(file, dir .. '/') == 0 ? strpart(file, len(dir) + 1) : file
enddef
def Regex(text: string): string
  return escape(text, '\.+*?()|[]{}^$')
enddef

# (a class of tests, by what is in it: its base may be one of the project's own, named anything)
def HasTests(at: number): bool
  for n in range(at + 1, line('$'))
    var text = getline(n)
    if text =~ '^\s*def\s\+test\|^\s*async\s\+def\s\+test' && indent(n) > indent(at)
      return true
    elseif text =~ '\S' && indent(n) <= indent(at) && text !~ '^\s*[])}#]'
      return false
    endif
  endfor
  return false
enddef

# ─── what runs them: {cmd, top, what, kind}, {} for no test here ─────────────────────────────────
const PythonFiles = ['pytest.ini', 'pyproject.toml', 'tox.ini', 'setup.cfg', 'setup.py']
def HasPytest(py: string): bool
  system(py .. ' -c "import sys, importlib.util as u; sys.exit(u.find_spec(\"pytest\") is None)"')
  return v:shell_error == 0
enddef
# the folder a Python file's tests run from (the debugger's too)
export def PythonTop(file: string): string
  var dir = fnamemodify(file, ':h')
  return Nearest(dir, PythonFiles) ?? GitTop(dir) ?? (Under(file, getcwd()) !=# file ? getcwd() : dir)
enddef
def Python(how: string, file: string): dict<any>
  var dir = fnamemodify(file, ':h')
  var top = PythonTop(file)
  # (python -m, as VSCode: the project's own modules are found from its top)
  var py = ''
  var pytest = true
  for d in [top, GitTop(dir)]
    for venv in ['.venv', 'venv', 'env']
      if py ==# '' && d !=# '' && executable(d .. '/' .. venv .. '/bin/python')
        py = shellescape(d .. '/' .. venv .. '/bin/python')
        # (one made with --system-site-packages has the system's pytest, and no program of its own for it)
        pytest = executable(d .. '/' .. venv .. '/bin/pytest') == 1 || HasPytest(py)
      endif
    endfor
    for [lock, tool] in [['uv.lock', 'uv'], ['poetry.lock', 'poetry'], ['Pipfile.lock', 'pipenv']]
      if py ==# '' && d !=# '' && filereadable(d .. '/' .. lock) && executable(tool)
        py = tool .. ' run python'
      endif
    endfor
  endfor
  var test = py .. ' -m pytest'
  if py ==# ''
    py = executable('python3') ? 'python3' : 'python'
    var module = HasPytest(py)
    pytest = module || executable('pytest') == 1
    test = module ? py .. ' -m pytest' : 'pytest'
  endif
  if !pytest
    test = py .. ' -m unittest'
  endif
  # (Django's own runner, unless pytest-django is set up: pytest alone knows no settings and no database)
  var site = Nearest(dir, ['manage.py'])
  if site !=# '' && indexof([top, site], (_, d) => indexof(['pytest.ini', '.pytest.ini'] + PythonFiles, (_, f) =>
      filereadable(d .. '/' .. f) && match(readfile(d .. '/' .. f), 'DJANGO_SETTINGS_MODULE\|django_settings') >= 0) >= 0) < 0
    [top, pytest, test] = [site, false, py .. ' manage.py test']
  endif
  var django = test =~# 'manage\.py'
  var run: dict<any> = {top: top, kind: 'python', what: 'all tests', cmd: test}
  if how ==# 'all'
    # (unittest looks into packages only by itself)
    run.cmd ..= !pytest && !django && isdirectory(top .. '/tests') && !filereadable(top .. '/tests/__init__.py') ? ' discover -s tests' : ''
    return run
  endif
  if fnamemodify(file, ':t') !~? 'test' && search('^\s*\%(import\|from\)\s\+\%(pytest\|unittest\)\>', 'nw') == 0
      || search('\C^\s*\%(async\s\+\)\?def\s\+test', 'nw') == 0
    return {}
  endif
  var names: list<string> = []
  if how ==# 'near'
    for l in Chain(line('.'), 'python')
      var [word, name] = matchlist(getline(l), '\(def\|class\)\s\+\(\w\+\)')[1 : 2]
      if word ==# 'class' && (name =~# '^Test' || getline(l) =~# 'Test' || HasTests(l))
        add(names, name)
      elseif word ==# 'def'
        # (a helper or a fixture: the tests of its class)
        if name =~# '^test'
          add(names, name)
        endif
        break
      endif
    endfor
  endif
  run.what = names[-1 :]->get(0, fnamemodify(file, ':t'))
  extend(run, {names: names, pytest: pytest, django: django ? site : ''})  # (for the debugger, see s:Suggest in dap.vim)
  var path = Under(file, top)
  if django
    run.cmd = test .. ' ' .. shellescape(join([substitute(fnamemodify(path, ':r'), '/', '.', 'g')] + names, '.'))
  elseif pytest
    run.cmd = test .. ' ' .. shellescape(join([path] + names, '::'))
  else
    var last = names[-1 :]->get(0, '') =~# '^test' ? '' : '.*'
    run.cmd = test .. (empty(names) ? '' : ' -k ' .. shellescape('*.' .. join(names, '.') .. last)) .. ' ' .. shellescape(path)
  endif
  return run
enddef

# the attributes above a function
def Attributes(l: number): string
  var out = matchstr(getline(l), '^\s*\zs#\[.\{-}\]\ze\s*\%(\a\)')
  for n in range(l - 1, max([1, l - 30]), -1)
    var text = getline(n)
    if text =~ '^\s*$' || indent(n) < indent(l) || indent(n) == indent(l) && text !~ '^\s*\%(#\[\|//\|[])}]\)'
      break
    elseif text !~ '^\s*//'
      out ..= ' ' .. text
    endif
  endfor
  return out
enddef
# The modules a file of a package is in: src/a/b.rs is a::b. One that is named elsewhere, #[path = "b_tests.rs"]
# mod tests; in the file beside it or in a folder above, by that
def Modules(top: string, parts: list<string>, file: string, deep = 0): list<string>
  var own = !empty(parts) && parts[-1] =~# '^\%(mod\|lib\|main\)$' ? parts[: -2] : copy(parts)
  if empty(own) || deep > 5
    return own
  endif
  var dir = fnamemodify(file, ':h')
  var name = fnamemodify(file, ':t')
  while dir ==# top || stridx(dir, top .. '/') == 0
    for f in globpath(escape(dir, ',\ *?[{`$'), '*.rs', 1, 1)
      if f ==# file
        continue
      endif
      var lines = readfile(f)
      for i in range(len(lines))
        if stridx(lines[i], name) < 0
          continue
        endif
        var path = matchstr(lines[i], '^\s*#\[\s*path\s*=\s*"\zs[^"]\+')
        if path ==# '' || simplify(dir .. '/' .. path) !=# file
          continue
        endif
        var mod = matchstr(join(lines[i : i + 3], ' '), '\<mod\s\+\zs\w\+\ze\s*;')
        if mod !=# ''
          var above = split(fnamemodify(Under(f, top), ':r'), '/')
          return Modules(top, above, f, deep + 1) + [mod]
        endif
      endfor
    endfor
    dir = fnamemodify(dir, ':h')
  endwhile
  return own
enddef
def Rust(how: string, file: string): dict<any>
  var top = Nearest(fnamemodify(file, ':h'), ['Cargo.toml'])
  if top ==# ''
    return {}
  endif
  if how ==# 'all'
    var all = top
    var up = top
    while up !=# '' && up !=# '/'
      if match(readfile(up .. '/Cargo.toml'), '^\s*\[workspace\]') >= 0
        all = up
      endif
      up = Nearest(fnamemodify(up, ':h'), ['Cargo.toml'])
    endwhile
    return {top: all, kind: 'rust', what: 'all tests', cmd: 'cargo test --no-fail-fast' .. (match(readfile(all .. '/Cargo.toml'), '^\s*\[workspace\]') >= 0 ? ' --workspace' : '')}
  endif
  const Test = '\<\%(test\|rstest\|test_case\|test_matrix\|quickcheck\|wasm_bindgen_test\)\>'
  if search('^\s*#\[\%(\s*cfg\)\@!.\{-}' .. Test .. '\|\<proptest!', 'nw') == 0
    return {}
  endif
  # the file's own module, and which of the package's programs it is in
  var parts = split(fnamemodify(Under(file, top), ':r'), '/')
  var target = ''
  var known = true
  if parts[0] ==# 'src' && get(parts, 1, '') ==# 'bin' && len(parts) > 2
    target = ' --bin ' .. shellescape(parts[2])
    parts = parts[3 :]
  elseif parts[0] ==# 'src'
    var lib = filereadable(top .. '/src/lib.rs') || match(readfile(top .. '/Cargo.toml'), '^\s*\[lib\]') >= 0
    var bin = filereadable(top .. '/src/main.rs')
    target = lib && parts !=# ['src', 'main'] ? ' --lib' : ''
    target ..= bin && parts !=# ['src', 'lib'] ? ' --bins' : ''
    parts = Modules(top .. '/src', parts[1 :], file)
  elseif index(['tests', 'examples', 'benches'], parts[0]) >= 0
      && (len(parts) == 2 || filereadable(join([top, parts[0], parts[1], 'main.rs'], '/')))
    target = ' --' .. {tests: 'test', examples: 'example', benches: 'bench'}[parts[0]] .. ' ' .. shellescape(parts[1])
    parts = parts[2 :]
  else
    known = false
    parts = []
  endif
  if parts[0 : 0] !=# ['src'] && !empty(parts) && parts[-1] =~# '^\%(mod\|lib\|main\)$'
    remove(parts, -1)
  endif
  var what = fnamemodify(file, ':t')
  var opts = ''
  var filter = empty(parts) ? '' : join(parts, '::') .. '::'
  if how ==# 'near'
    for l in Chain(line('.'), 'rust')
      var [word, name] = matchlist(getline(l), '\(fn\|mod\)\s\+\(\w\+\)')[1 : 2]
      if word ==# 'mod'
        filter ..= name .. '::'
        what = name
      else
        var above = Attributes(l)
        if substitute(above, '#\[\s*cfg\w*(.\{-})\]', '', 'g') =~ Test
          filter ..= name
          what = name
          # (rstest's and test_case's are several, named after it)
          opts = (known && above =~ '\<test\s*\%((.\{-})\)\?\]' && above !~ '\<\%(rstest\|test_case\|test_matrix\)\>' ? ' --exact' : '')
            .. ' --show-output' .. (above =~ '\<ignore\>' ? ' --include-ignored' : '')
        endif
        break
      endif
    endfor
  endif
  return {top: top, kind: 'rust', what: what, cmd: 'cargo test' .. target
    .. (filter .. opts ==# '' ? '' : ' -- ' .. (filter ==# '' ? '' : shellescape(filter)) .. opts)}
enddef

# (a file left out unless its tag is given, //go:build integration: go said there were no tests to run)
def Tags(): string
  var line = getline(1, 30)->filter((_, t) => t =~# "^//go:build ")->get(0, "")
  var tags = split(matchstr(line, 'build \zs.*'), '[^[:alnum:]_.!]\+')
    ->filter((_, t) => t !~# '^!\|^go\d\|^\%(ignore\|cgo\|race\|unix\|linux\|darwin\|windows\|\w*bsd\|js\|wasm\w*\|android\|ios\|amd64\|arm64\|arm\|386\|gc\|gccgo\)$')
  return empty(tags) ? '' : '-tags=' .. join(line =~ '&&' ? tags : tags[: 0], ',') .. ' '
enddef
# (the function that runs a testify suite, in another file of the package)
def SuiteIn(dir: string, suite: string, Func: string): string
  for f in globpath(escape(dir, ',\ *?[{`$'), '*_test.go', 1, 1)
    var name = ''
    for l in readfile(f)
      name = l =~# Func ? matchstr(l, ' \zs\w\+') : name
      if name !=# '' && l =~# '\<suite\.Run(.*\<' .. suite .. '\>'
        return name
      endif
    endfor
  endfor
  return ''
enddef
def Go(how: string, file: string): dict<any>
  var dir = fnamemodify(file, ':h')
  var top = Nearest(dir, ['go.mod']) ?? dir
  if how ==# 'all'
    return {top: top, kind: 'go', what: 'all tests', cmd: 'go test ./...'}
  elseif file !~# '_test\.go$'
    return {}
  endif
  const Func = '^func \(\%(Test\|Example\|Fuzz\|Benchmark\)\w*\)('
  var names: list<string> = []
  if how ==# 'near'
    for l in Chain(line('.'), 'go')
      var name = matchstr(getline(l), Func .. '\@>')->matchstr(' \zs\w\+')
      # (testify: a suite's method is a test within the function that runs the suite)
      var method = matchlist(getline(l), '^func (\w*\s*\*\?\(\w\+\)) \(Test\w*\)(')
      var run_it = getline(l) =~# '\<[tb]\.Run('
      var sub = matchstr(getline(l), '\<[tb]\.Run("\zs\%([^"\\]\|\\.\)*\ze"\s*,')
      if !empty(method)
        var ran = indexof(getline(1, '$'), (_, t) => t =~ '\<suite\.Run(.*\<' .. method[1] .. '\>')
        while ran >= 0 && getline(ran + 1) !~# Func
          ran -= 1
        endwhile
        var runner = ran < 0 ? SuiteIn(dir, method[1], Func) : matchstr(getline(ran + 1), ' \zs\w\+')
        if runner ==# ''
          break
        endif
        names = [runner, method[2]]
      elseif name !=# ''
        names = [name]
      elseif run_it && !empty(names)
        # (a name that is not known here, t.Run(tt.name, ...): any of them. The one in it was looked for right
        # below the test, and go said there were no tests to run)
        extend(names, sub ==# '' ? [''] : split(substitute(sub, '\s', '_', 'g'), '/'))
      elseif empty(names)
        break
      endif
    endfor
  endif
  while names[-1 :] ==# ['']
    remove(names, -1)
  endwhile
  var run: dict<any> = {top: dir, kind: 'go', what: fnamemodify(file, ':t'), names: names, tags: trim(Tags())}
  if !empty(names)
    run.what = join(mapnew(names, (_, n) => n ?? '...'), '/')
    run.regex = join(mapnew(names, (_, n) => n ==# '' ? '' : '^' .. Regex(n) .. '$'), '/')
    var rx = shellescape(run.regex)
    run.cmd = 'go test ' .. Tags() .. '-v ' .. (names[0] =~# '^Benchmark' ? "-run '^$' -bench " : '-run ') .. rx .. ' .'
    return run
  endif
  var all = getline(1, '$')->filter((_, t) => t =~# Func && t !~# '^func \%(Benchmark\|TestMain(\)')->map((_, t) => matchstr(t, ' \zs\w\+'))
  if empty(all)
    return {}
  endif
  run.cmd = 'go test ' .. Tags() .. '-run ' .. shellescape('^(' .. join(all, '|') .. ')$') .. ' .'
  return run
enddef

# a test macro's names: [suite, name] (GoogleTest), [name] (Catch2, doctest), [] (none)
def Macro(l: number): list<string>
  var text = join(getline(l, l + 3), ' ')
  var m = matchlist(text, '^\s*\(TYPED_TEST\|TEST\)\w*\s*(\s*\(\w\+\)\s*,\s*\(\w\+\)\s*)')
  if !empty(m)
    return [m[2], m[3]]
  endif
  m = matchlist(text, '^\s*\(\w\+\)\s*(\%(\s*[^",]\+,\)\?\s*"\(\%([^"\\]\|\\.\)*\)"')
  return empty(m) ? [] : [(m[1] =~# '^SCENARIO' ? 'Scenario: ' : '') .. substitute(m[2], '\\\(.\)', '\1', 'g')]
enddef
# the argument with which doctest's or Catch2's program runs only this case
def Case(l: number, name: string): string
  var any = getline(l) =~# 'TEMPLATE' ? '*' : ''
  # (a comma is between two names to both, a bracket is a tag to Catch2)
  return match(getline(1, '$'), '\<doctest\|DOCTEST_') >= 0 ? shellescape('-tc=' .. substitute(name, ',', '?', 'g') .. any)
    : shellescape(escape(name, '\,[]"') .. any)
enddef
def Ctest(how: string, file: string, root: string, jobs: number): dict<any>
  var build = root ==# '' ? '' : vimzip#cmake#command(root, jobs)
  if build ==# '' || !executable('ctest')
    return {}
  endif
  var dir = vimzip#cmake#dir(root)
  var run = {top: root, kind: 'c', what: 'all tests', dir: dir}
  var go = build .. ' && cd ' .. shellescape(dir) .. ' && '
  const run_all = 'ctest --output-on-failure'
  if how ==# 'all'
    run.cmd = go .. run_all
    return run
  endif
  var heads = how ==# 'near' ? Chain(line('.'), 'c')[: 0] : []
  if empty(heads)
    heads = range(1, line('$'))->filter((_, l) => getline(l) =~# Heads.c)
    run.what = fnamemodify(file, ':t')
  endif
  var tests = mapnew(heads, (_, l) => Macro(l))->filter((_, t) => !empty(t))
  if empty(tests)
    # (a program of its own: the test named after the file)
    if fnamemodify(file, ':t') !~? 'test'
      return {}
    endif
    run.cmd = go .. run_all .. ' -R ' .. shellescape(Regex(fnamemodify(file, ':t:r')))
    return run
  elseif len(tests) == 1
    run.what = join(tests[0], '.')
  endif
  # their names in ctest, where the project has each registered (gtest_discover_tests, catch_discover_tests)...
  var rx = mapnew(tests, (_, t) => len(t) == 2 ? '(^|[^A-Za-z0-9_])' .. t[0] .. '(/[0-9]+)?[.]' .. t[1] .. '(/|$)' : Regex(t[0]) .. '( - .*)?$')
  var some = shellescape(join(rx, '|'))
  # ... else the tests whose program was made of this file (its name is in it), all of them if there is none;
  # GoogleTest is told what to run there by its variable
  var gtest = copy(tests)->filter((_, t) => len(t) == 2)
    ->map((_, t) => printf('%s.%s:*/%s.%s/*:%s/*.%s:*/%s/*.%s', t[0], t[1], t[0], t[1], t[0], t[1], t[0], t[1]))
  var made = "n=$(ctest -N -V | awk '/^[0-9]+: Test command: /{print $1 + 0, $4}' | while read -r n c; do grep -qF "
    .. shellescape(fnamemodify(file, ':t')) .. ' "$c" 2>/dev/null && printf ",$n"; done); '
  if how ==# 'near' && len(tests) == 1 && empty(gtest)
    # (one of Catch2's or doctest's, whose program ctest has as one test: ctest cannot ask it for one, the
    # program itself can)
    var one = Case(heads[0], tests[0][0])
    run.cmd = go .. 'if ctest -N -R ' .. some .. " | grep -q 'Total Tests: 0$'; then "
      .. "p=$(ctest -N -V | awk '/^[0-9]+: Test command: /{print $4}' | while read -r c; do grep -qF "
      .. shellescape(fnamemodify(file, ':t')) .. ' "$c" 2>/dev/null && echo "$c" && break; done); if [ -n "$p" ]; then "$p" ' .. one
      .. '; else ' .. run_all .. '; fi; else ' .. run_all .. ' -R ' .. some .. '; fi'
    return run
  endif
  run.cmd = go .. 'if ctest -N -R ' .. some .. " | grep -q 'Total Tests: 0$'; then " .. made
    .. (empty(gtest) ? '' : 'GTEST_FILTER=' .. shellescape(join(gtest, ':')) .. ' ') .. run_all .. ' ${n:+-I 0,0,0$n}'
    .. '; else ' .. run_all .. ' -R ' .. some .. '; fi'
  return run
enddef

# {runner, top} of the nearest package.json that names one
def JsRunner(dir: string): list<string>
  var top = Nearest(dir, ['package.json'])
  while top !=# ''
    var pack: dict<any> = {}
    try
      pack = json_decode(join(readfile(top .. '/package.json'), "\n"))
    catch
    endtry
    var script = string(get(get(pack, 'scripts', {}), 'test', ''))
    var has = extend(copy(get(pack, 'dependencies', {})), get(pack, 'devDependencies', {}))
    # (the one its own test script runs before another that is there as well)
    for name in ['vitest', 'jest', 'mocha']->sort((a, b) => (stridx(script, b) >= 0 ? 1 : 0) - (stridx(script, a) >= 0 ? 1 : 0))
      if has_key(has, name) || script =~# '\<' .. name .. '\>'
        return [name, top]
      endif
    endfor
    if script =~# '\<node\>.*--test\>'
      return ['node', top]
    endif
    if top ==# GitTop(dir) || fnamemodify(top, ':h') ==# top
      break
    endif
    top = Nearest(fnamemodify(top, ':h'), ['package.json'])
  endwhile
  return []
enddef
# the title a test or a describe was given
def Title(l: number): string
  var line = getline(l) .. (getline(l) =~ '(\s*$' ? trim(getline(nextnonblank(l + 1))) : '')
  # (each()'s own values may be text as well)
  var title = matchlist(line, (line =~ '\.each\>.*)(' ? '\.each\>.*)' : '') .. '(\s*\([''"`]\)\(\%(\\.\|\%(\1\)\@!.\)*\)\1')->get(2, '')
  return substitute(title, '\\\(.\)', '\1', 'g')
enddef
def Js(how: string, file: string): dict<any>
  var found = JsRunner(fnamemodify(file, ':h'))
  if empty(found)
    return {}
  endif
  var [runner, top] = found
  var exe = findfile('node_modules/.bin/' .. runner, vimzip#file#Up(top))
  exe = runner ==# 'node' ? 'node --test' : (exe ==# '' ? 'npx ' .. runner : shellescape(fnamemodify(exe, ':p'))) .. (runner ==# 'vitest' ? ' run' : '')
  if how ==# 'all'
    return {top: top, kind: 'js', what: 'all tests', cmd: exe}
  elseif search(Heads.other .. '\|' .. Open, 'nw') == 0
    return {}
  endif
  # (app/[id].test.js: Jest takes a path as a regular expression and node, from 21 on, as a glob, which is
  # another file or none; a folder (shop) was not found by Jest either)
  var path = Under(file, top)
  if runner ==# 'node' && path =~ '[[*?{]' && str2nr(matchstr(system('node --version'), '\d\+')) > 20
    path = substitute(path, '[[*?{]', '[&]', 'g')
  endif
  path = (runner ==# 'jest' ? ' --runTestsByPath ' : ' ') .. shellescape(path)
  var titles = how ==# 'near' ? Chain(line('.'), 'other')->mapnew((_, l) => Title(l))->filter((_, t) => t !=# '') : []
  if empty(titles)
    return {top: top, kind: 'js', what: fnamemodify(file, ':t'), cmd: exe .. path}
  endif
  # (what each() and a template put into a title is not known here)
  var parts = mapnew(titles, (_, t) => split(t, '%[sdifjoOpc#]\|\${[^}]*}\|\$\h[[:alnum:]_.]*', 1)->map((_, w) => Regex(w))->join('.*'))
  var here = Chain(line('.'), 'other')[-1]
  var end = getline(here) =~# '^\s*\%(test\.\)\?\%(describe\|context\|suite\)\>' ? '' : '$'
  return {top: top, kind: 'js', what: titles[-1], cmd: runner ==# 'node' ? exe .. ' --test-name-pattern=' .. shellescape('^' .. parts[-1] .. end) .. path
    : exe .. path .. (runner ==# 'mocha' ? ' -g ' : ' -t ') .. shellescape('^' .. join(parts, runner ==# 'vitest' ? ' (> )?' : ' ') .. end)}
enddef

# the test's name for a command of one's own
def Name(): string
  var kind = Kind()
  for l in reverse(Chain(line('.'), kind))
    var text = getline(l)
    var name = kind ==# 'c' ? join(Macro(l), '.') : kind ==# 'other' ? Title(l)
      : matchlist(text, '\%(def\|fn\|func\)\s\+\(\w\+\)')->get(1, '')
    if name !=# ''
      return name
    endif
  endfor
  return ''
enddef

# the tests by the build tool of a project whose runner is not known here
def Built(dir: string): dict<any>
  for [names, cmd] in [[['Makefile', 'makefile', 'GNUmakefile'], 'make'], [['pom.xml'], 'mvn'], [['build.gradle', 'build.gradle.kts'], 'gradle'], [['*.sln', '*.csproj'], 'dotnet']]
    var top = Nearest(dir, names)
    var own = top .. '/' .. cmd .. 'w'
    var run = executable(own) ? './' .. cmd .. 'w' : executable(cmd) ? cmd : ''
    var goal = 'test'
    if top !=# '' && cmd ==# 'make'
      var rules = readfile(top .. '/' .. filter(copy(names), (_, n) => filereadable(top .. '/' .. n))[0])
      goal = indexof(['test', 'tests', 'check'], (_, t) => match(rules, '^' .. t .. '\s*:=\@!') >= 0) < 0 ? ''
        : filter(['test', 'tests', 'check'], (_, t) => match(rules, '^' .. t .. '\s*:=\@!') >= 0)[0]
    endif
    if top !=# '' && run !=# '' && goal !=# ''
      return {top: top, kind: '', what: run .. ' ' .. goal, cmd: run .. ' ' .. goal}
    endif
  endfor
  return {}
enddef
def FindIt(how: string, root: string, jobs: number): dict<any>
  var file = bufname('') ==# '' || &buftype !=# '' ? '' : expand('%:p')
  var own = get(g:, 'vimzip_test', '')
  if own !=# ''
    if file ==# '' && how !=# 'all' && own =~ '{\%(file\|name\|line\)}'
      return {}
    endif
    var name = how ==# 'near' && own =~ '{name}' ? Name() : ''
    var put = {file: how ==# 'all' ? '' : shellescape(Under(file, getcwd())), line: how ==# 'near' ? string(line('.')) : '',
      name: shellescape(name)}
    return {top: getcwd(), kind: '', what: how ==# 'all' || file ==# '' ? 'all tests' : name ?? fnamemodify(file, ':t'),
      cmd: substitute(own, '{\(file\|line\|name\)}', (m) => put[m[1]], 'g')}
  endif
  var kind = file ==# '' ? 'other' : Kind()
  if kind ==# 'other' && how ==# 'all'
    # (by what is in the project)
    file = file ?? getcwd() .. '/x'
    var dir = fnamemodify(file, ':h')
    kind = Nearest(dir, ['Cargo.toml']) !=# '' ? 'rust' : Nearest(dir, ['go.mod']) !=# '' ? 'go'
      : root !=# '' ? 'c' : !empty(JsRunner(dir)) ? 'js' : Nearest(dir, PythonFiles + ['conftest.py', 'requirements.txt']) !=# '' ? 'python' : 'other'
  endif
  var found = kind ==# 'python' ? Python(how, file) : kind ==# 'rust' ? Rust(how, file) : kind ==# 'go' ? Go(how, file)
    : kind ==# 'c' ? Ctest(how, file, root, jobs) : kind ==# 'js' || &filetype =~# '^\%(java\|type\)script' ? Js(how, file) : {}
  return empty(found) && how ==# 'all' ? Built(file ==# '' ? getcwd() : fnamemodify(file, ':h')) : found
enddef

# ─── how it went ─────────────────────────────────────────────────────────────────────────────────
# (names are from the folder it ran in, cargo's from the workspace's, ninja's from the build folder)
def Place(run: dict<any>, name: string): string
  if name[0] ==# '/'
    return filereadable(name) ? name : ''
  endif
  var dirs = [run.top] + (has_key(run, 'dir') ? [run.dir] : [])
  var top = GitTop(run.top)
  var d = run.top
  while top !=# '' && d !=# top && d !=# '/'
    d = fnamemodify(d, ':h')
    add(dirs, d)
  endwhile
  for dir in dirs
    if filereadable(dir .. '/' .. name)
      return simplify(dir .. '/' .. name)
    endif
  endfor
  return ''
enddef
def Item(file: string, lnum: any, text: string, col = 0): dict<any>
  return {filename: file, lnum: type(lnum) == v:t_number ? lnum : str2nr(lnum), col: col, type: 'E', text: trim(text)}
enddef
# where a function is, for a test that says no place: [file, line]
def Defined(files: list<string>, pat: string): list<any>
  for f in files
    if f !=# '' && filereadable(f)
      var l = match(readfile(f), pat)
      if l >= 0
        return [f, l + 1]
      endif
    endif
  endfor
  return []
enddef
# Python's line between an exception and the one raised from it: the last is what the test failed with, and
# its traceback begins in the test (the first's where it was caught)
const Raised = '^\%(  | \)\?\%(The above exception was the direct cause of\|During handling of the above exception,\)'
def Sum(lines: list<string>, pat: string): number
  return reduce(lines, (n, l) => n + str2nr(matchstr(l, pat)), 0)
enddef

# unittest's: "FAIL: test_x (tests.test_a.C.test_x)", its traceback, and what went wrong at the left
def SaidUnittest(run: dict<any>, lines: list<string>): dict<any>
  var items: list<any> = []
  var [title, at, text] = ['', [], '']
  var bad = {}
  var Done = () => {
    if title !=# '' && !empty(at)
      add(items, Item(at[0], at[1], title .. ': ' .. (text ?? 'failed')))
    endif
  }
  for l in lines
    var m = matchlist(l, '^\%(FAIL\|ERROR\): \(\S\+\) \=\(.*\)$')
    if !empty(m)
      Done()
      # (a subtest's own values are kept: [name] (i=2))
      var class = matchstr(m[2], '^(\zs[^)]\+')->split('\.')->filter((_, n) => n !=# m[1])->get(-1, '')
      [title, at, text] = [(class ==# '' || class ==# '__main__' ? '' : class .. '.') .. m[1] .. matchstr(m[2], ') \zs.*'), [], '']
      if m[2] =~# '\<_FailedTest\.'
        title = m[1]
      endif
      # (once for a test with several bad subtests or whose tearDown fails too)
      if m[1] !~# '^\%(setUp\|tearDown\)\%(Class\|Module\)$'
        bad[m[1] .. matchstr(m[2], '^([^)]*)')] = 1
      endif
      continue
    elseif l =~# '^Ran \d\+ test'
      break
    elseif l =~# '^UNEXPECTED SUCCESS: '
      Done()
      title = ''
      m = matchlist(l, '(\(\%(\h\w*\.\)\+\)\(\h\w*\)\.\(\h\w*\))$')
      var here = empty(m) ? [] : Defined([Place(run, substitute(m[1], '\.', '/', 'g')[: -2] .. '.py')], '\<def\s\+' .. m[3] .. '\>')
      if !empty(here)
        add(items, Item(here[0], here[1], m[2] .. '.' .. m[3] .. ': passed, though marked @expectedFailure'))
      endif
      continue
    elseif title !=# '' && l =~# Raised
      [at, text] = [[], '']
    endif
    m = matchlist(l, '^\%(  |\)\?\s\+File "\(.\{-}\)", line \(\d\+\)\(, in\)\?')
    if !empty(m)
      # (the first of the project's own: the test, not what it called; a line that cannot be read, that)
      if (empty(at) || m[3] ==# '') && m[1] !~ '/\%(site-packages\|lib/python[0-9.]\+\)/' && Place(run, m[1]) !=# ''
        at = [Place(run, m[1]), m[2]]
      endif
    elseif title !=# '' && text ==# '' && l =~# '^\%(  | \)\?[A-Za-z_][[:alnum:]_.]*\%(:\|$\)' && l !~# '^Traceback\|^ImportError: Failed to import test module: '
      text = substitute(l, '^  | ', '', '')
    endif
  endfor
  Done()
  var ran = Sum(lines, '^Ran \zs\d\+')
  var sums = copy(lines)->filter((_, l) => l =~ '^FAILED (')
  var failed = Sum(sums, 'failures=\zs\d\+') + Sum(sums, 'errors=\zs\d\+') + Sum(sums, 'unexpected successes=\zs\d\+')
  var passed = ran - len(bad) - Sum(sums, 'unexpected successes=\zs\d\+') - Sum(copy(lines)->filter((_, l) => l =~ '^\%(FAILED\|OK\) ('), 'skipped=\zs\d\+')
  return {items: items, failed: failed, passed: max([0, passed]), none: ran == 0}
enddef

def SaidPython(run: dict<any>, lines: list<string>): dict<any>
  var items: list<any> = []
  var [title, file, lnum, text] = ['', '', '', '']
  var marked = {}
  var words = {}
  var first = ''  # (line of what it says)
  var Done = () => {
    if file !=# ''
      add(items, Item(file, lnum, title .. ': ' .. (text ?? 'failed')))
      marked[title] = 1
      # (a subtest's: C.test_x (i=2))
      marked[substitute(title, ' [[(].*', '', '')] = 1
    elseif title !=# ''
      # (no place given, as for an async test without its plugin or a strict xfail that passed: by the summary)
      words[title] = text ?? first
    endif
  }
  var native = false
  var places: list<list<any>> = []
  if match(lines, '^Ran \d\+ test') >= 0
    return SaidUnittest(run, lines)
  endif
  var printed = 0  # (what the test itself wrote is not read: up to the next line as wide as the one above it)
  for l in lines
    if l =~ '^-\+ Captured \S.* -\+$'
      printed = strwidth(l)
      continue
    elseif printed > 0 && (l !~ '^\([_=]\)\1* .* \1\+$' || strwidth(l) < printed)
      continue
    endif
    printed = 0
    var m = matchlist(l, '^\([_―]\)\1* \(\S.\{-}\) \1\+$')
    if !empty(m) || l =~ '^=\{3,} .* =\{3,}$'
      Done()
      [title, file, lnum, text] = [get(m, 2, ''), '', '', '']
      native = false
      first = ''
      continue
    elseif title ==# ''
      # (its summary, for a test shown without a traceback: --tb=no, or without a place)
      m = matchlist(l, '^\%(FAILED\|ERROR\|SUBFAILED\%(\[.\{-}\]\)\?\%((.\{-})\)\?\) \(\S.\{-}\.py\)::\([^ []\+\%(\[.\{-}\]\)\?\)\%( - \(.*\)\)\?$')
      var name = empty(m) ? '' : substitute(m[2], '\[.*', '', '')
      var full = name ==# '' ? '' : substitute(name, '::', '.', 'g') .. strpart(m[2], len(name))
      var titles = name ==# '' ? [] : [full, 'ERROR at setup of ' .. full, 'ERROR at teardown of ' .. full]
      if name !=# '' && indexof(titles, (_, t) => has_key(marked, t)) < 0
        var at = Defined([Place(run, m[1])], '\<def\s\+' .. split(name, '::')[-1] .. '\>')
        var said = titles->mapnew((_, t) => get(words, t, ''))->filter((_, t) => t !=# '')->get(0, '')
        if m[3] ==# '' && said !=# ''
          m[3] = said
        endif
        # (--tb=line: "file:line: text", without the name)
        var i = m[3] ==# '' ? -1 : indexof(places, (_, p) => p[0] ==# Place(run, m[1]) && stridx(p[2], substitute(m[3], '\.\.\.$', '', '')) == 0)
        at = i >= 0 ? remove(places, i) : at
        if !empty(at)
          add(items, Item(at[0], at[1], full .. ': ' .. (m[3] ?? 'failed')))
        endif
      endif
      m = matchlist(l, '^ERROR \(\S.\{-}\.py\)\%( - \(.*\)\)\?$')
      if !empty(m) && !has_key(marked, 'ERROR collecting ' .. m[1]) && Place(run, m[1]) !=# ''
        add(items, Item(Place(run, m[1]), 1, m[1] .. ': ' .. (m[2] ?? 'cannot be read')))
      endif
      m = matchlist(l, '^\(\S.\{-}\.py\):\(\d\+\): \(\S.*\)')
      if !empty(m)
        add(places, [Place(run, m[1]), str2nr(m[2]), m[3]])
      endif
      continue
    endif
    if l =~# Raised
      [file, lnum, text] = ['', '', '']
      continue
    endif
    first = first ?? trim(l)
    # (--tb=native: Python's own traceback)
    # (an ExceptionGroup's has a line at the left, a missing fixture's test only "file x.py, line 3")
    m = matchlist(l, '^\%(  | \)\?  File "\(.\{-}\)", line \(\d\+\), in \|^file \(\S.\{-}\.py\), line \(\d\+\)$')
    m = !empty(m) && m[1] ==# '' ? ['', m[3], m[4]] : m
    if !empty(m)
      if file ==# '' && m[1] !~ '\<\%(site-packages\|lib/python[0-9.]\+\)/'
        [file, lnum] = [Place(run, m[1]), m[2]]
      endif
      native = true
      continue
    elseif native && l =~ '^\%(  | \)\?\h[[:alnum:]_.]*\%(: \|$\)' && text ==# ''
      text = substitute(l, '^  | ', '', '')
      continue
    endif
    m = matchlist(l, '^E\s\+File "\(.\{-}\)", line \(\d\+\)')
    if !empty(m)
      [file, lnum] = [Place(run, m[1]), m[2]]
      continue
    endif
    m = matchlist(l, '^E\s\+\(\S.*\)')
    if !empty(m) && (text ==# '' || text !~# '^\w*Error\>' && m[1] =~# '^SyntaxError: \|^IndentationError: ')
      text = m[1]
      continue
    endif
    # (the first of the project's own: the test, not what it called)
    m = matchlist(l, '^\(\S.\{-}\.py\):\(\d\+\): ')
    if !empty(m) && file ==# '' && m[1] !~ '\<\%(site-packages\|lib/python[0-9.]\+\)/'
      [file, lnum] = [Place(run, m[1]), m[2]]
    endif
  endfor
  Done()
  var sums = copy(lines)->filter((_, l) => l =~ '^=\+ .*\<in [0-9.]\+s\|^\d\+ .*\<in [0-9.]\+s')
  # (a long one has only one = on each side; pytest-sugar's, one below the other)
  var sugar = match(lines, '^Results ([0-9.]\+s):')
  if sugar >= 0
    extend(sums, filter(copy(lines[sugar :]), (_, l) => l =~ '^\s\+\d\+ \%(passed\|failed\|errors\?\)$'))
  endif
  var failed = Sum(sums, '\d\+\ze failed') + Sum(sums, '\d\+\ze errors\?\>')
  var passed = Sum(sums, '\d\+\ze passed')
  # (-qq says no numbers)
  failed = empty(sums) ? len(items) : failed
  return {items: items, failed: failed, passed: passed, none: match(lines, '\<no tests ran\|^collected 0 items$') >= 0 && empty(items)}
enddef

def SaidRust(run: dict<any>, lines: list<string>): dict<any>
  var items: list<any> = []
  var told = {}
  var name = ''
  var at: list<any> = []
  var errs = {}
  for l in lines
    if !empty(at)
      # (the message is on the lines below the place)
      # (pretty_assertions': the two values below a blank line, the lines that differ marked)
      if at[4] =~# '^assertion failed: `(' && l =~ '^\s*$\|^ \|^Diff <'
        continue
      elseif l =~ '^\%(note: \|stack backtrace\|thread \|----\)\|^$'
        add(items, Item(at[0], at[1], at[3] .. ': ' .. (at[4] ?? 'failed'), at[2]))
        at = []
      else
        at[4] ..= (at[4] ==# '' ? '' : ', ') .. trim(l)
        continue
      endif
    endif
    # (a documentation test is "src/lib.rs - add (line 6)")
    var m = matchlist(l, '^---- \(\S\+\)\( - .* (line \d\+)\)\?\%( - .*\)\? stdout ----$')
    if !empty(m)
      name = m[1] .. m[2]
      continue
    endif
    m = matchlist(l, '^thread ''\(.\{-}\)'' \%((\d\+) \)\?panicked at \%(''\(.*\)'', \)\?\(\S.\{-}\):\(\d\+\):\(\d\+\):\?$')
    if !empty(m)
      # (--show-output has those of tests that pass by panicking too)
      var test = name ?? m[1]
      var file = Place(run, m[3])
      var doc = matchstr(test, ' (line \zs\d\+')
      if doc !=# '' && file !=# ''
        # (its first line; the panic's own is a line of the program rustdoc made of it)
        m[4] = doc
      endif
      if file !=# '' && !has_key(told, test)
        told[test] = 1
        at = [file, m[4], str2nr(m[5]), test, m[2]]
      endif
      continue
    endif
    m = matchlist(l, '^Error: \(.*\)\|^note: \(test did not panic.\{-}\)\%( at \S\+:\d\+:\d\+\)\?$')
    if !empty(m) && name !=# ''
      errs[name] = m[1] .. m[2]
    endif
  endfor
  if !empty(at)
    add(items, Item(at[0], at[1], at[3] .. ': ' .. (at[4] ?? 'failed'), at[2]))
  endif
  var fails = copy(lines)->map((_, l) => matchstr(l, '^test \zs\S\+\%( - .* (line \d\+)\)\?\ze .*\.\.\. FAILED'))->filter((_, n) => n !=# '')
  filter(items, (_, i) => index(fails, matchstr(i.text, '^\S\+\%( - .\{-} (line \d\+)\)\?\ze: ')) >= 0 || empty(fails))
  # (one that returned an error, or should have panicked: at its name)
  for n in fails
    if !has_key(told, n)
      var last = split(n, '::')[-1]
      var files = [get(run, 'file', '')] + globpath(escape(run.top, ',\ *?[{`$'), 'src/**/*.rs', 1, 1) + globpath(escape(run.top, ',\ *?[{`$'), 'tests/**/*.rs', 1, 1)
      var def = Defined(files, '\<fn\s\+' .. last .. '\>')
      if !empty(def)
        add(items, Item(def[0], def[1], n .. ': ' .. get(errs, n, 'failed')))
      endif
    endif
  endfor
  var passed = Sum(lines, '^test result: .\{-}\zs\d\+\ze passed')
  var failed = Sum(lines, '^test result: .\{-}\zs\d\+\ze failed')
  return {items: items, failed: failed, passed: passed, none: match(lines, '^test result: ') >= 0 && passed + failed == 0}
enddef

def SaidGo(run: dict<any>, lines: list<string>): dict<any>
  var words: dict<string> = {}
  var logs = {}  # test: [[file, line, text], ...]
  var fails: list<string> = []
  var name = ''
  var last: list<any> = []
  var panic = ''
  var items: list<any> = []
  var example: list<string> = []
  var more = false
  var building = false
  var module = filereadable(run.top .. '/go.mod') ? matchstr(get(filter(readfile(run.top .. '/go.mod'), (_, l) => l =~ '^module\s'), 0, ''), '^module\s\+"\?\zs[^" ]\+') : ''
  # the package's name comes after its tests
  var Done = (pkg: string) => {
    var dir = module !=# '' && stridx(pkg, module .. '/') == 0 ? strpart(pkg, len(module) + 1) .. '/' : ''
    for n in fails
      for [f, l, t] in get(logs, n, [])
        add(items, Item(Place(run, dir .. f), l, n .. ': ' .. (t ?? 'failed')))
      endfor
      # (one that only failed, with no words, and is not there for one within it)
      if empty(get(logs, n, [])) && indexof(fails, (_, o) => stridx(o, n .. '/') == 0) < 0
        var def = Defined(globpath(escape(run.top .. '/' .. dir, ',\ *?[{`$'), '*_test.go', 1, 1), '^func ' .. split(n, '/')[0] .. '(')
        if !empty(def) && indexof(items, (_, i) => stridx(i.text, n .. ': panic: ') == 0) < 0
          add(items, Item(def[0], def[1], n .. ': ' .. get(words, n, 'failed')))
        endif
      endif
    endfor
    logs = {}
    last = []
  }
  var failed = 0
  var passed = 0
  for l in lines
    var m = matchlist(l, '^\s*\%(=== \%(RUN\|CONT\|NAME\|PAUSE\)\|--- \(FAIL\|PASS\|SKIP\):\)\s\+\(\S\+\)')
    if empty(m) && l =~ '--- '
      # (behind what the test printed without a new line)
      m = matchlist(l, '--- \(FAIL\|PASS\|SKIP\): \(\S\+\) ([0-9.]\+s)$')
    endif
    if !empty(m)
      name = m[2]
      last = []
      example = name =~# '^Example' && m[1] ==# 'FAIL' ? [name] : []
      if m[1] ==# 'FAIL'
        add(fails, name)
      elseif m[1] ==# 'PASS'
        passed += name =~ '/' ? 0 : 1
      endif
      continue
    endif
    # (an example's: "got:", what it printed, "want:", what it should have)
    if !empty(example) && l !~# '^FAIL\|^PASS\|^ok\s\|^exit status'
      words[example[0]] = trim(get(words, example[0], '') .. ' ' .. trim(l))
      continue
    endif
    m = matchlist(l, '^\%(FAIL\|ok\)\s\+\(\S\+\)\s')
    if !empty(m)
      Done(m[1])
      failed += len(filter(copy(fails), (_, n) => indexof(fails, (_, o) => stridx(o, n .. '/') == 0) < 0))
      [fails, name, panic] = [[], '', '']
      continue
    endif
    # (a package that does not compile, beside others whose tests ran: only theirs were listed)
    building = l =~ '^# \S' || building && l !~# '^\%(FAIL\|ok\)\>\|^\%(---\|===\) '
    m = !building ? [] : matchlist(l, '^\%(vet: \)\?\(\S.\{-}\.go\):\(\d\+\):\(\d\+\): \(\S.*\)')
    if !empty(m) && Place(run, m[1]) !=# ''
      add(items, Item(Place(run, m[1]), m[2], m[4], str2nr(m[3])))
      continue
    endif
    m = matchlist(l, '^panic: \(.*\)')
    if !empty(m)
      panic = panic ?? substitute(m[1], ' \[recovered.*', '', '')
      continue
    endif
    # (the first of the project's own files in the stack)
    m = matchlist(l, '^\s\+\(/\S.\{-}\.go\):\(\d\+\) +0x')
    if !empty(m) && panic !=# '' && panic !=# "\n" && stridx(m[1], GitTop(run.top) ?? run.top) == 0
      add(items, Item(m[1], m[2], (fails[-1 :]->get(0, name)) .. ': panic: ' .. panic))
      panic = "\n"
      continue
    endif
    m = matchlist(l, '^\s\+\(\S\+\.go\):\(\d\+\): \?\(.*\)')
    if !empty(m) && name !=# ''
      last = [m[1], m[2], trim(m[3])]
      logs[name] = add(get(logs, name, []), last)
      more = last[2] !=# ''
      continue
    elseif more && !empty(last) && l =~ '^\s\{8,}\S' && strlen(last[2]) < 160
      # (a message of several lines, "got 2" and "want 3" below it)
      last[2] ..= ' ' .. trim(l)
      continue
    endif
    # (testify's words are below)
    m = matchlist(l, '^\s\+Error:\s\+\(\S.*\)\|^\s\+\(\%(expected\|actual\)\s*: .*\)')
    if !empty(m) && !empty(last)
      last[2] ..= (last[2] ==# '' ? '' : ' ') .. trim(m[1] .. m[2])
    elseif !empty(last) && last[2] =~ ':$' && l =~ '^\s\{8,}\S' && l !~ '^\s\+\%(Error Trace\|Test\):'
      # ("Received unexpected error:", the error below it)
      last[2] ..= ' ' .. trim(l)
    elseif !empty(last) && l =~ '^\s\+Messages:\s\+\S'
      last[2] ..= ' (' .. matchstr(l, 'Messages:\s\+\zs.*\S') .. ')'
    endif
  endfor
  Done('')
  failed += len(filter(copy(fails), (_, n) => indexof(fails, (_, o) => stridx(o, n .. '/') == 0) < 0))
  filter(items, (_, i) => i.filename !=# '')
  return {items: items, failed: failed, passed: passed,
    none: match(lines, 'no tests to run\|\[no test files\]') >= 0 && match(lines, '^\s*--- \|^FAIL\|^ok\%(.*no tests to run\)\@!') < 0}
enddef

def SaidCtest(run: dict<any>, lines: list<string>): dict<any>
  var items: list<any> = []
  var at: list<any> = []
  var name = ''
  var Done = () => {
    if !empty(at) && at[0] !=# ''
      add(items, Item(at[0], at[1], (name ==# '' ? '' : name .. ': ') .. (at[2] ?? 'failed')))
    endif
    at = []
  }
  # a GoogleTest test that says no place (it threw, it crashed): where it is written
  var Written = (test: string): list<any> => {
    var top = escape(run.top, ',\ *?[{`$')
    var files = [get(run, 'file', '')] + (get(run, 'file', '') =~# '/x$' || get(run, 'what', '') ==# 'all tests' ? globpath(top .. '/test,' .. top .. '/tests,' .. top .. '/src,' .. top, '**/*test*.c*', 1, 1)[: 499] : [])
    var parts = split(test, '\.')
    return len(parts) < 2 ? [] : Defined(files, '\<\%(TYPED_\)\?TEST\w*\s*(\s*\%(' .. join(split(parts[0], '/'), '\|') .. '\)\s*,\s*' .. split(parts[1], '/')[0] .. '\>')
  }
  var prev = ''
  var open = ''
  var crash = ''
  for l in lines
    var m = matchlist(l, '^\[ RUN      \] \(\S\+\)')
    if !empty(m)
      Done()
      [name, open] = [m[1], m[1]]
      continue
    elseif l =~ '^\[\s*\%(OK\|FAILED\|SKIPPED\)\s*\] '
      open = ''
    elseif l =~ '^\s*\d\+/\d\+ Test\s*#\|^\s*Start\s\+\d\+: \|^\d\+% tests passed\|\<Segmentation fault\|^Aborted\>'
      if open !=# ''
        var def = Written(open)
        if !empty(def) && indexof(items, (_, i) => stridx(i.text, open .. ': ') == 0) < 0
          add(items, Item(def[0], def[1], open .. ': crashed' .. (crash ==# '' ? '' : ' (' .. crash .. ')')))
        endif
      endif
      open = ''
      crash = matchstr(l, '\*\*\*\%(Exception: \)\?\zs\S.\{-}\ze\s\+[0-9.]\+ sec')
    elseif l =~# '^TEST CASE:  '
      # (doctest's)
      name = trim(strpart(l, 10))
    elseif prev =~ '^-\{70,}$' && l =~ '^\S' && l !~ ':\d\+$'
      # (Catch2's headline)
      Done()
      name = l
    endif
    prev = l
    # GoogleTest; Catch2; doctest; assert()
    m = matchlist(l, '^\(\S.\{-}\):\(\d\+\): \%(Failure\|FAILED:\)$')
    if !empty(m)
      Done()
      at = [Place(run, m[1]), m[2], '']
      continue
    elseif l =~# '^unknown file: Failure$'
      Done()
      var def = Written(name)
      at = empty(def) ? [] : def + ['']
      continue
    endif
    m = matchlist(l, '^\(\S.\{-}\):\(\d\+\): \%(FATAL \)\?ERROR: \(.*\)')
    if !empty(m)
      Done()
      add(items, Item(Place(run, m[1]), m[2], (name ==# '' ? '' : name .. ': ') .. m[3]))
      continue
    endif
    m = matchlist(l, '^\%(Assertion failed: .*\|\S.\{-}: \(\S.\{-}\):\(\d\+\): .\{-}: \(Assertion .* failed\)\.\)$')
    if !empty(m) && m[1] !=# ''
      Done()
      add(items, Item(Place(run, m[1]), m[2], m[3]))
      continue
    endif
    if !empty(at)
      if l =~ '^\[\|^\s*$\|^[=-]\{10,}'
        Done()
      else
        at[2] ..= (at[2] ==# '' ? '' : ' ') .. trim(l)
      endif
    endif
  endfor
  Done()
  filter(items, (_, i) => i.filename !=# '')
  var total = Sum(lines, '^\d\+% tests passed.* out of \zs\d\+')
  var failed = Sum(lines, '^\d\+% tests passed, \zs\d\+')
  var passed = total - failed
  # (GoogleTest, Catch2 and doctest count the cases within a program, which is one test to ctest)
  for l in lines
    if l =~ '^\%(\[doctest\] \)\?test cases:\s*\d'
      var bad = str2nr(matchstr(l, '\d\+\ze failed'))
      passed += str2nr(matchstr(l, '\d\+\ze passed'))
      failed = max([0, failed - (bad > 0 ? 1 : 0)]) + bad
    elseif l =~ '^ \d\+ FAILED TESTS\?$'
      failed = max([0, failed - 1]) + str2nr(matchstr(l, '\d\+'))
    elseif l =~ '^\[  PASSED  \] \d'
      passed += str2nr(matchstr(l, '\d\+'))
    elseif l =~ '^All tests passed ('
      passed += str2nr(matchstr(l, '\d\+\ze test cases\?)'))
    endif
  endfor
  return {items: items, passed: passed, failed: failed, none: passed + failed == 0 && match(lines, '^No tests\%( were found\| ran\)\|^No test cases matched') >= 0}
enddef

# where a test that says no place is written (it threw a text, not an Error), by its describes' and its own title
def Titled(run: dict<any>, file: string, title: string): list<any>
  var top = escape(run.top, ',\ *?[{`$')
  var files = file !=# '' ? [Place(run, file)] : [get(run, 'file', '')]
  if file ==# '' && (files[0] =~# '/x$' || get(run, 'what', '') ==# 'all tests')
    files = split(globpath(top, '{test,tests,spec,src,t,__tests__}/**/*.{js,ts,jsx,tsx,mjs,cjs,mts,cts}', 1, 0), "\n")->filter((_, n) => n !~# '/node_modules/')[: 499]
  endif
  var [best, most] = [[], 0]
  for f in filter(files, (_, n) => n !=# '' && filereadable(n))
    var lnum = 0
    for l in readfile(f)
      lnum += 1
      var t = l =~ Heads.other ? matchlist(l, '(\s*\([''"`]\)\(\%(\\.\|\%(\1\)\@!.\)*\)\1')->get(2, '')->substitute('\\\(.\)', '\1', 'g') : ''
      if strlen(t) > most && strpart(title, strlen(title) - strlen(t)) ==# t
        [best, most] = [[f, lnum], strlen(t)]
      endif
    endfor
  endfor
  return best
enddef
def SaidJs(run: dict<any>, lines: list<string>): dict<any>
  var items: list<any> = []
  var [title, text] = ['', '']
  var [plain, file_now] = ['', '']
  var naming = false
  var told = {}
  var placed = {}
  # (those without a place, looked for at the end: Mocha and node name each a first time as it runs)
  var lost: dict<list<string>> = {}
  var Lost = () => {
    if title !=# '' && text !=# ''
      lost[title] = [file_now, plain, text]
    endif
  }
  for l in lines
    # (Jest's and Vitest's file)
    var suite = matchlist(l, '^\s*FAIL\s\+\(\S\+\)\(\%( \[.*\]\| (.*)\)\?$\)\?')
    if !empty(suite)
      Lost()
      file_now = suite[1]
      [title, plain, text] = [l =~ ' > ' ? '' : file_now, '', '']
      if title !=# ''
        continue
      endif
    endif
    # (node's, above each)
    suite = matchlist(l, '^test at \(\S.*\):\d\+:\d\+$')
    if !empty(suite)
      Lost()
      [file_now, title] = [suite[1], '']
    endif
    var m = matchlist(l, '^\s*● \(\S.*\)')  # Jest
    if !empty(m) && m[1] ==# 'Test suite failed to run'
      [title, plain, text] = [file_now ?? 'The tests', '', '']
      continue
    endif
    m = !empty(m) ? m : matchlist(l, '^\s*FAIL\s\+\S\+\%( \[.*\]\)\? > \(.*\)')  # Vitest
    m = !empty(m) ? m : matchlist(l, '^\s*✖ \(\S.\{-}\) ([0-9.]\+ms)$')  # node --test
    var mocha = matchlist(l, '^  \d\+) \(\S.*\)$')
    if !empty(m) || !empty(mocha)
      Lost()
      [title, text, naming] = [substitute(empty(m) ? mocha[1] : m[1], ' [›>] ', ' ', 'g'), '', !empty(mocha) && mocha[1] !~ ':$']
      title = empty(mocha) ? title : substitute(title, ':$', '', '')
      plain = title
      continue
    elseif title ==# ''
      continue
    elseif naming
      # (Mocha: a describe, then the test in it, each on a line)
      title ..= ' ' .. substitute(trim(l), ':$', '', '')
      plain = title
      naming = l !~ ':$'
      continue
    endif
    # (Babel's, of a file it cannot read: "SyntaxError: /x/a.test.js: Unexpected token (2:12)")
    m = matchlist(l, '^\s*SyntaxError: \(\S.\{-}\): \(\S.*\) (\(\d\+\):\(\d\+\))$')
    if !empty(m) && Place(run, m[1]) !=# ''
      add(items, Item(Place(run, m[1]), m[3], title .. ': SyntaxError: ' .. m[2], str2nr(m[4]) + 1))
      title = ''
      continue
    endif
    m = matchlist(l, '^\s*\%(at\|❯\) \%(.*[( ]\)\?\%(file://\)\?\([^() ]\+\):\(\d\+\):\(\d\+\))\?$')
    if !empty(m)
      var file = m[1] =~ '^node:\|node_modules/' ? '' : Place(run, m[1])
      if file !=# '' && !has_key(told, title .. file .. m[2])
        told[title .. file .. m[2]] = 1
        placed[title] = 1
        add(items, Item(file, m[2], title .. ': ' .. (text ?? 'failed'), str2nr(m[3])))
      endif
      title = file ==# '' ? title : ''
    elseif l =~ '\S' && l !~ '^\s*[✔✖ℹ▶﹣✓]' && (text ==# '' || l =~# '^\s*\%(Expected\|Received\)\>[^:]*: ')
      text = (text ==# '' ? '' : text .. ', ') .. substitute(trim(l), ' // Object.is equality$', '', '')
    endif
  endfor
  Lost()
  for [name, what] in lost->items()
    var at = has_key(placed, name) || what[1] ==# '' ? [] : Titled(run, what[0], what[1])
    if !empty(at)
      add(items, Item(at[0], at[1], name .. ': ' .. what[2]))
    endif
  endfor
  var [failed, passed] = [0, 0]
  for l in lines
    # (Jest and Vitest; node; Mocha)
    if l =~# '^\s*Tests:\?\s\+\d'
      failed += str2nr(matchstr(l, '\d\+\ze failed'))
      passed += str2nr(matchstr(l, '\d\+\ze passed'))
    else
      failed += str2nr(matchstr(l, '^\%(ℹ\|#\) fail \zs\d\+$\|^\s\+\zs\d\+\ze failing$'))
      passed += str2nr(matchstr(l, '^\%(ℹ\|#\) pass \zs\d\+$\|^\s\+\zs\d\+\ze passing\>'))
    endif
  endfor
  return {items: items, failed: failed, passed: passed,
    none: passed + failed == 0 && match(lines, '^No tests found\|^No test files found\|^\s*0 passing\|^\%(ℹ\|#\) tests 0$\|^\s*Tests:\?\s\+\d\+ skipped') >= 0}
enddef

def SaidIt(run: dict<any>, lines: list<string>): dict<any>
  var all = {python: SaidPython, rust: SaidRust, go: SaidGo, c: SaidCtest, js: SaidJs}
  var sum = {items: [], failed: 0, passed: 0, none: false}
  # (a build tool's or one's own command may run several: make test, pytest and then Jest)
  for kind in run.kind ==# '' ? sort(keys(all)) : [run.kind]
    var said = call(all[kind], [run, lines])
    for i in said.items
      i.bufnr = bufadd(i.filename)
      remove(i, 'filename')
    endfor
    extend(sum.items, said.items)
    sum.failed += said.failed
    sum.passed += said.passed
    sum.none = said.none && run.kind !=# ''
  endfor
  return sum
enddef

# (match(), search() and substitute() go by 'ignorecase')
def Exactly(F: func): dict<any>
  var kept = &ignorecase
  noautocmd set noignorecase
  try
    return F()
  finally
    noautocmd &ignorecase = kept
  endtry
enddef
# how: 'near' (the test at the cursor, or the file's where it is in none), 'file' or 'all'
export def Find(how: string, root: string, jobs: number): dict<any>
  return Exactly(() => FindIt(how, root, jobs))
enddef
# {items, failed, passed, none}: the problems, how many failed and passed (0: it does not say), whether none ran
export def Said(run: dict<any>, lines: list<string>): dict<any>
  return Exactly(() => SaidIt(run, lines))
enddef
