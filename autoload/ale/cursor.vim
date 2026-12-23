" ALE's own file of this name. The message of a problem that was fixed, or left behind, could stay
" on the last line: ALE clears it with a bare :echo, which clears only from where vim last wrote.
runtime pack/vimzip/start/ale/autoload/ale/cursor.vim

let s:Echo = funcref('ale#cursor#EchoCursorWarning')
let s:shown = ''
function! s:Line() abort
  return join(map(range(1, 60), 'screenstring(&lines - &cmdheight + 1, v:val)'), '')
endfunction
function! ale#cursor#EchoCursorWarning(...) abort
  let info = get(get(g:, 'ale_buffer_info', {}), bufnr(''), {})
  " (what was said since, "Formatted (ruff)", stays)
  let ours = get(info, 'echoed') && s:Line() ==# s:shown
  call s:Echo()
  if get(info, 'echoed')
    let s:shown = s:Line()
  elseif ours
    echo ''
  endif
endfunction
