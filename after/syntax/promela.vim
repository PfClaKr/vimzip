syn region promelaString start=+"+ skip=+\\.+ end=+"+
syn match promelaString "'\%(\\.\|[^\\']\)'"
