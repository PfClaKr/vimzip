" gitgutter's own file of this name, with a change shown and undone as text in the buffer's encoding
" (gitgutter#diff#hunk_diff() in diff.vim), and undone at the end of a file without a last line end
runtime pack/vimzip/start/vim-gitgutter/autoload/gitgutter/hunk.vim

let s:Undo = funcref('gitgutter#hunk#undo')
let s:Preview = funcref('gitgutter#hunk#preview')
function! gitgutter#hunk#undo() abort
  let g:vimzip_hunk_text = 2
  unlet! g:vimzip_hunk_eol
  " (gitgutter's :d takes the whole of a closed fold its lines are in: the rest of the function was gone too)
  let [win, folds] = [win_getid(), &l:foldenable]
  setlocal nofoldenable
  try
    call s:Undo()
  finally
    call setwinvar(win, '&foldenable', folds)
    unlet g:vimzip_hunk_text
  endtry
  if exists('g:vimzip_hunk_eol')
    if &l:endofline != g:vimzip_hunk_eol
      let &l:endofline = g:vimzip_hunk_eol
      call gitgutter#process_buffer(bufnr(''), 1)
    endif
    unlet g:vimzip_hunk_eol
  endif
endfunction
function! gitgutter#hunk#preview() abort
  let g:vimzip_hunk_text = 1
  try
    call s:Preview()
  finally
    unlet g:vimzip_hunk_text
  endtry
endfunction
