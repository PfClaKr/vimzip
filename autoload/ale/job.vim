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
