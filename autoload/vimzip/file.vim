vim9script
# findfile()'s and finddir()'s way to say: from this folder up. They take a list with commas or blanks
# between: in "~/My Projects/x" nothing was found (its project, .clang-format,
# formatter settings, tsconfig.json), or that of the folder vim was in.
export def Up(dir: string): string
  return escape(dir, ' ,;') .. ';'
enddef
