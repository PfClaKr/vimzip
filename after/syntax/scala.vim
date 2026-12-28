" block comments nest; in """...""" and raw"..." a backslash is one
syn clear scalaMultilineComment
syn region scalaMultilineComment start="/\*" end="\*/" contains=scalaMultilineComment,scalaDocLinks,scalaParameterAnnotation,scalaCommentAnnotation,scalaTodo,scalaCommentCodeBlock,@Spell fold
syn region scalaTripleString start=/"""/ end=/"""\ze\%([^"]\|$\)/ contains=scalaUnicodeChar
syn region scalaIString matchgroup=scalaInterpolationBrackets start=/\<raw"\%("\)\@!/ end=/"/ contains=scalaInterpolation,scalaInterpolationB
