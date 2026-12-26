" vim's own file of this name, with the list, the reading and the saving of autoload/vimzip/archive.vim
execute 'source' fnameescape($VIMRUNTIME . '/autoload/tar.vim')

let s:Browse = funcref('tar#Browse')
function! tar#Browse(file) abort
  if a:file =~# '^\a\+://' || expand('%') =~# '^\a\+://'
    " (over the network, by netrw)
    return s:Browse(a:file)
  endif
  call vimzip#archive#List('tar', a:file)
endfunction
