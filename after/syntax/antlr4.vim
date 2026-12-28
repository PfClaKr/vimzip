" what a rule takes literally: '//' began a comment
syn region antlr4String start=+'+ skip=+\\.+ end=+'+ oneline
syn region antlr4Set start=+\[+ skip=+\\.+ end=+\]+ oneline
hi def link antlr4String String
hi def link antlr4Set String
