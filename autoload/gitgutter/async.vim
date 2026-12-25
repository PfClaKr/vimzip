" gitgutter's own file of this name; a file in conflict is compared with our side of it. git has no
" plain copy of one in its index (git show :file failed), and every line was marked as added
runtime pack/vimzip/start/vim-gitgutter/autoload/gitgutter/async.vim

" (funcref(): gitgutter's function, not the one of its name below)
let s:Execute = funcref('gitgutter#async#execute')
function! gitgutter#async#execute(cmd, bufnr, handler) abort
  let m = matchlist(a:cmd, '^(\(.\{-} show --textconv \):\(.\{-} > \S\+\)\( || exit 0) && (.*\)$')
  let cmd = empty(m) ? a:cmd : '(' . m[1] . ':' . m[2] . ' || ' . m[1] . ':2:' . m[2] . m[3]
  return s:Execute(cmd, a:bufnr, a:handler)
endfunction
