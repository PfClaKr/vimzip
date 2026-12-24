" fzf.vim's own file of this name. A line of a search result is path:line:column:text, and a path with
" a number between colons in it (log-12:30:45.txt) was cut there: a new, empty log-12 was opened.
runtime pack/vimzip/start/fzf.vim/autoload/fzf/vim.vim

let s:own = getscriptinfo({'name': 'fzf\.vim/autoload/fzf/vim\.vim$'})
if !empty(s:own) && exists('*<SNR>' . s:own[-1].sid . '_ag_to_qf')
  let s:name = '<SNR>' . s:own[-1].sid . '_ag_to_qf'
  let s:Parse = funcref(s:name)
  function! s:ToQf(line) abort
    let found = s:Parse(a:line)
    if filereadable(found.filename)
      return found
    endif
    let end = match(a:line, ':\d\+:', 0, 2)
    while end > 0
      let path = strpart(a:line, 0, end)
      if filereadable(path)
        let rest = s:Parse('x' . strpart(a:line, end))
        let rest.filename = &autochdir ? fnamemodify(path, ':p') : path
        return rest
      endif
      let end = match(a:line, ':\d\+:', end + 1)
    endwhile
    return found
  endfunction
  execute "function! " . s:name . "(line)\n  return " . expand('<SID>') . "ToQf(a:line)\nendfunction"
endif
