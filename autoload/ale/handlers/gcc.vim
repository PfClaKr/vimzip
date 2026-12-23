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
