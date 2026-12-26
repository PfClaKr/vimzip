" ALE's own file of this name, with the server's reason when it does not rename ("No rename result
" received from server" for a word that cannot be a name, or a library's own function)
runtime pack/vimzip/start/ale/autoload/ale/rename.vim

let s:Handle = funcref('ale#rename#HandleLSPResponse')
function! ale#rename#HandleLSPResponse(conn_id, response) abort
  let map = ale#rename#GetMap()
  let id = get(a:response, 'id', '')
  if type(id) == v:t_dict || type(id) == v:t_list || !has_key(map, id)
    return
  endif
  if empty(get(a:response, 'result', {}))
    call remove(map, id)
    call ale#rename#SetMap(map)
    let error = get(a:response, 'error', {})
    let why = type(error) == v:t_dict ? get(error, 'message', '') : ''
    call ale#code_action#Say('Not renamed' . (why !=# '' ? ': ' . substitute(why, '\_s\+', ' ', 'g') : ': the server knows no such name here'))
    return
  endif
  " (Rust's module is a file too: its name after the text)
  let moves = []
  if type(get(a:response.result, 'documentChanges')) == v:t_list
    let moves = filter(copy(a:response.result.documentChanges), 'get(v:val, "kind", "") ==# "rename"')
    call filter(a:response.result.documentChanges, '!has_key(v:val, "kind")')
  endif
  call ale#code_action#Moving(map(moves, '[ale#util#ToResource(v:val.oldUri), ale#util#ToResource(v:val.newUri)]'))
  call s:Handle(a:conn_id, a:response)
endfunction
