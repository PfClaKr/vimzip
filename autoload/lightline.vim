" lightline's own file of this name, with the colors of the tab bar alone: those of its status bar, which
" vimzip does not use, were worked out too as vim started (3 ms) and with each theme
runtime pack/vimzip/start/lightline.vim/autoload/lightline.vim

if !get(get(get(g:, 'lightline', {}), 'enable', {}), 'statusline', 1)
  let s:Highlight = funcref('lightline#highlight')
  function! lightline#highlight(...) abort
    return s:Highlight('tabline')
  endfunction
  function! lightline#link(...) abort
    return ''
  endfunction
endif
