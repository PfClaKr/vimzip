" a comment after a command
syn match dosbatchRemComment "\c\%(&\s*\)\@<=@\=rem\>.*$" contains=dosbatchTodo,@Spell containedin=dosbatchString
