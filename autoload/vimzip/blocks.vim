vim9script
# 'indentexpr' for R, Lua, SCSS, Less, CSS: vim's look at the line above alone, or (R) put all of a call's
# lines under its "(" and took half a minute for a file of 1000 lines.
# Only brackets, and in Lua its words, are counted, in what is no text and no comment.

const Texts = {
  'r': '#\|["''`]',
  'lua': '--\[=*\[\|--\|\[=*\[\|["'']',
  'scss': '/\*\|:\@1<!//\|["'']',
  'less': '/\*\|:\@1<!//\|["'']',
  'css': '/\*\|["'']',
}
const Sign = '[][(){}]'
const Signs = {'lua': Sign .. '\|\<\%(function\|if\|do\|repeat\|end\|until\)\>'}
const Close = {'lua': '^\%([])}]\|\%(end\|until\|then\|else\|elseif\)\>\)'}
# it goes on in the next line, it goes on from the last
const On = {
  'r': '\%(%[^% ]*%\||>\|[-+*/~=^&|<>!:]\|\<function([^()]*)\|\<else\)$',
  'lua': '\%([^=<>~]=\|[=<>~]=\|\.\.\|[-+*/%^<>]\|\<\%(and\|or\|not\|return\)\)$',
}
const From = {
  'lua': '^\%(\%(and\|or\)\>\|\.\.\|--\@![-+*/%^]\|[.:]\a\|[<>=~]=\)',
}

# as read last: what is code in each line, what is open after it: [the sign, its line], [what ends a text, its line]
var code: list<string> = []
var open: list<list<any>> = []
var lines: list<string> = []
var buf = 0
var tick = 0

def ReadOn(kind: string, line: string, lnum: number, before: list<any>)
  var stack = copy(before)
  var text = trim(line)
  if len(text) > 5000
    add(code, 'x')
    add(open, stack)
    return
  endif
  var got = ''
  var i = 0
  if !empty(stack) && stack[-1][0] !~ '^' .. Signs->get(kind, Sign) .. '$'
    # (in a text or a comment)
    i = Past(text, stack[-1][0], 0)
    if i < 0
      add(code, '')
      add(open, stack)
      return
    endif
    remove(stack, -1)
    got = 'x'
  endif
  while true
    var at = match(text, Texts[kind], i)
    if at < 0
      got ..= strpart(text, i)
      break
    endif
    got ..= strpart(text, i, at - i)
    var sign = matchstr(text, Texts[kind], at)
    if sign ==# '#' || sign ==# '--' || sign ==# '//'
      break
    endif
    var ends = sign ==# '/*' ? '*/' : sign =~ '\[$' ? substitute(matchstr(sign, '\[=*\[$'), '\[', ']', 'g') : sign
    i = Past(text, ends, at + len(sign))
    if sign !~ '^\%(--\|/\*\)'
      got ..= 'x'
    endif
    if i < 0
      # (a ' or " ends with its line, but in R)
      if len(ends) > 1 || kind ==# 'r'
        Count(kind, got, lnum, stack)
        add(code, trim(got))
        add(open, add(stack, [ends, lnum]))
        return
      endif
      break
    endif
  endwhile
  Count(kind, got, lnum, stack)
  add(code, trim(got))
  add(open, stack)
enddef

# the byte after the end of a text
def Past(text: string, ends: string, from: number): number
  return len(ends) == 1 ? matchend(text, '\%(\\.\|[^\\' .. ends .. ']\)*' .. ends, from) : stridx(text, ends, from) < 0 ? -1 : stridx(text, ends, from) + len(ends)
enddef

def Count(kind: string, text: string, lnum: number, stack: list<any>)
  var i = 0
  while true
    var [sign, from, to] = matchstrpos(text, '\C' .. get(Signs, kind, Sign), i)
    if from < 0
      return
    endif
    if sign =~# '^\%([])}]\|end\|until\)$'
      if !empty(stack)
        remove(stack, -1)
      endif
    else
      add(stack, [sign, lnum])
    endif
    i = to
  endwhile
enddef

# the line above with code in it (0: none)
def Above(lnum: number): number
  var l = lnum - 1
  while l > 0 && code[l - 1] ==# ''
    l -= 1
  endwhile
  return l
enddef

def Depth(lnum: number): number
  return lnum > 1 ? len(open[lnum - 2]) : 0
enddef

# the first line of what ends in it: "f(a," of "  b)"
def First(lnum: number, depth: number): number
  var l = lnum
  while Depth(l) > depth
    l = open[l - 2][depth][1]
  endwhile
  return l
enddef

# whether it goes on from the line above
def Goes(kind: string, line: string, above: number, inside: string): bool
  if kind =~# 'css$\|^less$'
    return inside !=# '(' && code[above - 1] =~ ':$\|,$'
      && (code[above - 1] =~ '^[-$@[:alnum:]_]\+\s*:\%(\s\|$\)' || above > 1 && code[above - 1] =~ ',$' && Above(above) > 0
        && Depth(above) == Depth(Above(above)) && code[Above(above) - 1] =~ '\%(^[-$@[:alnum:]_]\+\s*:.*,\|:\)$')
  endif
  return code[above - 1] =~# On[kind] || line =~# get(From, kind, '^$a')
enddef

export def Indent(): number
  var lnum = v:lnum
  var kind = &filetype
  # (gg=G: the line after the last one asked for)
  if buf != bufnr() || b:changedtick - tick > 1 || len(lines) != lnum - 2 || lnum > 2 && getline(lnum - 2) !=# lines[-1]
    var now = getline(1, lnum - 1)
    var same = buf == bufnr() ? min([len(lines), len(now)]) : 0
    if same > 0 && lines[: same - 1] != now[: same - 1]
      var most = same
      same = 0
      while same < most && trim(lines[same]) ==# trim(now[same])
        same += 1
      endwhile
    endif
    if len(code) > same
      remove(code, same, -1)
      remove(open, same, -1)
    endif
    lines = now
  elseif lnum > 1
    add(lines, getline(lnum - 1))
  endif
  while len(code) < lnum - 1
    ReadOn(kind, lines[len(code)], len(code) + 1, empty(open) ? [] : open[-1])
  endwhile
  buf = bufnr()
  tick = b:changedtick

  var line = trim(getline(lnum))
  var stack: list<any> = lnum > 1 ? open[lnum - 2] : []
  if !empty(stack) && stack[-1][0] !~ '^' .. get(Signs, kind, Sign) .. '$'
    # (a text is left as it is)
    return stack[-1][0] ==# '*/' && line =~ '^\*' ? indent(stack[-1][1]) + 1 : mode() ==# 'i' ? indent(prevnonblank(lnum - 1)) : indent(lnum)
  endif
  var depth = len(stack)
  var p = Above(lnum)
  if p == 0
    return 0
  endif
  var at = 0
  var base = 0
  if depth > 0
    at = stack[-1][1]
    var from = code[at - 1] =~# get(Close, kind, '^[])}]') ? at : First(at, depth - 1)
    if line =~# get(Close, kind, '^[])}]')
      return indent(from)
    endif
    base = indent(from) + shiftwidth()
  elseif line =~# get(Close, kind, '^[])}]')
    return 0
  endif
  var s = First(p, depth)
  const Middle = '^\%(then\|else\|elseif\)\>'
  if s <= at || kind ==# 'lua' && code[s - 1] =~# Middle
    return base
  endif
  var inside = depth > 0 ? stack[-1][0] : ''
  if at > 0 && code[at - 1] =~# '\%(^\|\s\)if$' && line =~# '^\%(and\|or\)\>'
    # (an "if" alone, its conditions below)
    return base
  endif
  var going = Goes(kind, line, p, inside)
  # (the first of a statement, or its second line, which the others are in line with)
  var last = s
  while true
    var q = Above(s)
    if q <= at || !Goes(kind, code[s - 1], q, inside)
      return going ? indent(last) + (last == s ? shiftwidth() : 0) : indent(s)
    endif
    last = s
    s = First(q, depth)
    if s <= at || kind ==# 'lua' && code[s - 1] =~# Middle
      return going ? indent(last) : base
    endif
  endwhile
  return -1
enddef
