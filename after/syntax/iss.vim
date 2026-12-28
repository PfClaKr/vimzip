" the [Code] section is Pascal
let s:own = b:current_syntax
unlet b:current_syntax
syn include @issPascal syntax/pascal.vim
let b:current_syntax = s:own
syn region issCode matchgroup=issSection start="^\[Code\]" end="^\ze\[\a\+\]\s*$" contains=@issPascal
