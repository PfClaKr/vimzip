" one line of text typed into a popup (the settings' values and search, a stash's message): its text and
" the caret, a count of letters

" [text, caret, whether the key was one of typing]
function! vimzip#field#Key(text, caret, key) abort
  let [n, at] = [strchars(a:text), a:caret]
  let [left, right] = [strcharpart(a:text, 0, at), strcharpart(a:text, at)]
  if a:key ==# "\<BS>" || a:key ==# "\<C-h>"
    return [strcharpart(left, 0, max([0, at - 1])) . right, max([0, at - 1]), 1]
  elseif a:key ==# "\<Del>"
    return [left . strcharpart(right, 1), at, 1]
  elseif a:key ==# "\<C-u>"
    return [right, 0, 1]
  elseif a:key ==# "\<C-w>"
    let left = substitute(left, '\S*\s*$', '', '')
    return [left . right, strchars(left), 1]
  elseif index(["\<Left>", "\<Right>", "\<Home>", "\<End>", "\<C-a>", "\<C-e>"], a:key) >= 0
    let to = {"\<Left>": at - 1, "\<Right>": at + 1, "\<Home>": 0, "\<C-a>": 0}
    return [a:text, max([0, min([n, get(to, a:key, n)])]), 1]
  elseif a:key[0] !=# "\x80" && a:key =~# '^\p\+$'
    return [left . a:key . right, at + strchars(a:key), 1]
  endif
  return [a:text, at, 0]
endfunction

" the part of it with the caret in at most room cells: [shown, byte of the caret, its bytes]
function! vimzip#field#Show(text, caret, room) abort
  let [text, from] = [a:text . '_', 0]
  while from < a:caret && strwidth(strcharpart(text, from, a:caret - from + 1)) > a:room - (from > 0)
    let from += 1
  endwhile
  let lead = from ? '…' : ''
  let shown = lead . strcharpart(text, from)
  while strwidth(shown) > max([1, a:room])
    let shown = strcharpart(shown, 0, strchars(shown) - 1)
  endwhile
  return [shown, strlen(lead . strcharpart(text, from, a:caret - from)), strlen(strcharpart(text, a:caret, 1))]
endfunction

" a window's title with its keys, three blanks apart: on a narrow one those in the middle go, not the
" last, which says how to close it
function! vimzip#field#Title(title, room) abort
  let parts = split(a:title, '   ')
  while len(parts) > 2 && strwidth(join(parts, '   ')) > a:room
    call remove(parts, -2)
  endwhile
  return join(parts, '   ')
endfunction

" the cells a line of code takes, a tab to its next stop. Not by strdisplaywidth(): it counts what the
" window the cursor is in puts in where it wraps the line ('breakindent'), and strwidth() no tabs
function! vimzip#field#Cells(text) abort
  if stridx(a:text, "\t") < 0
    return strwidth(a:text)
  endif
  let [cells, parts] = [0, split(a:text, "\t", 1)]
  for part in parts[: -2]
    let cells += strwidth(part)
    let cells += &tabstop - cells % &tabstop
  endfor
  return cells + strwidth(parts[-1])
endfunction
