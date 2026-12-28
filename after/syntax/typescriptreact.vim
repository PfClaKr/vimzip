" a / after ++, -- or a ! that asserts divides
syn clear typescriptRegexpString
syn region typescriptRegexpString start=#\%(\%(++\|--\|[[:alnum:]_$)\]]!\)\s*\)\@9<!\%(\%(\<return\|\<typeof\|\<case\|\_[^)\]'"[:blank:][:alnum:]_$]\)\s*\)\@<=/\ze[^*/]# skip=#\\.\|\[\%(\\.\|[^]\\]\)\+\]# end=#/[dgimyusv]\{,8}#
      \ contains=typescriptRegexpCharClass,typescriptRegexpGroup,@typescriptRegexpSpecial oneline keepend extend
" <T,>(a: T) => and <T extends A>(...) open no tag
syn clear tsxRegion
syn region tsxRegion start=+<\_s*\z([a-zA-Z1-9\$_-]\+\(\.\k\+\)*\)\%(\s*,\|\s\+\%(extends\|=\)\s\)\@!+ skip=+<!--\_.\{-}-->+ end=+</\_s*\z1>+ matchgroup=tsxCloseString end=+\*\@1<!/>+
      \ fold contains=tsxRegion,tsxCloseString,tsxCloseTag,tsxTag,tsxCommentInvalid,tsxFragment,tsxEscJs,@Spell keepend extend
" <Table<Row> a="b">: the types end no tag
syn region tsxTypeArgs start=+\%(<\u[[:alnum:]_.$]*\)\@60<=<+ end=+>+ contained containedin=tsxTag contains=tsxTypeArgs,@typescriptType,typescriptString
