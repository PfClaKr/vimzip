" what follows <<EOF in its line is code
syn match zshHereDocRest /\%(<<-\=\s*\%(\\\=\w\+\|"[^"]*"\|'[^']*'\)\)\@<=\s\+[|&;<>].*$/ contained containedin=zshHereDoc contains=TOP,zshHereDocRest
