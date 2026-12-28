" a string in a comment may hold the comment's end
syn region ocamlCommentString start=+"+ skip=+\\.+ end=+"+ contained containedin=ocamlComment contains=@Spell
syn match ocamlCommentString +'"'+ contained containedin=ocamlComment
hi def link ocamlCommentString ocamlComment
