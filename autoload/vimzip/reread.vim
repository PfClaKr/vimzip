vim9script
# a file read again as another program changed it (an agent, a git pull, a formatter): the cursors, the
# scrolling, the marks and the breakpoints stay on their text, as in VSCode. Vim keeps their line numbers:
# with two imports put in on top each was two lines off.

var before: dict<dict<any>> = {}

# called before vim reads the file
export def Before(b: number)
  var n = getbufinfo(b)[0].linecount
  if n > 50000
    return
  endif
  var views: list<any> = []
  for w in win_findbuf(b)
    var view: dict<any> = {}
    g:VimzipView = {}
    win_execute(w, 'g:VimzipView = winsaveview()')
    views->add([w, g:VimzipView])
  endfor
  unlet! g:VimzipView
  before[b] = {lines: getbufline(b, 1, '$'), views: views}
enddef

export def After(b: number)
  if !before->has_key(b)
    return
  endif
  var was = before->remove(b)
  if !bufloaded(b)
    return
  endif
  var now = getbufline(b, 1, '$')
  if was.lines == now
    return
  endif
  var hunks = diff(was.lines, now, {output: 'indices'})
  # where line l went: in a changed part, to the line as far into it
  def To(l: number): number
    var by = 0
    for h in hunks
      if l <= h.from_idx
        break
      elseif l <= h.from_idx + h.from_count
        return max([1, h.to_idx + min([l - h.from_idx, max([h.to_count, 1])])])
      endif
      by = h.to_idx + h.to_count - h.from_idx - h.from_count
    endfor
    return min([max([l + by, 1]), len(now)])
  enddef
  for [w, view] in was.views
    var to = To(view.lnum)
    if to != view.lnum && winbufnr(w) == b
      var by = to - view.lnum
      win_execute(w, 'winrestview(' .. string(extend(view, {lnum: to, topline: max([1, view.topline + by])})) .. ')')
    elseif winbufnr(w) == b
      # (vim puts it in the first column)
      win_execute(w, 'winrestview(' .. string({lnum: view.lnum, col: view.col, curswant: view.curswant, topline: view.topline}) .. ')')
    endif
  endfor
  for m in getmarklist(b) + getmarklist()->filter((_, m) => m.pos[0] == b)
    if m.mark =~ "^'[a-zA-Z]$"
      setpos(m.mark, [b, To(m.pos[1]), m.pos[2], 0])
    endif
  endfor
  # (all taken off first: placed again with its number, a sign stays at the old line too)
  var breaks = sign_getplaced(b, {group: 'vimzip_break'})[0].signs
  if !empty(breaks)
    var taken: dict<bool> = {}
    sign_unplace('vimzip_break', {buffer: b})
    for s in breaks
      var to = To(s.lnum)
      if !taken->has_key(to)
        sign_place(s.id, 'vimzip_break', s.name, b, {lnum: to, priority: s.priority})
        taken[to] = true
      endif
    endfor
  endif
enddef
defcompile
