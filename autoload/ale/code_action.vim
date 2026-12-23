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
    echo printf('Renamed in %d place%s%s', n, n == 1 ? '' : 's', files > 1 ? ' in ' . files . ' files' : '')
  endif
endfunction
