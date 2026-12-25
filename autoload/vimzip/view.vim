vim9script
# The brackets' colors and the sticky lines (see s:ViewNow in vimrc): what goes over every line in
# view, or above it, at each scroll step, compiled. In a file of its own: a compiled function in vimrc
# cannot have a variable named as one of the script's there.

# (a bracket in a string or comment does not count: asked of the syntax only when the line has a
# quote or comment mark before it, which is 10 times faster)
export def InText(line: number = 0, column: number = 0): bool
  var [l, c] = line > 0 ? [line, column] : [line('.'), col('.')]
  var text = getline(l)
  return (c > 1 ? strpart(text, 0, c - 1) : text) =~# '["''`#]\|//\|/\*\|--\|^\s*\*'
        && synIDattr(synID(l, c, 0), 'name') =~? 'string\|comment\|character\|regex'
enddef

export def BracketsOf(l: number, known: dict<any>): list<any>
  if !has_key(known, l)
    var found = []
    var t = getline(l)
    if len(t) <= 1000
      var at = match(t, '[()[\]{}]')
      while at >= 0
        if !InText(l, at + 1)
          add(found, [at + 1, strpart(t, at, 1)])
        endif
        at = match(t, '[()[\]{}]', at + 1)
      endwhile
    endif
    known[l] = found
  endif
  return known[l]
enddef

export def BracketsDepthBack(l: number, known: dict<any>, depths: dict<any>): number
  for below in range(l + 1, l + 10)
    if has_key(depths, below)
      var steps = []
      for k in range(l, below - 1)
        for [_, ch] in BracketsOf(k, known)
          add(steps, stridx('([{', ch) >= 0 ? 1 : -1)
        endfor
      endfor
      var depth = depths[below]
      for n in steps
        depth -= n
      endfor
      var d = depth
      for n in steps
        d += n
        if d < 0
          return -1
        endif
      endfor
      return depth >= 0 ? depth : -1
    endif
  endfor
  return -1
enddef

# (a match for each line and color, put on the lines that have none yet, or whose brackets changed:
# all of them put anew at each scroll step had vim draw the whole window again)
export def BracketsPaint(top: number, bot: number, from: number, known: dict<any>, depths: dict<any>)
  var tick = [bufnr(''), b:changedtick]
  var have: dict<any> = get(w:, 'vimzip_brackets', {})
  # what is out of view: kept for a few screens, until the text changes
  var away = get(w:, 'vimzip_brackets_tick', []) != tick || len(have) > 5 * (bot - top + 1)
  w:vimzip_brackets_tick = tick
  if away
    for l in keys(have)
      if str2nr(l) < top || str2nr(l) > bot
        for id in remove(have, l)[1]
          silent! matchdelete(id)
        endfor
      endif
    endfor
  endif
  var depth = from
  var folded = 0
  for l in range(top, bot)
    if l <= folded
      continue
    elseif l == folded + 1
      depth = has_key(depths, l) ? depths[l] : DepthAt(l, 500)
    endif
    if foldclosed(l) > 0
      # (not the lines in a closed fold: a comparison's, thousands of them, took 0.6 s to color, and
      # had vim go over a match for each from then on)
      folded = foldclosedend(l)
      continue
    endif
    depths[l] = depth
    var brackets = BracketsOf(l, known)
    if empty(brackets) && !has_key(have, l)
      continue
    endif
    var at: list<list<any>> = [[], [], []]
    for [col, ch] in brackets
      if stridx('([{', ch) >= 0
        add(at[depth % 3], [l, col])
        depth += 1
      else
        depth = max([0, depth - 1])
        add(at[depth % 3], [l, col])
      endif
    endfor
    if has_key(have, l)
      if have[l][0] == at
        continue
      endif
      for id in have[l][1]
        silent! matchdelete(id)
      endfor
    endif
    var ids = []
    for i in range(3)
      for n in range(0, len(at[i]) - 1, 8)
        add(ids, matchaddpos('VimzipBracket' .. (i + 1), at[i][n : n + 7], -1))
      endfor
    endfor
    have[l] = [at, ids]
  endfor
  if folded < bot
    depths[bot + 1] = depth
  endif
  w:vimzip_brackets = have
enddef

# sticky scroll: the lines that open the function, class or block the top of the window is in, kept
# over it while scrolling (VSCode's); g:vimzip_sticky = 0 turns it off
# (over the brackets known already: searchpair() asked the syntax of each { and } above again)
export def BraceHeads(top: number, known: dict<any>): list<number>
  var heads: list<number> = []
  var open = 0
  w:vimzip_heads_more = false
  var start = reltime()
  var l = top - 1
  # (not further up than that: a long JSON list has nothing around it to find, 25000 lines above)
  var last = max([0, top - 2000])
  while l > last && (l % 50 != 0 || reltimefloat(reltime(start)) < 0.02)
    var brackets = BracesOf(l, known)
    var i = len(brackets) - 1
    while i >= 0
      if brackets[i] == [1, '}'] && open == 0
        # (a definition ends here: nothing around what is below it. Between two functions the whole
        # file above was gone through, 20 ms at each scroll step and each letter typed)
        return heads
      elseif brackets[i][1] == '}'
        open += 1
      elseif brackets[i][1] == '{' && open > 0
        open -= 1
      elseif brackets[i][1] == '{'
        # the head: this line, or the one before when the { stands alone (K&R and Allman alike)
        var head = l > 1 && getline(l) =~ '^\s*{' ? prevnonblank(l - 1) : l
        if index(heads, head) < 0
          insert(heads, head)
        endif
        if indent(head) == 0 || len(heads) == 3
          return heads
        endif
      endif
      i -= 1
    endwhile
    l -= 1
  endwhile
  # (out of time: on from here in a moment, what was gone through is known)
  w:vimzip_heads_more = l > last
  return heads
enddef
# a line's { and } only: the ( and [ of the lines above, thousands of them, need no asking
def BracesOf(l: number, known: dict<any>): list<any>
  if has_key(known, l)
    return known[l]
  endif
  var key = '{' .. l
  if !has_key(known, key)
    var found = []
    var t = getline(l)
    if len(t) <= 1000
      var at = match(t, '[{}]')
      while at >= 0
        if !InText(l, at + 1)
          add(found, [at + 1, strpart(t, at, 1)])
        endif
        at = match(t, '[{}]', at + 1)
      endwhile
    endif
    known[key] = found
  endif
  return known[key]
enddef

# the first line of a buffer that changed since this was asked before (1: not known)
var changed_from: dict<number> = {}
var listeners: dict<number> = {}
def Changed(b: number, start: number, _: number, _: number, _: list<any>)
  changed_from[b] = min([get(changed_from, b, start), start])
enddef
export def ChangedFrom(b: number): number
  if !has_key(listeners, b)
    listeners[b] = listener_add(Changed, b)
    return 1
  endif
  listener_flush(b)
  return has_key(changed_from, b) ? remove(changed_from, b) : 1
enddef
# (a file read again: its lines came without a word to the listener, which may be gone too)
export def ChangedAll(b: number)
  if has_key(listeners, b)
    listener_remove(remove(listeners, b))
  endif
enddef
export def BracketsKeep(known: dict<any>, depths: dict<any>, from: number)
  filter(known, (k, _) => str2nr(k[0] == '{' ? k[1 :] : k) < from)
  filter(depths, (k, _) => str2nr(k) <= from)
enddef

# how many brackets are open where a line starts
# (without asking the syntax, only strings on one line and comments taken out: a bracket missed up
# there shifts the colors at worst)
export def DepthAt(top: number, above: number = 4000): number
  var depth = 0
  var open = 0
  var l = top - 1
  var last = max([0, top - above])
  while l > last && depth < 30
    var t = getline(l)
    if t =~ '["''`]\|//\|/\*' && len(t) <= 1000
      t = substitute(t, '"\%(\\.\|[^"\\]\)*"\|''\%(\\.\|[^''\\]\)*''\|`[^`]*`\|/\*.\{-}\*/\|//.*', ' ', 'g')
    endif
    var found: list<number> = []
    var before = depth
    var at = len(t) > 1000 ? -1 : match(t, '[()[\]{}]')
    while at >= 0
      add(found, stridx('([{', strpart(t, at, 1)) >= 0 ? 1 : -1)
      at = match(t, '[()[\]{}]', at + 1)
    endwhile
    for n in reverse(found)
      if n < 0
        open += 1
      elseif open > 0
        open -= 1
      else
        depth += 1
      endif
    endfor
    # (a line that is not indented opens a definition, or ends one: nothing around it to look for,
    # which would go over the whole file above)
    if depth > before && t =~ '^\S' || depth == 0 && open == 1 && t[0] == '}'
      return depth
    endif
    l -= 1
  endwhile
  return depth
enddef

# the overview ruler's rows of h for a file of n lines: each one's kind of change, and the line a
# click on it goes to (5000 changes, a JSON file formatted, took 0.1 s)
export def RulerMarks(hunks: list<any>, h: number, n: number): list<any>
  var marks = repeat([''], h)
  var target: dict<number> = {}
  for [_, old, first, new] in hunks
    var kind = old == 0 ? 'Add' : new == 0 ? 'Delete' : 'Change'
    var start = max([first, 1])
    for r in range((start - 1) * h / n, (start + max([new, 1]) - 2) * h / n)
      if r >= h
        break
      endif
      if marks[r] == '' || kind == 'Change'
        marks[r] = kind
      endif
      if !has_key(target, r)
        target[r] = start
      endif
    endfor
  endfor
  return [marks, target]
enddef
