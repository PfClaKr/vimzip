" Space fc (replace in the project), taken back: u does it in the file it is typed in, as vim's u
" does, and the others stayed replaced without a word. That is said now, and :UndoReplace takes it
" back in all of them, also those not open.
let s:files = {}
" the ones before it: :UndoReplace again takes those back
let s:before = []

" files: full path -> 'raw': its lines are as on disk (not a buffer's), 'was': {index: line before},
" 'now': all its lines after it
function! vimzip#replaced#Keep(files, say, write) abort
  if empty(a:files)
    return
  endif
  " (up to five, fewer of them over a big project: each has all the lines of its files)
  if !empty(s:files)
    let s:before += [s:files]
    let s:before = s:before[max([0, len(s:before) - 4]) :]
  endif
  let lines = 0
  for i in range(len(s:before) - 1, 0, -1)
    for f in values(s:before[i])
      let lines += len(f.now)
    endfor
    if lines > 200000
      call remove(s:before, 0, i)
      break
    endif
  endfor
  let [s:files, s:Say, s:Write] = [a:files, a:say, a:write]
  for [path, f] in items(s:files)
    let f.buf = s:Loaded(path)
    let f.seq = f.buf > 0 ? undotree(f.buf).seq_cur : -1
    let f.below = 0
  endfor
  call s:Watch()
endfunction
function! s:Watch() abort
  augroup vimzip_replaced
    autocmd!
    if len(s:files) > 1
      autocmd TextChanged * call s:Changed()
    endif
  augroup END
endfunction

function! s:Loaded(path) abort
  return get(map(filter(getbufinfo({'bufloaded': 1}), 'v:val.name ==# a:path'), 'v:val.bufnr'), 0, -1)
endfunction

function! s:Changed() abort
  let mine = filter(values(s:files), 'v:val.buf == bufnr("")')
  if empty(mine)
    return
  endif
  let [f, below] = [mine[0], undotree().seq_cur < mine[0].seq]
  " (said once, not at each u after it)
  if below && !f.below
    let still = filter(values(s:files), {_, o -> o isnot f && !(o.buf > 0 && bufloaded(o.buf) && undotree(o.buf).seq_cur < o.seq)})
    if !empty(still)
      call s:Say(printf('Undone in this file only, %d more stay%s replaced (:UndoReplace: there too)', len(still), len(still) == 1 ? 's' : ''), 'WarningMsg')
    endif
  endif
  let f.below = below
endfunction

" where line i of a is in b, -1 when it was changed or taken out: lines put in above it move it
function! s:Mapped(a, b) abort
  let hunks = a:a ==# a:b ? [] : diff(a:a, a:b, {'output': 'indices'})
  function! s:At(i) abort closure
    let by = 0
    for h in hunks
      if h.from_idx > a:i
        break
      elseif a:i < h.from_idx + h.from_count
        return -1
      endif
      let by += h.to_count - h.from_count
    endfor
    return a:i + by
  endfunction
  return funcref('s:At')
endfunction

" a line as on disk -> as in the buffer
function! s:Text(b, line) abort
  let line = getbufvar(a:b, '&fileformat') ==# 'dos' ? substitute(a:line, '\r$', '', '') : a:line
  let enc = getbufvar(a:b, '&fileencoding')
  return enc ==# '' || enc ==# &encoding ? line : iconv(line, enc, &encoding)
endfunction

function! s:Save(b) abort
  if bufwinid(a:b) > 0
    call win_execute(bufwinid(a:b), 'call s:Write("update")')
    return
  endif
  let id = popup_create(a:b, {'hidden': 1})
  call win_execute(id, 'call s:Write("update")')
  call popup_close(id)
endfunction

" [lines put back, lines changed since]
function! s:Back(path, f) abort
  let b = s:Loaded(a:path)
  if b < 0 && !a:f.raw
    if !filereadable(a:path)
      throw 'gone'
    endif
    let b = bufadd(a:path)
    silent call bufload(b)
  endif
  let open = b > 0 && (!a:f.raw || getbufvar(b, '&modified') || bufwinid(b) > 0)
  let [now, was] = [a:f.now, a:f.was]
  if open && a:f.raw
    let now = map(copy(now), 's:Text(b, v:val)')
    let was = map(copy(was), 's:Text(b, v:val)')
  endif
  let lines = open ? getbufline(b, 1, '$') : readfile(a:path, 'b')
  let before = copy(now)
  for [i, l] in items(was)
    let before[i] = l
  endfor
  let [At, Undone, back, since] = [s:Mapped(now, lines), s:Mapped(before, lines), {}, 0]
  for [i, l] in items(was)
    let to = At(str2nr(i))
    if to >= 0 && get(lines, to, '') ==# now[i]
      let back[to] = l
    elseif Undone(str2nr(i)) < 0
      let since += 1
    endif
  endfor
  if empty(back)
    return [0, since]
  endif
  if open
    for [i, l] in items(back)
      call setbufline(b, i + 1, l)
    endfor
    call s:Save(b)
  else
    for [i, l] in items(back)
      let lines[i] = l
    endfor
    if writefile(lines, a:path, 'b') != 0
      throw 'not written'
    endif
    if b > 0
      execute 'silent checktime' b
    endif
  endif
  return [len(back), since]
endfunction

function! vimzip#replaced#Undo(say, write) abort
  let [s:Say, s:Write] = [a:say, a:write]
  if empty(s:files)
    call s:Say('No replace to undo', 'WarningMsg')
    return
  endif
  call s:Write('wall')
  let [files, left, failed] = [0, [], []]
  for [path, f] in items(s:files)
    try
      let [back, since] = s:Back(path, f)
    catch
      let [back, since] = [0, 0]
      call add(failed, fnamemodify(path, ':t'))
    endtry
    let files += back > 0
    if since
      call add(left, fnamemodify(path, ':t'))
    endif
  endfor
  let s:files = empty(s:before) ? {} : remove(s:before, -1)
  call s:Watch()
  let More = {l -> l[0] . (len(l) > 1 ? ' and ' . (len(l) - 1) . ' more' : '')}
  call s:Say((files ? printf('Undid the replace in %d file%s', files, files == 1 ? '' : 's') : 'Nothing left to undo')
        \ . (empty(failed) ? '' : '; could not write ' . More(failed))
        \ . (empty(left) ? '' : '; not all in ' . More(left) . ', changed since'), empty(left + failed) ? 'None' : 'WarningMsg')
endfunction
