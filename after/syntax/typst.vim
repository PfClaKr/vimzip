" block comments nest, and an address holds no comment
syn clear typstCommentBlock typstCommentLine
syn region typstCommentBlock start="/\*" end="\*/" contains=typstCommentBlock,typstCommentTodo,@Spell
syn match typstCommentLine #:\@1<!//.*# contains=typstCommentTodo,@Spell
