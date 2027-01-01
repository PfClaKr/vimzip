" the menu of a right click (or Shift+F10) in the code, on a tab and in the file tree, and the list of
" every action by name (Space p, Ctrl+Shift+p). Both do an action by its shortcut's own mapping
" (autoload/vimzip/shortcuts.vim), and show the key next to it.

function! s:Highlights() abort
  highlight default link VimzipMenuKey Comment
  for [name, group] in [['key', 'VimzipMenuKey'], ['line', 'Comment']]
    if empty(prop_type_get('vimzip_menu_' . name))
      call prop_type_add('vimzip_menu_' . name, {'highlight': group})
    endif
  endfor
endfunction

" ─── the menu ────────────────────────────────────────────────────────────────────────────────────
" items: [text, key shown, what to do]; [] is a line between two groups
function! vimzip#menu#Open(items, row, col) abort
  if empty(a:items)
    return
  endif
  call s:Highlights()
  let s:items = a:items
  let s:at = 0
  let keyw = max(map(copy(a:items), {_, i -> strdisplaywidth(get(i, 1, ''))}))
  let width = max(map(copy(a:items), {_, i -> strdisplaywidth(get(i, 0, ''))})) + (keyw ? keyw + 3 : 0)
  let text = []
  for item in a:items
    if empty(item)
      let line = repeat('─', width)
      call add(text, {'text': line, 'props': [{'col': 1, 'length': strlen(line), 'type': 'vimzip_menu_line'}]})
      continue
    endif
    let line = item[0] . repeat(' ', width - strdisplaywidth(item[0]) - strdisplaywidth(item[1])) . item[1]
    call add(text, {'text': line, 'props': item[1] ==# '' ? [] : [{'col': strlen(line) - strlen(item[1]) + 1, 'length': strlen(item[1]), 'type': 'vimzip_menu_key'}]})
  endfor
  " (under the pointer, or over it where there is no room below)
  let high = len(text) + 2
  let row = a:row + high <= &lines ? a:row + 1 : a:row > high ? a:row - high : max([1, &lines - high])
  let s:id = popup_create(text, {'line': row, 'col': max([1, min([a:col, &columns - width - 3])]), 'border': [], 'padding': [0, 1, 0, 1],
        \ 'borderchars': ['─', '│', '─', '│', '╭', '╮', '╯', '╰'], 'highlight': 'Normal', 'zindex': 300, 'mapping': 0, 'cursorline': 1,
        \ 'maxheight': &lines - 3, 'wrap': 0, 'filter': function('s:Filter'), 'callback': function('s:Done')})
endfunction
function! s:Move(id, by) abort
  let n = len(s:items)
  let s:at = (s:at + a:by + n) % n
  while empty(s:items[s:at])
    let s:at = (s:at + (a:by < 0 ? n - 1 : 1)) % n
  endwhile
  call win_execute(a:id, 'call cursor(' . (s:at + 1) . ', 1)')
endfunction
function! s:Filter(id, key) abort
  if a:key ==# 'j' || a:key ==# "\<Down>" || a:key ==# "\<C-n>" || a:key ==# "\<Tab>" || a:key ==# "\<ScrollWheelDown>"
    call s:Move(a:id, 1)
  elseif a:key ==# 'k' || a:key ==# "\<Up>" || a:key ==# "\<C-p>" || a:key ==# "\<S-Tab>" || a:key ==# "\<ScrollWheelUp>"
    call s:Move(a:id, -1)
  elseif a:key ==# "\<CR>" || a:key ==# ' '
    call popup_close(a:id, s:at)
  elseif a:key ==# "\<LeftMouse>"
    let m = getmousepos()
    let row = m.winid == a:id ? m.line - 1 : -2
    " (a click beside it closes it, one on a line between two groups or the edge does nothing)
    if m.winid != a:id
      call popup_close(a:id, -1)
    elseif m.winrow > 1 && m.winrow < popup_getpos(a:id).height && !empty(get(s:items, row, []))
      call popup_close(a:id, row)
    endif
  elseif a:key ==# "\<RightMouse>"
    " (the menu of the place clicked now, in its stead)
    call popup_close(a:id, -1)
    call VimzipRightClick()
  elseif a:key ==# "\<Esc>" || a:key ==# 'q' || a:key ==# "\<C-c>"
    call popup_close(a:id, -1)
  endif
  return 1
endfunction
function! s:Done(id, at) abort
  if a:at >= 0
    let Do = s:items[a:at][2]
    call timer_start(0, {-> Do()})
  endif
endfunction

" ─── what is in it ───────────────────────────────────────────────────────────────────────────────
function! s:Key(id) abort
  let keys = vimzip#shortcuts#Of(a:id)
  return empty(keys) ? '' : vimzip#shortcuts#Show(keys[0])
endfunction
function! s:Item(name, id, visual) abort
  return [a:name, s:Key(a:id), {-> vimzip#shortcuts#Run(a:id, a:visual)}]
endfunction
function! s:Type(keys) abort
  return {-> feedkeys(a:keys, 'n')}
endfunction

function! vimzip#menu#Code(visual) abort
  let [v, file] = [a:visual, &buftype ==# '' && bufname('') !=# '']
  let word = !v && expand('<cword>') =~# '\k'
  let code = &filetype !~# '^\%(\|text\|markdown\|gitcommit\|csv\|log\|help\)$'
  let items = []
  if word && code && &buftype ==# ''
    let items += [s:Item('Go to the definition', 'definition', 0), s:Item('Peek the definition', 'peek', 0), s:Item('References', 'references', 0), []]
    let items += &modifiable ? [s:Item('Rename everywhere', 'rename', 0), s:Item('Quick fix', 'quick_fix', 0)] : []
  endif
  if code && file && &modifiable
    let items += [s:Item(v ? 'Format the selection' : 'Format', 'format', v), s:Item('Comment', 'comment', v), []]
  endif
  if v
    let items += &modifiable ? [['Cut', 'd', s:Type('gvygvd')]] : []
    let items += [['Copy', 'y', s:Type('gvy')]]
  endif
  if &modifiable && getreg('"') !=# ''
    let items += [['Paste', 'p', s:Type(v ? 'gvp' : getregtype('"') ==# 'V' || col('.') >= col('$') - 1 ? 'p' : 'P')]]
  endif
  if v
    let items += [s:Item('Find it in the project', 'find', 1)]
  endif
  if file && code
    let items += [[], s:Item('Breakpoint here', 'debug_break', 0)]
    let items += !empty(get(vimzip#test#Find('near', '', 1), 'names', [])) ? [s:Item('Run the test here', 'test', 0)] : []
  endif
  if file
    let items += [s:Item(v ? 'Send the selection to the AI' : 'Send this line to the AI', v ? 'ai' : 'ai_line', v)]
  endif
  return s:Tidy(items)
endfunction
" (no line at an end, nor two together)
function! s:Tidy(items) abort
  let out = []
  for i in a:items
    if !empty(i) || !empty(get(out, -1, []))
      call add(out, i)
    endif
  endfor
  return empty(get(out, -1, [0])) ? out[: -2] : out
endfunction

" the tree's own menu (m), by name instead of letter
function! vimzip#menu#Tree() abort
  let node = g:NERDTreeFileNode.GetSelected()
  if empty(node)
    return []
  endif
  let items = node.path.isDirectory ? [['Open / close', 'Enter', {-> feedkeys("\<CR>", 'm')}]]
        \ : [['Open', 'Enter', {-> feedkeys("\<CR>", 'm')}], ['Open beside', 'Ctrl+v', {-> feedkeys("\<C-v>", 'm')}], ['Open below', 'Ctrl+x', {-> feedkeys("\<C-x>", 'm')}]]
  let items += [[]]
  for i in g:NERDTreeMenuItem.AllEnabled()
    if !i.isSeparator() && !i.isSubmenu()
      let text = substitute(i.text, '^(.)\s*', '', '')
      let items += [[toupper(text[0]) . text[1 :], 'm ' . i.shortcut, function(i.execute, [], i)]]
    endif
  endfor
  return s:Tidy(items)
endfunction

" ─── every action by name ────────────────────────────────────────────────────────────────────────
" [name, what it is found by too, the command]: what has no key
let s:commands = [
      \ ['New file', 'untitled create', 'enew'],
      \ ['Save every file', 'write all', 'wall'],
      \ ['Close the other tabs', 'buffers', 'call VimzipCloseOthers()'],
      \ ['Show this file in the tree', 'reveal explorer', 'NERDTreeFind'],
      \ ['Quit vim', 'exit close', 'VimzipQuitAll'],
      \ ["Run the project's tests", 'test all', 'Test all'],
      \ ['Run the last test again', 'test', 'Test last'],
      \ ['Write your own snippets', 'edit', 'Snippets edit'],
      \ ['Status bar theme', 'colors look', 'Settings theme'],
      \ ['Code colors', 'colorscheme theme', 'Settings code colors'],
      \ ['Change the shortcuts', 'keys keybindings', 'Settings shortcuts'],
      \ ['Word wrap on / off', 'long lines', 'set wrap!'],
      \ ['Show tabs and spaces on / off', 'whitespace list', 'set list!'],
      \ ['Commit', 'git message', 'Git commit'],
      \ ['Undo the last rename', 'revert', 'UndoRename'],
      \ ['Undo the last replace in the project', 'revert', 'UndoReplace'],
      \ ['Read the include paths from CMake again', '', 'CMake'],
      \ ['Install a language server', 'lsp clangd pyright gopls rust-analyzer completion', 'Lsp'],
      \ ['Update vimzip', 'version upgrade', 'VimzipUpdate'],
      \ ['About this vimzip', 'version info', 'VimzipInfo'],
      \ ['Messages shown earlier', 'log', 'messages']]
let s:used = []  " the ones picked, the last first
function! vimzip#menu#Palette(visual) abort
  let rows = []
  for [group, actions] in vimzip#shortcuts#Groups()
    for a in actions
      call add(rows, [group . ': ' . a[1], join(map(copy(vimzip#shortcuts#Of(a[0])), 'vimzip#shortcuts#Show(v:val)'), '  '), get(a, 3, ''), a[0]])
    endfor
  endfor
  for [name, words, command] in s:commands
    call add(rows, [name, '', words, ':' . command])
  endfor
  let first = map(copy(s:used), {_, u -> indexof(rows, {_, r -> r[3] ==# u})})
  let rows = map(filter(copy(first), 'v:val >= 0'), 'rows[v:val]') + filter(copy(rows), {_, r -> index(s:used, r[3]) < 0})
  let width = max(map(copy(rows), 'strdisplaywidth(v:val[0])')) + 2
  " (the words a row is also found by stand far to the right, out of sight)
  let source = map(copy(rows), {i, r -> i . "\t" . r[0] . repeat(' ', width - strdisplaywidth(r[0])) . r[1] . repeat(' ', 200) . r[2]})
  call fzf#run(fzf#wrap({'source': source, 'sink*': function('s:Picked', [rows, a:visual]),
        \ 'options': ['--prompt', 'Do> ', '--delimiter', "\t", '--with-nth', '2..', '--no-multi', '--tiebreak', 'begin,index', '--no-hscroll', '--ellipsis', '',
        \   '--bind', 'enter:wait+accept', '--header', 'Enter does it   (its keys on the right)']}))
endfunction
function! s:Picked(rows, visual, lines) abort
  let line = get(a:lines, -1, '')
  if line !~# '^\d\+\t'
    return
  endif
  let what = a:rows[str2nr(line)][3]
  let s:used = [what] + filter(s:used, 'v:val !=# what')[: 8]
  call timer_start(0, {-> what[0] ==# ':' ? s:Command(what[1 :]) : vimzip#shortcuts#Run(what, a:visual)})
endfunction
function! s:Command(command) abort
  try
    execute a:command
  catch
    call VimzipSay(substitute(v:exception, '^Vim\%((\a\+)\)\=:', '', ''), 'WarningMsg')
  endtry
endfunction
