" ALE's own file of this name. After a rename in several files the cursor was at the start of its
" line; a file with a special character in its path (pages/[id].tsx, "my file.py") was not found,
" its changes going into a new file; and what was done is said, as the question stood there still.
runtime pack/vimzip/start/ale/autoload/ale/code_action.vim

let s:Apply = funcref('ale#code_action#ApplyChanges')
function! ale#code_action#ApplyChanges(filename, changes, options) abort
  if bufname('%') !=# '' && resolve(expand('%:p')) ==# resolve(a:filename)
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
  let view = winsaveview()
  call s:Apply(fnameescape(fnamemodify(a:filename, ':~:.')), a:changes, a:options)
  call winrestview(view)
endfunction

let s:Handle = funcref('ale#code_action#HandleCodeAction')
function! ale#code_action#HandleCodeAction(code_action, options) abort
  call s:Handle(a:code_action, a:options)
  if get(a:code_action, 'description', '') ==# 'rename'
    let n = 0
    for f in a:code_action.changes
      let n += len(f.textChanges)
    endfor
    let files = len(a:code_action.changes)
    redraw
    let said = printf('Renamed in %d place%s%s', n, n == 1 ? '' : 's', files > 1 ? ' in ' . files . ' files' : '')
    echo said
    call s:Left(get(g:, 'vimzip_renamed', ''), map(copy(a:code_action.changes), 'resolve(v:val.fileName)'), said)
  endif
endfunction

" the files that still have the old name, said after it: a server knows the files its settings give it,
" tests/ not with pyright's include = ["src"], nor a file that require()s this one in JavaScript, and
" the rename broke those without a word. (A name of the project's own by its look, not a "value")
function! s:Left(old, changed, said) abort
  if !executable('rg') || a:old !~# '^\w\+$' || a:old !~# '\w_\w\|\l\u' && len(a:old) < 8
    return
  endif
  let ext = fnamemodify(a:changed[0], ':e')
  let kinds = ext =~# '^[cm]\=[jt]sx\=$' ? '*.{js,jsx,ts,tsx,mjs,cjs,mts,cts,vue,svelte}' : ext =~# '^pyi\=$' ? '*.{py,pyi}' : '*.' . ext
  let dir = fnamemodify(a:changed[0], ':h')
  let git = finddir('.git', escape(dir, ' ,\;') . ';')
  let root = git ==# '' ? dir : fnamemodify(git, ':p:h:h')
  let lines = []
  call job_start(['rg', '-lwF', '-g', kinds, '--', a:old, root], {'in_io': 'null', 'err_io': 'null',
        \ 'out_cb': {_, l -> add(lines, resolve(l))}, 'close_cb': {_ -> s:LeftSay(a:old, filter(lines, 'index(a:changed, v:val) < 0'), a:said)}})
endfunction
function! s:LeftSay(old, files, said) abort
  if empty(a:files) || mode() !=# 'n'
    return
  endif
  let msg = a:said . '; ' . a:old . ' is still in ' . (len(a:files) == 1 ? fnamemodify(a:files[0], ':.') : len(a:files) . ' other files') . ' (Space fs)'
  redraw
  echohl WarningMsg
  echo strdisplaywidth(msg) < &columns - 12 ? msg : strcharpart(msg, 0, &columns - 14) . '…'
  echohl None
endfunction
