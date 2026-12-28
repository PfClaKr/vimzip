" (comments in a define too, indented)
syn match gdbComment "^\s*#.*" contained contains=@Spell containedin=gdbDefine,gdbMultilineCommand
