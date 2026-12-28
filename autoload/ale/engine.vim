" ALE's own file of this name, with the columns of the checkers that do not count bytes turned into
" them: the problems' marks, and ]e, were off after Korean on the line
runtime pack/vimzip/start/ale/autoload/ale/engine.vim

" a checker's problems in a file: the first 1000, errors before the rest. All 18000 of a few thousand
" lines pasted into the wrong kind of file kept vim still for 25 s.
def ale#engine#First(list: list<any>, key: string, error: any)
  if len(list) <= 1000
    return
  endif
  var first = []
  var rest = []
  for d in list
    if get(d, key, error) == error
      add(first, d)
      if len(first) >= 1000
        break
      endif
    elseif len(rest) < 1000
      add(rest, d)
    endif
  endfor
  remove(list, 0, -1)
  extend(list, extend(first, rest)[: 999])
enddef

let s:Fix = funcref('ale#engine#FixLocList')
function! ale#engine#FixLocList(buffer, linter_name, from_other_source, loclist) abort
  if index(['ruff', 'eslint', 'shellcheck', 'cargo', 'rustc'], a:linter_name) >= 0
    " (characters)
    let list = map(copy(a:loclist), 'extend({"vcol": 1}, v:val)')
  else
    let list = copy(a:loclist)
  endif
  " (a buffer with no name yet is checked under its folder's: "The file is executable but ...")
  if a:linter_name ==# 'ruff' && bufname(a:buffer) ==# ''
    call filter(list, 'get(v:val, "code", "") !~# "^\\%(EXE\\|INP\\)"')
  endif
  call ale#engine#First(list, 'type', 'E')
  let fixed = s:Fix(a:buffer, a:linter_name, a:from_other_source, list)
  " (a problem in a.ts, not open, was shown in a.tsx: bufnr() takes a name as a pattern)
  let bufs = {}
  for item in fixed
    if get(item, 'filename', '') !=# '' && item.bufnr > 0
      if !has_key(bufs, item.filename)
        let bufs[item.filename] = vimzip#file#Buf(item.filename)
      endif
      let item.bufnr = bufs[item.filename]
    endif
  endfor
  return fixed
endfunction

" (given the linter itself for an answer of 'unchanged', which matched no name: checking for ever)
let s:Inactive = funcref('ale#engine#MarkLinterInactive')
function! ale#engine#MarkLinterInactive(info, linter) abort
  call s:Inactive(a:info, type(a:linter) == v:t_dict ? a:linter.name : a:linter)
endfunction
