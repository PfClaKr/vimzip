" Space a on a selection, Space ci on a line: the code, its place and its problems put into the
" AI agent's prompt (see s:AiSend in the vimrc). Enter is left to the user: it could answer a
" question the agent is asking just then.

" what is sent: from = {file, first, last, lines, filetype, modified, problems}
function! vimzip#ai#text(from, cwd) abort
  let place = a:from.file ==# '' ? '' : s:Path(a:from.file, a:cwd) . ':' . a:from.first . (a:from.last > a:from.first ? '-' . a:from.last : '')
  let code = map(copy(a:from.lines), 's:Clean(v:val)')
  let text = place ==# '' ? [] : [place]
  " (the place alone says too little where the file on disk is not what is on the screen)
  let whole = place ==# '' || a:from.modified || get(g:, 'vimzip_ai_send', 'code') !=# 'place'
  let size = strlen(join(code, "\n"))
  if whole && size > s:most
    if place ==# '' || a:from.modified
      return ['', 'Too much to send at once (' . size / 1024 . ' KB): ' . (place ==# '' ? 'select less' : 'save the file or select less')]
    endif
    let whole = 0
  endif
  if whole
    " (a fence longer than any in the code itself, Markdown's)
    let fence = '```'
    while match(code, '^\s*' . fence) >= 0
      let fence .= '`'
    endwhile
    let text += [fence . matchstr(a:from.filetype, '^\w\+')] + code + [fence]
  endif
  for p in a:from.problems[: 19]
    let kind = p.type ==? 'E' ? 'error' : p.type ==? 'I' ? 'info' : 'warning'
    let line = printf('%s on line %d: %s', kind, p.lnum, s:Clean(substitute(p.text, '\_s\+', ' ', 'g')))
    " (a checker says the same of each column)
    if index(text, line) < 0
      call add(text, line)
    endif
  endfor
  return [join(text, "\r") . "\r", place ==# '' ? 'the selection' : place]
endfunction
" (a terminal's input holds 64 KB: more, with the agent busy, and vim would wait for it)
let s:most = 30000
" (control characters out: an Esc in the code could end the paste, and the rest be typed as keys)
function! s:Clean(line) abort
  return substitute(a:line, '[\x01-\x08\x0a-\x1f\x7f\u80-\u9f]', '', 'g')
endfunction
function! s:Path(file, cwd) abort
  for f in [a:file, resolve(a:file)]
    for d in [a:cwd, resolve(a:cwd)]
      if d !=# '/' && stridx(f, d . '/') == 0
        return f[strlen(d) + 1 :]
      endif
    endfor
  endfor
  return a:file
endfunction

" Whether the agent takes a paste now, from what it writes (ESC[?2004h, l when it stops): without it
" each line would be a message of its own, or a command
let s:state = {}  " terminal buffer: {paste, tail, at (its last output)}
function! vimzip#ai#output(buf, msg) abort
  let s = get(s:state, a:buf, {'paste': 0, 'tail': ''})
  let text = s.tail . a:msg
  let [on, off] = [strridx(text, "\e[?2004h"), strridx(text, "\e[?2004l")]
  if on >= 0 || off >= 0
    let s.paste = on > off
  endif
  let s.tail = strpart(text, max([0, strlen(text) - 7]))
  let s.at = reltime()
  let s:state[a:buf] = s
endfunction
function! vimzip#ai#gone(buf) abort
  silent! call remove(s:state, a:buf)
endfunction

" pasted once the agent is ready: one just started draws its screen first
let s:queue = {}  " terminal buffer: [[text, what it is], ...], in the order sent
function! vimzip#ai#paste(buf, text, said, fresh) abort
  let s:queue[a:buf] = add(get(s:queue, a:buf, []), [a:text, a:said])
  if len(s:queue[a:buf]) == 1
    call s:Try(a:buf, a:fresh, reltime())
  endif
endfunction
function! s:Try(buf, fresh, since) abort
  let s = get(s:state, a:buf, {'paste': 0})
  let waited = reltimefloat(reltime(a:since))
  if term_getstatus(a:buf) !~# 'running'
    call remove(s:queue, a:buf)  " (it stopped: the panel says why)
  elseif s.paste && (!a:fresh || waited > 8 || reltimefloat(reltime(s.at)) > 0.5)
    for [text, said] in remove(s:queue, a:buf)
      call ch_sendraw(job_getchannel(term_getjob(a:buf)), "\e[200~" . text . "\e[201~")
    endfor
    call VimzipSay('Given to the AI agent: ' . said . ' (add your question, Enter sends it)')
  elseif waited > 30
    call remove(s:queue, a:buf)
    call VimzipSay('Not sent: the AI agent takes no pasted text now', 'WarningMsg')
  else
    call timer_start(100, {-> s:Try(a:buf, a:fresh, a:since)})
  endif
endfunction
