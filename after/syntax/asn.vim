" /* block comments */
syn region asnComment start="/\*" end="\*/" contains=asnComment,@Spell
hi def link asnComment Comment
