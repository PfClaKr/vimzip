" a name before => is a string: (s => 1, y => 2, q => 3) began a substitution
syn match perlHashKey "\<\%(-\=\h\w*\)\ze\s*=>"
hi def link perlHashKey perlString
