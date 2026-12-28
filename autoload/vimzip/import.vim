vim9script
# The file an import names, for gf, gx and Ctrl+click: gf opened the folder of import './comp' or require
# 'lib' and knew no '@/util' and no './util.js' of a util.ts, gx knew a name only with its extension

const Script = ['.ts', '.tsx', '.d.ts', '.js', '.jsx', '.mjs', '.cjs', '.vue', '.svelte', '.astro', '.json', '.css', '.scss']

def First(files: list<string>): string
  for f in files
    if filereadable(f)
      return simplify(fnamemodify(f, ':p'))
    endif
  endfor
  return ''
enddef

# what the text at the column is in: what is in its quotes
def Quoted(line: string, col: number): string
  var at = 0
  while true
    var [text, from, to] = matchstrpos(line, '\(["''`]\)\zs\%(\1\@!.\)*\ze\1', at, 1)
    if from < 0
      return ''
    elseif col - 1 >= from - 1 && col - 1 <= to
      return text
    endif
    at = to + 1
  endwhile
  return ''
enddef

# the project's folder of a file: with .git, else vim's
def Root(dir: string): string
  var git = finddir('.git', vimzip#file#Up(dir)) ?? findfile('.git', vimzip#file#Up(dir))
  return git ==# '' ? getcwd() : fnamemodify(git, ':p:s?/$??:h')
enddef

def OfScript(name: string, dir: string): string
  var bases: list<string> = []
  if name =~ '^\.\.\=\%(/\|$\)'
    bases = [dir .. '/' .. name]
  else
    # tsconfig.json's "paths": {"@/*": ["./src/*"]}
    for conf in ['tsconfig.json', 'jsconfig.json', 'tsconfig.app.json']
      var file = findfile(conf, vimzip#file#Up(dir))
      # (and the one it extends)
      for _ in range(3)
        if file ==# '' || !filereadable(file)
          break
        endif
        var text = join(filter(readfile(file, '', 2000), (_, l) => l !~ '^\s*//'), ' ')
        var home = fnamemodify(file, ':p:h')
        var base = home .. '/' .. (matchstr(text, '"baseUrl"\s*:\s*"\zs[^"]*') ?? '.')
        var at = matchend(text, '"paths"\s*:\s*{')
        while at >= 0
          var m = matchlist(text, '"\([^"]*\)"\s*:\s*\[\s*"\([^"]*\)"', at)
          if empty(m)
            break
          endif
          var head = matchstr(m[1], '^[^*]*')
          if m[1] =~ '\*' ? stridx(name, head) == 0 : name ==# m[1]
            add(bases, base .. '/' .. substitute(m[2], '\*', escape(strpart(name, len(head)), '\&~'), ''))
          endif
          at = matchend(text, '"[^"]*"\s*:\s*\[\s*"[^"]*"', at)
        endwhile
        if text =~ '"baseUrl"'
          add(bases, base .. '/' .. name)
        endif
        var more = matchstr(text, '"extends"\s*:\s*\[\=\s*"\zs\.[^"]*')
        file = more ==# '' ? '' : simplify(home .. '/' .. more .. (more =~ '\.json$' ? '' : '.json'))
      endfor
    endfor
    if name =~ '^\$lib\%(/\|$\)'
      var kit = findfile('package.json', vimzip#file#Up(dir))
      add(bases, (kit ==# '' ? Root(dir) : fnamemodify(kit, ':p:h')) .. '/src' .. '/lib' .. name[4 :])
    endif
    # (Vite's, Nuxt's and Next.js' usual ones, set in a file that is a program)
    if name =~ '^[@~]/'
      var root = Root(dir)
      var pack = findfile('package.json', vimzip#file#Up(dir))
      for r in uniq([pack ==# '' ? root : fnamemodify(pack, ':p:h'), root])
        bases += [r .. '/src' .. name[1 :], r .. name[1 :], r .. '/app' .. name[1 :]]
      endfor
    endif
  endif
  for base in bases
    # (a .js there is a .ts here)
    var bare = substitute(base, '\.[cm]\=jsx\=$', '', '')
    var found = First([base] + mapnew(Script, (_, e) => base .. e) + (bare ==# base ? [] : mapnew(Script[: 2], (_, e) => bare .. e))
      + mapnew(Script, (_, e) => base .. '/index' .. e))
    if found !=# ''
      return found
    endif
  endfor
  return name =~ '^\.' ? '' : vimzip#modules#OfPackage(name, dir, Root(dir))
enddef

def OfPython(line: string, col: number, dir: string): string
  var from = matchlist(line, '^\s*from\s\+\(\.*\)\([[:alnum:]_.]*\)\s\+import\>')
  var dots = ''
  var name = ''
  var word = matchstr(line, '\%<' .. (col + 1) .. 'c[[:alnum:]_.]*\%>' .. col .. 'c')
  if !empty(from)
    [dots, name] = [from[1], from[2]]
  elseif line =~ '^\s*import\s' && word !=# 'import'
    name = word
  else
    return ''
  endif
  var bases: list<string> = []
  if dots !=# ''
    bases = [dir .. repeat('/..', len(dots) - 1)]
  else
    # (its own folder, and those above it to the project's)
    var root = Root(dir)
    var d = dir
    while len(d) >= len(root) && d !=# '/'
      bases += [d, d .. '/src']
      d = fnamemodify(d, ':h')
    endwhile
    bases = uniq(bases + [getcwd()])
  endif
  var path = tr(name, '.', '/')
  # on what it imports: a file of its own, else the one it is in
  if !empty(from) && col > matchend(line, '^.\{-}\<import\>')
    for b in bases
      var own = First([b .. '/' .. path .. '/' .. word .. '.py', b .. '/' .. path .. '/' .. word .. '/__init__.py'])
      if own !=# ''
        return own
      endif
    endfor
    return ''
  endif
  for b in bases
    var f = path ==# '' ? First([b .. '/__init__.py']) : First([b .. '/' .. path .. '.py', b .. '/' .. path .. '/__init__.py', b .. '/' .. path .. '.pyi'])
    if f !=# ''
      return f
    endif
  endfor
  return ''
enddef

# (vimzip#modules#: the languages that name a module, not a file)
export def File(line: string, col: number, dir: string, type: string): string
  var text = Quoted(line, col)
  return Known(line, col, dir, type, text) ?? vimzip#modules#File(line, col, dir, type, text, Root(dir))
enddef

def Known(line: string, col: number, dir: string, type: string, text: string): string
  if type =~# '^\%(javascript\|typescript\)\|^\%(vue\|svelte\|astro\)$'
    return text !=# '' && line =~# '\<\%(import\|from\|require\|export\|mock\|resolve\)\>' ? OfScript(substitute(text, '?.*', '', ''), dir) : ''
  elseif type ==# 'python' && text ==# ''
    return OfPython(line, col, dir)
  elseif type ==# 'lua'
    if text ==# '' || line !~# '\<\%(require\|dofile\|loadfile\)\>'
      return ''
    endif
    var path = tr(text, '.', '/')
    var root = Root(dir)
    return First([root .. '/' .. path .. '.lua', root .. '/' .. path .. '/init.lua', root .. '/lua/' .. path .. '.lua',
      root .. '/lua/' .. path .. '/init.lua', root .. '/src/' .. path .. '.lua', dir .. '/' .. path .. '.lua', dir .. '/' .. path .. '/init.lua'])
  elseif type ==# 'ruby'
    return text !=# '' && line =~# '\<require' ? First([dir .. '/' .. text .. '.rb', Root(dir) .. '/lib/' .. text .. '.rb', dir .. '/' .. text]) : ''
  elseif type =~# '^\%(scss\|sass\)$'
    if text ==# '' || line !~# '@\%(use\|import\|forward\)\>'
      return ''
    endif
    # ('vars' is _vars.scss, vars.scss or vars/_index.scss)
    var base = dir .. '/' .. text
    var part = fnamemodify(base, ':h') .. '/_' .. fnamemodify(base, ':t')
    return First([part .. '.scss', base .. '.scss', part .. '.sass', base .. '.sass', part, base, base .. '/_index.scss', base .. '/index.scss', base .. '.css'])
  elseif type ==# 'rust'
    var name = matchstr(line, '^\s*\%(pub\%((.*)\)\=\s\+\)\=mod\s\+\zs\w\+\ze\s*;')
    var stem = expand('%:t:r')
    return name ==# '' ? '' : First([dir .. '/' .. name .. '.rs', dir .. '/' .. name .. '/mod.rs', dir .. '/' .. stem .. '/' .. name .. '.rs', dir .. '/' .. stem .. '/' .. name .. '/mod.rs'])
  elseif type ==# 'cmake'
    var name = matchstr(line, '\c^\s*add_subdirectory\s*(\s*"\=\zs[^"[:blank:])]\+')
    return name ==# '' || col <= stridx(line, '(') ? '' : First([dir .. '/' .. name .. '/CMakeLists.txt'])
  elseif type =~# '^\%(sh\|bash\|zsh\)$'
    # (. "$DIR/conf.sh": beside it, or in the project)
    var name = matchstr(line, '^\s*\%(\.\|source\)\s\+"\=\%(\$\w\+\|\${[^}]*}\|\$(\%([^()]\|([^()]*)\)*)\)/\zs[^"[:blank:];]\+')
    return name ==# '' ? '' : First([dir .. '/' .. name, Root(dir) .. '/' .. name])
  elseif type ==# 'dart'
    var name = matchstr(text, '^package:[^/]*/\zs.*')
    var pub = findfile('pubspec.yaml', vimzip#file#Up(dir))
    return name ==# '' ? '' : First([(pub ==# '' ? Root(dir) : fnamemodify(pub, ':p:h')) .. '/lib/' .. name])
  elseif type ==# 'php'
    return text =~ '^/' && line =~# '__DIR__' ? First([dir .. text]) : ''
  elseif type =~# '^\%(html\|htmldjango\|jinja\)$' && text =~ '^/[^/]'
    var root = Root(dir)
    var name = substitute(text, '[?#].*$', '', '')
    return First([root .. name, root .. '/public' .. name, root .. '/static' .. name, dir .. name])
  endif
  return ''
enddef
defcompile
