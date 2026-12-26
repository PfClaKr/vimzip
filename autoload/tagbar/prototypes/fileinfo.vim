" tagbar's own file of this name: with i.tsx open too, Enter in the outline of [id].tsx went to i.tsx
" (bufnr() takes the name as a pattern)
runtime pack/vimzip/start/tagbar/autoload/tagbar/prototypes/fileinfo.vim

let s:New = funcref('tagbar#prototypes#fileinfo#new')
function! tagbar#prototypes#fileinfo#new(fname, ftype, typeinfo) abort
  let info = s:New(a:fname, a:ftype, a:typeinfo)
  let b = vimzip#file#Buf(a:fname)
  let info.bufnr = b > 0 ? b : info.bufnr
  return info
endfunction
