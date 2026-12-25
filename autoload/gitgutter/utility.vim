" gitgutter's own file of this name. A file opened from a commit is compared with the commit before;
" the first commit has none, nor has a file that a commit added (its other side is commit 000...):
" "g:gitgutter_diff_base (...^) is invalid", twice, and Press ENTER. With nothing there, then.
runtime pack/vimzip/start/vim-gitgutter/autoload/gitgutter/utility.vim

" ("Cursor is not in a hunk" stays until the cursor moves, as what vimzip says: see autoload/ale/cursor.vim)
let s:Warn = funcref('gitgutter#utility#warn')
function! gitgutter#utility#warn(message) abort
  call s:Warn(a:message)
  let g:vimzip_said = [bufnr('')] + getpos('.')[1 : 2] + [a:message, reltime(), 'WarningMsg']
endfunction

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
" (and the code of the command before is put back only where this one's is another: with sh -c 'exit 0'
" after each, every command was two)
function! gitgutter#utility#system(cmd, ...) abort
  let m = matchlist(a:cmd, '^(\(.\{-} show --textconv \):\(.\{-} > \S\+\)\( || exit 0) && (.*\)$')
  let cmd = empty(m) ? a:cmd : '(' . m[1] . ':' . m[2] . ' 2>/dev/null || ' . m[1] . ':2:' . m[2] . m[3]
  call gitgutter#debug#log(cmd, a:000)
  let [before, sh] = [v:shell_error, [&shell, &shellcmdflag, &shellredir]]
  if &shell !=# 'sh'
    set shell=sh shellcmdflag=-c shellredir=>%s\ 2>&1
  endif
  try
    silent let out = call('system', [cmd] + a:000)
    let code = v:shell_error
    if code != before
      silent call system('exit ' . before)
    endif
  finally
    if sh[0] !=# 'sh'
      let [&shell, &shellcmdflag, &shellredir] = sh
    endif
  endtry
  return [out, code]
endfunction

" (git -c is from 2010: asked of git with a command of its own, 7 ms as vim started)
function! gitgutter#utility#git_supports_command_line_config_override() abort
  return 1
endfunction

" the name a file has in git's index. A file renamed since is there under its new name too (git mv), or
" not at all, except after git add -N: then git was to compare the whole work tree for the renamed
" files, at each file opened, and vim waited for it (10 ms, more in a large project). Asked now only
" of a file that git knows as empty, in the background: see gitgutter#diff#handler
let s:BasePath = funcref('gitgutter#utility#base_path')
function! gitgutter#utility#base_path(bufnr) abort
  if gitgutter#utility#getbufvar(a:bufnr, 'basepath', '') ==# '' && gitgutter#utility#get_diff_base(a:bufnr) ==# ''
    call gitgutter#utility#setbufvar(a:bufnr, 'basepath', ':' . gitgutter#utility#repo_path(a:bufnr, 0))
    call gitgutter#utility#setbufvar(a:bufnr, 'renamed_asked', 0)
  endif
  return s:BasePath(a:bufnr)
endfunction

" a file git was told to leave alone (git update-index --assume-unchanged) has no changes to stage,
" undo or show: Space ga / gu / gp there stopped at E605
let s:HasPath = funcref('gitgutter#utility#has_repo_path')
function! gitgutter#utility#has_repo_path(bufnr) abort
  return s:HasPath(a:bufnr) && gitgutter#utility#repo_path(a:bufnr, 0) isnot -3
endfunction
