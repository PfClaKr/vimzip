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

" the keys at the top of a list, written as everywhere in vimzip: Ctrl+x, not C-X
if !empty(s:own) && exists('*<SNR>' . s:own[-1].sid . '_build_hint')
  let s:hint = '<SNR>' . s:own[-1].sid . '_build_hint'
  let s:Hint = funcref(s:hint)
  function! s:Keys(...) abort
    let text = substitute(call(s:Hint, a:000), '\C\%(\<\|\e\[[0-9;]*m\)\zs\%([CAS]-\)\+\a\>',
          \ {m -> substitute(substitute(substitute(m[0], 'C-', 'Ctrl+', ''), 'A-', 'Alt+', ''), '\%(+\|S-\)\zs\a$', '\l&', '')}, 'g')
    for [from, to] in [['Show', 'show'], ['Open', 'open'], ['HSplit', 'below'], ['VSplit', 'beside'], ['Select/deselect all', 'all / none']]
      let text = substitute(text, '\C\<' . escape(from, '/') . '\>', to, 'g')
    endfor
    " (what is asked for most first: the end is cut on a narrow list)
    let keys = split(text, '  ')
    return join(sort(keys, {a, b -> s:Rank(a) - s:Rank(b)}), '  ')
  endfunction
  function! s:Rank(key) abort
    return a:key =~# 'open$' ? 0 : a:key =~# '\%(beside\|below\)$' ? 1 : 2
  endfunction
  execute "function! " . s:hint . "(...)\n  return call('" . expand('<SID>') . "Keys', a:000)\nendfunction"
endif

" and the file beside the list: preview.sh cuts the name at its first : ("File not found log-12"). Such
" a file is given to it as an open one, with its line.
let s:Preview = funcref('fzf#vim#with_preview')
let s:with_colon = join(['p=$1; shift; case $1 in --tag) ;; *:*) r=$1; f=; [ -f "$1" ] && f=$1 r=;',
      \ 'while [ "$r" ]; do f=$f${r%%:*}; [ -f "$f" ] && break; [ "$r" = "${r#*:}" ] && break; r=${r#*:}; f=$f:; done;',
      \ 'case $f in *:*) if [ -f "$f" ]; then l=; [ "$f" = "$1" ] || { l=${1#"$f"}; l=${l#:}; l=:${l%%:*}; };',
      \ 'exec "$0" "$p" "/dev/fd/3$l" 3<"$f"; fi;; esac;; esac; exec "$0" "$p" "$@"'], ' ')
let s:no_bash = expand('<sfile>:p:h') . '/preview.sh'
function! fzf#vim#with_preview(...) abort
  let own = get(get(g:, 'fzf_vim', {}), 'preview_bash', '') !=# '' || executable('bash')
  if !own
    let g:fzf_vim = extend(get(g:, 'fzf_vim', {}), {'preview_bash': exepath('sh')})
  endif
  let spec = call(s:Preview, a:000)
  if get(get(g:, 'fzf_vim', {}), 'preview_bash', '') ==# exepath('sh') && type(get(spec, 'options', 0)) == v:t_list
    call map(spec.options, {_, o -> substitute(o, '^\S* \zs\S*/preview\.sh\S*', {-> fzf#shellescape(s:no_bash)}, '')})
  endif
  if type(get(spec, 'options', 0)) == v:t_list
    let i = index(spec.options, '--preview') + 1
    if i > 0 && get(spec.options, i, '') =~# '^\S*bash '
      let bash = matchstr(spec.options[i], '^\S* ')
      let spec.options[i] = bash . "-c '" . s:with_colon . "' " . spec.options[i]
    endif
  endif
  return spec
endfunction
