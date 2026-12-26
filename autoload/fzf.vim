" fzf's fzf#run(), with vimzip's settings for as long as a list starts (vimrc, s:FzfRun)
" (in a file of this name: vim lets a function called fzf#... be made nowhere else, E746)
if exists('*fzf#run') && !exists('s:Run')
  let s:Run = funcref('fzf#run')
  function! fzf#run(...) abort
    return VimzipFzfRun(s:Run, a:000)
  endfunction
endif
