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

" (each line of a problem over several underlined to its end, not one cell further: that one was
" drawn after the message)
let s:Positions = funcref('ale#highlight#CreatePositions')
function! ale#highlight#CreatePositions(lnum, col, end_lnum, end_col) abort
  if a:lnum >= a:end_lnum
    return s:Positions(a:lnum, a:col, a:end_lnum, a:end_col)
  endif
  let pos = [[a:lnum, a:col, max([1, col([a:lnum, '$']) - a:col])]]
  for l in range(a:lnum + 1, a:end_lnum - 1)
    if col([l, '$']) > 1
      call add(pos, [l, 1, col([l, '$']) - 1])
    endif
  endfor
  call add(pos, [a:end_lnum, 1, a:end_col])
  " (matchaddpos() takes eight at a time)
  return map(range(0, len(pos) - 1, 8), 'pos[v:val : v:val + 7]')
endfunction
