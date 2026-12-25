" ALE's own file of this name, without going over gcc's output twice more, 0.1 ms a line, for problems
" in headers and inlined functions when it names none; and what is wrong in a header said at its
" #include ("Error found in header. See :ALEDetail" it was, an error for a warning too)
runtime pack/vimzip/start/ale/autoload/ale/handlers/gcc.vim

let s:All = funcref('ale#handlers#gcc#HandleGCCFormatWithIncludes')
function! ale#handlers#gcc#HandleGCCFormatWithIncludes(buffer, lines) abort
  if match(a:lines, ' inlined from \|^In file included from') < 0
    return ale#handlers#gcc#HandleGCCFormat(a:buffer, a:lines)
  endif
  let items = s:All(a:buffer, a:lines)
  for item in items
    if item.text =~# '^Error found in header'
      let found = {}
      for line in split(get(item, 'detail', ''), "\n")
        let m = matchlist(line, '^\(.\{-1,}\):\(\d\+\):\%(\d\+:\)\= \(fatal error\|error\|warning\): \(.*\)$')
        if !empty(m) && (empty(found) || found.warning && m[3] !=# 'warning')
          let found = {'warning': m[3] ==# 'warning', 'text': fnamemodify(m[1], ':t') . ' line ' . m[2] . ': ' . m[4]}
          if !found.warning | break | endif
        endif
      endfor
      if !empty(found)
        let item.text = 'In ' . found.text
        let item.type = found.warning ? 'W' : 'E'
      endif
    endif
  endfor
  return items
endfunction

" (without the code shown under each problem: a line of it with two colons, printf("a: %d b: %d"), was
" one more problem, on line 1; nor the compiler's warnings about its own options, which have no line:
" -march=native's "invalid feature combination" stood on line 1 of every file)
let s:Format = funcref('ale#handlers#gcc#HandleGCCFormat')
function! ale#handlers#gcc#HandleGCCFormat(buffer, lines) abort
  return s:Format(a:buffer, filter(copy(a:lines),
        \ 'v:val !~# "^\\s*\\d* | \\|^\\%([^: ]\\+: \\)\\=warning: " && v:val =~# ":\\d\\|\\<\\%(error\\|warning\\|note\\): "'))
endfunction
