" a # inside a word begins no comment
syn clear fishComment
syn match fishComment /\%(^\|[[:space:];|&()]\)\@1<=#.*/ contains=fishTodo,@Spell
