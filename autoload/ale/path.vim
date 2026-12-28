" ALE's own file of this name, for which any file under /tmp was one it had written itself: in a
" project there a header's error was put on the .cpp's last line. Its own are in vim's folder there
runtime pack/vimzip/start/ale/autoload/ale/path.vim

let s:own = fnamemodify(tempname(), ':h') . '/'
function! ale#path#IsTempName(filename) abort
  return stridx(ale#path#Simplify(a:filename), s:own) == 0
endfunction

" (a project's files, looked for from a file up: with findfile() and the path escaped for a command,
" nothing was found from a folder with one of ' # % [ { $ , ; | in its name, app/[id]/ too: the server
" did not start, or without the project's settings, and its own eslint was not used)
let s:NearestFile = funcref('ale#path#FindNearestFile')
let s:NearestDirectory = funcref('ale#path#FindNearestDirectory')
let s:NearestEither = funcref('ale#path#FindNearestFileOrDirectory')
def s:Upward(buffer: any, name: string, file: bool, folder: bool): string
  var dir = fnamemodify(fnamemodify(bufname(buffer), ':p'), ':h')
  while dir !=# ''
    var path = (dir ==# '/' ? '' : dir) .. '/' .. name
    if file && filereadable(path)
      return ale#path#Simplify(resolve(path))
    elseif folder && isdirectory(path)
      return ale#path#Simplify(resolve(path) .. '/')
    endif
    var up = fnamemodify(dir, ':h')
    if up ==# dir
      break
    endif
    dir = up
  endwhile
  return ''
enddef
function! ale#path#FindNearestFile(buffer, filename) abort
  return a:filename =~# '^/\|[*?[]' ? s:NearestFile(a:buffer, a:filename) : s:Upward(a:buffer, a:filename, v:true, v:false)
endfunction
function! ale#path#FindNearestDirectory(buffer, name) abort
  return a:name =~# '^/\|[*?[]' ? s:NearestDirectory(a:buffer, a:name) : s:Upward(a:buffer, a:name, v:false, v:true)
endfunction
function! ale#path#FindNearestFileOrDirectory(buffer, name) abort
  return a:name =~# '^/\|[*?[]' ? s:NearestEither(a:buffer, a:name) : s:Upward(a:buffer, a:name, v:true, v:true)
endfunction
