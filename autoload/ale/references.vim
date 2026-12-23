" ALE's own file of this name, with the uses found (gr) in a list as the problems and search results
" are, by their path in the project: it was a window named ALEPreviewWindow, of full paths
let g:ale_references_show_contents = 0  " (read here: ALE's failed for a line not on disk yet, E684)
runtime pack/vimzip/start/ale/autoload/ale/references.vim

let s:Display = funcref('ale#references#DisplayReferences')
function! ale#references#DisplayReferences(item_list, options) abort
  if get(a:options, 'use_fzf') == 1
    call s:Display(a:item_list, a:options)
  else
    call VimzipUses(map(copy(a:item_list), {_, i -> {'filename': i.filename, 'lnum': get(i, 'line', get(i, 'lnum', 1)), 'col': get(i, 'column', get(i, 'col', 1))}}))
  endif
endfunction
