" the package of an import: import "base" Data.List
syn region hsString start=+"+ skip=+\\\\\|\\"+ end=+"+ contained containedin=hsImportGroup
" [sql| a quasi quote |]: a lone " in it colored the rest
syn region hsQuasiQuote start="\[\%([[:alnum:]_'.]\+\)|\%([^]|]*<-\)\@!" end="|\]" keepend
hi def link hsQuasiQuote hsString
