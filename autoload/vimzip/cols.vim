" The columns of a build's problems as vim's bytes: gcc 11 and later count screen cells, a tab to the next 8 and
" a Hangul letter 2 (clang bytes, and gcc too where it reads the file from ALE)
let s:gcc = {}
function! vimzip#cols#gcc(exe) abort
  if !has_key(s:gcc, a:exe)
    let out = executable(a:exe) ? system(shellescape(a:exe) . ' --version') : ''
    let s:gcc[a:exe] = out =~# 'Free Software Foundation' && str2nr(matchstr(out, ') \zs\d\+')) >= 11
  endif
  return s:gcc[a:exe]
endfunction
function! vimzip#cols#byte(text, col) abort
  if a:col < 2 || a:text !~# '[^\x20-\x7e]'
    return a:col
  endif
  let [at, cell] = [0, 0]
  for ch in split(a:text, '\zs')
    let cell += ch ==# "\t" ? 8 - cell % 8 : strdisplaywidth(ch)
    if cell >= a:col
      return at + 1
    endif
    let at += len(ch)
  endfor
  return at + a:col - cell
endfunction
" a build's problems, in the C and C++ files gcc named (clang ends with "2 errors generated.")
function! vimzip#cols#build(items, lines) abort
  let c = filter(copy(a:items), 'bufname(v:val.bufnr) =~? "\\.\\%([ch]\\|cc\\|cpp\\|cxx\\|hh\\|hpp\\|hxx\\|inl\\)$"')
  if empty(c) || !vimzip#cols#gcc($CC !=# '' ? split($CC)[0] : 'cc') || match(a:lines, '^\d\+ \%(warning\|error\)s\= .*\<generated\.') >= 0
    return
  endif
  let texts = {}
  for i in c
    if !has_key(texts, i.bufnr)
      let texts[i.bufnr] = bufloaded(i.bufnr) ? getbufline(i.bufnr, 1, '$') : filereadable(bufname(i.bufnr)) ? readfile(bufname(i.bufnr)) : []
    endif
    let i.col = vimzip#cols#byte(get(texts[i.bufnr], i.lnum - 1, ''), i.col)
  endfor
endfunction
