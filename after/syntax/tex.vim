" addresses take a % as it is, and what the comment package leaves out is a comment
syn region texZone start="\\\%(url\|path\|nolinkurl\)\s*{" end="}"
syn region texZone matchgroup=texStatement start="\\href\s*{" end="}"
syn region texZone start="\\lstinline\%(\[[^]]*\]\)\=\z([^\ta-zA-Z[]\)" end="\z1"
syn region texZone start="\\mintinline\%(\[[^]]*\]\)\={[^}]*}\z([^\ta-zA-Z{]\)" end="\z1"
syn region texCommentEnv matchgroup=texComment start="\\begin{comment}" end="\\end{comment}" contains=@Spell
hi def link texCommentEnv texComment
