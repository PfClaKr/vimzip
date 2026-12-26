" files by their address: vim scp://host//etc/hosts, :e https://..., file:///home/me/x.py. The part of
" vim's netrw for it is read when one is opened (vimzip leaves netrw out, the tree shows folders): each
" was a new, empty file of that name
function! s:Load() abort
  if exists('*netrw#Nread')
    return
  endif
  unlet! g:loaded_netrw
  let &runtimepath .= ',' . escape($VIMRUNTIME . '/pack/dist/opt/netrw', '\,')
  let g:netrw_silent = get(g:, 'netrw_silent', 1)
  let g:netrw_dirhistmax = 0
  runtime autoload/netrw.vim
endfunction
function! vimzip#net#File(url) abort
  let file = substitute(a:url, '^file://\%(localhost\)\=\|[?#].*$', '', 'g')
  return substitute(file, '\%(%\x\x\)\+', '\=join(blob2str(eval("0z" . substitute(submatch(0), "%", "", "g"))), "\n")', 'g')
endfunction
function! vimzip#net#Read(url) abort
  if a:url =~# '^file://'
    let [b, file] = [bufnr(''), vimzip#net#File(a:url)]
    setlocal bufhidden=wipe nobuflisted
    execute 'keepalt edit' fnameescape(file)
    return
  endif
  call s:Load()
  let b:vimzip_net = 1
  silent doautocmd BufReadPre
  try
    call netrw#Nread(2, a:url)
  catch
    let error = substitute(v:exception, '^Vim(\a\+):', '', '')
  endtry
  setlocal nomodified
  if line('$') == 1 && getline(1) ==# '' || exists('error')
    " (typed in and saved, it took the place of the one there)
    setlocal readonly
    call timer_start(0, {-> VimzipSay('Not read, or empty: ' . a:url . (exists('error') ? ' (' . error . ')' : ''), 'WarningMsg')})
  endif
  if a:url =~# '^https\=://'
    setlocal readonly
  endif
  silent doautocmd BufReadPost
endfunction
function! vimzip#net#Put(url) abort
  if a:url =~# '^file://'
    execute 'read' fnameescape(vimzip#net#File(a:url))
    return
  endif
  call s:Load()
  call netrw#Nread(1, a:url)
endfunction
function! vimzip#net#Write(url) abort
  call s:Load()
  silent doautocmd BufWritePre
  " (all lines: a function with a range writes the cursor's line alone without one)
  %call netrw#NetWrite(a:url)
  if v:shell_error
    setlocal modified
    call timer_start(0, {-> VimzipSay('Not saved: ' . a:url, 'ErrorMsg')})
    return
  endif
  setlocal nomodified
  silent doautocmd BufWritePost
  call VimzipSay('Saved ' . a:url)
endfunction
