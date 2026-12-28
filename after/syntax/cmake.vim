" [=[ text ]=], as it stands
syn region cmakeBracketString start="\[\z(=*\)\[" end="\]\z1\]" containedin=cmakeArguments
hi def link cmakeBracketString String
