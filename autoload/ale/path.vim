" ALE's own file of this name, for which any file under /tmp was one it had written itself: in a
" project there a header's error was put on the .cpp's last line. Its own are in vim's folder there
runtime pack/vimzip/start/ale/autoload/ale/path.vim

let s:own = fnamemodify(tempname(), ':h') . '/'
function! ale#path#IsTempName(filename) abort
  return stridx(ale#path#Simplify(a:filename), s:own) == 0
endfunction
