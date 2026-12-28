" block comments nest
syn clear watComment
syn region watComment start=";;" end="$"
syn region watComment start="(;;\@!" end=";)" contains=watComment
