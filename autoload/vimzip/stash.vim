" :Stash (Space gz): the changes put away with git stash, newest first, with what the picked one
" holds below it. Enter puts it back, p puts it back and takes it off the list, d deletes it (u
" brings it back), s puts the changes there are now away.

function! vimzip#stash#show() abort
  highlight default link VimzipStashRow VimzipPeekLine
  highlight default link VimzipStashAdd VimzipRulerAdd
  highlight default link VimzipStashDel VimzipRulerDelete
  highlight default link VimzipStashHunk Identifier
  highlight default link VimzipStashFile Title
  highlight default link VimzipStashFaint VimzipBlame
  highlight default link VimzipStashSaid WarningMsg
  highlight default VimzipStashCaret cterm=reverse gui=reverse
  for name in ['Row', 'Add', 'Del', 'Hunk', 'File', 'Faint', 'Said', 'Caret']
    if empty(prop_type_get('vimzip_stash_' . name))
      call prop_type_add('vimzip_stash_' . name, {'highlight': 'VimzipStash' . name, 'priority': name ==# 'Row' ? 5 : 10, 'combine': 1})
    endif
  endfor
  if get(s:, 'id', 0)
    call popup_close(s:id)
  endif
  let top = FugitiveWorkTree()
  let top = top ==# '' ? getcwd() : top
  if top !=# get(s:, 'top', '')
    let s:gone = []  " (the deleted ones u brings back: [commit, message])
  endif
  let [s:top, s:at, s:first, s:scroll, s:mode, s:typed, s:said, s:shown] = [top, 0, 0, 0, '', '', '', {}]
  call s:Load()
  let s:id = popup_create('', {'border': [], 'borderchars': ['─', '│', '─', '│', '╭', '╮', '╯', '╰'],
        \ 'padding': [0, 1, 0, 1], 'filter': {id, key -> s:Filter(id, get(s:pad, key, key))}, 'mapping': 0, 'wrap': 0, 'zindex': 300,
        \ 'highlight': 'Normal', 'callback': {-> execute('let s:id = 0')}})
  call s:Render()
  augroup vimzip_stash
    autocmd!
    autocmd VimResized * if s:id | call s:Render() | endif
  augroup END
endfunction

" ─── git ─────────────────────────────────────────────────────────────────────────────────────────
" (in English: its messages are read below)
function! s:Cmd(args) abort
  return 'LC_ALL=C git -c core.quotepath=false -C ' . shellescape(s:top) . ' ' . a:args
endfunction
function! s:List() abort
  let lines = systemlist(s:Cmd('stash list --format=%H%x09%ct%x09%gs'))
  return v:shell_error ? [] : filter(map(lines, 'split(v:val, "\t", 1)'), 'len(v:val) >= 3')
endfunction
function! s:Load() abort
  let s:items = []
  for [sha, time; rest] in s:List()
    let what = join(rest, ' ')
    let m = matchlist(what, '^\%(WIP on\|On\) \([^:]*\): \(.*\)$')
    let text = empty(m) ? what : what =~# '^WIP' ? 'changes after "' . substitute(m[2], '^\x\+ ', '', '') . '"' : m[2]
    call add(s:items, {'sha': sha, 'time': str2nr(time), 'what': what, 'text': text, 'branch': get(m, 1, '')})
  endfor
  let s:at = max([0, min([s:at, len(s:items) - 1])])
  call s:Preview()
endfunction
function! s:Item() abort
  return get(s:items, s:at, {})
endfunction
" what the picked one holds: read in the background, the first 3000 lines
function! s:Preview() abort
  let [s:scroll, item] = [0, s:Item()]
  if empty(item) || has_key(s:shown, item.sha)
    return
  endif
  let [sha, out] = [item.sha, []]
  let diff = ' --no-color --no-ext-diff --stat -p '
  " (the new files are in a third parent, there only when it holds any)
  let cmd = '{ ' . s:Cmd('diff' . diff . sha . '^1 ' . sha) . '; ' . s:Cmd('rev-parse -q --verify ' . sha . '^3') . ' >/dev/null && '
        \ . s:Cmd('diff-tree --root --no-commit-id' . diff . sha . '^3') . '; } | head -n 3000'
  call job_start(['sh', '-c', cmd], {'err_io': 'null', 'out_cb': {_, l -> add(out, l)},
        \ 'close_cb': {_ -> s:Previewed(sha, out)}})
endfunction
function! s:Previewed(sha, out) abort
  let s:shown[a:sha] = map(a:out, 'substitute(v:val, "\t", "    ", "g")')
  if s:id && get(s:Item(), 'sha', '') ==# a:sha
    call s:Render()
  endif
endfunction

" the files read again after it: [whether git did it, what it said]
function! s:Change(before, args) abort
  let out = system(s:Cmd(a:args))
  let ok = !v:shell_error
  call VimzipGitAfter(a:before)
  return [ok, out]
endfunction
function! s:Why(out) abort
  let lines = map(split(a:out, "\n"), 'trim(v:val)')
  let i = match(lines, 'would be overwritten by merge')
  if i >= 0
    return get(lines, i + 1, 'a file') . ' has changes of its own: commit them or put them away (s) first'
  elseif match(lines, 'already exists, no checkout') >= 0
    return matchstr(lines[match(lines, 'already exists, no checkout')], '^.*\ze already exists') . ' is there already'
  endif
  return substitute(get(filter(copy(lines), 'v:val =~# "^\\%(error\\|fatal\\):"'), 0, get(lines, 0, 'git failed')), '^\a\+: ', '', '')
endfunction
" (by its commit: one made in a terminal meanwhile moved the numbers)
function! s:Drop(sha) abort
  let i = index(map(s:List(), 'v:val[0]'), a:sha)
  if i < 0
    return 'It is not in the list any more'
  endif
  let out = system(s:Cmd('stash drop -q ' . shellescape('stash@{' . i . '}')))
  return v:shell_error ? s:Why(out) : ''
endfunction
" the first file that keeps a stash from going back, or '' (asked first: git put the new files back
" and only then stopped at a changed one)
function! s:InTheWay(sha) abort
  let dirty = split(system(s:Cmd('diff --name-only')), "\n")
  for f in split(system(s:Cmd('diff --name-only ' . a:sha . '^1 ' . a:sha)), "\n")
    if index(dirty, f) >= 0
      return f . ' has changes of its own: commit them or put them away (s) first'
    endif
  endfor
  call system(s:Cmd('rev-parse -q --verify ' . a:sha . '^3'))
  for f in v:shell_error ? [] : split(system(s:Cmd('ls-tree -r --name-only ' . a:sha . '^3')), "\n")
    if getftype(s:top . '/' . f) !=# ''
      return f . ' is there already'
    endif
  endfor
  return ''
endfunction
function! s:Apply(item, drop) abort
  let before = VimzipGitBefore()
  let way = s:InTheWay(a:item.sha)
  if way !=# ''
    let s:said = 'Not put back: ' . way
    return
  endif
  " (what was staged staged again, unless that part does not fit any more)
  let [ok, out] = s:Change(before, 'stash apply --index ' . a:item.sha)
  if !ok && out =~# 'without --index'
    let [ok, out] = s:Change(before, 'stash apply ' . a:item.sha)
  endif
  if !ok && out !~# 'CONFLICT'
    let s:said = 'Not put back: ' . s:Why(out)
    return
  endif
  let why = ok && a:drop ? s:Drop(a:item.sha) : ''
  call popup_close(s:id)
  if !ok
    " (the file that has them shown: ]x said there was none in another)
    let files = map(split(system(s:Cmd('diff --name-only --diff-filter=U')), "\n"), 's:top . "/" . v:val')
    if !empty(files) && index(map(copy(files), 'resolve(v:val)'), resolve(expand('%:p'))) < 0
      try
        call VimzipEditWin()
        execute 'edit' fnameescape(files[0])
      catch
      endtry
    endif
    call VimzipSay('Put back with conflicts in ' . (len(files) == 1 ? fnamemodify(files[0], ':t') : len(files) . ' files') . ' (]x goes to the next one); the stash is kept', 'WarningMsg')
  elseif why !=# ''
    call VimzipSay('Put back, but still in the list: ' . why, 'WarningMsg')
  else
    call VimzipSay('Put back: ' . a:item.text . (a:drop ? '' : ' (still in the list)'))
  endif
endfunction
function! s:Delete(item) abort
  let s:said = s:Drop(a:item.sha)
  if s:said ==# ''
    call add(s:gone, [a:item.sha, a:item.what])
    let s:said = 'Deleted: ' . a:item.text . ' (u brings it back)'
  endif
  call s:Load()
endfunction
function! s:Undelete() abort
  if empty(s:gone)
    let s:said = 'Nothing deleted here to bring back'
    return
  endif
  let [sha, what] = s:gone[-1]
  let out = system(s:Cmd('stash store -m ' . shellescape(what) . ' ' . sha))
  if v:shell_error
    let s:said = 'Not brought back: ' . s:Why(out)
    return
  endif
  call remove(s:gone, -1)
  let [s:at, s:said] = [0, 'Brought back, at the top']
  call s:Load()
endfunction
function! s:Push(message, ...) abort
  let new = a:0 || get(g:, 'vimzip_stash_untracked', 0)
  let had = len(s:List())
  let [ok, out] = s:Change(VimzipGitBefore(), 'stash push' . (new ? ' -u' : '') . (a:message ==# '' ? '' : ' -m ' . shellescape(a:message)))
  if !ok
    let s:said = 'Not put away: ' . s:Why(out)
  elseif len(s:List()) == had
    if !new && system(s:Cmd('status --porcelain')) =~# '^??'
      let s:mode = 'new'
    else
      let s:said = 'No changes to put away'
    endif
  else
    let [s:at, s:said] = [0, 'Put away']
  endif
  call s:Load()
endfunction

" ─── the window ──────────────────────────────────────────────────────────────────────────────────
function! s:Cut(text, w) abort
  if strdisplaywidth(a:text) <= a:w
    return a:text
  endif
  let text = strcharpart(a:text, 0, a:w)
  while strdisplaywidth(text) > a:w - 1
    let text = strcharpart(text, 0, strchars(text) - 1)
  endwhile
  return text . '…'
endfunction
function! s:Pad(text, w) abort
  let text = s:Cut(a:text, a:w)
  return text . repeat(' ', a:w - strdisplaywidth(text))
endfunction
function! s:Line(text, kind) abort
  return a:kind ==# '' ? {'text': a:text} : {'text': a:text, 'props': [{'col': 1, 'length': strlen(a:text), 'type': 'vimzip_stash_' . a:kind}]}
endfunction
" the kind of each line of a diff (a deleted line "-- x" reads "--- x": only a file's head has one)
function! s:Kinds(lines) abort
  let [kinds, head] = [[], 1]
  for l in a:lines
    let head = l =~# '^diff ' ? 1 : l =~# '^@@ ' ? 0 : head
    call add(kinds, l =~# '^diff ' ? 'File' : l =~# '^@@ ' ? 'Hunk' : head ? 'Faint' : l[0] ==# '+' ? 'Add' : l[0] ==# '-' ? 'Del' : '')
  endfor
  return kinds
endfunction

function! s:Render() abort
  let width = max([10, min([110, &columns - 6])])
  let room = max([4, min([40, &lines - 6])])
  let s:rows = max([1, min([len(s:items), max([1, room / 3])])])
  let s:height = max([1, room - s:rows - 2])
  let s:first = max([0, min([s:first, s:at, len(s:items) - s:rows]), s:at - s:rows + 1])
  let text = []
  let side = width < 50 ? 0 : min([40, width / 3])
  for i in range(s:first, min([len(s:items), s:first + s:rows]) - 1)
    let item = s:items[i]
    let about = side ? '  ' . s:Cut((item.branch ==# '' ? '' : item.branch . ', ') . VimzipAgo(item.time), side) : ''
    let name = s:Pad(item.text, width - strdisplaywidth(about))
    let row = s:Line(name . about, i == s:at ? 'Row' : '')
    let row.props = get(row, 'props', []) + [{'col': strlen(name) + 1, 'length': strlen(about), 'type': 'vimzip_stash_Faint'}]
    call add(text, row)
  endfor
  if empty(s:items)
    call add(text, s:Line(s:Cut('No stashes: s puts the changes there are now away', width), ''))
  endif
  call add(text, s:Line(repeat('─', width), 'Faint'))
  let item = s:Item()
  let lines = empty(item) ? [] : get(s:shown, item.sha, ['Reading...'])
  let s:scroll = max([0, min([s:scroll, len(lines) - s:height])])
  let kinds = s:Kinds(lines)
  for i in range(s:scroll, s:scroll + s:height - 1)
    call add(text, i < len(lines) ? s:Line(s:Cut(lines[i], width), kinds[i]) : {'text': ''})
  endfor
  let last = s:mode ==# 'delete' ? 'Delete "' . s:Cut(item.text, max([1, width - 24])) . '"?  y yes   n no'
        \ : s:mode ==# 'new' ? 'Only files new to git here. Put them away too?  y yes   n no' : s:mode ==# 'message' ? 'Message (may be empty): ' : s:said
  let line = s:Line(s:Cut(last, width), last ==# '' ? '' : 'Said')
  if s:mode ==# 'message'
    let [shown, at, len] = vimzip#field#Show(s:typed, s:caret, max([1, width - strlen(last)]))
    let line = {'text': last . shown, 'props': [{'col': 1, 'length': strlen(last), 'type': 'vimzip_stash_Said'}]
          \ + (s:caret < strchars(s:typed) ? [{'col': strlen(last) + at + 1, 'length': len, 'type': 'vimzip_stash_Caret'}] : [])}
  endif
  call add(text, line)
  call popup_settext(s:id, text)
  call popup_setoptions(s:id, {'title': s:Cut(vimzip#field#Title(s:Title(), width), width), 'minwidth': width, 'maxwidth': width,
        \ 'minheight': len(text), 'maxheight': len(text)})
endfunction
function! s:Title() abort
  return s:mode ==# 'message' ? ' Put the changes away   Enter do it   Esc cancel '
        \ : empty(s:items) ? ' Stashes   s put away' . (empty(s:gone) ? '' : '   u undelete') . '   q close '
        \ : ' Stashes   Enter put back   p and remove   d delete   s put away   Ctrl+d/u scroll   q close '
endfunction

" ─── keys ────────────────────────────────────────────────────────────────────────────────────────
function! s:Move(to) abort
  let to = max([0, min([len(s:items) - 1, a:to])])
  if to != s:at
    let s:at = to
    call s:Preview()
  endif
endfunction
function! s:Typing(key) abort
  if a:key ==# "\<CR>"
    let s:mode = ''
    call s:Push(trim(s:typed))
  elseif a:key ==# "\<Esc>" || a:key ==# "\<C-c>"
    let s:mode = ''
  else
    let [s:typed, s:caret, _] = vimzip#field#Key(s:typed, s:caret, a:key)
  endif
endfunction
" (tmux and PuTTY send the number pad's Home and End for the plain ones)
let s:pad = {"\<kHome>": "\<Home>", "\<kEnd>": "\<End>", "\<kPageUp>": "\<PageUp>", "\<kPageDown>": "\<PageDown>", "\<kEnter>": "\<CR>"}
function! s:Filter(id, key) abort
  " (vim's own events: the cursor resting, the mouse moving)
  if index(["\<CursorHold>", "\<MouseMove>", "\<Ignore>", "\<FocusGained>", "\<FocusLost>"], a:key) >= 0
    return 0
  endif
  let item = s:Item()
  if s:mode ==# 'message'
    call s:Typing(a:key)
    call s:Render()
    return 1
  elseif s:mode ==# 'delete'
    let s:mode = ''
    if a:key ==? 'y'
      call s:Delete(item)
    endif
    call s:Render()
    return 1
  endif
  if s:mode ==# 'new'
    let s:mode = ''
    if a:key ==? 'y'
      call s:Push(trim(s:typed), 1)
    endif
    call s:Render()
    return 1
  endif
  let scrolls = {"\<C-d>": s:height / 2, "\<C-u>": -s:height / 2, "\<C-f>": s:height, "\<PageDown>": s:height,
        \ "\<C-b>": -s:height, "\<PageUp>": -s:height, "\<ScrollWheelDown>": 3, "\<ScrollWheelUp>": -3}
  let moves = {'j': s:at + 1, "\<Down>": s:at + 1, "\<C-n>": s:at + 1, 'k': s:at - 1, "\<Up>": s:at - 1, "\<C-p>": s:at - 1,
        \ 'g': 0, "\<Home>": 0, 'G': len(s:items), "\<End>": len(s:items)}
  let s:said = ''
  if index(['q', 'x', "\<Esc>", "\<C-c>"], a:key) >= 0
    call popup_close(a:id)
  elseif a:key ==# ':'
    call popup_close(a:id)
    return 0
  elseif has_key(scrolls, a:key)
    let s:scroll += scrolls[a:key]
  elseif has_key(moves, a:key)
    call s:Move(moves[a:key])
  elseif a:key ==# "\<LeftMouse>"
    let m = getmousepos()
    if m.winid != a:id
      call popup_close(a:id)
    elseif m.winrow >= 2 && m.winrow <= s:rows + 1
      call s:Move(s:first + m.winrow - 2)
    endif
  elseif a:key ==# 's'
    " (asked for a message, and then told that there is nothing)
    if system(s:Cmd('status --porcelain')) ==# '' && !v:shell_error && empty(getbufinfo({'bufmodified': 1}))
      let s:said = 'No changes to put away'
    else
      let [s:mode, s:typed, s:caret] = ['message', '', 0]
    endif
  elseif a:key ==# 'u'
    call s:Undelete()
  elseif empty(item)
    return 1
  elseif a:key ==# "\<CR>" || a:key ==# 'p'
    call s:Apply(item, a:key ==# 'p')
  elseif a:key ==# 'd'
    if get(g:, 'vimzip_stash_confirm', 1)
      let s:mode = 'delete'
    else
      call s:Delete(item)
    endif
  endif
  if s:id
    call s:Render()
  endif
  return 1
endfunction
