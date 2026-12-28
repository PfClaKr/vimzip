" raw and many-line strings, code in a string, and block comments that nest
syn region dartStrCode matchgroup=dartEscape start=+\${+ end=+}+ contained contains=dartStrCode,dartStrBraces,dart.*String,dartNumber,dartComment
syn region dartStrBraces start=+{+ end=+}+ contained transparent contains=dartStrCode,dartStrBraces,dart.*String,dartNumber
syn match dartEscape contained "\$\h\w*"
syn region dartDQString start=+"+ end=+"+ end=+$+ extend contains=dartEscape,dartStrCode,dartSpecialError,@Spell
syn region dartSQString start=+'+ end=+'+ end=+$+ extend contains=dartEscape,dartStrCode,dartSpecialError,@Spell
syn region dartDQString start=+"""+ end=+"""+ extend contains=dartEscape,dartStrCode,@Spell
syn region dartSQString start=+'''+ end=+'''+ extend contains=dartEscape,dartStrCode,@Spell
syn region dartRawString start=+\<r"+ end=+"+ end=+$+
syn region dartRawString start=+\<r'+ end=+'+ end=+$+
syn region dartRawString start=+\<r"""+ end=+"""+
syn region dartRawString start=+\<r'''+ end=+'''+
hi def link dartRawString String
syn clear dartComment
syn region dartComment start="/\*" end="\*/" contains=dartComment,dartTodo,@Spell
