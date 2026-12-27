vim9script
# The indent of a line of Python as vim's own python#GetIndent has it (see autoload/python.vim), but
# fast: gg=G took 11 ms a line, a minute for a file of 6000, vim standing still. For each line it searched
# the 50 above for the bracket around it three times, asking the syntax at each bracket on the way;
# here a line's brackets are found once, and kept until it or a line above it changes.

# by line number: its brackets that are not in a string or a comment and have none to pair with in
# the line, as [closing columns, opening columns]
var kept: dict<list<list<number>>> = {}
var last_kept = 0
# the text they are of: its buffer, syntax, b:changedtick; and what tells of changes
var kept_of: list<any> = []
var tick = 0
var told = false
var listener = 0
def Changed(_: number, start: number, _: number, _: number, _: list<any>)
  told = true
  if start > last_kept
    return
  endif
  if last_kept - start > 500
    Forget()
    return
  endif
  for l in range(start, last_kept)
    if has_key(kept, l)
      remove(kept, l)
    endif
  endfor
  last_kept = start - 1
enddef
def Forget()
  [kept, last_kept] = [{}, 0]
enddef
# (the file read again: no change is told of)
augroup vimzip_pyindent
  autocmd!
  autocmd BufReadPost * Forget()
augroup END
def Fresh()
  var of = [bufnr(''), &syntax]
  if of != kept_of
    if listener > 0
      listener_remove(listener)
    endif
    listener = listener_add(Changed)
    [kept, last_kept, kept_of] = [{}, 0, of]
  else
    told = false
    listener_flush()
    if !told && b:changedtick != tick
      Forget()
    endif
  endif
  tick = b:changedtick
enddef

def Alone(lnum: number): list<list<number>>
  if has_key(kept, lnum)
    return kept[lnum]
  endif
  var text = getline(lnum)
  var closing: list<number> = []
  var opening: list<number> = []
  var at = match(text, '[][(){}]')
  # (without a quote or a # in it a line is all in a string or a comment, or none of it)
  var plain = at >= 0 && text !~ '["''#]' && empty(synstack(lnum, 1))
  while at >= 0
    if !plain && InText(lnum, at + 1)
      # (in a string or a comment)
    elseif stridx('([{', strpart(text, at, 1)) >= 0
      add(opening, at + 1)
    elseif !empty(opening)
      remove(opening, -1)
    else
      add(closing, at + 1)
    endif
    at = match(text, '[][(){}]', at + 1)
  endwhile
  kept[lnum] = [closing, opening]
  last_kept = max([last_kept, lnum])
  return kept[lnum]
enddef
def InText(lnum: number, col: number): bool
  for id in synstack(lnum, col)
    if synIDattr(id, 'name') =~ '\%(Comment\|Todo\|String\|Bytes\|Doctest\|DoctestValue\)$'
      return true
    endif
  endfor
  return false
enddef

# the bracket open where this line starts, [line, column], up to 50 lines above from; and the one
# around that, if asked for; further up, to 500, as long as no statement is seen that brackets cannot hold
def Around(lnum: number, from: number, second: bool = false): list<list<number>>
  var need = 0
  var found: list<list<number>> = []
  for l in range(lnum - 1, max([1, from - 500]), -1)
    if l < from - 50 && getline(l) =~ '^\s*\%(@\|\%(def\|class\|from\|import\|return\|raise\|while\|with\|try\)\>\)'
        && empty(Alone(l)[1])
      break
    endif
    var [closing, opening] = Alone(l)
    for i in range(len(opening) - 1, 0, -1)
      if need > 0
        need -= 1
      else
        add(found, [l, opening[i]])
        if !second || len(found) == 2
          return found
        endif
      endif
    endfor
    need += len(closing)
  endfor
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
  # (the line starts in a string: as it is)
  if synIDattr(synID(lnum, 1, 1), 'name') =~ '\%(String\|Doctest\|DoctestValue\)$'
    return -1
  endif
  # (or with the quotes that end it)
  if line =~ '^\s*\%("\{3}\|''\{3}\)'
    var text = prevnonblank(lnum - 1)
    if text > 0 && synIDattr(synID(text, col([text, '$']) - 1, 1), 'name') =~ 'String$'
      return -1
    endif
  endif
  if getline(lnum - 1) =~ '\\$'
    if lnum > 1 && getline(lnum - 2) =~ '\\$'
      return indent(lnum - 1)
    endif
    return indent(lnum - 1) + Value(get(g:, 'pyindent_continue', g:python_indent.continue))
  endif
  var plnum = prevnonblank(lnum - 1)
  if plnum == 0
    return 0
  endif

  Fresh()
  # in brackets: under the open one, unless it ends its line (a comment behind it is no argument)
  var around = Around(lnum, lnum, true)
  if !empty(around)
    var [l, c] = around[0]
    if strpart(getline(l), c) !~ '^\s*\%(#.*\)\=$'
      return c
    elseif line =~ '^\s*[])}]' && !g:python_indent.closed_paren_align_last_line
      return indent(Begun(l))
    endif
  endif
  # (the line before in brackets: the indent of the line they start in)
  var before = Around(plnum, plnum)
  var plstart = empty(before) ? plnum : before[0][0]
  var plindent = indent(plstart)
  if !empty(around)
    if around[0][0] == plnum
      return indent(Begun(plnum)) + (len(around) > 1 ? Value(get(g:, 'pyindent_nested_paren', g:python_indent.nested_paren))
        : Value(get(g:, 'pyindent_open_paren', g:python_indent.open_paren)))
    endif
    if plstart != around[0][0]
      return plindent
    endif
    return indent(Begun(plnum))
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
    # (a line that is there already may be of the same block: no reason to take it out)
    return Dedented(lnum, indent(plnum)) || mode() != 'i' && line =~ '\S' && indent(lnum) == indent(plnum) ? -1 : indent(plnum) - shiftwidth()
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
    if Belongs(lnum)
      return -1
    endif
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
# if the else or elif has its if, for, while or try above, at its own column
def Belongs(lnum: number): bool
  var own = indent(lnum)
  for l in range(lnum - 1, max([1, lnum - 1000]), -1)
    if indent(l) <= own && getline(l) !~ '^\s*\%(#\|$\|[])}]\)' && synIDattr(synID(l, 1, 1), 'name') !~ 'String$'
      return indent(l) == own && getline(l) =~ '^\s*\%(async\s\+\)\=\%(if\|elif\|for\|while\|try\|except\)\>'
    endif
  endfor
  return false
enddef
# the line that a string which ends in this one starts in, or the line itself
def Begun(lnum: number): number
  var l = lnum
  while l > 1 && (l < lnum && getline(l) == '' || synIDattr(synID(l, 1, 1), 'name') =~ 'String$')
    l -= 1
  endwhile
  return l
enddef
def InComment(lnum: number, col: number): bool
  for id in synstack(lnum, col)
    if synIDattr(id, 'name') =~ '\%(Comment\|Todo\)$'
      return true
    endif
  endfor
  return false
enddef
