" ALE's own file of this name, without going over gcc's output twice more, 0.1 ms a line, for problems
" in headers and inlined functions when it names none
runtime pack/vimzip/start/ale/autoload/ale/handlers/gcc.vim

let s:All = funcref('ale#handlers#gcc#HandleGCCFormatWithIncludes')
function! ale#handlers#gcc#HandleGCCFormatWithIncludes(buffer, lines) abort
  return match(a:lines, ' inlined from \|^In file included from') < 0
        \ ? ale#handlers#gcc#HandleGCCFormat(a:buffer, a:lines) : s:All(a:buffer, a:lines)
endfunction
