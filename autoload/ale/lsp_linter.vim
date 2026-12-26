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

" a file outside any project: no server was started for a .rs file without a Cargo.toml, a .go file
" without go.mod or a script outside git, and gd, gr and K did nothing. Its folder is the project then
" (not the home folder itself, for those that read all of it)
let s:Root = funcref('ale#lsp_linter#FindProjectRoot')
function! ale#lsp_linter#FindProjectRoot(buffer, linter) abort
  let root = s:Root(a:buffer, a:linter)
  if root !=# '' || bufname(a:buffer) ==# '' || index(['clangd', 'analyzer', 'tsc', 'gopls', 'language_server', 'zls', 'analysis_server'], a:linter.name) < 0
    return root
  endif
  let dir = fnamemodify(bufname(a:buffer), ':p:h')
  if !isdirectory(dir) || bufname(a:buffer) =~# '^\a\+://'
    return ''
  elseif a:linter.name ==# 'analyzer'
    return s:RustAlone(a:buffer, dir)
  endif
  return a:linter.name !=# 'clangd' && (dir ==# '/' || resolve(dir) ==# resolve($HOME)) ? '' : dir
endfunction
" (rust-analyzer is told such files when it starts: started again for one it was not told of)
let s:alone = {}
function! s:RustAlone(buffer, dir) abort
  let file = fnamemodify(bufname(a:buffer), ':p')
  if index(get(s:alone, a:dir, []), file) < 0
    let files = glob(escape(a:dir, '\*?[]{}') . '/*.rs', 1, 1)
    if len(files) > 20
      let files = filter(map(getbufinfo({'bufloaded': 1}), 'v:val.name'), 'v:val =~# ''\.rs$'' && fnamemodify(v:val, '':h'') ==# a:dir')
    endif
    call ale#lsp#Stop(ale#Var(a:buffer, 'rust_analyzer_executable') . ':' . a:dir)
    let s:alone[a:dir] = uniq(sort(files + [file]))
  endif
  return a:dir
endfunction
let s:Options = funcref('ale#lsp_linter#GetOptions')
function! ale#lsp_linter#GetOptions(buffer, linter) abort
  let options = s:Options(a:buffer, a:linter)
  if a:linter.name ==# 'analyzer' && type(options) == v:t_dict && s:Root(a:buffer, a:linter) ==# ''
    return extend({'detachedFiles': get(s:alone, fnamemodify(bufname(a:buffer), ':p:h'), []), 'checkOnSave': v:false}, options)
  endif
  return options
endfunction
