" the package of an import: import "base" Data.List
syn region hsString start=+"+ skip=+\\\\\|\\"+ end=+"+ contained containedin=hsImportGroup
