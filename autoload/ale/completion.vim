" ALE's own file of this name. A server may say only when asked about the one chosen what else it changes:
" TypeScript 7 and rust-analyzer do for the import a name needs, so it was not added
runtime pack/vimzip/start/ale/autoload/ale/completion.vim

let s:items = []
let s:Parse = funcref('ale#completion#ParseLSPCompletions')
function! ale#completion#ParseLSPCompletions(response) abort
  let info = get(b:, 'ale_completion_info', {})
  let conn = get(info, 'conn_id', '')
  let result = get(a:response, 'result')
  let b:vimzip_incomplete = type(result) == v:t_dict && get(result, 'isIncomplete') is v:true
  let items = type(result) == v:t_dict ? get(result, 'items', []) : result
  let items = type(items) == v:t_list ? items : []
  if has_key(info, 'prefix')
    let word = info.prefix =~# '\k$' ? info.prefix : ''
    let items = s:Pick(items, word, strpart(getline(info.line), 0, info.column - 1 - len(word)))
  endif
  if !ale#lsp#Resolves(conn)
    return s:Parse({'result': items})
  endif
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

" the items for the word typed, in the server's order (ALE took the first 50 as they came), and as they
" go in after the text before it: TypeScript's ?.name for a dot typed took the dot's place
def s:Pick(all: list<any>, typed: string, lead: string): list<any>
  const start = strutf16len(lead, true)
  const n = strcharlen(typed)
  var picked: list<list<any>> = []
  for one in all
    var text: string = one.label
    const edit = get(one, 'textEdit')
    if type(edit) == v:t_dict
      const range = get(edit, 'range', get(edit, 'insert', {}))
      text = edit.newText
      const from: number = empty(range) ? start : range.start.character
      if from < start
        const covered = strpart(lead, byteidxcomp(lead, from, true))
        if stridx(text, covered) != 0
          continue
        endif
        text = strpart(text, len(covered))
        one.textEdit = extendnew(edit, {newText: text})
      endif
    elseif type(get(one, 'insertText')) == v:t_string
      text = one.insertText
    endif
    if n == 0 || strcharpart(text, 0, n) ==? typed
      const key = get(one, 'sortText')
      picked->add([(type(key) == v:t_string ? key : '') .. "\x01" .. one.label, len(picked), one])
    endif
  endfor
  # (the label where the server's order leaves it open, as VSCode)
  picked->sort((a, b) => a[0] ==# b[0] ? a[1] - b[1] : a[0] ># b[0] ? 1 : -1)
  return picked[: 199]->mapnew((_, p) => p[2])
enddef

" (none found: said as well, and the words of the files can come in their place)
let s:Show = funcref('ale#completion#Show')
function! ale#completion#Show(result) abort
  call s:Show(a:result)
  if empty(a:result) && get(get(b:, 'ale_completion_info', {}), 'source', '') ==# 'ale-callback' && ale#util#Mode() ==# 'i'
    call b:CompleteCallback([])
  endif
endfunction

let s:User = funcref('ale#completion#HandleUserData')
function! ale#completion#HandleUserData(completed_item) abort
  if !vimzip#complete#Took(a:completed_item)
    return
  endif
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
