" ALE's own file of this name. The matches of :lvimgrep, :lgrep, :Gllog were replaced by the problems of
" the first file they led to, and :lnext went on in those: a window's list that is not ALE's stays
" (ALE's has a file's path for a title, theirs the command)
runtime pack/vimzip/start/ale/autoload/ale/list.vim

let s:Set = funcref('ale#list#SetLists')
function! ale#list#SetLists(buffer, loclist) abort
  if g:ale_set_loclist && !g:ale_set_quickfix
    for id in win_findbuf(str2nr(a:buffer))
      let own = getloclist(id, {'title': 0, 'size': 0})
      if own.size > 0 && own.title =~# '^[^/]'
        return
      endif
    endfor
  endif
  call s:Set(a:buffer, a:loclist)
endfunction
