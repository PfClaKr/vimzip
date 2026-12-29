" Snippets, as VSCode's: a name (for, main ...), Tab, and its code is there; Tab goes on to the next
" blank, Shift+Tab back. Ours are in langs.snippets, one's own in ~/.config/vimzip/snippets and the
" project's .vscode/*.code-snippets, both in VSCode's format. g:vimzip_snippets = 0 turns them off
let s:dir = expand('<sfile>:p:h')
let s:own = g:vimzip_home . '/.config/vimzip/snippets'

" ─── which there are ─────────────────────────────────────────────────────────────────────────────
" {file type: [{name, what, body, ours, line}, ...]}; line: only as the first thing in a line
function! s:Ours() abort
  if exists('s:ours')
    return s:ours
  endif
  let [s:ours, types, last] = [{}, [], {}]
  for l in readfile(s:dir . '/langs.snippets')
    if l =~# '^= '
      let types = split(l[2 :])
    elseif l[0] ==# "\t" || l ==# ''
      if !empty(last)
        call add(last.body, l[1 :])
      endif
    elseif l[0] !=# '"'
      let [all, inline, name, what; _] = matchlist(l, '^\(+\=\)\(\S\+\)\s*\(.*\)$')
      let last = {'name': name, 'what': what, 'body': [], 'ours': 1, 'line': inline ==# ''}
      for t in types
        let s:ours[t] = add(get(s:ours, t, []), last)
      endfor
    endif
  endfor
  for list in values(s:ours)
    for one in list
      while !empty(one.body) && one.body[-1] ==# ''
        call remove(one.body, -1)
      endwhile
    endfor
  endfor
  return s:ours
endfunction

" VSCode's names of the languages that vim calls something else
let s:ids = {'sh': ['shellscript'], 'bash': ['shellscript', 'sh'], 'zsh': ['shellscript', 'sh'], 'cs': ['csharp'], 'make': ['makefile'],
      \ 'ps1': ['powershell'], 'tex': ['latex'], 'objc': ['objective-c'], 'objcpp': ['objective-cpp'], 'gitcommit': ['git-commit'],
      \ 'text': ['plaintext'], '': ['plaintext'], 'dosbatch': ['bat'], 'eruby': ['erb'], 'pug': ['jade'], 'vb': ['vb']}
function! s:Types() abort
  let types = split(&filetype, '\.')
  return empty(types) ? [''] : types
endfunction
" JSON with comments and commas after the last one, as VSCode reads it
function! s:Json(text) abort
  let string = '"\%(\\.\|[^"\\]\)*"'
  let text = substitute(a:text, string . '\|//[^\n]*\|/\*\_.\{-}\*/', '\=submatch(0)[0] ==# "/" ? "" : submatch(0)', 'g')
  let text = substitute(text, string . '\|,\ze\_s*[]}]', '\=submatch(0) ==# "," ? "" : submatch(0)', 'g')
  return json_decode(text)
endfunction
let s:files = {}  " path: {time, all: [snippet, ...]}
function! s:File(path) abort
  let time = getftime(a:path) . ' ' . getfsize(a:path)
  if get(get(s:files, a:path, {}), 'time', '') ==# time
    return s:files[a:path].all
  endif
  let all = []
  try
    for [key, one] in items(s:Json(join(readfile(a:path), "\n")))
      if type(one) != v:t_dict || !has_key(one, 'body')
        continue
      endif
      let prefix = get(one, 'prefix', '')
      let what = get(one, 'description', key)
      let body = type(one.body) == v:t_list ? join(one.body, "\n") : one.body
      for name in type(prefix) == v:t_list ? prefix : [prefix]
        call add(all, {'name': name, 'what': type(what) == v:t_list ? join(what) : what, 'body': split(body, "\n", 1),
              \ 'ours': 0, 'line': 0, 'scope': split(get(one, 'scope', ''), '\s*,\s*')})
      endfor
    endfor
  catch
    let all = []
    let text = 'Snippets not read, ' . fnamemodify(a:path, ':~') . ': ' . substitute(v:exception, '^Vim\%((\a\+)\)\=:', '', '')
    call timer_start(0, {-> execute('echohl WarningMsg | echo strcharpart(' . string(text) . ', 0, &columns - 12) | echohl None', '')})
  endtry
  let s:files[a:path] = {'time': time, 'all': all}
  return all
endfunction
" those for this file: one's own first, and in place of ours of the same name
function! s:All() abort
  let [ids, ours, all] = [[], [], []]
  for t in s:Types()
    let ids += [t] + get(s:ids, t, [])
    let ours += get(s:Ours(), t, [])
  endfor
  let files = map(filter(copy(ids), 'v:val !=# ""'), 's:own . "/" . v:val . ".json"')
        \ + glob(s:own . '/*.code-snippets', 1, 1) + glob('.vscode/*.code-snippets', 1, 1)
  for f in filter(files, 'filereadable(v:val)')
    let all += filter(copy(s:File(fnamemodify(f, ':p'))), {_, s -> empty(s.scope) || indexof(s.scope, {_, id -> index(ids, id) >= 0}) >= 0})
  endfor
  let names = {}
  for one in all
    let names[' ' . one.name] = 1
  endfor
  return all + filter(copy(ours), '!has_key(names, " " . v:val.name)')
endfunction

" whether it can stand there: a word of its own, and ours not in a comment, a string or a line's middle
function! s:Fits(one, lead) abort
  if a:one.name =~# '^\k' ? a:lead =~# '\k$' : a:lead !~# '\%(^\|\s\)$'
    return 0
  endif
  return !a:one.ours || (a:one.line ? a:lead =~# '^\s*$' : a:lead !~# '\%(\.\|->\|::\|[$@\\-]\)$')
endfunction
function! s:InText(col) abort
  return synIDattr(synIDtrans(synID(line('.'), a:col, 1)), 'name') =~# '^\%(Comment\|String\)$'
endfunction
function! s:Before() abort
  return strpart(getline('.'), 0, col('.') - 1)
endfunction
" the longest name that ends at the cursor
function! s:Find() abort
  let [before, best] = [s:Before(), {}]
  if before !~# '\S$'
    return best
  endif
  for one in s:All()
    let at = len(before) - len(one.name)
    if one.name !=# '' && at >= 0 && strpart(before, at) ==# one.name && len(one.name) > len(get(best, 'name', ''))
          \ && s:Fits(one, strpart(before, 0, at))
      let best = one
    endif
  endfor
  return !empty(best) && best.ours && s:InText(len(before)) ? {} : best
endfunction

" ─── what a body means ───────────────────────────────────────────────────────────────────────────
" a list of {s: text} and blanks {n: number, c: what is in it, a list again, o: choices, x: transform}
function! s:Parse(text) abort
  let [s:in, s:i] = [a:text, 0]
  let nodes = s:Nodes(0)
  let all = s:Blanks(nodes, [])
  if indexof(all, 'v:val.n == 0') < 0
    call add(nodes, {'n': 0, 'c': []})
  endif
  " (of several with one number the first with a text in it is typed in, the others follow it)
  let main = {}
  for b in all
    if !has_key(b, 'x') && (!has_key(main, b.n) || empty(main[b.n].c) && !empty(b.c))
      let main[b.n] = b
    endif
  endfor
  for b in all
    if get(main, b.n, {}) isnot b
      let b.copy = 1
    endif
  endfor
  return nodes
endfunction
function! s:Blanks(nodes, all) abort
  for n in a:nodes
    if has_key(n, 'n')
      call add(a:all, n)
      call s:Blanks(n.c, a:all)
    endif
  endfor
  return a:all
endfunction
function! s:Take(pattern) abort
  let m = matchstr(s:in, '^\%(' . a:pattern . '\)', s:i)
  let s:i += len(m)
  return m
endfunction
function! s:Nodes(inner) abort
  let nodes = []
  while s:i < len(s:in)
    let text = s:Take('[^\\$}]\+')
    if text ==# ''
      let ch = s:in[s:i]
      if ch ==# '}' && a:inner
        let s:i += 1
        break
      elseif ch ==# '$'
        let [from, got] = [s:i, s:Dollar()]
        if type(got) == v:t_list
          let nodes += got
          continue
        endif
        let s:i = from
      elseif ch ==# '\' && s:in[s:i + 1] =~# '[\\$}]'
        let s:i += 1
      endif
      let text = s:in[s:i]
      let s:i += 1
    endif
    call add(nodes, {'s': text})
  endwhile
  return nodes
endfunction
" $1, ${1:text}, ${1|a,b|}, ${1/find/put/}, and the same with a variable's name; 0: only a $
function! s:Dollar() abort
  let s:i += 1
  let open = s:Take('{') !=# ''
  let name = s:Take('\d\+\|\h\w*')
  if name ==# ''
    return 0
  endif
  let blank = name =~# '^\d' ? {'n': str2nr(name), 'c': []} : {}
  let ch = open ? s:Take('[}:|/]') : '}'
  if ch ==# ':'
    let inside = s:Nodes(1)
  elseif ch ==# '|' && !empty(blank)
    let list = s:Take('\%(\\.\|[^|\\]\)*')
    if s:Take('|}') ==# ''
      return 0
    endif
    let blank.o = map(split(list, '\%(\\.\|[^\\,]\)*\zs,', 1), {_, v -> substitute(v, '\\\([\\,|]\)', '\1', 'g')})
    let inside = [{'s': blank.o[0]}]
  elseif ch ==# '/'
    let x = {'find': s:Take('\%(\\.\|[^/\\]\)*')}
    let s:i += 1
    let x.put = s:Take('\%(\\.\|\${[^}]*}\|[^/\\]\)*')
    let s:i += 1
    let x.flags = s:Take('\a*')
    if s:Take('}') ==# ''
      return 0
    endif
    let inside = []
  elseif ch ==# '}'
    let inside = []
  else
    return 0
  endif
  if !empty(blank)
    let blank.c = inside
    if exists('x')
      let blank.x = x
    endif
    return [blank]
  endif
  let value = s:Variable(name)
  if value is v:null
    return [{'s': empty(inside) ? name : s:Text(inside)}]
  elseif value ==# '' && !empty(inside)
    return inside
  endif
  return [{'s': exists('x') ? s:Transform(value, x) : value}]
endfunction

function! s:Variable(name) abort
  let path = expand('%:p')
  let days = {'CURRENT_YEAR': '%Y', 'CURRENT_YEAR_SHORT': '%y', 'CURRENT_MONTH': '%m', 'CURRENT_MONTH_NAME': '%B',
        \ 'CURRENT_MONTH_NAME_SHORT': '%b', 'CURRENT_DATE': '%d', 'CURRENT_DAY_NAME': '%A', 'CURRENT_DAY_NAME_SHORT': '%a',
        \ 'CURRENT_HOUR': '%H', 'CURRENT_MINUTE': '%M', 'CURRENT_SECOND': '%S', 'CURRENT_SECONDS_UNIX': '%s', 'CURRENT_TIMEZONE_OFFSET': '%z'}
  if has_key(days, a:name)
    let v = strftime(days[a:name])
    return a:name =~# 'OFFSET$' ? substitute(v, '\d\d$', ':&', '') : v
  elseif a:name ==# 'TM_FILENAME'
    return expand('%:t')
  elseif a:name ==# 'TM_FILENAME_BASE'
    return expand('%:t:r')
  elseif a:name ==# 'TM_FILEPATH'
    return path
  elseif a:name ==# 'TM_DIRECTORY'
    return expand('%:p:h')
  elseif a:name ==# 'RELATIVE_FILEPATH'
    return fnamemodify(path, ':.')
  elseif a:name ==# 'WORKSPACE_FOLDER'
    return getcwd()
  elseif a:name ==# 'WORKSPACE_NAME'
    return fnamemodify(getcwd(), ':t')
  elseif a:name ==# 'TM_CURRENT_LINE'
    return getline('.')
  elseif a:name ==# 'TM_CURRENT_WORD'
    return expand('<cword>')
  elseif a:name ==# 'TM_LINE_INDEX'
    return string(line('.') - 1)
  elseif a:name ==# 'TM_LINE_NUMBER'
    return string(line('.'))
  elseif a:name ==# 'CLIPBOARD'
    return substitute(getreg('"'), '\n$', '', '')
  elseif a:name =~# '^\%(TM_SELECTED_TEXT\|CURSOR_INDEX\|CURSOR_NUMBER\)$'
    return a:name ==# 'CURSOR_NUMBER' ? '1' : a:name ==# 'CURSOR_INDEX' ? '0' : ''
  elseif a:name ==# 'RANDOM'
    return printf('%06d', rand() % 1000000)
  elseif a:name ==# 'RANDOM_HEX'
    return printf('%06x', rand() % 0x1000000)
  elseif a:name ==# 'UUID'
    let h = printf('%08x%08x%08x%08x', rand(), rand(), rand(), rand())
    return join([h[: 7], h[8 : 11], '4' . h[13 : 15], 'a' . h[17 : 19], h[20 :]], '-')
  elseif a:name =~# '^\%(LINE_COMMENT\|BLOCK_COMMENT_\%(START\|END\)\)$'
    let [open, close] = split(&commentstring . '%s', '%s', 1)[: 1]
    return trim(a:name =~# '_END$' ? close : open)
  endif
  return v:null
endfunction

" ${1/find/put/flags}: JavaScript's pattern as vim's, which is the same but for a few signs
function! s:Transform(text, x) abort
  let find = substitute(a:x.find, '\\/', '/', 'g')
  let find = substitute(find, '(?:', '%(', 'g')
  let lazy = {'*?': '{-}', '+?': '{-1,}', '??': '{-0,1}'}
  let find = substitute(find, '\\.\|[*+?]?\|[<>=&@~]\|%(\@!', {m -> get(lazy, m[0], m[0][0] ==# '\' ? m[0] : '\' . m[0])}, 'g')
  try
    return substitute(a:text, '\v' . (a:x.flags =~# 'i' ? '\c' : '\C') . find, {m -> s:Put(m, a:x.put)}, a:x.flags =~# 'g' ? 'g' : '')
  catch
    return a:text
  endtry
endfunction
function! s:Put(m, put) abort
  return substitute(a:put, '\\\(.\)\|\$\(\d\+\)\|\${\(\d\+\)\%(:\([^}]*\)\)\=}', {p ->
        \ p[1] ==# 'n' ? "\n" : p[1] !=# '' ? p[1] : s:Case(get(a:m, p[2] . p[3], ''), p[4])}, 'g')
endfunction
function! s:Case(v, how) abort
  let Up = {w -> toupper(strcharpart(w, 0, 1)) . strcharpart(w, 1)}
  let words = split(a:v, '[^[:alnum:]]\+\|\l\zs\ze\u')
  if a:how ==# '/upcase'
    return toupper(a:v)
  elseif a:how ==# '/downcase'
    return tolower(a:v)
  elseif a:how ==# '/capitalize'
    return Up(a:v)
  elseif a:how ==# '/pascalcase'
    return join(map(words, {_, w -> Up(w)}), '')
  elseif a:how ==# '/camelcase'
    return join(map(words, {i, w -> i ? Up(w) : tolower(w)}), '')
  elseif a:how ==# '/snakecase'
    return tolower(join(words, '_'))
  elseif a:how[0] ==# '+'
    return a:v !=# '' ? a:how[1 :] : ''
  elseif a:how[0] ==# '?'
    let both = split(a:how[1 :], ':', 1)
    return a:v !=# '' ? both[0] : get(both, 1, '')
  endif
  return a:v !=# '' ? a:v : substitute(a:how, '^-', '', '')
endfunction

function! s:Text(nodes) abort
  return join(map(copy(a:nodes), 'has_key(v:val, "s") ? v:val.s : s:Text(v:val.c)'), '')
endfunction
" every piece with where it begins and ends in the text, those inside another before it
function! s:Pieces(nodes, at, all) abort
  let at = a:at
  for n in a:nodes
    let from = at
    let at = has_key(n, 's') ? at + len(n.s) : s:Pieces(n.c, at, a:all)
    call add(a:all, {'node': n, 'from': from, 'to': at})
  endfor
  return at
endfunction
function! s:Follow(nodes) abort
  let all = s:Blanks(a:nodes, [])
  let main = {}
  for b in all
    if !has_key(b, 'copy')
      let main[b.n] = s:Text(b.c)
    endif
  endfor
  for b in all
    if has_key(b, 'copy') && has_key(main, b.n)
      let text = main[b.n]
      let b.c = [{'s': has_key(b, 'x') ? s:Transform(text, b.x) : text}]
    endif
  endfor
endfunction

" ─── the ones being filled in ────────────────────────────────────────────────────────────────────
" the last is in the blank of the one before it: {buf, nodes, n: the blank one is in, top, col: where it
" begins, head, tail: what is before and after it in its lines, below: lines after it}
let [s:open, s:moving] = [[], 0]
silent! call prop_type_add('vimzip_snippet', {'highlight': 'VimzipSnippet', 'start_incl': 1, 'end_incl': 1, 'priority': -1})

function! s:Place(one, top, col) abort
  let lines = split(s:Text(a:one.nodes), "\n", 1)
  let last = a:top + len(lines) - 1
  let end = len(lines[-1]) + (len(lines) > 1 ? 0 : a:col - 1)
  call extend(a:one, {'top': a:top, 'col': a:col, 'head': strpart(getline(a:top), 0, a:col - 1),
        \ 'tail': strpart(getline(last), end), 'below': line('$') - last})
endfunction
" its text as it is in the file now, or v:null where what is around it has changed
function! s:Now(one) abort
  let last = line('$') - a:one.below
  if last < a:one.top
    return v:null
  endif
  let text = join(getline(a:one.top, last), "\n")
  let [head, tail] = [a:one.head, a:one.tail]
  if len(text) < len(head) + len(tail) || strpart(text, 0, len(head)) !=# head || strpart(text, len(text) - len(tail)) !=# tail
    return v:null
  endif
  return strpart(text, len(head), len(text) - len(head) - len(tail))
endfunction
function! s:Pos(one, at) abort
  let lines = split(strpart(s:Text(a:one.nodes), 0, a:at), "\n", 1)
  return len(lines) == 1 ? [a:one.top, a:one.col + a:at] : [a:one.top + len(lines) - 1, len(lines[-1]) + 1]
endfunction
" how far a place in the file is into its text (which is what s:Now() gave), -1 before it
function! s:At(one, lnum, col) abort
  if a:lnum < a:one.top || a:lnum == a:one.top && a:col < a:one.col
    return -1
  elseif a:lnum == a:one.top
    return a:col - a:one.col
  endif
  return len(join(getline(a:one.top, a:lnum - 1), "\n")) + 1 - len(a:one.head) + a:col - 1
endfunction
function! s:Blank(one) abort
  let all = []
  call s:Pieces(a:one.nodes, 0, all)
  let i = indexof(all, {_, p -> get(p.node, 'n', -1) == a:one.n && !has_key(p.node, 'copy')})
  return i < 0 ? {} : all[i]
endfunction

" what was typed, taken into the piece it is in; 0 when it is not in one
function! s:Edit(one, old, new) abort
  let [old, new] = [a:old, a:new]
  let p = s:Blank(a:one)
  if !empty(p)
    let rest = len(old) - p.to
    if len(new) >= p.from + rest && strpart(new, 0, p.from) ==# strpart(old, 0, p.from) && strpart(new, len(new) - rest) ==# strpart(old, p.to)
      let p.node.c = [{'s': strpart(new, p.from, len(new) - rest - p.from)}]
      return 1
    endif
  endif
  let [from, most] = [0, min([len(old), len(new)])]
  while from < most && old[from] ==# new[from]
    let from += 1
  endwhile
  let same = 0
  while same < most - from && old[len(old) - 1 - same] ==# new[len(new) - 1 - same]
    let same += 1
  endwhile
  let to = len(old) - same
  let all = []
  call s:Pieces(a:one.nodes, 0, all)
  call filter(all, 'v:val.from <= from && v:val.to >= to')
  let at = indexof(all, 'has_key(v:val.node, "n")')
  let p = get(all, at < 0 ? 0 : at, {})
  if empty(p)
    return 0
  endif
  let text = strpart(old, p.from, from - p.from) . strpart(new, from, len(new) - same - from) . strpart(old, to, p.to - to)
  if has_key(p.node, 's')
    let p.node.s = text
  else
    let p.node.c = [{'s': text}]
    if has_key(p.node, 'copy') && !has_key(p.node, 'x')
      for b in s:Blanks(a:one.nodes, [])
        if b.n == p.node.n && !has_key(b, 'copy')
          let b.c = [{'s': text}]
        endif
      endfor
    endif
  endif
  return 1
endfunction
function! s:Write(top, count, lines) abort
  let old = getline(a:top, a:top + a:count - 1)
  let more = len(a:lines) - a:count
  if more > 0
    call append(a:top + a:count - 1, repeat([''], more))
  elseif more < 0
    call deletebufline('', a:top + len(a:lines), a:top + a:count - 1)
  endif
  for i in range(len(a:lines))
    if get(old, i, '') !=# a:lines[i] || i >= a:count
      call setline(a:top + i, a:lines[i])
    endif
  endfor
endfunction

" after each change: what was typed is taken in, and the blanks of the same number follow
function! s:Sync() abort
  if empty(s:open)
    return
  elseif s:open[0].buf != bufnr('')
    return s:Close(0)
  elseif get(s:, 'tick', -1) == b:changedtick
    return
  endif
  for i in reverse(range(len(s:open)))
    let one = s:open[i]
    let [now, old] = [s:Now(one), s:Text(one.nodes)]
    if now is v:null || now !=# old && !s:Edit(one, old, now)
      call s:Close(i)
      continue
    endif
    let from = get(s:Blank(one), 'from', 0)
    call s:Follow(one.nodes)
    let text = s:Text(one.nodes)
    if text ==# now
      continue
    endif
    " (what is in this blank, the cursor and the snippets in it, stays where it is in it)
    let [cur, inner] = [s:At(one, line('.'), col('.')), map(s:open[i + 1 :], 's:At(one, v:val.top, v:val.col)')]
    call s:Write(one.top, count(now, "\n") + 1, split(one.head . text . one.tail, "\n", 1))
    call s:Place(one, one.top, one.col)
    let by = get(s:Blank(one), 'from', 0) - from
    for j in range(len(inner))
      call call('s:Place', [s:open[i + 1 + j]] + s:Pos(one, inner[j] + by))
    endfor
    if cur >= from
      call call('cursor', s:Pos(one, cur + by))
    endif
  endfor
  let s:tick = b:changedtick
  call s:Mark()
endfunction
" (still) in it: the cursor gone elsewhere ends it
function! s:Moved() abort
  if s:moving
    return
  endif
  call s:Sync()
  while !empty(s:open)
    let one = s:open[-1]
    let at = s:At(one, line('.'), col('.'))
    if at >= 0 && at <= len(s:Text(one.nodes))
      return
    endif
    call s:Close(len(s:open) - 1)
  endwhile
endfunction
" ends the i-th and those in it
function! s:Close(i) abort
  if empty(s:open)
    return
  endif
  let buf = s:open[0].buf
  call s:Chosen()
  let s:open = a:i > 0 ? s:open[: a:i - 1] : []
  if bufloaded(buf)
    call prop_remove({'type': 'vimzip_snippet', 'bufnr': buf, 'all': 1})
  endif
  if empty(s:open)
    autocmd! vimzip_snippets
  elseif buf == bufnr('')
    call s:Mark()
  endif
endfunction
function! s:Mark() abort
  call prop_remove({'type': 'vimzip_snippet', 'all': 1})
  for one in s:open
    let all = []
    call s:Pieces(one.nodes, 0, all)
    for p in filter(all, 'get(v:val.node, "n", 0) > 0 && !has_key(v:val.node, "copy") && v:val.to > v:val.from')
      let [l, c] = s:Pos(one, p.from)
      let [el, ec] = s:Pos(one, p.to)
      call prop_add(l, c, {'type': 'vimzip_snippet', 'end_lnum': el, 'end_col': ec})
    endfor
  endfor
endfunction
function! s:Watch() abort
  augroup vimzip_snippets
    autocmd!
    autocmd TextChangedI,TextChangedP * call s:Sync()
    autocmd CursorMovedI * call s:Moved()
    " (not for Ctrl+o or Ctrl+s, after which one types on)
    autocmd InsertLeave * if !s:moving && mode(1) !~# '^ni' | call s:Close(0) | endif
    autocmd ModeChanged s:n if !s:moving | call s:Close(0) | endif
    autocmd BufLeave * call s:Close(0)
  augroup END
endfunction

" ─── keys ────────────────────────────────────────────────────────────────────────────────────────
" Tab (1) or Shift+Tab (-1) while typing: the keys to do instead, '' when it is not for us
function! vimzip#snippets#Tab(dir) abort
  if !get(g:, 'vimzip_snippets', 1) || &buftype !=# '' || mode() !=# 'i'
    return ''
  endif
  let info = pumvisible() ? complete_info(['selected', 'items']) : {}
  let choice = !empty(s:open) && has_key(get(s:Blank(s:open[-1]), 'node', {}), 'o')
  if !choice && a:dir > 0 && get(info, 'selected', -1) >= 0
    " (one of ours: its code; the list of complete.vim, where that is there, sees to it itself)
    let ours = get(info.items[info.selected], 'user_data', '') is# 'vimzip_snippet' && !s:Listed()
    return "\<C-y>" . (ours ? "\<C-g>u\<Cmd>call vimzip#snippets#Expand()\<CR>" : '')
  elseif !choice && a:dir > 0 && !empty(s:Find())
    " (u afterwards gives the name back)
    return (empty(info) ? '' : "\<C-e>") . "\<C-g>u\<Cmd>call vimzip#snippets#Expand()\<CR>"
  elseif !empty(s:open)
    return (empty(info) ? '' : "\<C-y>") . "\<Cmd>call vimzip#snippets#Jump(" . a:dir . ")\<CR>"
  endif
  return ''
endfunction
" the same with a blank's text selected
function! vimzip#snippets#Selected(key) abort
  if empty(s:open)
    return a:key
  endif
  return a:key ==# "\<BS>" || a:key ==# "\<Del>" ? "\<C-g>\"_c" : "\<Cmd>call vimzip#snippets#Jump(" . (a:key ==# "\<Tab>" ? 1 : -1) . ")\<CR>"
endfunction

function! vimzip#snippets#Expand() abort
  call s:Sync()
  let one = s:Find()
  if !empty(one)
    call s:Insert(one, col('.') - len(one.name))
  endif
endfunction
" its code in place of what is from column from to the cursor
function! s:Insert(one, from) abort
  let [l, line] = [line('.'), getline('.')]
  let [head, tail] = [strpart(line, 0, a:from - 1), strpart(line, col('.') - 1)]
  let [indent, step] = [matchstr(head, '^\s*'), &expandtab ? repeat(' ', shiftwidth()) : "\t"]
  let body = map(copy(a:one.body), {i, v -> (i && v !=# '' ? indent : '') . substitute(v, '^\t\+', '\=repeat(step, len(submatch(0)))', '')})
  let new = {'buf': bufnr(''), 'nodes': s:Parse(join(body, "\n")), 'n': 0}
  call s:Follow(new.nodes)
  call s:Write(l, 1, split(head . s:Text(new.nodes) . tail, "\n", 1))
  call s:Place(new, l, a:from)
  " (those it is in take its text in, before it is one of them)
  call s:Sync()
  if !empty(s:open)
    let outer = s:open[-1]
    call s:Place(new, l, a:from)
    if s:Now(new) isnot v:null && s:Now(new) !=# s:Text(new.nodes)
      call s:Close(0)
    endif
  endif
  call add(s:open, new)
  let s:tick = b:changedtick
  call s:Watch()
  call s:Go(s:Numbers(new)[0])
endfunction
function! s:Numbers(one) abort
  let all = uniq(sort(map(filter(s:Blanks(a:one.nodes, []), '!has_key(v:val, "copy")'), 'v:val.n'), 'n'))
  return filter(copy(all), 'v:val > 0') + [0]
endfunction
function! vimzip#snippets#Jump(dir) abort
  call s:Sync()
  while !empty(s:open)
    let all = s:Numbers(s:open[-1])
    let to = index(all, s:open[-1].n) + a:dir
    if to >= 0 && to < len(all)
      return s:Go(all[to])
    elseif len(s:open) == 1
      return
    endif
    " (back from the first blank of one that is in another: to the other's)
    call s:Close(len(s:open) - 1)
  endwhile
endfunction
" to a blank: its text selected, so that typing takes its place; the last, $0, ends the snippet
function! s:Go(n) abort
  let one = s:open[-1]
  let one.n = a:n
  call s:Chosen()
  let p = s:Blank(one)
  if empty(p)
    return s:Close(len(s:open) - 1)
  endif
  let [text, from, to] = [s:Text(p.node.c), s:Pos(one, p.from), s:Pos(one, p.to)]
  let choices = get(p.node, 'o', [])
  if a:n == 0
    call s:Close(len(s:open) - 1)
  else
    call s:Mark()
  endif
  let typing = mode() ==# 'i'
  if text !=# '' && empty(choices)
    let to[1] = max([1, to[1] - len(matchstr(text, '.$'))])
    let s:goal = [from, to]
    let s:moving = 1
    " (no InsertLeave: it checks the file, saves it ...; and what is typed over is not copied)
    let s:ei = &eventignore
    call feedkeys((typing ? "\<Cmd>set eventignore+=InsertLeave\<CR>" : '') . "\<Esc>\<Cmd>call vimzip#snippets#Select()\<CR>\<C-r>_", 'ni')
  elseif typing
    call cursor(to)
    if !empty(choices)
      call s:Choose(from[1], choices, text)
    endif
  else
    let s:goal = [from, to, choices, text]
    let s:moving = 1
    call feedkeys("\<Esc>\<Cmd>call vimzip#snippets#Type()\<CR>", 'ni')
  endif
endfunction
" the choices of a blank as a list, the one it has now first, as that is what vim puts there
function! s:Choose(col, all, now) abort
  let i = index(a:all, a:now)
  " (Tab takes one and goes on, also where another Tab of vimzip's sees to the lists)
  inoremap <buffer> <expr> <silent> <Tab> vimzip#snippets#Tab(1)
  inoremap <buffer> <expr> <silent> <S-Tab> vimzip#snippets#Tab(-1)
  let s:keys = bufnr('')
  call complete(a:col, map(i > 0 ? a:all[i :] + a:all[: i - 1] : copy(a:all), '{"word": v:val, "dup": 1, "empty": 1}'))
endfunction
function! s:Chosen() abort
  if get(s:, 'keys', 0) == bufnr('')
    silent! iunmap <buffer> <Tab>
    silent! iunmap <buffer> <S-Tab>
    let s:keys = 0
  endif
endfunction
function! vimzip#snippets#Select() abort
  let &eventignore = s:ei
  silent! doautocmd <nomodeline> vimzip_pairs InsertLeave
  call cursor(s:goal[0])
  execute "normal! v\<C-g>"
  call cursor(s:goal[1])
  let s:moving = 0
endfunction
function! vimzip#snippets#Type() abort
  let [from, to, choices, text] = s:goal
  call cursor(to)
  execute 'startinsert' . (to[1] > len(getline(to[0])) ? '!' : '')
  call feedkeys("\<Cmd>call vimzip#snippets#Typing()\<CR>", 'ni')
endfunction
function! vimzip#snippets#Typing() abort
  let [from, to, choices, text] = s:goal
  let s:moving = 0
  call cursor(to)
  if !empty(choices)
    call s:Choose(from[1], choices, text)
  endif
endfunction
function! vimzip#snippets#Stop() abort
  call s:Close(0)
endfunction

" ─── in the list of completions ──────────────────────────────────────────────────────────────────
" those that begin with base and can stand there, for complete(): taken from it (Tab), the code is put in
function! vimzip#snippets#Items(base) abort
  if a:base ==# '' || !get(g:, 'vimzip_snippets', 1) || &buftype !=# ''
    return []
  endif
  let before = s:Before()
  let lead = strpart(before, len(before) - len(a:base)) ==# a:base ? strpart(before, 0, len(before) - len(a:base)) : before
  if s:InText(max([1, len(before)]))
    return []
  endif
  let all = filter(s:All(), {_, s -> stridx(s.name, a:base) == 0 && s:Fits(s, lead)})
  return map(all, {_, s -> {'word': s.name, 'menu': '[snippet] ' . s.what, 'info': s:Preview(s), 'dup': 1, 'user_data': 'vimzip_snippet'}})
endfunction
function! s:Preview(one) abort
  let nodes = s:Parse(substitute(join(a:one.body, "\n"), '\t', '    ', 'g'))
  call s:Follow(nodes)
  return s:Text(nodes)
endfunction
function! s:Listed() abort
  let s:listed = get(s:, 'listed', filereadable(s:dir . '/complete.vim'))
  return s:listed
endfunction
function! vimzip#snippets#Done(item) abort
  if s:Listed() && vimzip#complete#Took(a:item)
    call feedkeys("\<C-g>u\<Cmd>call vimzip#snippets#Expand()\<CR>", 'ni')
  endif
endfunction

" ─── :Snippets ───────────────────────────────────────────────────────────────────────────────────
" a list of them to pick from, with the code beside it (VSCode's Insert Snippet)
function! vimzip#snippets#Pick() abort
  let all = s:All()
  if &buftype !=# '' || !&modifiable
    echo 'Snippets go in a file being edited'
    return
  elseif empty(all)
    echo 'No snippets for ' . (&filetype ==# '' ? 'this file' : &filetype) . ' yet; :Snippets edit writes your own'
    return
  endif
  let dir = tempname()
  call mkdir(dir)
  for i in range(len(all))
    call writefile(split(s:Preview(all[i]), "\n", 1), dir . '/' . i)
  endfor
  let rows = map(copy(all), {i, s -> i . "\t" . printf('%-14s', s.name) . "\t" . s.what . (s.ours ? '' : ' (yours)')})
  let s:pick = {'all': all, 'dir': dir, 'win': win_getid()}
  call fzf#run(fzf#wrap({'source': rows, 'sink': function('s:Picked'),
        \ 'options': ['--prompt', 'Snippet> ', '--delimiter', "\t", '--with-nth', '2,3', '--preview', 'cat ' . dir . '/{1}', '--preview-window', 'right,55%']}))
endfunction
function! s:Picked(row) abort
  let s:pick.one = s:pick.all[str2nr(a:row)]
  call timer_start(0, {-> s:PickedNow()})
endfunction
function! s:PickedNow() abort
  if win_getid() != s:pick.win || mode() !=# 'n'
    return
  endif
  call feedkeys((col('.') >= col('$') - 1 || getline('.') =~# '^\s*$' ? 'A' : 'i') . "\<Cmd>call vimzip#snippets#Put()\<CR>", 'ni')
endfunction
function! vimzip#snippets#Put() abort
  call delete(s:pick.dir, 'rf')
  call s:Insert(s:pick.one, col('.'))
endfunction
" one's own for this language, in VSCode's format
function! vimzip#snippets#Edit() abort
  let type = s:Types()[0]
  let f = s:own . '/' . (type ==# '' ? 'all.code-snippets' : type . '.json')
  silent! call mkdir(s:own, 'p')
  execute 'edit' fnameescape(f)
  if !filereadable(f) && line('$') == 1 && getline(1) ==# ''
    call setline(1, ['{', "\t// $1, $2 are the blanks Tab goes to, ${1:text} one with a text in it, $0 the last",
          \ "\t" . '"Name in the list": {', "\t\t" . '"prefix": "name",', "\t\t" . '"description": "What it is",',
          \ "\t\t" . '"body": ["first line ${1:text}", "\tsecond line $0"]', "\t}", '}'])
    call cursor(4, 14)
  endif
endfunction
