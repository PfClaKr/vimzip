" comments nest
syn clear cfmlTagComment
syn region cfmlTagComment start="<!---" end="--->" contains=cfmlTagComment,@Spell
