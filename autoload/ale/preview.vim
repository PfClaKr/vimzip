" ALE's own file of this name, with several definitions found (gd on an overloaded function, on a class
" with a constructor) in the list the uses (gr) are in: it was a window named ALEPreviewWindow, of full
" paths and no word of what is there
runtime pack/vimzip/start/ale/autoload/ale/preview.vim

function! ale#preview#ShowSelection(items, ...) abort
  call VimzipUses(map(copy(a:items), {_, i -> {'filename': i.filename, 'lnum': i.line, 'col': i.column}}),
        \ has_key(get(a:items, 0, {}), 'match') ? 'symbol' : 'definition')
endfunction
