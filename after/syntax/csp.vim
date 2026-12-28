" block comments nest
syn clear cspComment
syn region cspComment start="--" end="$" contains=cspTodo,cspOldRttComment,cspSdlRttComment keepend
syn region cspComment start="{-" end="-}" contains=cspTodo,cspComment
