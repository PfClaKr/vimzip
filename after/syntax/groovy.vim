" /regex/ and $/ many lines /$, by what is before them: a / after a value divides
syn region groovyString start=+\%([-=(,\[{:;!&|?~+*%<>]\s*\|^\s*\|\<\%(return\|in\|case\)\s\+\)\@<=/\%([/*]\)\@!+ skip=+\\/+ end=+/+ oneline contains=groovySpecialChar,groovyRegexChar,groovyELExpr
syn region groovyString start=+\$/+ skip=+\$[$/]+ end=+/\$+ contains=groovyELExpr
