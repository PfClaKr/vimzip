vim9script
# findfile()'s and finddir()'s way to say: from this folder up. They take a list with commas or blanks
# between: in "~/My Projects/x" nothing was found (its project, .clang-format,
# formatter settings, tsconfig.json), or that of the folder vim was in.
export def Up(dir: string): string
  return escape(dir, ' ,;') .. ';'
enddef
# The buffer of this file, or -1. bufnr() takes a name as a pattern: while b.ts was not open it gave
# lib.ts for "b.ts", and btn.tsx for "/x/btn.ts".
export def Buf(file: string): number
  var path = fnamemodify(file, ':p')
  var b = bufnr(path)
  if b > 0 && fnamemodify(bufname(b), ':p') ==# path
    return b
  endif
  var real = resolve(path)
  for info in getbufinfo()
    if info.name !=# '' && (info.name ==# path || resolve(info.name) ==# real)
      return info.bufnr
    endif
  endfor
  return -1
enddef
