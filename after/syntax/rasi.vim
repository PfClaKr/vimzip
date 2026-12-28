" (a comment after a value took the colors off it, and "a//b" was one)
syn match rasiProperty transparent '^\s*[^[:blank:]/]\S*\s*:.*;\s*\%(//.*\|/\*.*\)\=$' keepend contained contains=rasiPropertyId,rasiInvPropertyId,rasiPropertyVal,rasiComment,rasiCommentL
syn match rasiPropertyVal ':\s*[^;]\+;\ze\s*\%(//.*\|/\*.*\)\=$'ms=s+1,hs=s+1 contained contains=@rasiPropertyVals
syn cluster rasiSectionContent add=rasiString
syn region rasiString start=+"+ skip=+\\"+ end=+"+ oneline contained containedin=rasiThemeSectionContent
