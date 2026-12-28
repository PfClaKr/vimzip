" (a comment ends any line)
syn clear pamconfArgs
syn match pamconfArgs contained '\%([^[:blank:]#]\|\\#\)\S*' nextgroup=pamconfArgs,pamconfArgsLineCont skipwhite
syn match pamconfComment '\s\zs#.*' contains=pamconfTodo,@Spell
