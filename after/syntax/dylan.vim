" block comments nest, and a character may be an escape
syn clear dylanComment
syn match dylanComment "//.*" contains=@Spell
syn region dylanComment start="/\*" end="\*/" contains=dylanComment
syn match dylanCharacter "'\\\%(<\x\+>\|.\)'"
