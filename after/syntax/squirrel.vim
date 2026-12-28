" @"..." ends at its quote, wherever that is ("" is one)
syn clear squirrelMultiString
syn region squirrelMultiString start=+@"+ skip=+""+ end=+"+
syn match squirrelShComment "#.*$"
