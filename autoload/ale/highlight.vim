" ALE's own file of this name: with many problems those near the view are marked (see s:AleMany in
" vimrc), without all of them marked first, and then unmarked
runtime pack/vimzip/start/ale/autoload/ale/highlight.vim

let s:Update = funcref('ale#highlight#UpdateHighlights')
function! ale#highlight#UpdateHighlights() abort
  let items = get(b:, 'ale_highlight_items', [])
  if len(items) > 300 && items isnot get(b:, 'vimzip_ale_cut', 0) && get(b:, 'ale_enabled', 1) && g:ale_enabled
    call VimzipAleMany()
  else
    call s:Update()
  endif
endfunction
