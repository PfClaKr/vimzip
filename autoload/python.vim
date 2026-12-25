" Vim's own file of this name, with a line's indent worked out by a compiled function
source $VIMRUNTIME/autoload/python.vim

let s:Slow = funcref('python#GetIndent')
function! python#GetIndent(lnum, ...) abort
  " (with a function given, as bitbake's files have it, brackets not looked for, or a very long line
  " near: vim's own)
  if a:0 || g:python_indent.disable_parentheses_indenting || a:lnum != v:lnum
        \ || max(map(getline(max([1, a:lnum - 50]), a:lnum), 'len(v:val)')) > 2000
    return call(s:Slow, [a:lnum] + a:000)
  endif
  return vimzip#pyindent#Indent(a:lnum)
endfunction
