" x ? "a":"b": the first one is a string, no symbol
syn region rubyString matchgroup=rubyStringDelimiter start=+\%([[:alnum:]_)\]?!]\s*?\s*\)\@<="+ end=+"+ skip=+\\\\\|\\"+ contains=@rubyStringSpecial
" "a.class": no keyword. Vim's went over the line's end after "a.", where no state of the syntax can be kept: in a
" file with "Foo.new." / "  bar" in it, Enter took 0.7 s and gg=G 17 s
if hlexists('rubyKeywordAsMethod')
  syn clear rubyKeywordAsMethod
  syn match rubyKeywordAsMethod "\%(\%(\.\@1<!\.\)\|&\.\|::\)\s*\%([_[:lower:]][_[:alnum:]]*\|\%(BEGIN\|END\)\>\)" transparent contains=rubyDotOperator,rubyScopeOperator
  " (not below a comment that ends in a ".")
  syn match rubyKeywordAsMethod "\%(^[^#]*\%(\.\@1<!\.\|&\.\|::\)\s*\n\)\@<=\s\+\%([_[:lower:]][_[:alnum:]]*\|\%(BEGIN\|END\)\>\)" transparent contains=NONE
endif
