" ALE's own file of this name, for a file gone (:bw, another project opened) before its language
" server was up: E680, and the server's other files waiting were not told to it
runtime pack/vimzip/start/ale/autoload/ale/lsp_linter.vim

let s:Init = funcref('ale#lsp_linter#OnInit')
function! ale#lsp_linter#OnInit(linter, details, Callback) abort
  if bufexists(a:details.buffer)
    call s:Init(a:linter, a:details, a:Callback)
  endif
endfunction
