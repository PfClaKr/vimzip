" block comments, and strings: a // in one began a comment
syn region stylusComment start="/\*" end="\*/" contains=cssTodo,@Spell
syn region stylusString start=+"+ skip=+\\.+ end=+"+ oneline containedin=stylusCssAttribute
syn region stylusString start=+'+ skip=+\\.+ end=+'+ oneline containedin=stylusCssAttribute
hi def link stylusString String
hi def link stylusComment Comment
