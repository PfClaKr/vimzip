" ALE's own file of this name. A quick fix the server works out itself (Go's "Add test", "Extract to a
" new file"): why it could not was not said, nothing happened; and the server, not told that its changes
" were made, waited for that
runtime pack/vimzip/start/ale/autoload/ale/codefix.vim

let s:commands = {}
let s:Apply = funcref('ale#codefix#ApplyLSPCodeAction')
function! ale#codefix#ApplyLSPCodeAction(data, item) abort
  let c = get(a:item, 'command')
  let command = type(c) == v:t_dict ? c : type(c) == v:t_string && has_key(a:item, 'arguments') ? a:item : {}
  if empty(command)
    return s:Apply(a:data, a:item)
  endif
  " (one with changes of its own as well: those first)
  if type(get(a:item, 'edit')) == v:t_dict
    call s:Apply(a:data, {'edit': a:item.edit})
  endif
  let id = ale#lsp#Send(a:data.connection_id, ale#lsp#message#ExecuteCommand(command.command, get(command, 'arguments', [])))
  let s:commands[id] = get(a:item, 'title', '')
endfunction

let s:Handle = funcref('ale#codefix#HandleLSPResponse')
function! ale#codefix#HandleLSPResponse(conn_id, response) abort
  let id = get(a:response, 'id', '')
  if get(a:response, 'method', '') ==# 'workspace/applyEdit'
    call s:Handle(a:conn_id, a:response)
    call ale#lsp#SendResponse(a:conn_id, id, {'applied': v:true})
  elseif !has_key(a:response, 'method') && type(id) == v:t_number && has_key(s:commands, id)
    call remove(s:commands, id)
    let error = get(a:response, 'error')
    if type(error) == v:t_dict
      call ale#code_action#Say('Not done: ' . substitute(get(error, 'message', ''), '\_s\+', ' ', 'g'))
    endif
  else
    call s:Handle(a:conn_id, a:response)
  endif
endfunction
