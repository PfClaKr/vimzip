" a regular expression wherever a value is due, and the #! line
syn region javaScriptRegexpString start=+\%(\%([+]\{2}\|--\)\s*\)\@9<!\%([-,(=+:;?!&|~^<>%*[{]\s*\|=>\s*\|^\s*\|\<\%(return\|typeof\|case\|in\|of\|do\|else\|void\|delete\|throw\|await\|yield\)\s\+\)\@<=/\%([/*]\)\@!+
      \ skip=+\\.\|\[\%(\\.\|[^]\\]\)*\]+ end=+/[dgimsuvy]*+ contains=@htmlPreproc oneline
syn match javaScriptComment "\%^#!.*$"
" a string goes on after a \ at the line's end
syn region javaScriptStringS start=+'+ skip=+\\\\\|\\'\|\\$+ end=+'\|$+ contains=javaScriptSpecial,@htmlPreproc
syn region javaScriptStringD start=+"+ skip=+\\\\\|\\"\|\\$+ end=+"\|$+ contains=javaScriptSpecial,@htmlPreproc
