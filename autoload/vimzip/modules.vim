vim9script
# What import.vim leaves: the file of a module, package or template named in a language's own way
# (import com.a.B, use App\Models\User, use crate::net, \input{ch/one}, {% extends "base.html" %})

const Sources = ['', 'src', 'lib', 'app', 'source', 'test', 'tests']

def First(files: list<string>): string
  for f in files
    if filereadable(f)
      return simplify(fnamemodify(f, ':p'))
    endif
  endfor
  return ''
enddef

# in the folder, then in each above it up to the project's: its parts (subs), with each ending
def Up(dir: string, root: string, subs: list<string>, name: string, ends: list<string>): string
  var d = dir
  while true
    for sub in subs
      for e in ends
        var f = d .. '/' .. (sub ==# '' ? '' : sub .. '/') .. name .. e
        if filereadable(f)
          return simplify(fnamemodify(f, ':p'))
        endif
      endfor
    endfor
    if d ==# root || d ==# '/' || len(d) <= len(root)
      return ''
    endif
    d = fnamemodify(d, ':h')
  endwhile
  return ''
enddef

# the names from the line's import at the column: a.b.C, and of a.b.{C, D} the one there
def Dotted(line: string, col: number, pat: string, sep: string): list<string>
  var path = matchstr(line, pat)
  if path ==# ''
    return []
  endif
  var parts = split(path, sep)
  var brace = stridx(line, '{')
  if brace > 0 && col > brace
    var word = matchstr(line, '\%<' .. (col + 1) .. 'c\w*\%>' .. col .. 'c')
    parts += word ==# '' ? [] : [word]
  endif
  return parts
enddef

def OfJvm(line: string, col: number, dir: string, root: string): string
  var parts = Dotted(line, col, '^\s*import\s\+\%(static\s\+\|given\s\+\)\=\zs[[:alnum:]_.]\+', '\.')
  var ends = ['.java', '.kt', '.scala', '.groovy']
  var module = matchstr(dir, '^.*\ze/src/\w\+/\%(java\|kotlin\|scala\|groovy\)\%(/\|$\)')
  # (import a.B.Inner, import static a.B.f: B's)
  while !empty(parts)
    var path = join(parts, '/')
    var found = Up(dir, root, [''], path, ends)
    if found ==# '' && parts[-1] =~# '^\u'
      for d in (module ==# '' ? [] : [module .. '/src/*/*/']) + [root .. '/*/src/*/*/', root .. '/*/*/src/*/*/', root .. '/src/']
        for e in ends
          found = get(glob(escape(d, '[{`$\ ') .. path .. e, true, true), 0, '')
          if found !=# ''
            return found
          endif
        endfor
      endfor
    endif
    if found !=# ''
      return found
    endif
    remove(parts, -1)
  endwhile
  return ''
enddef

def OfGo(name: string, dir: string): string
  var file = findfile('go.mod', vimzip#file#Up(dir))
  if file ==# ''
    return ''
  endif
  var top = fnamemodify(file, ':p:h')
  var module = matchstr(get(filter(readfile(file, '', 50), (_, l) => l =~# '^module\s'), 0, ''), '^module\s\+"\=\zs[^"[:blank:]]\+')
  var own = name ==# module || stridx(name, module .. '/') == 0
  var folder = own ? top .. strpart(name, len(module)) : top .. '/vendor/' .. name
  var files = filter(glob(escape(folder, '[{`$\ ') .. '/*.go', true, true), (_, f) => f !~# '_test\.go$')
  return First([folder .. '/' .. fnamemodify(folder, ':t') .. '.go', folder .. '/doc.go'] + files)
enddef

def OfRust(line: string, col: number, dir: string): string
  var text = matchstr(line, '^\s*\%(pub\%((.\{-})\)\=\s\+\)\=use\s\+\zs.*')
  if text ==# ''
    return ''
  endif
  # up to the name at the column
  var upto = strpart(line, 0, matchend(line, '\w*', col - 1))
  var parts = split(matchstr(upto, 'use\s\+\zs[[:alnum:]_:]*'), '::')
  if upto =~ '{'
    parts += split(matchstr(upto, '[[:alnum:]_:]*$'), '::')
  endif
  var stem = expand('%:t:r')
  var here = stem =~# '^\%(mod\|lib\|main\)$' ? dir : dir .. '/' .. stem
  var toml = findfile('Cargo.toml', vimzip#file#Up(dir))
  var base = ''
  while !empty(parts) && parts[0] =~# '^\%(crate\|super\|self\)$'
    var word = remove(parts, 0)
    if word ==# 'crate'
      base = toml ==# '' ? dir : fnamemodify(toml, ':p:h') .. '/src'
    else
      base = word ==# 'self' ? here : fnamemodify(base ?? here, ':h')
    endif
  endwhile
  # (a crate of the workspace, by its folder's name)
  if base ==# '' && !empty(parts) && toml !=# ''
    var name = remove(parts, 0)
    var beside = fnamemodify(toml, ':p:h:h')
    var folder = get(filter([beside .. '/' .. name, beside .. '/' .. tr(name, '_', '-'), beside .. '/crates/' .. tr(name, '_', '-')], (_, d) => isdirectory(d .. '/src')), 0, '')
    base = folder ==# '' ? dir .. '/' .. name : folder .. '/src'
  endif
  while !empty(parts)
    var path = base .. '/' .. join(parts, '/')
    var found = First([path .. '.rs', path .. '/mod.rs'])
    if found !=# ''
      return found
    endif
    remove(parts, -1)
  endwhile
  return First([base .. '/lib.rs', base .. '/main.rs', base .. '.rs', base .. '/mod.rs'])
enddef

def OfPhp(line: string, col: number, dir: string, root: string, text: string): string
  if text !=# ''
    if line =~# '\<\%(view\|extends\|include\w*\|component\|each\|make\)\s*(' && text =~# '^[[:alnum:]_.:/-]\+$'
      var name = tr(substitute(text, '^\w\+::', '', ''), '.', '/')
      return Up(dir, root, ['resources/views', ''], name, ['.blade.php', '.php'])
    elseif text =~ '^/' && line =~# '\<dirname(\|__FILE__'
      # (dirname(__DIR__) . '/x', dirname(__DIR__, 2), dirname(dirname(__FILE__)))
      var up = count(line, 'dirname(') + max([0, str2nr(matchstr(line, '__\s*,\s*\zs\d\+')) - 1]) - (line =~# '__FILE__' ? 1 : 0)
      return First([fnamemodify(dir, repeat(':h', up)) .. text])
    endif
    return ''
  endif
  var name = matchstr(line, '^\s*use\s\+\%(function\s\+\|const\s\+\)\=\\\=\zs[[:alnum:]_\\]\+')
  var brace = stridx(line, '{')
  if name ==# ''
    return ''
  elseif brace > 0 && col > brace
    name ..= matchstr(line, '\%<' .. (col + 1) .. 'c[[:alnum:]_\\]*\%>' .. col .. 'c')
  endif
  var file = findfile('composer.json', vimzip#file#Up(dir))
  var top = file ==# '' ? root : fnamemodify(file, ':p:h')
  var tries: list<string> = []
  if file !=# ''
    # "App\\": "app/" or ["app/", "lib/"], the longest first
    var json = join(readfile(file), ' ')
    var at = 0
    var found: list<list<string>> = []
    while at >= 0
      var m = matchlist(json, '"\(\%(\w\|\\\\\)*\)"\s*:\s*\[\=\s*"\([^"]*\)"', at)
      if empty(m)
        break
      endif
      at = matchend(json, '"\%(\w\|\\\\\)*"\s*:\s*\[\=\s*"[^"]*"', at)
      var prefix = substitute(m[1], '\\\\', '\', 'g')
      if (prefix =~ '\\$' || prefix ==# '') && stridx(name, prefix) == 0
        add(found, [prefix, m[2]])
      endif
    endwhile
    for [prefix, folder] in sort(found, (a, b) => len(b[0]) - len(a[0]))
      add(tries, top .. '/' .. folder .. '/' .. tr(strpart(name, len(prefix)), '\', '/') .. '.php')
    endfor
  endif
  var path = tr(name, '\', '/')
  return First(tries + [top .. '/' .. path .. '.php', top .. '/src/' .. path .. '.php', top .. '/src/' .. substitute(path, '^[^/]*/', '', '') .. '.php', top .. '/' .. tolower(path[0]) .. path[1 :] .. '.php'])
enddef

# a template's name, from the folders frameworks keep them in
def OfTemplate(name: string, dir: string, root: string): string
  var found = Up(dir, root, ['', 'templates', 'static', 'views'], name, [''])
  if found ==# ''
    for d in ['/*/', '/*/*/', '/*/*/*/']
      found = get(glob(escape(root, '[{`$\ ') .. d .. '{templates,static}/' .. escape(name, '[{`$\ '), true, true), 0, '')
      if found !=# ''
        break
      endif
    endfor
  endif
  return found
enddef

# a package of the same repository, or one installed: what its package.json says it begins with
export def OfPackage(name: string, dir: string, root: string): string
  var own = matchstr(name, '^\%(@[^/]\+/\)\=[^/]\+')
  var sub = strpart(name, len(own) + 1)
  if own ==# '' || own =~ '^\.\|^\a\+:'
    return ''
  endif
  var folder = finddir('node_modules/' .. own, vimzip#file#Up(dir))
  if folder ==# ''
    for d in ['/packages/*/', '/apps/*/', '/libs/*/', '/packages/*/*/', '/*/']
      for f in glob(escape(root, '[{`$\ ') .. d .. 'package.json', true, true)
        if match(readfile(f, '', 30), '"name"\s*:\s*"\V' .. escape(own, '\') .. '"') >= 0
          folder = fnamemodify(f, ':h')
          break
        endif
      endfor
      if folder !=# ''
        break
      endif
    endfor
  endif
  if folder ==# ''
    return ''
  endif
  folder = resolve(fnamemodify(folder, ':p:h'))
  var ends = ['', '.ts', '.tsx', '.d.ts', '.js', '.jsx', '.mjs', '.cjs', '/index.ts', '/index.tsx', '/index.d.ts', '/index.js']
  if sub !=# ''
    return First(mapnew(ends, (_, e) => folder .. '/' .. sub .. e) + mapnew(ends, (_, e) => folder .. '/src/' .. sub .. e))
  endif
  var json = filereadable(folder .. '/package.json') ? join(readfile(folder .. '/package.json'), ' ') : ''
  var tries: list<string> = []
  for key in ['source', 'types', 'typings', 'main', 'module']
    var f = matchstr(json, '"' .. key .. '"\s*:\s*"\zs[^"]*')
    if f !=# ''
      tries += mapnew(ends, (_, e) => folder .. '/' .. f .. e)
    endif
  endfor
  return First(tries + mapnew(ends[8 :], (_, e) => folder .. '/src' .. e) + mapnew(ends[8 :], (_, e) => folder .. e))
enddef

export def File(line: string, col: number, dir: string, type: string, text: string, root: string): string
  if type =~# '^\%(java\|kotlin\|scala\|groovy\)$'
    return OfJvm(line, col, dir, root)
  elseif type ==# 'go'
    return text !=# '' && line =~# '^\s*\%(import\s\+\)\=\%([[:alnum:]_.]\+\s\+\)\="[^"]*"\s*\%(//.*\)\=$' ? OfGo(text, dir) : ''
  elseif type ==# 'rust'
    return OfRust(line, col, dir)
  elseif type =~# '^\%(php\|blade\)$'
    return OfPhp(line, col, dir, root, text)
  elseif type =~# '^\%(haskell\|lhaskell\|elm\|purescript\)$'
    var name = matchstr(line, '^import\s\+\%(safe\s\+\)\=\%(qualified\s\+\)\=\%("[^"]*"\s\+\)\=\zs\u[[:alnum:]_.'']*')
    return name ==# '' ? '' : Up(dir, root, Sources + ['library'], tr(name, '.', '/'), ['.hs', '.elm', '.purs', '.lhs', '.hsc'])
  elseif type ==# 'perl'
    var name = matchstr(line, '\%<' .. (col + 1) .. 'c[[:alnum:]_:]*\%>' .. col .. 'c')
    return line =~# '^\s*\%(use\|require\|no\)\s' && name =~# '^\u' ? Up(dir, root, ['', 'lib', 't/lib'], substitute(name, '::', '/', 'g'), ['.pm']) : ''
  elseif type ==# 'proto'
    return text !=# '' && line =~# '^\s*import\>' ? Up(dir, root, ['', 'proto', 'protos', 'protobuf', 'src', 'api', 'third_party'], text, ['']) : ''
  elseif type =~# '^\%(tex\|plaintex\|latex\)$'
    if line !~# '\\\%(input\|include\|subfile\|includegraphics\|bibliography\|addbibresource\|includestandalone\|lstinputlisting\|includepdf\)\>'
      return ''
    endif
    var name = matchstr(line, '\%<' .. (col + 1) .. 'c[^{},[:blank:]]\+\%>' .. col .. 'c\ze\%(,[^{}]*\)\=}')
    return name ==# '' ? '' : Up(dir, root, ['', 'figures', 'images', 'img', 'fig'], name, ['', '.tex', '.bib', '.pdf', '.png', '.jpg', '.jpeg', '.svg', '.eps'])
  elseif type =~# '^\%(html\|htmldjango\|jinja\|python\)$'
    return text !=# '' && text !~ '^/\|\s' && (type ==# 'python' ? text =~# '\.\%(html\|htm\|j2\|jinja2\=\|txt\)$'
      : line =~# '{%-\=\s*\%(extends\|include\|import\|from\|static\)\>\|url_for(\|asset(') ? OfTemplate(text, dir, root) : ''
  elseif type ==# 'less'
    return text !=# '' && line =~# '@import\>' ? First(mapnew(['', '.less', '.css'], (_, e) => dir .. '/' .. text .. e)) : ''
  elseif type ==# 'd'
    var name = matchstr(line, '^\s*\%(public\s\+\|static\s\+\)*import\s\+\%(\w\+\s*=\s*\)\=\zs[[:alnum:]_.]\+')
    return name ==# '' ? '' : Up(dir, root, Sources, tr(name, '.', '/'), ['.d', '/package.d'])
  elseif type ==# 'erlang'
    var lib = line =~# '^-include_lib('
    return text ==# '' || line !~# '^-include' ? '' : First([dir .. '/' .. text, fnamemodify(dir, ':h') .. '/include/' .. text, fnamemodify(dir, ':h') .. '/src/' .. text]
      + (lib ? [root .. '/' .. substitute(text, '^[^/]*/', '', ''), root .. '/apps/' .. text, root .. '/_build/default/lib/' .. text, root .. '/deps/' .. text] : []))
  elseif type ==# 'elixir'
    var parts = Dotted(line, col, '^\s*\%(alias\|import\|use\|require\)\s\+\zs\u[[:alnum:]_.]*', '\.')
    # (MyApp.UserStore is my_app/user_store.ex)
    var path = join(map(parts, (_, p) => tolower(substitute(p, '\(\l\|\d\)\ze\u\|\u\zs\ze\u\l', '\1_', 'g'))), '/')
    return path ==# '' ? '' : Up(dir, root, ['', 'lib', 'test/support', 'test'], path, ['.ex', '.exs'])
  elseif type ==# 'nim'
    if line !~# '^\s*\%(import\|from\|include\)\s'
      return ''
    endif
    var name = matchstr(line, '\%<' .. (col + 1) .. 'c[[:alnum:]_./]*\%>' .. col .. 'c')
    # (std/[os, strutils]: each in it)
    var head = matchstr(strpart(line, 0, col - 1), '[[:alnum:]_./]*/\ze\[[^]]*$')
    return name ==# '' ? '' : Up(dir, root, ['', 'src'], head .. name, ['.nim'])
  elseif type ==# 'crystal'
    return text !=# '' && line =~# '^\s*require\>' ? First([dir .. '/' .. text .. '.cr', root .. '/src/' .. text .. '.cr', root .. '/lib/' .. text .. '/src/' .. text .. '.cr']) : ''
  elseif type ==# 'vim'
    var name = matchstr(line, '\%<' .. (col + 1) .. 'c[[:alnum:]_#./-]*\%>' .. col .. 'c')
    if name =~ '#'
      return Up(dir, root, ['autoload'], tr(matchstr(name, '^.*\ze#'), '#', '/'), ['.vim'])
    endif
    return line =~# '\<ru\%[ntime]\>' && name =~ '/' ? Up(dir, root, [''], name, ['']) : ''
  elseif type ==# 'rst'
    var name = matchstr(line, ':doc:`\%([^`<]*<\)\=\zs[^`>]\+') ?? matchstr(line, '^\s\{2,}\%([^<]*<\)\=\zs[[:alnum:]_./-]\+\ze>\=\s*$')
    return name ==# '' ? '' : name =~ '^/' ? Up(dir, root, [''], name[1 :], ['.rst', '.md', '.txt']) : First(mapnew(['.rst', '.md', '.txt'], (_, e) => dir .. '/' .. name .. e))
  endif
  return ''
enddef
defcompile
