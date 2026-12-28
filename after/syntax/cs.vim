" $@"..." and @$"...": a backslash is one, "" a quote
syn region csInterVerbatimString matchgroup=csQuote start=+\$@"+ start=+@\$"+ skip=+""+ end=+"+ extend contains=csInterpolation,csEscapedInterpolation,@Spell
