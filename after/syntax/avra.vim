" (AVR's assemblers take C's comments too)
syn match avraComment "//.*"
syn region avraComment start="/\*" end="\*/"
syn match avraString "'\%(\\.\|[^\\']\)'"
hi! def link avraComment Comment
