" a # inside quotes begins no comment
syn clear muttrcComment
syn match muttrcComment "\%(^\|\s\)\@1<=#.*$" contains=@Spell
syn region muttrcQuoted start=+"+ skip=+\\.\|\\$+ end=+"+ contains=muttrcEscape
syn region muttrcQuoted start=+'+ skip=+\\$+ end=+'+
hi def link muttrcQuoted String
