vim9script
# Enter in the languages vim has no indent for (Crystal, Nim, Haskell, F#, CoffeeScript, Svelte, Razor, Twig ...): the
# next line a step in after what opens a block, "end" and "else" back under its first line. Only while typing:
# = leaves their lines as they are.

# begins a block and ends it, counted in each line; mid: ends one and begins another; last: a line whose end has
# what is below it a step in, in languages without an "end"; under: what else, catch ... are in line with
const Tag = '<\a[[:alnum:]:._-]*\%([^<>"'']\|"[^"]*"\|''[^'']*''\|=>\)*>'
const Void = '^<\%(area\|base\|br\|col\|embed\|hr\|img\|input\|link\|meta\|param\|source\|track\|wbr'
  .. '\|cf\%(\%(if\|loop\|function\|component\|output\|query\|try\|catch\|script\|switch\|case\|transaction\|mail\)\>\)\@!\w*\)\>\|/>$'
const Percent = {open: '{%[-+]\=\s*\%(if\|for\|block\|macro\|filter\|call\|with\|autoescape\|embed\|verbatim\|raw\|unless\|case\|capture'
  .. '\|tablerow\|comment\|spaceless\|blocktrans\%(late\)\=\|ifchanged\|form\|paginate\|cache\|apply\|sandbox\)\>[^%]*%}',
  close: '{%[-+]\=\s*end\w*', mid: '^{%[-+]\=\s*\%(else\|elif\|elsif\|elseif\|empty\|when\|plural\)\>', tags: true}
const Elixir = {open: '<%[=-]\=[^%]*\<\%(do\|fn\>[^%]*->\)\s*%>', close: '<%\s*end\>', mid: '^<%\s*\%(else\|[^%]*->\)', tags: true}
const Pl = {open: '\c^\%(begin\|if\|case\|loop\|for\|while\)\>', close: '\c^end\>', mid: '\c^\%(else\|elsif\|elseif\|exception\|when\)\>', note: '--'}
const Layout = '\%(\<\%(do\|where\|of\|let\|then\|else\|mdo\)\|[^=<>/!:]=\|->\)$'
const Known: dict<dict<any>> = {
  crystal: {open: '^\%([[:alnum:]_@.]\+ \%(||\)\== \|private \|protected \)\=\%(if\|unless\|while\|until\|case\|def\|class\|module\|struct\|enum\|lib\|macro\|begin\|annotation\|union\|select\)\>\|\<do\%(\s*|[^|]*|\)\=$',
    close: '\<end\>', mid: '^\%(else\|elsif\|when\|in\|rescue\|ensure\)\>', note: '#'},
  applescript: {open: '\c^\%(tell\>\%(.*\<to\>\)\@!\|repeat\>\|on \%(error\>\)\@!\|to \|try\>\|considering\>\|ignoring\>\|with timeout\>\|with transaction\>\|using terms\>\|script\>\|if\>.*\<then$\)',
    close: '\c^end\>', mid: '\c^\%(else\|on error\)\>', note: '--'},
  csh: {open: '^\%(foreach\|while\|switch\)\>\|^if\>.*\<then$', close: '^\%(end\|endif\|endsw\)\>', mid: '^else\>', note: '#'},
  apache: {open: '^<\a', close: '^</', mid: '^$a', note: '#'},
  plsql: Pl, mysql: Pl,
  earthfile: {open: '^\%(IF\|FOR\|WITH\|TRY\|WAIT\)\>', close: '^END\>', mid: '^\%(ELSE\|CATCH\|FINALLY\)\>', last: '^[[:alnum:]_-]\+:$', note: '#', join: '\\$'},
  dockerfile: {join: '\\$', note: '#'},
  ninja: {last: '^\%(rule\|build\|pool\)\>.*[^$]$', join: '\$$', note: '#'},
  nim: {last: '\%([^=<>!]=\|:\|\<\%(object\|tuple\|enum\)\)$\|^\%(type\|var\|let\|const\|import\)$', note: '#',
    under: '^\%(if\|elif\|when\|case\|of\|try\|except\|for\|while\)\>', words: 'else elif of except finally'},
  coffee: {last: '\%([-=]>\|[^=<>!]=\|:\)$\|^\%(if\|unless\|else\|for\|while\|until\|loop\|switch\|when\|try\|catch\|finally\|class\)\>\%(.*\<then\>\)\@!', note: '#',
    under: '^\%(\w\+ = \)\=\%(if\|unless\|else if\|try\|catch\|switch\|when\)\>', words: 'else catch finally'},
  fsharp: {last: '\%([^=<>!:]=\|->\|\<\%(then\|else\|do\|try\|with\|finally\|begin\|struct\|sig\|function\)\)$', note: '//',
    under: '^\%(if\|elif\|try\)\>\|\<\%(try\)$', words: 'else elif finally'},
  haskell: {last: Layout, note: '--'}, purescript: {last: Layout, note: '--'}, agda: {last: Layout, note: '--'},
  roc: {last: '\%([^=<>!:]=\|->\|\<is\)$\|^\%(if\|else\)\>.*\%(then\|else\)$', note: '#'},
  lean: {last: '\%(:=\|=>\|\<\%(by\|where\|do\|then\|else\)\)$', note: '--'},
  svelte: {open: '{#\w', close: '{/\w', mid: '^{:\w', tags: true}, razor: {tags: true}, htmlangular: {tags: true}, cf: {tags: true}, mason: {tags: true},
  twig: Percent, jinja: Percent, htmldjango: Percent, liquid: Percent,
  mustache: {open: '{{[#^]', close: '{{/', mid: '^{{\s*else\>', tags: true},
  smarty: {open: '{\%(if\|foreach\|for\|while\|section\|block\|capture\|function\|literal\|strip\|nocache\)\>', close: '{/\w', mid: '^{\%(else\|elseif\|foreachelse\)\>', tags: true},
  latte: {open: '{\%(if\|foreach\|for\|while\|block\|define\|snippet\|switch\|ifset\)\>', close: '{/\w*}', mid: '^{\%(else\|elseif\|case\)\>', tags: true},
  blade: {open: '@\%(if\|unless\|isset\|auth\|guest\|for\|foreach\|forelse\|while\|switch\|push\|once\|verbatim\|component\|slot\|can\|cannot\|error\|env\|production\|prepend\|fragment\|session\)\>\|@section([^,()]*)$\|@php$',
    close: '@\%(end\w*\|show\|stop\)\>', mid: '^@\%(else\w*\|empty\|case\|default\)\>', tags: true},
  ejs: {open: '{\s*[-_]\=%>', close: '<%[-_]\=\s*}', mid: '^<%[-_]\=\s*}.*{\s*[-_]\=%>', tags: true},
  heex: Elixir, eelixir: Elixir, surface: Elixir,
}

# the keys at which a line is indented again
export def Keys(): string
  var how = get(Known, &filetype, {})
  if empty(how)
    return '!^F,o,O'
  endif
  # (a closing bracket put in by itself is stepped over: no key to indent by; "end" and "else" are typed)
  const Words = {crystal: '0=end 0=else 0=elsif 0=when 0=rescue 0=ensure', csh: '0=end 0=endif 0=endsw 0=else', applescript: '0=~end 0=~else',
    plsql: '0=~end 0=~else 0=~elsif 0=~exception', mysql: '0=~end 0=~else 0=~elseif', earthfile: '0=END 0=ELSE 0=CATCH 0=FINALLY',
    apache: '0=</', svelte: '0=</ =/if =/each =/await =/key =/snippet =:else =:then =:catch', mustache: '0=</ =/ =else',
    smarty: '0=</ =/if =/foreach =/for =/while =/section =/block =else', latte: '0=</ =/if =/foreach =/for =/while =/block =/ =else', ejs: '0=</ <>>'}
  var keys = get(Words, &filetype, has_key(how, 'words') ? '0=' .. substitute(how.words, ' ', ' 0=', 'g') : get(how, 'tags', false) ? '0=</ =end =else =elif =elsif =empty' : '')
  return join(['!^F', 'o', 'O'] + split(keys), ',')
enddef

def Bare(l: string, how: dict<any>): string
  var t = trim(l)
  var note = get(how, 'note', '')
  return note ==# '' || stridx(t, note) < 0 ? t : t =~ '^' .. note ? '' : substitute(t, '\s\+' .. note .. '\%(\s.*\)\=$', '', '')
enddef

# how many blocks a line leaves open, and how many of those above it ends
def Count(t: string, how: dict<any>): list<number>
  if has_key(how, 'open') && t =~# how.mid
    return [1, 1]
  endif
  var pat = join((has_key(how, 'open') ? [how.close, how.open] : []) + (get(how, 'tags', false) ? ['</\a[^>]*>', Tag] : []), '\|')
  if pat ==# ''
    return [0, 0]
  endif
  var [opens, ends, i] = [0, 0, 0]
  while i < len(t)
    var [got, from, to] = matchstrpos(t, '\C' .. pat, i)
    if from < 0
      break
    endif
    i = max([to, i + 1])
    if from > 0 && has_key(how, 'open') && how.open =~ '^\%(\\c\)\=^' && got !~ '^\%(end\|do\)\>'
      # (its own words begin a line)
      break
    endif
    if get(how, 'tags', false) && got =~ '^<\a' && got !~ '^<%'
      opens += got =~? Void ? 0 : 1
    elseif got =~ '^</\a' || has_key(how, 'close') && got =~# '^\%(' .. substitute(how.close, '\\c\|^^\|\\<', '', 'g') .. '\)'
      [opens, ends] = opens > 0 ? [opens - 1, ends] : [0, ends + 1]
    else
      opens += 1
    endif
  endwhile
  return [opens, ends]
enddef

export def Indent(): number
  var how = get(Known, &filetype, {})
  var p = prevnonblank(v:lnum - 1)
  # (after " */", the end of a comment: in line with its /*)
  if p > 0 && getline(p) =~ '^\s*\*/\s*$' && indent(p) % shiftwidth() == 1
    return indent(p) - 1
  elseif empty(how) || p == 0
    return -1
  elseif &filetype ==# 'jinja' && expand('%:t') =~? '\.\%(ya\=ml\|conf\|cfg\|ini\|sh\|json\|service\|env\|toml\|txt\|sql\|py\|properties\)\>'
    # (the template of a settings file: its lines are where the file has them)
    return -1
  endif
  var line = trim(getline(v:lnum))
  # (what ends a block, or else: under the line that began it)
  if has_key(how, 'under') && line =~# '^\%(' .. join(split(how.words), '\|') .. '\)\>'
    var l = p
    while l > 0 && (getline(l) !~ '\S' || trim(getline(l)) !~# how.under || l < p && indent(l) >= indent(p) && indent(p) > 0)
      l = prevnonblank(l - 1)
    endwhile
    return l > 0 ? indent(l) : -1
  endif
  var here = line ==# '' ? [0, 0] : get(how, 'tags', false) && line =~ '^</' ? [0, 1] : Count(line, how)
  if here[1] > 0
    var depth = 0
    for l in range(p, max([1, p - 3000]), -1)
      var [opens, ends] = Count(Bare(getline(l), how), how)
      if opens > depth
        return indent(l)
      endif
      depth += ends - opens
    endfor
    return -1
  endif
  # (after a comment: as it is)
  var before = Bare(getline(p), how)
  if before ==# ''
    return indent(p)
  endif
  if has_key(how, 'join')
    var goes = p > 1 && p == v:lnum - 1 && getline(p - 1) =~ how.join && getline(p - 1) !~ '^\s*#'
    if before =~ how.join
      return p == v:lnum - 1 ? indent(p) + (goes ? 0 : shiftwidth()) : indent(p)
    elseif goes
      var l = p - 1
      while l > 1 && getline(l - 1) =~ how.join
        l -= 1
      endwhile
      return indent(l)
    endif
  endif
  if before =~# get(how, 'last', '^$a') && before !~# '^module\>.*\<where$'
    # (the end of "proc f(a: int," / "b: int) =": from its first line)
    var view = getcurpos()
    cursor(p, 1)
    var at = count(before, ')') > count(before, '(') ? searchpair('(', '', ')', 'bnW', '', max([1, p - 100])) : 0
    setpos('.', view)
    return indent(at > 0 ? at : p) + shiftwidth()
  endif
  return indent(p) + (Count(before, how)[0] > 0 ? shiftwidth() : 0)
enddef

# Django's and Liquid's: vim's knew HTML's tags only, or lost count at an {% endif %}. = goes by vim's
export def Mixed(own: string): number
  return vimzip#blocks#Typing() && searchpair('\c<\%(script\|style\)\>', '', '\c</\%(script\|style\)>', 'bnW') == 0 ? Indent() : eval(own)
enddef

# Julia: "f(x) =" has its body a step in (vim's knew blocks and brackets only)
export def Julia(): number
  var p = prevnonblank(v:lnum - 1)
  return p > 0 && p == v:lnum - 1 && getline(p) =~ '[^=<>!~+*/-]=\s*$' && getline(p) !~ '^\s*#' ? indent(p) + shiftwidth() : g:GetJuliaIndent()
enddef
