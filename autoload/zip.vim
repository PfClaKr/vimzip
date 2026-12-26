" vim's own file of this name, with the list, the reading and the saving of autoload/vimzip/archive.vim
execute 'source' fnameescape($VIMRUNTIME . '/autoload/zip.vim')

let s:Browse = funcref('zip#Browse')
function! zip#Browse(file) abort
  if a:file =~# '^\a\+://' || expand('%') =~# '^\a\+://'
    return s:Browse(a:file)
  endif
  call vimzip#archive#List('zip', a:file)
endfunction

let s:Read = funcref('zip#Read')
function! zip#Read(url, mode) abort
  return a:mode && a:url =~# '^zipfile:///' ? vimzip#archive#Read(a:url) : s:Read(a:url, a:mode)
endfunction

let s:Write = funcref('zip#Write')
function! zip#Write(url) abort
  return a:url =~# '^zipfile:///' ? vimzip#archive#Write(a:url) : s:Write(a:url)
endfunction
