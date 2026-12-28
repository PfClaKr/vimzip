" #"{" and #"^"" are characters: they began a string
syn match rebolCharacter +#"\%(\^([^)]*)\|\^.\|[^"^]\)"+
