" ALE's own file of this name. rust-analyzer refused to rename a module, "Client does not support rename
" capability": its file is renamed with it (see autoload/ale/rename.vim), and it is told so
runtime pack/vimzip/start/ale/autoload/ale/lsp/message.vim

let s:Initialize = funcref('ale#lsp#message#Initialize')
function! ale#lsp#message#Initialize(root_path, options, capabilities) abort
  for conn in values(ale#lsp#GetConnections())
    if conn.root ==# a:root_path && conn.id =~# 'rust-analyzer' && conn.init_options is a:options
      let a:capabilities.workspace.workspaceEdit = {'documentChanges': v:true, 'resourceOperations': ['rename']}
    endif
  endfor
  return s:Initialize(a:root_path, a:options, a:capabilities)
endfunction
