" ' after a value transposes, and /* block comments */
syn clear scilabString
syn region scilabString start=+\%([[:alnum:]_)\]}'.]\)\@1<!'+ skip=+''\|""+ end=+['"]+ oneline
syn region scilabString start=+"+ skip=+""\|''+ end=+["']+ oneline
syn region scilabComment start="/\*" end="\*/" contains=scilabTodo
