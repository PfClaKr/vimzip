vim9script
# 'indentexpr' for markup with a language in it: ERB (vim's lost count at an "if" and at most ends of tags),
# Svelte and EJS (vim has none), Astro, Django, Jinja, Twig and Liquid (= knew no {% if %}). Tags, blocks and brackets are
# counted together from the top of the file.

const Void = '^\%(area\|base\|br\|col\|embed\|hr\|img\|input\|link\|meta\|param\|source\|track\|wbr\)$'
# (their end may be left out)
const Loose = '^\%(li\|p\|dt\|dd\|option\|tr\|td\|th\)$'
const Text = '"\%(\\.\|[^"\\]\)*"\|''\%(\\.\|[^''\\]\)*'''
const Words = '\%(\%(^\|;\|<%[-=]\=\|[^=!<>]=\)\s*\)\@<=\%(if\|unless\|case\|for\|while\|until\|begin\|def\|else\|elsif\|when\|in\|rescue\|ensure\)\>[:?]\@!\|\<do\ze\s*\%(|[^|]*|\s*\)\=\%([-]\=%>\|$\)\|[.:@$]\@1<!\<end\>[:?]\@!'
const Signs = {
  'eruby': {
    'code': Text .. '\|[-+=]\=%>\|[][(){}]\|\%(^\|\s\)#\%(.\{-}\ze[-]\=%>\|.*\)\|' .. Words,
    'tag': '<%[-=#]\=\|["'']\|/\=>',
    'text': '<%[-=#]\=\|<!--\|</\a[[:alnum:]:._-]*\s*\%(>\|$\)\|<\a[[:alnum:]:._-]*',
  },
  'svelte': {
    'code': Text .. '\|`\%(\\.\|[^`\\]\)*`\|/\*.\{-}\*/\|\%(^\|\s\)//.*\|[][(){}]',
    'tag': '{\|["'']\|/\=>',
    'text': '{[#/:]\=\|<!--\|</\a[[:alnum:]:._-]*\s*\%(>\|$\)\|<\a[[:alnum:]:._-]*',
  },
  'ejs': {
    'code': Text .. '\|`\%(\\.\|[^`\\]\)*`\|[-_]\=%>\|/\*.\{-}\*/\|\%(^\|\s\)//.*\|[][(){}]',
    'tag': '<%[-=_#]\=\|["'']\|/\=>',
    'text': '<%[-=_#]\=\|<!--\|</\a[[:alnum:]:._-]*\s*\%(>\|$\)\|<\a[[:alnum:]:._-]*',
  },
  'astro': {
    'code': Text .. '\|`\%(\\.\|[^`\\]\)*`\|/\*.\{-}\*/\|\%(^\|\s\)//.*\|[][(){}]\|</\%(\a[[:alnum:]:._-]*\)\=\s*\%(>\|$\)\|[[:alnum:]_$]\@1<!<\%(\a[[:alnum:]:._-]*\|\ze>\)',
    'tag': '{\|["''`]\|/\=>',
    'text': '{\|<!--\|</\%(\a[[:alnum:]:._-]*\)\=\s*\%(>\|$\)\|<\%(\a[[:alnum:]:._-]*\|\ze>\)',
  },
  'django': {
    'code': Text .. '\|[-+]\=[%}]}\|[][(){}]',
    'tag': '{[%{#]\|["'']\|/\=>',
    'text': '{[%{#]\|<!--\|</\a[[:alnum:]:._-]*\s*\%(>\|$\)\|<\a[[:alnum:]:._-]*',
  }}
# what else a {% ... %} begins, besides what has its {% end... %} in the file
const Blocks = '^\%(if\|for\|block\|macro\|filter\|call\|with\|autoescape\|embed\|verbatim\|raw\|unless\|case\|capture\|tablerow\|comment'
  .. '\|spaceless\|blocktrans\%(late\)\=\|ifchanged\|form\|paginate\|cache\|apply\|sandbox\)$'
const Else = '^\%(else\|elif\|elsif\|elseif\|empty\|when\|plural\)$'
var names: list<string> = []

# what is open after each line: [what, its line, its name, how far in from the line's first letter what follows it is]
var open: list<list<any>> = []
var lines: list<string> = []
var buf = 0
var tick = 0

def Last(stack: list<any>, what: string): number
  var i = len(stack) - 1
  while i >= 0 && stack[i][0] !=# what
    i -= 1
  endwhile
  return i
enddef

def ReadOn(kind: dict<string>, line: string, lnum: number, before: list<any>): list<any>
  var stack = copy(before)
  var text = trim(line)
  if len(text) > 5000
    return stack
  elseif lnum == 1 && text ==# '---' && kind is Signs.astro
    # (Astro's code, above its markup)
    return [['script', 1, '---', 0]]
  endif
  var i = 0
  while i < len(text)
    var top = empty(stack) ? '' : stack[-1][0]
    if top ==# 'script' || top ==# 'style' || top ==# '-->' || top ==# '#>' || top ==# '#}'
      # (as far as its end; a style's brackets)
      var ends = top ==# '#>' ? '%>' : top ==# '-->' || top ==# '#}' ? top : stack[-1][2] ==# 'do' ? '<%-\=\s*end\>' : stack[-1][2] ==# '---' ? '^---$' : '\c</' .. top .. '\s*>'
      i = matchend(text, ends, i)
      if i < 0
        return stack
      endif
      remove(stack, -1)
      continue
    endif
    var where = top ==# '<' ? 'tag' : top ==# '"' ? 'tag' : top =~ '^[<({]' || top ==# 'word' ? 'code' : 'text'
    var pat = top ==# '"' ? stack[-1][2] .. '\|' .. matchstr(kind.tag, '^.\{-}\ze\\|') : kind[where]
    # (the 1: "^" is the line's beginning, not i)
    var [sign, from, to] = matchstrpos(text, pat, i, 1)
    if from < 0
      return stack
    endif
    i = to
    var next = matchend(text, '\s*', to)
    if sign =~ '^<%'
      add(stack, [sign ==# '<%#' ? '#>' : '<%', lnum, '', next])
    elseif sign ==# '<!--'
      add(stack, ['-->', lnum, '', next])
    elseif sign ==# '{#' && kind is Signs.django
      add(stack, ['#}', lnum, '', next])
    elseif sign =~ '^{[%{]$'
      var name = sign ==# '{%' ? matchstr(text, '^[-+]\=\s*\zs\w\+', to) : ''
      if name =~# '^end' || name =~# Else
        var at = Last(stack, 'block')
        while at >= 0 && name !~# Else && len(name) > 3 && stack[at][2] !=# name[3 :]
          at = at == 0 ? -1 : Last(stack[: at - 1], 'block')
        endwhile
        if at >= 0
          var old = stack[at][2]
          remove(stack, at, -1)
          if name =~# Else
            add(stack, ['block', lnum, old, 0])
          endif
        endif
      elseif (index(names, name) >= 0 || name =~# Blocks) && name !=# '' && !(name ==# 'set' && strpart(text, to) =~ '^[^%]*=')
        add(stack, ['block', lnum, name, 0])
      endif
      add(stack, ['{%', lnum, '', next])
    elseif top ==# '"'
      if sign ==# '{'
        add(stack, ['{', lnum, '', next])
      else
        remove(stack, -1)
      endif
    elseif where ==# 'tag'
      if sign =~ '^["''`]$'
        add(stack, ['"', lnum, sign, next])
      elseif sign ==# '{'
        add(stack, ['{', lnum, '', next])
      else
        var tag = remove(stack, -1)
        if sign ==# '>' && tag[2] !~? Void
          # (a <script type="text/x-template"> has markup in it)
          var other = text =~? '\<type=["'']\=\%(text/\%(x-\|html\|ng-\|template\)\)'
          add(stack, [tag[2] =~? '^\%(script\|style\)$' && !other ? tolower(tag[2]) : 'tag', tag[1], tag[2], 0])
        endif
      endif
    elseif where ==# 'text' || sign =~ '^<[/[:alpha:]]\|^<$'
      if sign =~ '^{'
        var name = matchstr(text, '^\w*', to)
        var at = Last(stack, 'block')
        if sign ==# '{#'
          add(stack, ['block', lnum, name, 0])
        elseif sign !=# '{' && at >= 0
          remove(stack, at, -1)
          if sign ==# '{:'
            add(stack, ['block', lnum, name, 0])
          endif
        endif
        add(stack, ['{', lnum, '', next])
      elseif sign =~ '^</'
        var name = matchstr(sign, '^</\zs[^>[:space:]]*')
        var at = len(stack) - 1
        while at >= 0 && stack[at][0] ==# 'tag' && stack[at][2] !=? name
          at -= 1
        endwhile
        if at >= 0 && stack[at][0] ==# 'tag'
          var from_line = remove(stack, at, -1)[0][1]
          if sign !~ '>$'
            # (its ">" is on the next line)
            add(stack, ['<', from_line, 'br', next])
          endif
        endif
      else
        var name = sign[1 :]
        if name =~? Loose && top ==# 'tag' && stack[-1][2] ==? name
          remove(stack, -1)
        endif
        add(stack, ['<', lnum, name, next])
      endif
    elseif sign =~ '%>$'
      # (what it leaves open, it leaves open to an <% end %>)
      var at = Last(stack, '<%')
      if at >= 0
        var left = remove(stack, at, -1)
        for one in left[1 :]
          add(stack, one[0] ==# 'word' && one[2] =~# '^do' && text =~# '\<javascript_tag\>' ? ['script', left[0][1], 'do', 0] : ['block', left[0][1], one[0], 0])
        endfor
      endif
    elseif sign =~ '[%}]}$'
      var at = Last(stack, '{%')
      if at >= 0
        remove(stack, at, -1)
      endif
    elseif sign =~ '^[[({]$'
      add(stack, ['(', lnum, '', next])
    elseif sign =~ '^[])}]$' || sign ==# 'end' || sign =~# '^\%(else\|elsif\|when\|in\|rescue\|ensure\)$'
      var word = sign =~ '^\a'
      if top ==# (word ? 'word' : '(') || top ==# '{' && !word
        remove(stack, -1)
      elseif top ==# '<%' && len(stack) > 1
        # (of a <% if %> above it; "})" ends a "f(function () {" above)
        var at = Last(stack, 'block')
        if at >= 0 && (sign !~ '[])]' || stack[at][2] ==# '(')
          var code = stack[-1]
          remove(stack, at, -1)
          add(stack, code)
        endif
      endif
      if word && sign !=# 'end'
        add(stack, ['word', lnum, sign, 0])
      endif
    elseif sign =~ '^\a'
      add(stack, ['word', lnum, trim(sign), 0])
    endif
  endwhile
  return stack
enddef

# how many of those open its first signs close, and whether they begin another ("else")
def Closes(kind: dict<string>, line: string, lnum: number, stack: list<any>): list<any>
  if empty(stack)
    return []
  endif
  var signs = matchstr(line, '^\%(</\a[^>]*>\|</>\|---$\|{%[-+]\=\s*\%(end\w*\|else\|elif\|elsif\|elseif\|empty\|when\|plural\)\>\%(.\{-}%}\)\=\|[-+]\=[%}#]}\|{[/:]\w\+[^}]*}\=\|<%-\=\s*\%(end\|else\|elsif\|when\|in\|rescue\|ensure\)\>\|<%[-_]\=\s*}\|\%(end\|else\|elsif\|when\|rescue\|ensure\)\>\|[-+=_]\=%>\|-->\|/\=>\ze\s*\%($\|</\)\|[])}]\)')
  if signs ==# ''
    return []
  endif
  var least = stack
  var rest = line
  while signs !=# ''
    var now = ReadOn(kind, signs, lnum, least)
    var same = 0
    while same < len(now) && same < len(least) && now[same] == least[same]
      same += 1
    endwhile
    if same >= len(least)
      break
    endif
    least = same == 0 ? [] : least[: same - 1]
    rest = strpart(rest, len(signs))
    signs = rest =~ '^[])}/>]' ? matchstr(rest, '^\%([])}]\|/\=>\)') : matchstr(rest, '^</\a[^>]*>')
    if now != least
      break
    endif
  endwhile
  return len(least) < len(stack) ? stack[len(least)] : []
enddef

export def Indent(): number
  var kind = get(Signs, &filetype, Signs.django)
  var lnum = v:lnum
  var typing = vimzip#blocks#Typing()
  vimzip#blocks#Anew()
  # (gg=G: the line after the last one asked for)
  if buf == bufnr() && b:changedtick - tick <= 1 && lnum > 2 && len(lines) == lnum - 2 && getline(lnum - 2) ==# lines[-1]
    add(lines, getline(lnum - 1))
  else
    if kind is Signs.django
      # (a project's own {% element %} ... {% endelement %}, too)
      var ends = matchbufline('%', '{%[-+]\=\s*end\zs\w\+', 1, '$')->mapnew((_, m) => m.text)->sort()->uniq()
      if ends != names
        names = ends
        buf = 0
      endif
    endif
    var now = lnum > 1 ? getline(1, lnum - 1) : []
    var same = buf == bufnr() ? min([len(lines), len(now)]) : 0
    if same > 0 && lines[: same - 1] != now[: same - 1]
      var most = same
      same = 0
      while same < most && trim(lines[same]) ==# trim(now[same])
        same += 1
      endwhile
    endif
    if len(open) > same
      remove(open, same, -1)
    endif
    lines = now
  endif
  while len(open) < len(lines)
    add(open, ReadOn(kind, lines[len(open)], len(open) + 1, empty(open) ? [] : open[-1]))
  endwhile
  buf = bufnr()
  tick = b:changedtick
  var p = prevnonblank(lnum - 1)
  if p == 0
    return 0
  endif
  var stack = open[-1]
  var line = trim(getline(lnum))
  var top: list<any> = empty(stack) ? ['', 0, '', 0] : stack[-1]
  var closed = Closes(kind, line, lnum, stack)
  if !empty(closed)
    return indent(closed[1])
  elseif top[0] ==# 'script' && !typing && match(lines, '^\s*[{<]%', top[1]) >= 0
    # (<% if %> among its lines: they are as the file has them)
    return vimzip#blocks#Same(lnum)
  elseif top[0] ==# 'script'
    var n = top[2] ==# '---' && p == 1 ? 0 : p == top[1] ? indent(p) + shiftwidth() : vimzip#indent#Inside(lnum, nextnonblank(top[1] + 1))
    # (a comment's lines; what goes on from the line above)
    return n >= 0 ? n : getline(p) =~ '^\s*/\*\%(.*\*/\)\@!' ? indent(p) + (typing || line =~ '^\*' ? 1 : 0)
      : !typing && getline(p) !~ '^\s*\*' && getline(p) =~ '\S' && indent(lnum) <= indent(p) + shiftwidth() && indent(lnum) >= indent(top[1]) ? indent(lnum)
      : indent(p) + (line =~ '^[?&|]' && getline(p) !~ '^\s*[?&|:]' ? shiftwidth() : 0)
  elseif top[0] ==# 'style'
    return p == top[1] ? indent(p) + shiftwidth() : vimzip#indent#Rules(p, top[1], line)
  elseif top[0] =~ '^\%(-->\|#[>}]\)$' || top[0] ==# 'tag' && top[2] =~? '^\%(pre\|textarea\)$'
    return !typing ? vimzip#blocks#Same(lnum) : p != top[1] ? indent(p)
      : top[0] ==# '-->' && top[3] < len(trim(getline(p))) ? indent(p) + strdisplaywidth(strpart(trim(getline(p)), 0, top[3]))
      : indent(p) + (&filetype =~# '^\%(svelte\|astro\)$' ? 0 : shiftwidth())
  endif
  # (in line with what is above it in the same block; Svelte's {(e) => { case "a": and "? b" a step further in)
  var l = p
  var script = &filetype =~# '^\%(svelte\|astro\)$' && top[0] =~ '^[({]$'
  const Case = '^\s*\%(case\>.*\|default\s*\):$'
  while l > top[1]
    var before = l > 1 ? open[l - 2] : []
    if len(before) == len(stack) && before == stack && getline(l) =~ '\S' && empty(Closes(kind, trim(getline(l)), l, before))
      if !script
        return indent(l)
      elseif line =~ '^?' && getline(l) !~ '^\s*[?:]'
        return indent(l) + shiftwidth()
      elseif line =~ '^:' ? getline(l) =~ '^\s*?' : line =~# '^\%(case\>\|default\s*:\)' ? getline(l) =~# Case : getline(l) !~ '^\s*[?:]'
        return indent(l) + (getline(l) =~# Case && line !~# Case ? shiftwidth() : 0)
      endif
    endif
    l = prevnonblank(l - 1)
  endwhile
  if top[1] == 0
    return 0
  elseif !typing && top[2] ==? 'html' && line =~? '^<\%(head\|body\)\>' && indent(lnum) == indent(top[1])
    # (in line with <html>, where the file has them so)
    return indent(lnum)
  elseif &filetype ==# 'eruby' || top[0] ==# '<' && &filetype !~# '^\%(svelte\|astro\)$' && !typing && indent(lnum) == indent(top[1]) + top[3]
    # (under the first of a call's arguments, or of a tag's)
    var first = trim(getline(top[1]))
    if top[0] =~ '^[(<]$' && top[3] < len(first)
      return indent(top[1]) + strdisplaywidth(strpart(first, 0, top[3]))
    elseif top[0] ==# '<%' && first =~ ',$'
      var at = matchend(first, '^\s*[[:alnum:]_.?!@]\+\s\+\ze[^=[:space:]]', top[3])
      return indent(top[1]) + (at > 0 ? strdisplaywidth(strpart(first, 0, at)) : shiftwidth())
    endif
  endif
  return indent(top[1]) + shiftwidth()
enddef
