" raw strings, and block comments that nest
syn region kdlString start=+\<r\=\z(#\+\)"+ end=+"\z1+
syn clear kdlComment
syn match kdlComment "//.*$" contains=kdlTodo,@Spell
syn region kdlComment start="/\*" end="\*/" contains=kdlComment,kdlTodo,@Spell
