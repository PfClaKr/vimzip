" ALE's own file of this name. After a rename in several files the cursor was at the start of its
" line; a file with a special character in its path (pages/[id].tsx, "my file.py") was not found,
" its changes going into a new file; those of b.ts, not open, went into lib.ts, which was (bufnr()
" takes the name as a pattern), over what stood there; and what was done is said, as the question
" stood there still.
runtime pack/vimzip/start/ale/autoload/ale/code_action.vim

let s:Apply = funcref('ale#code_action#ApplyChanges')
function! ale#code_action#ApplyChanges(filename, changes, options) abort
  let b = vimzip#file#Buf(a:filename)
  if b == bufnr('')
    let [l, c] = [line('.'), col('.')]
    let on = filter(copy(a:changes), {_, x -> x.start.line == l && x.end.line == l && x.start.offset <= c && c <= x.end.offset
          \ && x.newText !~# '\n'})
    call s:Apply('%', a:changes, a:options)
    " (on the renamed word, not after it: "again", gr, was about the ( there)
    if len(on) == 1 && line('.') == l
      call cursor(l, col('.') - len(on[0].newText))
    endif
    return
  endif
  " (another file: in this window for a moment, as ALE does it)
  let [view, orig, alt] = [winsaveview(), bufnr(''), bufnr('#')]
  if b < 0
    let b = bufadd(fnamemodify(a:filename, ':p'))
  endif
  call setbufvar(b, '&buflisted', 1)
  execute 'silent keepalt buffer' b
  try
    call s:Apply('%', a:changes, a:options)
  finally
    execute 'silent keepalt buffer' orig
    call winrestview(view)
  endtry
endfunction

" a quick fix that makes a file (Rust's module, Go's test): made first, then its text
let s:GetChanges = funcref('ale#code_action#GetChanges')
function! ale#code_action#GetChanges(edit) abort
  if type(a:edit) != v:t_dict || type(get(a:edit, 'documentChanges')) != v:t_list
    return s:GetChanges(a:edit)
  endif
  let made = []
  for c in filter(copy(a:edit.documentChanges), 'get(v:val, "kind", "") ==# "create"')
    let file = ale#util#ToResource(c.uri)
    if !filereadable(file) && !isdirectory(file)
      call mkdir(fnamemodify(file, ':h'), 'p')
      call writefile([], file)
      call add(made, fnamemodify(file, ':~:.'))
    endif
  endfor
  if !empty(made)
    call s:Say('Made ' . join(made, ', '), 'None')
    if exists('*ale#Queue')
      call ale#Queue(300, 'lint_file')
    endif
  endif
  return s:GetChanges(extend({'documentChanges': filter(copy(a:edit.documentChanges), '!has_key(v:val, "kind")')}, a:edit, 'keep'))
endfunction

let [s:moving, s:moved] = [[], []]
function! s:NameNow(file) abort
  for [old, new] in s:moved
    if stridx(a:file . '/', old . '/') == 0
      return new . a:file[strlen(old) :]
    endif
  endfor
  return a:file
endfunction
function! ale#code_action#Moving(moves) abort
  let s:moving = a:moves
endfunction
let s:Handle = funcref('ale#code_action#HandleCodeAction')
function! ale#code_action#HandleCodeAction(code_action, options) abort
  let rename = get(a:code_action, 'description', '') ==# 'rename'
  " (in a list, Space ff: no other file can be shown in its window, and nothing was renamed)
  if win_gettype() ==# 'popup'
    call timer_start(200, {-> ale#code_action#HandleCodeAction(a:code_action, a:options)})
    return
  endif
  if rename
    " (typed in while the server was still thinking: its lines and columns are of the text before,
    " and the new name went over other words)
    for f in a:code_action.changes
      let b = vimzip#file#Buf(f.fileName)
      if b > 0 && has_key(s:asked, b) && s:asked[b] != s:State(b)
        call s:Say('Not renamed: ' . fnamemodify(f.fileName, ':t') . ' changed before the answer came (Space cr again)', 'WarningMsg')
        return
      endif
    endfor
  endif
  let moves = rename ? s:moving : []
  let s:moving = []
  for [old, new] in moves
    if filereadable(new) || isdirectory(new)
      call s:Say('Not renamed: ' . fnamemodify(new, ':~:.') . ' is there already', 'WarningMsg')
      return
    endif
  endfor
  call s:Handle(a:code_action, a:options)
  if rename
    let s:moved = filter(copy(moves), 'VimzipMoveFile(v:val[0], v:val[1])')
    let n = 0
    for f in a:code_action.changes
      let n += len(f.textChanges)
    endfor
    let files = len(a:code_action.changes)
    let said = printf('Renamed in %d place%s%s', n, n == 1 ? '' : 's', files > 1 ? ' in ' . files . ' files' : '')
    if !empty(s:moved)
      let how = fnamemodify(s:moved[0][0], ':t') ==# fnamemodify(s:moved[0][1], ':t') ? ':~:.' : ':t'
      let said .= '; ' . fnamemodify(s:moved[0][0], how) . ' is ' . fnamemodify(s:moved[0][1], how) . ' now'
    endif
    call s:Say(said, 'None')
    let names = map(copy(a:code_action.changes), 's:NameNow(v:val.fileName)')
    call s:Remember(names)
    call s:Left(get(g:, 'vimzip_renamed', ''), map(copy(names), 'resolve(v:val)'), said)
  endif
endfunction

" the text as it is, by its place in the undo history: 'changedtick' counts a save as well
let s:asked = {}
function! s:State(buf) abort
  let t = undotree(a:buf)
  return [t.seq_cur, t.seq_last]
endfunction
" a rename was asked for: its answer can take a while (rust-analyzer reads the project first)
function! ale#code_action#Asked(new) abort
  let s:asked = {}
  for info in getbufinfo({'bufloaded': 1})
    if info.name !=# '' && getbufvar(info.bufnr, '&buftype') ==# ''
      let s:asked[info.bufnr] = s:State(info.bufnr)
    endif
  endfor
  call s:Say('Renaming ' . get(g:, 'vimzip_renamed', '') . ' to ' . a:new . ' …', 'None')
endfunction
function! ale#code_action#Say(msg) abort
  call s:Say(a:msg, 'WarningMsg')
endfunction

" (kept until the cursor moves: what is under the cursor, said a moment later, covered it at once;
" see autoload/ale/cursor.vim)
function! s:Say(msg, hl) abort
  let msg = strdisplaywidth(a:msg) < &columns - 12 ? a:msg : strcharpart(a:msg, 0, &columns - 14) . '…'
  redraw
  execute 'echohl' a:hl
  echo msg
  echohl None
  let g:vimzip_said = [bufnr('')] + getpos('.')[1 : 2] + [msg, reltime(), a:hl]
endfunction

" u takes the rename back in the file it is typed in, as vim's u does, and the others kept the new
" name without a word: said then, and :UndoRename takes it back in all
let s:renamed = {}
function! s:Remember(files) abort
  let s:renamed = {}
  if len(a:files) > 1 || !empty(s:moved)
    for f in a:files
      let b = vimzip#file#Buf(f)
      if b > 0 && bufloaded(b)
        let s:renamed[b] = undotree(b).seq_cur
        call setbufvar(b, 'vimzip_undone', 0)
      endif
    endfor
  endif
  augroup vimzip_renamed
    autocmd!
    if len(s:renamed) > 1 || !empty(s:moved)
      autocmd TextChanged * call s:Undone()
    endif
  augroup END
endfunction
function! s:Still() abort
  return filter(map(keys(s:renamed), 'str2nr(v:val)'), {_, b -> bufloaded(b) && undotree(b).seq_cur == s:renamed[b]})
endfunction
function! s:Undone() abort
  let b = bufnr('')
  if !has_key(s:renamed, b)
    return
  endif
  " (said once, not at each u after it)
  let [was, b:vimzip_undone] = [get(b:, 'vimzip_undone'), undotree().seq_cur < s:renamed[b]]
  if was || !b:vimzip_undone
    return
  endif
  let still = s:Still()
  " (a file renamed with it: not by halves)
  if !empty(s:moved)
    UndoRename
    return
  endif
  if !empty(still)
    call s:Say('Undone in this file only, not in ' . fnamemodify(bufname(still[0]), ':t')
          \ . (len(still) > 1 ? ' and ' . (len(still) - 1) . ' more' : '') . ' (:UndoRename: there too)', 'WarningMsg')
  endif
endfunction
function! ale#code_action#UndoRename(write) abort
  let still = s:Still()
  " (typed in since: its u is not the rename's)
  let since = filter(map(keys(s:renamed), 'str2nr(v:val)'), {_, b -> bufloaded(b) && undotree(b).seq_cur > s:renamed[b]})
  if empty(still) && empty(s:moved)
    call s:Say('No rename to undo', 'WarningMsg')
    return
  endif
  let s:Write = a:write
  for b in still
    " (each in its window, or in one not shown: also from the tree or a terminal)
    let w = bufwinid(b)
    let id = w > 0 ? w : popup_create(b, {'hidden': 1})
    call win_execute(id, ['silent undo', 'call s:Write("update")'])  " (not formatted, as the autosave)
    if w <= 0
      call popup_close(id)
    endif
  endfor
  let [moved, s:moved] = [s:moved, []]
  for [old, new] in moved
    call VimzipMoveFile(new, old)
  endfor
  let n = len(still) + (empty(still) && !empty(moved))
  call s:Say(printf('Undid the rename in %d file%s', n, n == 1 ? '' : 's')
        \ . (empty(since) ? '' : '; not in ' . fnamemodify(bufname(since[0]), ':t') . ', changed since'), empty(since) ? 'None' : 'WarningMsg')
endfunction

" the files that still have the old name, said after it: a server knows the files its settings give it,
" tests/ not with pyright's include = ["src"], nor a file that require()s this one in JavaScript, and
" the rename broke those without a word. (A name of the project's own by its look, not a "value")
function! s:Left(old, changed, said) abort
  if a:old =~# '^\w\+$' && a:old !~# '\w_\w\|\l\u' && len(a:old) < 8
    " (a short one: only where it is defined, as the tags know: clangd without a compile_commands.json
    " renamed alpha() in main.c and lib.h, and lib.c kept it)
    let files = map(taglist('^\C' . a:old . '$', a:changed[0]), 'resolve(fnamemodify(v:val.filename, ":p"))')
    let Kin = {f -> index(['c', 'cc', 'cpp', 'cxx', 'h', 'hh', 'hpp', 'hxx'], fnamemodify(f, ':e')) >= 0 ? 'c' : fnamemodify(f, ':e')}
    let files = filter(uniq(sort(files)), 'index(a:changed, v:val) < 0 && Kin(v:val) ==# Kin(a:changed[0])')
    " (not a list of every main or run)
    call s:LeftSay(a:old, len(files) == 1 ? files : [], a:said)
    return
  elseif !executable('rg') || a:old !~# '^\w\+$'
    return
  endif
  let ext = fnamemodify(a:changed[0], ':e')
  let kinds = ext =~# '^[cm]\=[jt]sx\=$' ? '*.{js,jsx,ts,tsx,mjs,cjs,mts,cts,vue,svelte}' : ext =~# '^pyi\=$' ? '*.{py,pyi}' : '*.' . ext
  let dir = fnamemodify(a:changed[0], ':h')
  let git = finddir('.git', vimzip#file#Up(dir))
  let root = git ==# '' ? dir : fnamemodify(git, ':p:h:h')
  let lines = []
  call job_start(['rg', '--no-config', '-lwF', '-g', kinds, '--', a:old, root], {'in_io': 'null', 'err_io': 'null',
        \ 'out_cb': {_, l -> add(lines, resolve(l))}, 'close_cb': {_ -> s:LeftSay(a:old, filter(lines, 'index(a:changed, v:val) < 0'), a:said)}})
endfunction
function! s:LeftSay(old, files, said) abort
  if empty(a:files) || mode() !=# 'n'
    return
  endif
  let msg = a:said . '; ' . a:old . ' is still in ' . (len(a:files) == 1 ? fnamemodify(a:files[0], ':.') : len(a:files) . ' other files') . ' (Space fs)'
  call s:Say(msg, 'WarningMsg')
endfunction
