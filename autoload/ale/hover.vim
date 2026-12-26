" ALE's own file of this name. K where the server has no documentation did nothing, without a word.
runtime pack/vimzip/start/ale/autoload/ale/hover.vim

" (asked by K: not by the mouse resting there, nor for the line at the bottom)
function! s:ByKey(id) abort
  let options = get(ale#hover#GetMap(), a:id, {})
  return !empty(options) && !get(options, 'hover_from_balloonexpr') && !get(options, 'truncated_echo')
endfunction

let s:Lsp = funcref('ale#hover#HandleLSPResponse')
function! ale#hover#HandleLSPResponse(conn_id, response) abort
  let id = get(a:response, 'id', '')
  let asked = type(id) == v:t_number && !has_key(a:response, 'method') && s:ByKey(id)
  call s:Lsp(a:conn_id, a:response)
  if asked
    let result = get(a:response, 'result')
    if type(result) != v:t_dict || empty(ale#hover#ParseLSPResult(get(result, 'contents', ''))[1])
      call VimzipNoDocs()
    endif
  endif
endfunction

let s:Ts = funcref('ale#hover#HandleTSServerResponse')
function! ale#hover#HandleTSServerResponse(conn_id, response) abort
  let asked = get(a:response, 'command', '') ==# 'quickinfo' && s:ByKey(get(a:response, 'request_seq', 0))
  call s:Ts(a:conn_id, a:response)
  if asked && get(a:response, 'success', v:false) isnot v:true
    call VimzipNoDocs()
  endif
endfunction
