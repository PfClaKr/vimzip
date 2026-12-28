" /a regular expression/ where a value is due; code in a string may hold strings
syn region swiftRegex start=+\%([=(,\[{:&|]\s*\|^\s*\|\<\%(return\|in\)\s\+\)\@<=/\%([/* ]\)\@!+ skip=+\\.+ end=+/+ oneline
syn region swiftInterpolationParens transparent start=/(/ end=/)/ contained containedin=swiftInterpolationRegion contains=TOP
hi def link swiftRegex String
" ##"..."## and more: up to the same count of #
syn region swiftString start=/\z(##\+\)"/ end=/"\z1/
syn region swiftString start=/\z(#\+\)"""/ end=/"""\z1/
