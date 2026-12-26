" ALE's own file of this name. A language server that ended at once (its node is gone, a broken install)
" was still written to: "E631: ch_sendraw(): Write failed" and Press ENTER, which took the next key typed
runtime pack/vimzip/start/ale/autoload/ale/job.vim

let s:Send = funcref('ale#job#SendRaw')
function! ale#job#SendRaw(id, string) abort
  try
    call s:Send(a:id, a:string)
  catch /E630\|E631\|E906/
  endtry
endfunction

" what a server said as it ended (see ale#lsp#Stop in autoload/ale/lsp.vim)
let s:said = {}
let s:Start = funcref('ale#job#Start')
function! ale#job#Start(command, options) abort
  if get(a:options, 'mode', '') !=# 'raw' || has_key(a:options, 'err_cb')
    return s:Start(a:command, a:options)
  endif
  return s:Start(a:command, extend({'err_cb': function('s:Error')}, a:options))
endfunction
function! s:Error(job_id, text) abort
  let s:said[a:job_id] = strpart(get(s:said, a:job_id, '') . a:text, 0, 4000)
endfunction
function! ale#job#Said(job_id) abort
  let lines = filter(split(get(s:said, a:job_id, ''), "[\r\n]\\+"), 'v:val =~# "\\S" && v:val !~# ":\\s*$"')
  let i = match(lines, '\c\<\%(\w*error\|\w*exception\|not found\|cannot\|no such\)\>')
  return empty(lines) ? '' : trim(lines[max([0, i])])
endfunction
