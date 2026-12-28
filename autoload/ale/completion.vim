" ALE's own file of this name. A server may say only when asked about the one chosen what else it changes:
" TypeScript 7 and rust-analyzer do for the import a name needs, so it was not added
runtime pack/vimzip/start/ale/autoload/ale/completion.vim

let s:items = []
let s:Parse = funcref('ale#completion#ParseLSPCompletions')
function! ale#completion#ParseLSPCompletions(response) abort
  let conn = get(get(b:, 'ale_completion_info', {}), 'conn_id', '')
  if !ale#lsp#Resolves(conn)
    return s:Parse(a:response)
  endif
  let result = get(a:response, 'result')
  let items = type(result) == v:t_dict ? get(result, 'items', []) : result
  let items = type(items) == v:t_list ? items : []
  " (each item's number goes through as the end of its menu text)
  let marked = []
  for i in range(len(items))
    call add(marked, extend(copy(items[i]), {'detail': get(items[i], 'detail', '') . "\x01" . i}))
  endfor
  let found = s:Parse({'result': marked})
  for f in found
    let i = str2nr(matchstr(f.menu, "\x01\\zs\\d\\+$"))
    let f.menu = substitute(f.menu, "\x01.*", '', '')
    let data = json_decode(f.user_data)
    if !has_key(data, 'code_actions')
      let f.user_data = json_encode(extend(data, {'vimzip_item': i}))
    endif
  endfor
  let s:items = [conn, items]
  return found
endfunction

let s:User = funcref('ale#completion#HandleUserData')
function! ale#completion#HandleUserData(completed_item) abort
  call s:User(a:completed_item)
  let data = get(a:completed_item, 'user_data', '')
  let data = type(data) == v:t_dict ? data : data =~# '"vimzip_item"' ? json_decode(data) : {}
  let i = get(data, 'vimzip_item', -1)
  if i < 0 || i >= len(get(s:items, 1, []))
    return
  endif
  let [conn, items] = s:items
  call ale#lsp#RegisterCallback(conn, function('s:Resolved'))
  let id = ale#lsp#Send(conn, [0, 'completionItem/resolve', items[i]])
  if id > 0
    let file = expand('%:p')
    call ale#lsp#About(id, ale#util#ToURI(file))
    let s:waits = [id, bufnr(''), file, reltime()]
  endif
endfunction

let s:waits = []
function! s:Resolved(conn, response) abort
  if empty(s:waits) || get(a:response, 'id', 0) isnot s:waits[0] || has_key(a:response, 'method')
    return
  endif
  let [_, buf, file, at] = remove(s:waits, 0, -1)
  let item = get(a:response, 'result')
  let edits = type(item) == v:t_dict ? get(item, 'additionalTextEdits') : []
  if type(edits) == v:t_list && !empty(edits) && reltimefloat(reltime(at)) < 5
    let changes = map(copy(edits), {_, e -> {'newText': e.newText,
          \ 'start': {'line': e.range.start.line + 1, 'offset': e.range.start.character + 1},
          \ 'end': {'line': e.range.end.line + 1, 'offset': e.range.end.character + 1}}})
    call s:Apply(buf, {'description': 'completion', 'changes': [{'fileName': file, 'textChanges': changes}]}, 0)
  endif
endfunction
" (not under an open menu, whose text it would move away)
function! s:Apply(buf, action, tries) abort
  if bufnr('') != a:buf || a:tries > 50
    return
  elseif pumvisible()
    call timer_start(100, {-> s:Apply(a:buf, a:action, a:tries + 1)})
    return
  endif
  call ale#code_action#HandleCodeAction(a:action, {})
endfunction
