" gitgutter's own file of this name. A file opened from a commit is compared with the commit before;
" the first commit has none, nor has a file that a commit added (its other side is commit 000...):
" "g:gitgutter_diff_base (...^) is invalid", twice, and Press ENTER. With nothing there, then.
runtime pack/vimzip/start/vim-gitgutter/autoload/gitgutter/utility.vim

let s:Base = funcref('gitgutter#utility#get_diff_base')
let s:bases = {}
function! gitgutter#utility#get_diff_base(bufnr) abort
  let base = s:Base(a:bufnr)
  if base !~# '^\x\{40,}^$'
    return base
  endif
  if !has_key(s:bases, base)
    let git = gitgutter#git(a:bufnr)
    let s:bases[base] = trim(system(git . ' rev-parse --verify --quiet ' . gitgutter#utility#shellescape(base)
          \ . ' || ' . git . ' hash-object -t tree /dev/null'))
  endif
  return s:bases[base] !=# '' ? s:bases[base] : base
endfunction

" a file in conflict is compared with our side of it here too, as in async.vim (Space gu, undoing a
" change, stopped at E684)
let s:System = funcref('gitgutter#utility#system')
function! gitgutter#utility#system(cmd, ...) abort
  let m = matchlist(a:cmd, '^(\(.\{-} show --textconv \):\(.\{-} > \S\+\)\( || exit 0) && (.*\)$')
  let cmd = empty(m) ? a:cmd : '(' . m[1] . ':' . m[2] . ' 2>/dev/null || ' . m[1] . ':2:' . m[2] . m[3]
  return call(s:System, [cmd] + a:000)
endfunction

" a file git was told to leave alone (git update-index --assume-unchanged) has no changes to stage,
" undo or show: Space ga / gu / gp there stopped at E605
let s:HasPath = funcref('gitgutter#utility#has_repo_path')
function! gitgutter#utility#has_repo_path(bufnr) abort
  return s:HasPath(a:bufnr) && gitgutter#utility#repo_path(a:bufnr, 0) isnot -3
endfunction
