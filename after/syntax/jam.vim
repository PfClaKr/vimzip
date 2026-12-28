" # begins a comment after a blank, not only at a line's start
syn match jamCommentL2 "\%(\s\)\@1<=#.*$" contains=@jamCommentGroup
