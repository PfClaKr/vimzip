" vimzip: a tag's methods, 24 of them, made once and given to each tag (tagbar looked each up by its
" name for every tag: a third of the time the outline of a file with 400 took to open)
execute 'runtime pack/vimzip/start/tagbar/autoload/tagbar/prototypes/normaltag.vim'
let s:New = funcref('tagbar#prototypes#normaltag#new')
let s:methods = filter(s:New(''), {_, v -> type(v) == v:t_func})
function! tagbar#prototypes#normaltag#new(name) abort
  return extend({'name': a:name, 'fields': {'line': 0, 'column': 0, 'end': 0}, 'prototype': '', 'data_type': '',
        \ 'path': '', 'fullpath': a:name, 'depth': 0, 'parent': {}, 'tline': -1, 'fileinfo': {}, 'typeinfo': {},
        \ '_childlist': [], '_childdict': {}}, s:methods)
endfunction
