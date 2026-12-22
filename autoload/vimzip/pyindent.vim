vim9script
# The indent of a line of Python as vim's own python#GetIndent has it (see autoload/python.vim), but
# fast: gg=G took 11 ms a line, a minute for a file of 6000, vim standing still. For each line it searched
# the 50 above for the bracket around it three times, asking the syntax at each bracket on the way;
# here each line's brackets are paired by its text, and the syntax asked for those left alone.

# a line's brackets with none to pair with in it, as [closing columns, opening columns], by its text
var alone: dict<list<list<number>>> = {}
def Alone(text: string, lnum: number): list<list<number>>
  var triple = text =~ '"""\|''''''\|\\$'
  if !triple && has_key(alone, text)
    return alone[text]
  endif
  var t = text
  if !triple && t =~ '["''#]'
    t = substitute(t, '#.*\|"\%(\\.\|[^"\\]\)*"\|''\%(\\.\|[^''\\]\)*''', (m) => repeat(' ', len(m[0])), 'g')
  endif
  var closing: list<number> = []
  var opening: list<number> = []
  var at = match(t, '[][(){}]')
  while at >= 0
    if triple && InText(lnum, at + 1)
      # (where a string of more lines starts or ends: the syntax knows which part is it)
    elseif stridx('([{', strpart(t, at, 1)) >= 0
      add(opening, at + 1)
    elseif !empty(opening)
      remove(opening, -1)
    else
      add(closing, at + 1)
    endif
    at = match(t, '[][(){}]', at + 1)
  endwhile
  if !triple
    if len(alone) > 5000
      alone = {}
    endif
    alone[text] = [closing, opening]
  endif
  return [closing, opening]
enddef
def InText(lnum: number, col: number): bool
  for id in synstack(lnum, col)
    if synIDattr(id, 'name') =~ '\%(Comment\|Todo\|String\|Bytes\)$'
      return true
    endif
  endfor
  return false
enddef

# the bracket open where this line starts, [line, column], up to 50 lines above from; and the one
# around that, if asked for
def Around(lnum: number, from: number, second: bool = false): list<list<number>>
  var need = 0
  var found: list<list<number>> = []
  var l = lnum - 1
  var last = from <= 50 ? 1 : from - 50
  while l >= last
    var text = getline(l)
    if text =~ '[][(){}]'
      var [closing, opening] = Alone(text, l)
      for c in reverse(copy(opening))
        if InText(l, c)
          continue
        elseif need > 0
          need -= 1
        else
          add(found, [l, c])
          if !second || len(found) == 2
            return found
          endif
        endif
      endfor
      for c in closing
        need += InText(l, c) ? 0 : 1
      endfor
    endif
    l -= 1
  endwhile
  return found
enddef

# (an amount set as vimscript, as shiftwidth()*2)
function Value(expr) abort
  return eval(a:expr)
endfunction
def Dedented(lnum: number, expected: number): bool
  return indent(lnum) <= expected - shiftwidth()
enddef

export def Indent(lnum: number): number
  var line = getline(lnum)
  if getline(lnum - 1) =~ '\\$'
    if lnum > 1 && getline(lnum - 2) =~ '\\$'
      return indent(lnum - 1)
    endif
    return indent(lnum - 1) + Value(get(g:, 'pyindent_continue', g:python_indent.continue))
  endif
  # (the line starts in a string: as it is)
  if synIDattr(synID(lnum, 1, 1), 'name') =~ 'String$'
    return -1
  endif
  var plnum = prevnonblank(lnum - 1)
  if plnum == 0
    return 0
  endif

  # in brackets: under the open one, unless it ends its line
  var around = Around(lnum, lnum, true)
  if !empty(around)
    var [l, c] = around[0]
    if c != col([l, '$']) - 1
      return c
    elseif line =~ '^\s*[])}]' && !g:python_indent.closed_paren_align_last_line
      return indent(l)
    endif
  endif
  # (the line before in brackets: the indent of the line they start in)
  var before = Around(plnum, plnum)
  var plstart = empty(before) ? plnum : before[0][0]
  var plindent = indent(plstart)
  if !empty(around)
    if around[0][0] == plnum
      return indent(plnum) + (len(around) > 1 ? Value(get(g:, 'pyindent_nested_paren', g:python_indent.nested_paren))
        : Value(get(g:, 'pyindent_open_paren', g:python_indent.open_paren)))
    endif
    return plstart == around[0][0] ? indent(plnum) : plindent
  endif

  # the line before, without a comment at its end
  var pline = getline(plnum)
  if pline =~ '#' && InComment(plnum, len(pline))
    var min = 1
    var max = len(pline)
    while min < max
      var c = (min + max) / 2
      if InComment(plnum, c)
        max = c
      else
        min = c + 1
      endif
    endwhile
    pline = strpart(pline, 0, min - 1)
  endif
  if pline =~ ':\s*$'
    return plindent + shiftwidth()
  endif
  if getline(plnum) =~ '^\s*\(break\|continue\|raise\|return\|pass\)\>'
    return Dedented(lnum, indent(plnum)) ? -1 : indent(plnum) - shiftwidth()
  endif
  if line =~ '^\s*\(except\|finally\)\>'
    for l in range(lnum - 1, 1, -1)
      if getline(l) =~ '^\s*\(try\|except\)\>'
        return indent(l) >= indent(lnum) ? -1 : indent(l)
      endif
    endfor
    return -1
  endif
  if line =~ '^\s*\(elif\|else\)\>'
    if getline(plstart) =~ '^\s*\(for\|if\|elif\|try\)\>'
      return plindent
    endif
    return Dedented(lnum, plindent) ? -1 : plindent - shiftwidth()
  endif
  if !empty(before)
    return Dedented(lnum, plindent) ? -1 : plindent
  endif
  return -1
enddef
def InComment(lnum: number, col: number): bool
  for id in synstack(lnum, col)
    if synIDattr(id, 'name') =~ '\%(Comment\|Todo\)$'
      return true
    endif
  endfor
  return false
enddef
