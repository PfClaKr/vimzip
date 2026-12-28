" ALE's own file of this name. rust-analyzer refused to rename a module, "Client does not support rename
" capability", and did not offer to create the file of a new one: files are renamed (autoload/ale/rename.vim)
" and created (autoload/ale/code_action.vim) with the text, and it and gopls are told so
runtime pack/vimzip/start/ale/autoload/ale/lsp/message.vim

let s:Initialize = funcref('ale#lsp#message#Initialize')
function! ale#lsp#message#Initialize(root_path, options, capabilities) abort
  " (TypeScript 7: as plain text the type and the documentation ran into one, "numberdoc of it")
  if type(a:options) == v:t_dict && has_key(a:options, 'vimzip_ts')
    let a:capabilities.textDocument.hover.contentFormat = ['markdown', 'plaintext']
  endif
  " (the hint of a call's parameters, see autoload/vimzip/complete.vim)
  let a:capabilities.textDocument.signatureHelp = {'signatureInformation': {'documentationFormat': ['plaintext'],
        \ 'parameterInformation': {'labelOffsetSupport': v:true}, 'activeParameterSupport': v:true}}
  for conn in values(ale#lsp#GetConnections())
    if conn.root ==# a:root_path && conn.id =~# 'rust-analyzer\|gopls' && conn.init_options is a:options
      let a:capabilities.workspace.workspaceEdit = {'documentChanges': v:true, 'resourceOperations': ['create', 'rename']}
      if conn.id =~# 'rust-analyzer'
        " (else it offers no name that needs a use; see autoload/ale/completion.vim)
        let a:capabilities.textDocument.completion.completionItem.resolveSupport = {'properties': ['additionalTextEdits']}
      endif
    endif
  endfor
  let message = s:Initialize(a:root_path, a:options, a:capabilities)
  " (zls looks for the project's symbols in these alone: Space fS found none in Zig)
  if type(a:root_path) == v:t_string && a:root_path !=# ''
    let message[2].workspaceFolders = [{'uri': ale#util#ToURI(a:root_path), 'name': fnamemodify(a:root_path, ':t')}]
  endif
  return message
endfunction

" quick fixes asked for with the problems on the line as the server gave them: ALE's lack who said it, and
" gopls knew them not (no "Remove variable x")
let s:CodeAction = funcref('ale#lsp#message#CodeAction')
function! ale#lsp#message#CodeAction(buffer, line, column, end_line, end_column, diagnostics) abort
  let here = []
  for [id, sent] in items(get(get(g:ale_buffer_info, a:buffer, {}), 'vimzip_sent', {}))
    call extend(here, filter(copy(sent[2]), 'v:val.range.start.line < a:end_line && v:val.range.end.line >= a:line - 1'))
  endfor
  let here = deepcopy(here)
  if !empty(here)
    call ale#lsp#DiagnosticsIn(here, ale#util#ToURI(fnamemodify(bufname(a:buffer), ':p')))
  endif
  return s:CodeAction(a:buffer, a:line, a:column, a:end_line, a:end_column, empty(here) ? a:diagnostics : here)
endfunction
