" ALE's own file of this name, with the columns of the checkers that do not count bytes turned into
" them: the problems' marks, and ]e, were off after Korean on the line
runtime pack/vimzip/start/ale/autoload/ale/engine.vim

let s:Fix = funcref('ale#engine#FixLocList')
function! ale#engine#FixLocList(buffer, linter_name, from_other_source, loclist) abort
  if index(['ruff', 'eslint', 'shellcheck', 'cargo', 'rustc'], a:linter_name) >= 0
    " (characters)
    let list = map(copy(a:loclist), 'extend({"vcol": 1}, v:val)')
  else
    let list = a:loclist
  endif
  return s:Fix(a:buffer, a:linter_name, a:from_other_source, list)
endfunction

" (given the linter itself for an answer of 'unchanged', which matched no name: checking for ever)
let s:Inactive = funcref('ale#engine#MarkLinterInactive')
function! ale#engine#MarkLinterInactive(info, linter) abort
  call s:Inactive(a:info, type(a:linter) == v:t_dict ? a:linter.name : a:linter)
endfunction
