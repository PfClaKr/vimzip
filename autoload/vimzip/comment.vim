vim9script
# gc, gcc, gC, Ctrl+/: vim's own (pack/dist/opt/comment, still there for ic, ac) puts 'commentstring' around
# each line and looks no further. That broke the code where the line had a /* */ or <!-- --> already, put
# <!-- --> in a <script> and a <style> and // into JSX, where it is text, and /* */ in files that know no
# such comment.

type Mark = list<string>
const Slashes: Mark = ['//', '']
const Stars: Mark = ['/*', '*/']
const Html: Mark = ['<!--', '-->']
# where vim has no 'commentstring' (its /*%s*/ is meant for C), or a wrong one
const Own: dict<list<Mark>> = {
  arduino: [Slashes, Stars], d: [Slashes, Stars], dts: [Slashes, Stars], fsharp: [Slashes, ['(*', '*)']],
  glsl: [Slashes, Stars], gomod: [Slashes], gowork: [Slashes], swift: [Slashes, Stars], jsonc: [Slashes, Stars],
  objc: [Slashes, Stars], objcpp: [Slashes, Stars], wgsl: [Slashes, Stars], verilog: [Slashes, Stars],
  asm: [Stars, ['#', ''], [';', ''], ['//', '']], ninja: [['#', '']], bib: [['%', '']], po: [['#', '']],
  'terraform-vars': [['#', ''], Slashes], handlebars: [['{{!--', '--}}']], mustache: [['{{!', '}}']],
  jinja: [['{#', '#}']], htmldjango: [['{#', '#}']], blade: [['{{--', '--}}']], heex: [['<%!--', '--%>']],
  eelixir: [['<%#', '%>']], dosbatch: [['REM', ''], ['::', '']], dosini: [[';', ''], ['#', '']], ld: [Stars],
  csv: [], tsv: [], gosum: [], json: [], text: [], sas: [Stars, ['*', ';']], maxima: [Stars], lifelines: [Stars],
  poke: [Stars], promela: [Stars], xquery: [['(:', ':)']], jsp: [['<%--', '--%>']], ejs: [['<%#', '%>']], tla: [['\*', '']],
  gp: [['\\', ''], Stars], texinfo: [['@c', '']], st: [['"', '"']], cf: [['<!---', '--->']],
}
# and those whose comments are to the line's end, by what begins them (they got //)
const Line = {
  '#': 'ampl apachestyle apkbuild bqn capnp cl cmakecache cmusrc coffee conaryrecipe crystal debcopyright dep3patch earthfile'
    .. ' ecd elmfilt esmtprc exim gitolite gkrellmrc gn gnuplot gretl gtkrc hjson hocon hog icemenu initng inittab ipfilter jam janet'
    .. ' ldif lilo lout maple mss n3 nftables ntriples obj opam pcap pf pfmain pine pip privoxy promql ptcap puppet radiance ratpoison'
    .. ' rego resolv robots sage salt sparql squid sshallowedsigners sshauthorizedkeys sshknownhosts starlark tiltfile trig turtle'
    .. ' uiua upstart vgrindefs vrml',
  '--': 'agda ahdl applescript asn bsdl cabalconfig cabalproject cooklang csp dhall euphoria3 euphoria4 gdmo lace lean mib n1ql'
    .. ' plsql sqlanywhere sqlforms sqlhana sqlinformix sqloracle unison',
  ';': 'a65 art asm68k asmh8300 asterisk asteriskvm autoit avra def dracula fasm gdresource hollywood idlang iss jess kix llvm'
    .. ' monk pic povini rebol skill tasm vmasm winbatch wvdial z8a',
  '%': 'abc ist logtalk mf mmix mp slrnrc texmf', '!': 'cterm inform sqr uil', '*': 'spice snobol4', '$': 'master nastran',
}
def Known(): dict<list<Mark>>
  var all = copy(Own)
  for [mark, types] in items(Line)
    for t in split(types)
      all[t] = [[mark, '']]
    endfor
  endfor
  return all
enddef
const Marked = Known()
# (in a C file with a /* */ on the line: //)
const Both = '^\%(c\|cpp\|php\|scss\|less\|java\|javascript\|typescript\|javascriptreact\|typescriptreact\|cs\|go\|rust\|kotlin\|scala\|dart\|groovy\|proto\|zig\|solidity\|cuda\|hlsl\)$'
# files of tags with code in them
const Tags = '^\%(html\|xhtml\|vue\|svelte\|astro\|php\|blade\|eruby\|eelixir\|heex\|htmldjango\|jinja\|handlebars\|mustache\|razor\)$'

# the marks for the lines from lnum on, the first the one to put
def Marks(lnum: number): list<Mark>
  var ft = split(&filetype, '\.')->get(0, '')
  if ft =~# Tags
    var code = InCode(lnum, ft)
    if !empty(code)
      return code
    endif
  endif
  if ft =~# '^\%(java\|type\)scriptreact$\|^javascript$' && vimzip#indent#Around(lnum) ==# 'E'
    return [['{/*', '*/}'], Slashes]
  elseif has_key(Marked, ft)
    return Marked[ft]
  endif
  var cms = &commentstring
  if ft !~# Both && cms =~ '^/\* \?%s \?\*/$' && get(b:, 'undo_ftplugin', '') !~# 'commentstring\|\<cms\>'
    # (vim's default: it knows of no comment in these; most of what has no name is a file of settings)
    return ft ==# '' ? [['#', '']] : [Slashes]
  elseif cms !~ '%s'
    return []
  endif
  var set = split(cms, '%s', 1)
  var mark: Mark = [trim(set[0]), trim(set[1])]
  var all = [mark]
  if ft =~# Both
    all += filter([Slashes, Stars], (_, m) => m != mark)
  endif
  return all
enddef

# in a <script>, a <style> or between Astro's ---: their marks; for PHP outside <?php HTML's
def InCode(lnum: number, ft: string): list<Mark>
  var view = getcurpos()
  cursor(lnum, 1)
  var at = search('\c</\?\%(script\|style\)\>', 'bnW', max([1, lnum - 20000]))
  var php = ft ==# 'php' ? search('<?\%(php\|=\)\?\|?>', 'bnW') : 0
  setpos('.', view)
  if ft ==# 'php' && (php > 0 ? match(getline(php), '.*\zs\%(<?\|?>\)') : -1) >= 0
      && matchstr(getline(php), '.*\zs\%(<?\|?>\)') ==# '<?'
    return [Slashes, Stars, ['#', '']]
  elseif ft ==# 'astro' && getline(1) =~ '^---' && lnum > 1
    if empty(filter(getline(2, lnum - 1), (_, l) => l =~ '^---')) && getline(lnum) !~ '^---'
      return [Slashes, Stars, Html]
    endif
  endif
  var line = at > 0 ? getline(at) : ''
  var tag = matchstr(line, '\c.*\zs</\?\%(script\|style\)\>[^>]*')
  if tag =~? '^<script' && tag !~? 'type=["'']\%(text/\%(template\|html\|x-\)\|application/\%(ld+\)\?json\)' && getline(lnum) !~? '^\s*</script'
    # (HTML's last: </script> itself put in a comment, to be taken out of it)
    return [Slashes, Stars, Html]
  elseif tag =~? '^<style' && getline(lnum) !~? '^\s*</style'
    return tag =~? 'lang=["'']\?\%(scss\|sass\|less\|stylus\)' ? [Slashes, Stars, Html] : [Stars, Html]
  endif
  return ft =~# '^\%(html\|xhtml\|vue\|svelte\|astro\|php\)$' ? [Html] : []
enddef

# a mark inside the text, put out of action (/* */ is /1* *1/, as other editors' plugins write it) and back
def Hide(text: string, mark: Mark, by: number): string
  if mark[1] ==# '' || mark[1] ==# '*)'
    return text
  endif
  var res = text
  for m in mark
    var [a, b] = m ==# mark[0] ? [strpart(m, 0, len(m) - 1), m[-1]] : [m[0], strpart(m, 1)]
    var pat = '\V' .. escape(a, '\') .. '\(1\*\)' .. escape(b, '\')
    res = substitute(res, by > 0 ? pat : substitute(pat, '1\\\*', '1\\+', ''),
      (n) => a .. (by > 0 ? n[1] .. '1' : strpart(n[1], 1)) .. b, 'g')
  endfor
  return res
enddef

# the text in a line's comment, [false] when it is not one
def Bare(line: string, mark: Mark): list<any>
  var text = trim(line)
  if strpart(text, 0, len(mark[0])) !=? mark[0] || mark[0] =~ '\a$' && text !~? '^\a\+\%(\s\|$\)'
    return [false, '']
  endif
  text = strpart(text, len(mark[0]))
  if mark[1] !=# ''
    # (/* a */ b /* c */ is not one comment)
    if strpart(text, max([0, len(text) - len(mark[1])])) !=? mark[1] || mark[1] !=# '*)' && stridx(text, mark[1]) != len(text) - len(mark[1])
      return [false, '']
    endif
    text = substitute(strpart(text, 0, len(text) - len(mark[1])), ' $', '', '')
  else
    text ..= matchstr(line, '\S\zs\s\+$')
  endif
  return [true, Hide(substitute(text, '^ ', '', ''), mark, -1)]
enddef

def Do()
  if !&modifiable
    return
  endif
  var [from, to] = [line("'["), line("']")]
  var lines = getline(from, to)
  var some = filter(copy(lines), (_, l) => l =~ '\S')
  if empty(some)
    return
  endif
  var marks = Marks(from + match(lines, '\S'))
  if empty(marks)
    echo 'No comments in' (&filetype ==# '' ? 'this file' : &filetype .. ' files')
    return
  endif
  # gC, gc on a part of a line: from there on
  var start = col("'[") - 1
  if from == to && start > len(matchstr(lines[0], '^\s*')) && marks[0][1] ==# ''
    var [head, rest] = [strpart(lines[0], 0, start), strpart(lines[0], start)]
    var [is, text] = Bare(rest, marks[0])
    setline(from, head .. (is ? matchstr(rest, '^\s*') .. text : marks[0][0] .. ' ' .. rest))
    return
  endif
  var mark = marks[0]
  var off = false
  for m in marks
    if empty(filter(copy(some), (_, l) => !Bare(l, m)[0]))
      [mark, off] = [m, true]
      break
    endif
  endfor
  if off
    map(lines, (_, l) => l !~ '\S' ? l : matchstr(l, '^\s*') .. Bare(l, mark)[1])
  else
    if mark == Stars && index(marks, Slashes) >= 0 && match(some, '/\*\|\*/') >= 0
      mark = Slashes
    endif
    # at the smallest indent of them, in blanks all of them have
    var pre = matchstr(some[0], '^\s*')
    for l in some
      while strpart(l, 0, len(pre)) !=# pre
        pre = strpart(pre, 0, len(pre) - 1)
      endwhile
    endfor
    var first = exists('g:comment_first_col') || exists('b:comment_first_col')
    map(lines, (_, l) => l !~ '\S' ? l : (first ? '' : pre) .. mark[0] .. ' '
      .. Hide(strpart(l, first ? 0 : len(pre)), mark, 1) .. (mark[1] ==# '' ? '' : ' ' .. mark[1]))
  endif
  noautocmd keepjumps setline(from, lines)
enddef

export def Toggle(): string
  &operatorfunc = (_) => Do()
  return 'g@'
enddef
