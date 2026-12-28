" // comments (Delphi, Free Pascal), and { ... } and (* ... *) that end by their own sign
syn clear pascalComment
syn region pascalComment start="(\*\$\@!" end="\*)" contains=pascalTodo,pascalSpaceError,@Spell
syn region pascalComment start="{\$\@!" end="}" contains=pascalTodo,pascalSpaceError,@Spell
syn match pascalComment "//.*$" contains=pascalTodo,pascalSpaceError,@Spell
