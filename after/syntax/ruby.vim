" x ? "a":"b": the first one is a string, no symbol
syn region rubyString matchgroup=rubyStringDelimiter start=+\%([[:alnum:]_)\]?!]\s*?\s*\)\@<="+ end=+"+ skip=+\\\\\|\\"+ contains=@rubyStringSpecial
