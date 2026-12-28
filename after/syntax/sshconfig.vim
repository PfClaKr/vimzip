" Host a # a comment
syn clear sshconfigHostPort
syn match sshconfigHostPort "\<\%(\d\{1,3}\.\)\{3}\d\{1,3}\%(:\d\+\)\?\>"
syn match sshconfigHostPort "\<\%([-a-zA-Z0-9]\+\.\)\+[-a-zA-Z0-9]\{2,}\%(:\d\+\)\?\>"
syn match sshconfigHostPort "\<\%(\x\{,4}:\)\+\x\{,4}[:/]\d\+\>"
syn match sshconfigHostPort "\c\%(\<Host\%(name\)\= \+\)\@<=[^#[:blank:]]\%(\s*[^#[:blank:]]\+\|\S\@<=#\+\)*"
