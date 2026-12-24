" ALE's own file of this name, for a file gone (:bw, another project opened) before its language
" server was up: E680, and the server's other files waiting were not told to it. And the same
" problems sent again are not worked through again: pyright sends a file's six times as it starts,
" and with 650 in a file vim stood still for 4 s
runtime pack/vimzip/start/ale/autoload/ale/lsp_linter.vim

let s:Init = funcref('ale#lsp_linter#OnInit')
function! ale#lsp_linter#OnInit(linter, details, Callback) abort
  if bufexists(a:details.buffer)
    " (a server started by K, gd or the hover line, before the file's checks: what it says right after
    " starting, that it is to be asked for problems (pyright), was lost, and none showed)
    let id = a:details.connection_id
    call ale#lsp#RegisterCallback(id, function('ale#lsp_linter#HandleLSPResponse'))
    let map = ale#lsp_linter#GetLSPLinterMap()
    let map[id] = a:linter
    call s:Init(a:linter, a:details, a:Callback)
  endif
endfunction

let s:Response = funcref('ale#lsp_linter#HandleLSPResponse')
function! ale#lsp_linter#HandleLSPResponse(conn_id, response) abort
  " (sent by the server itself, or asked for by ALE)
  if get(a:response, 'method', '') ==# 'textDocument/publishDiagnostics'
    let [uri, list] = [a:response.params.uri, a:response.params.diagnostics]
  elseif has_key(a:response, 'vimzip_uri') && type(get(a:response, 'result')) == v:t_dict
        \ && type(get(a:response.result, 'items')) == v:t_list
    let [uri, list] = [a:response.vimzip_uri, a:response.result.items]
  else
    return s:Response(a:conn_id, a:response)
  endif
  let b = bufnr('^' . escape(ale#util#ToResource(uri), '\*?[]{},$~ ') . '$')
  " (a file not open here shows none)
  if b <= 0 || !bufloaded(b)
    return s:Response(a:conn_id, a:response)
  endif
  call ale#engine#First(list, 'severity', 1)
  let info = get(g:ale_buffer_info, b, {})
  let tick = getbufvar(b, 'changedtick')
  if get(get(info, 'vimzip_sent', {}), a:conn_id, []) ==# [tick, len(get(info, 'loclist', [])), list]
    let checking = ale#engine#IsCheckingBuffer(b)
    if has_key(a:response, 'vimzip_uri')
      let a:response.result = {'kind': 'unchanged'}
    else
      let a:response.params.diagnostics = 'unchanged'
    endif
    call s:Response(a:conn_id, a:response)
    " (a check that waited for this is done: as ale#engine#SetResults ends it)
    if checking && !ale#engine#IsCheckingBuffer(b)
      if g:ale_echo_cursor
        call ale#cursor#EchoCursorWarning()
      endif
      call setbufvar(b, 'ale_save_event_fired', 0)
      call setbufvar(b, 'ale_linted', getbufvar(b, 'ale_linted', 0) + 1)
      call ale#command#RemoveManagedFiles(b)
      silent doautocmd <nomodeline> User ALELintPost
    endif
    return
  endif
  let sent = deepcopy(list)
  call ale#lsp#DiagnosticsIn(list, uri)
  call s:Response(a:conn_id, a:response)
  if !empty(info) && !ale#ShouldDoNothing(b)
    let info.vimzip_sent = extend(get(info, 'vimzip_sent', {}), {a:conn_id : [tick, len(info.loclist), sent]})
  endif
endfunction
