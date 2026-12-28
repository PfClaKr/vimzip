" ALE's own file of this name, with the order of two problems worked out by a compiled function:
" a file's problems are sorted three times for each result, and with 650 of them that was 0.2 s
runtime pack/vimzip/start/ale/autoload/ale/util.vim

" (its questions asked as vimzip's: the old name there, typed over)
function! ale#util#Input(...) abort
  return call('VimzipAleInput', a:000)
endfunction

let s:Execute = funcref('ale#util#Execute')
function! ale#util#Execute(expr) abort
  if a:expr ==# "echom 'No definitions found'"
    call VimzipNoDefinition()
  else
    call s:Execute(a:expr)
  endif
endfunction

def! ale#util#LocItemCompare(left: dict<any>, right: dict<any>): number
  if left.bufnr != right.bufnr
    return left.bufnr < right.bufnr ? -1 : 1
  endif
  if left.bufnr == -1 && left.filename !=# right.filename
    return left.filename <# right.filename ? -1 : 1
  endif
  if left.lnum != right.lnum
    return left.lnum < right.lnum ? -1 : 1
  endif
  if left.col != right.col
    return left.col < right.col ? -1 : 1
  endif
  if !has_key(left, 'type') || !has_key(right, 'type')
    return 0
  endif
  if left.type ==# right.type && get(left, 'sub_type', '') ==# get(right, 'sub_type', '')
    return 0
  endif
  var [a, b] = [ale#util#GetItemPriority(left), ale#util#GetItemPriority(right)]
  return a < b ? -1 : a > b ? 1 : 0
enddef
def! ale#util#LocItemCompareWithText(left: dict<any>, right: dict<any>): number
  var n = ale#util#LocItemCompare(left, right)
  if n != 0 || left.text ==# right.text
    return n
  endif
  return left.text <# right.text ? -1 : 1
enddef

" only the lines that differ (a formatted file, a rename): see VimzipSetLines
let s:SetAll = funcref('ale#util#SetBufferContents')
function! ale#util#SetBufferContents(buffer, lines) abort
  let old = bufloaded(a:buffer) ? getbufline(a:buffer, 1, '$') : []
  if empty(old) || empty(a:lines)
    return s:SetAll(a:buffer, a:lines)
  endif
  let new = getbufvar(a:buffer, '&fileformat') is# 'dos' ? map(copy(a:lines), 'substitute(v:val, ''\r\+$'', '''', '''')') : a:lines
  call VimzipSetLines(a:buffer, new)
  return new
endfunction

" (gd from btn.tsx to btn.ts, or from util.hpp to util.h, not open: bufnr() said it was this file, and
" the cursor went to the line of the other file in this one)
let s:Open = funcref('ale#util#Open')
function! ale#util#Open(filename, line, column, options) abort
  if get(a:options, 'open_in', 'current-buffer') isnot# 'current-buffer'
    return s:Open(a:filename, a:line, a:column, a:options)
  endif
  if vimzip#file#Buf(a:filename) == bufnr('')
    normal! m`
  else
    call ale#util#Execute('edit +' . a:line . ' ' . fnameescape(a:filename))
  endif
  call cursor(a:line, a:column)
  normal! zvzz
endfunction
