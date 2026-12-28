" @comment{a} in one line went on over the entries after it
syn region bibComment2 start=/@Comment\s*{\ze[^{}]*}/ end=/}/ contains=@bibCommentContents nextgroup=bibEntry
