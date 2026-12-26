" ALE's own file of this name. The message of a problem that was fixed, or left behind, could stay
" on the last line: ALE clears it with a bare :echo, which clears only from where vim last wrote.
runtime pack/vimzip/start/ale/autoload/ale/cursor.vim

let s:Echo = funcref('ale#cursor#EchoCursorWarning')
let s:shown = ''
function! s:Line() abort
  return join(map(range(1, 60), 'screenstring(&lines - &cmdheight + 1, v:val)'), '')
endfunction
" and what vim or a command said: "E486: Pattern not found", "fatal: ..." of a :GMove, the answer of a
" :pwd were gone within half a second (what is there since before the cursor last moved may go)
let s:before = ''
augroup vimzip_told
  autocmd!
  autocmd CursorMoved,InsertLeave,BufEnter * let s:before = s:Line()
augroup END
function! s:Told() abort
  let line = s:Line()
  return line !~# '^\s*$\|^[:/?]' && line !=# s:shown && line !=# s:before
endfunction
" what vimzip said stays until the cursor moves: "Not switched: ..." after Space go, "Formatted" after
" Space cf, were gone before they could be read, on a line with a problem or a name with a type
function! s:Said() abort
  if s:Told()
    return 1
  endif
  let said = get(g:, 'vimzip_said', [])
  if empty(said) || said[: 2] != [bufnr('')] + getpos('.')[1 : 2]
    return 0
  endif
  let line = s:Line()
  if line =~# '^\s*$' && reltimefloat(reltime(said[4])) < 2
    " (wiped by the drawing of what the key changed)
    execute 'echohl' said[5]
    echo said[3]
    echohl None
    return 1
  endif
  return line =~# '^\V' . escape(strcharpart(said[3], 0, 25), '\')
endfunction
let s:Truncated = funcref('ale#cursor#TruncatedEcho')
function! ale#cursor#TruncatedEcho(message) abort
  if !s:Said()
    call s:Truncated(a:message)
    let s:shown = s:Line()
  endif
endfunction
function! ale#cursor#EchoCursorWarning(...) abort
  if s:Said()
    return
  endif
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
