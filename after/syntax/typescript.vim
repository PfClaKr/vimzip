" a / after ++, -- or a ! that asserts divides
syn clear typescriptRegexpString
syn region typescriptRegexpString start=#\%(\%(++\|--\|[[:alnum:]_$)\]]!\)\s*\)\@9<!\%(\%(\<return\|\<typeof\|\<case\|\_[^)\]'"[:blank:][:alnum:]_$]\)\s*\)\@<=/\ze[^*/]# skip=#\\.\|\[\%(\\.\|[^]\\]\)\+\]# end=#/[dgimyusv]\{,8}#
      \ contains=typescriptRegexpCharClass,typescriptRegexpGroup,@typescriptRegexpSpecial oneline keepend extend
