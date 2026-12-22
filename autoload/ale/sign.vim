" ALE's own file of this name, with a problem's last line moved with its first as lines above it come
" and go: only the first was, and with 100 lines deleted the mark of each problem below went over
" 100 lines. With 6000 (a paste undone while it was checked) vim stood still for minutes, putting
" hundreds of thousands of marks
runtime pack/vimzip/start/ale/autoload/ale/sign.vim

let s:Set = funcref('ale#sign#SetSigns')
function! ale#sign#SetSigns(buffer, loclist) abort
  let items = filter(copy(a:loclist), 'has_key(v:val, "end_lnum")')
  let first = map(copy(items), 'v:val.lnum')
  call s:Set(a:buffer, a:loclist)
  for i in first ==# map(copy(items), 'v:val.lnum') ? [] : range(len(items))
    let items[i].end_lnum = max([items[i].lnum, items[i].end_lnum + items[i].lnum - first[i]])
  endfor
endfunction
