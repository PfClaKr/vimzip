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
" a build's problems: rustc and tsc count characters, gcc cells in the C and C++ files it named (clang,
" which ends with "2 errors generated.", bytes as vim)
function! vimzip#cols#build(items, lines) abort
  let gcc = -1
  let texts = {}
  for i in a:items
    let name = bufname(i.bufnr)
    let chars = name =~? '\.\%(rs\|[jt]sx\=\)$'
    if i.col < 2 || !(chars || name =~? '\.\%([ch]\|cc\|cpp\|cxx\|hh\|hpp\|hxx\|inl\)$')
      continue
    endif
    if !chars && gcc < 0
      let gcc = vimzip#cols#gcc($CC !=# '' ? split($CC)[0] : 'cc')
            \ && match(a:lines, '^\d\+ \%(warning\|error\)s\= .*\<generated\.') < 0
    endif
    if chars || gcc
      if !has_key(texts, name)
        let texts[name] = bufloaded(i.bufnr) ? getbufline(i.bufnr, 1, '$') : filereadable(name) ? readfile(name) : []
      endif
      let text = get(texts[name], i.lnum - 1, '')
      let i.col = chars ? max([1, byteidxcomp(text, i.col - 1) + 1]) : vimzip#cols#byte(text, i.col)
    endif
  endfor
endfunction
