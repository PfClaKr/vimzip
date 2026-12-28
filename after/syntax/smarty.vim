" {* comments *}, and strings in a tag
syn region smartyComment start="{\*" end="\*}" containedin=ALLBUT,smartyComment
syn region smartyString start=+"+ skip=+\\.+ end=+"+ contained containedin=smartyZone
syn region smartyString start=+'+ skip=+\\.+ end=+'+ contained containedin=smartyZone
hi def link smartyComment Comment
hi def link smartyString String
