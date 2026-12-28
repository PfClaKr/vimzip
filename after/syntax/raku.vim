" a #`( comment ) with others in it ends at its own bracket
syn clear rakuBracketComment
syn region rakuBracketComment matchgroup=rakuBracketComment start="#[`|=](" end=")" contains=rakuAttention,rakuCommentParen
syn region rakuBracketComment matchgroup=rakuBracketComment start="#[`|=]\[" end="\]" contains=rakuAttention,rakuCommentParen
syn region rakuBracketComment matchgroup=rakuBracketComment start="#[`|=]{" end="}" contains=rakuAttention,rakuCommentParen
syn region rakuBracketComment matchgroup=rakuBracketComment start="#[`|=]<" end=">" contains=rakuAttention,rakuCommentParen
syn region rakuBracketComment matchgroup=rakuBracketComment start="#[`|=]«" end="»" contains=rakuAttention
syn region rakuBracketComment matchgroup=rakuBracketComment start="#[`|=]\z([[({<]\{2,}\)" end="\%(\]\|)\|}\|>\)\{2,}" contains=rakuAttention
syn region rakuCommentParen start="(" end=")" contained transparent contains=rakuCommentParen
syn region rakuCommentParen start="\[" end="\]" contained transparent contains=rakuCommentParen
syn region rakuCommentParen start="{" end="}" contained transparent contains=rakuCommentParen
syn region rakuCommentParen start="<" end=">" contained transparent contains=rakuCommentParen
" \' in a regex begins no string
syn clear rakuStringSQ
syn region rakuStringSQ matchgroup=rakuQuote start="\\\@1<!'" skip="\\\@1<!\\'" end="'" contains=@rakuInterp_q,rakuEscQuote keepend extend
syn clear rakuStringDQ
syn region rakuStringDQ matchgroup=rakuQuote start=+\\\@1<!"+ skip=+\\\@1<!\\"+ end=+"+ contains=@rakuInterp_qq,rakuEscDoubleQuote keepend extend
