" a / after a value divides
syn clear awkSearch
syn region awkSearch oneline start="\%([[:alnum:]_)\]"$][[:blank:]]*\)\@<!/\%([=*]\)\@!" start="\<\%(return\|print\|case\|in\)[[:blank:]]*\zs/" skip="\\\\\|\\/\|\[[^]]*\]" end="/" contains=awkBrackets,awkRegExp,awkSpecialCharacter
