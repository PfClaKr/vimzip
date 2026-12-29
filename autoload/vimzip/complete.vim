" The list of completions that opens while typing, and the hint of a call's parameters, as VSCode's: from
" the language server through ALE's connection to it, or without one from the words of the open files
" (g:vimzip_complete, g:vimzip_signature = 0 turn them off; see "completion while typing" in the vimrc)

let s:typed = 0    " the text changed by a key typed, not by going through the list
let s:list = {}    " what the list was made from: {buf, lnum, lead, word, items, whole, server}
let s:timer = 0
let s:sign = {'id': 0, 'timer': 0, 'asked': 0}
let s:max = 50     " (as many as ALE gives)
let s:prose = '^\%(\|text\|markdown\|gitcommit\|gitrebase\|help\|csv\|tsv\|log\|mail\|rst\|asciidoc\|org\)$'
let s:has_snippets = !empty(globpath(&runtimepath, 'autoload/vimzip/snippets.vim'))

" on, unless vimzip runs light
function! vimzip#complete#On(what) abort
  return get(g:, 'vimzip_' . a:what, !get(g:, 'vimzip_light', 0))
endfunction
function! vimzip#complete#Start() abort
  augroup vimzip_complete
    autocmd!
    autocmd InsertCharPre * let s:typed = 1
    autocmd TextChangedI,TextChangedP * call s:Changed()
    autocmd CursorMovedI * if s:sign.id | call s:SignLater('') | endif
    autocmd CompleteDone * call s:Done()
    autocmd InsertLeave,BufLeave,WinLeave * call s:Stop()
  augroup END
endfunction
" a key that changes the text and is no character: Backspace
function! vimzip#complete#Typed() abort
  let s:typed = 1
endfunction

" ─── where the cursor is ─────────────────────────────────────────────────────────────────────────
function! s:Here() abort
  let before = strpart(getline('.'), 0, col('.') - 1)
  let word = matchstr(before, &filetype =~# '^\%(java\|type\)script' ? '\%(\k\|\$\)*$' : '\k*$')
  return {'buf': bufnr(''), 'lnum': line('.'), 'word': word, 'lead': strpart(before, 0, len(before) - len(word)),
        \ 'server': has_key(VimzipLspOn(), &filetype) && bufname('') !=# ''}
endfunction
function! s:Busy() abort
  return mode(1) !~# '^ic\=$' || &buftype !=# '' || &paste || reg_executing() !=# ''
        \ || (pumvisible() && !s:Ours())
endfunction
function! s:Ours() abort
  return pumvisible() && complete_info(['mode']).mode ==# 'eval'
endfunction
" in a comment or a string, by its colors: '', 'comment' or 'string'
function! s:Inside() abort
  let name = ''
  for id in synstack(line('.'), max([1, col('.') - 1]))
    let name = synIDattr(id, 'name') . ' ' . synIDattr(synIDtrans(id), 'name')
  endfor
  return name =~? 'comment' ? 'comment' : name =~? 'string\|character' ? 'string' : ''
endfunction
" the character before the cursor that opens the list with no letter typed (a dot, ->, ::)
function! s:Trigger(at) abort
  let all = ale#lsp#GetAllCompletionTriggerCharactersForBuffer(a:at.buf)
  let ch = matchstr(a:at.lead, '->$\|::$\|.$')
  let ch = len(ch) == 2 || index(all, ch) >= 0 || (empty(all) && ch ==# '.') ? ch : ''
  " (a number's point is none, nor a : or > alone; a quote's names come with quotes of their own)
  return ch =~# '[[:space:]"''`]' || ch =~# '^[:>]$' || a:at.lead =~# '\%(^\|[^[:alnum:]_]\)\d\+\.$' ? '' : ch
endfunction

" ─── the list ────────────────────────────────────────────────────────────────────────────────────
function! s:Changed() abort
  let typed = s:typed
  let s:typed = 0
  if !typed || s:Busy()
    return
  endif
  let [s:hand, s:taken] = [s:Here().word, 0]
  call s:SignLater(matchstr(strpart(getline('.'), 0, col('.') - 1), '\S\ze\s*$'))
  " (not while a macro is recorded: a Tab or Enter that took a name finds no list when it is played)
  if vimzip#complete#On('complete') && reg_recording() ==# ''
    call s:Look(0)
  endif
endfunction
" Ctrl+Space: the list now, also where it does not open by itself
function! vimzip#complete#Now() abort
  if s:Busy()
    return
  endif
  let s:list = {}
  call s:Look(1)
endfunction
function! s:Look(asked) abort
  call timer_stop(s:timer)
  let at = s:Here()
  let again = !empty(s:list) && s:list.buf == at.buf && s:list.lnum == at.lnum && s:list.lead ==# at.lead
  if a:asked
    call s:Ask(at, 1)
    return
  elseif again && stridx(tolower(at.word), tolower(s:list.word)) == 0 && (at.word !=# '' || s:list.word ==# '')
    call s:Show(at)
    if s:list.whole
      return
    endif
  else
    let s:list = {}
    if !s:Wanted(at)
      call s:Hide()
      return
    endif
  endif
  let s:timer = timer_start(at.server ? 60 : 120, {-> s:Later(at)})
endfunction
" (not where the cursor went on without a character typed: ")" over the one there. The list of every name
" opened after print(i), and Enter put False in)
function! s:Later(at) abort
  let now = s:Here()
  if !s:Busy() && now.buf == a:at.buf && now.lnum == a:at.lnum && now.lead ==# a:at.lead && s:Wanted(now)
    call s:Ask(now, 0)
  endif
endfunction
function! s:Wanted(at) abort
  if line2byte(line('$') + 1) > g:ale_maximum_file_size || a:at.word =~# '^\d'
    return 0
  endif
  let include = &filetype =~# '^\%(c\|cpp\)$' && a:at.lead =~# '^\s*#\s*include\s*[<"]'
  if a:at.word ==# ''
    return a:at.server && s:Trigger(a:at) !=# '' && (include || s:Inside() ==# '')
  endif
  let least = max([1, get(g:, 'vimzip_complete_chars', 1)])
  return strchars(a:at.word) >= (a:at.server ? least : max([3, least]))
        \ && (a:at.server || &filetype !~# s:prose) && (include || s:Inside() ==# '')
endfunction
function! s:Ask(at, asked) abort
  if a:at.server && exists('g:loaded_ale') && ale#completion#GetCompletions('ale-callback', {'callback': function('s:Answer', [a:at]),
        \ 'prefix': a:at.word !=# '' ? a:at.word : s:Trigger(a:at)})
    return
  endif
  if a:at.word !=# '' && (a:asked || strchars(a:at.word) >= 3 && &filetype !~# s:prose)
    call s:Take(a:at, s:Words(a:at.word), 1, 0)
  endif
endfunction
function! s:Answer(at, items) abort
  let server = !empty(a:items)
  let items = server ? a:items : strchars(a:at.word) >= 3 ? s:Words(a:at.word) : []
  call s:Take(a:at, items, len(items) < s:max && !get(b:, 'vimzip_incomplete', 0), server)
endfunction
" an answer, which may be about what was typed a moment ago
function! s:Take(at, items, whole, server) abort
  let now = s:Here()
  if s:Busy() || now.buf != a:at.buf || now.lnum != a:at.lnum || now.lead !=# a:at.lead || stridx(tolower(now.word), tolower(a:at.word)) != 0
    return
  endif
  let s:list = extend(copy(a:at), {'items': a:items, 'whole': a:whole, 'server': a:server})
  call s:Show(now)
endfunction

function! s:Add(found, seen, matches) abort
  for m in a:matches
    if !has_key(a:seen, m.text) && len(a:found) < s:max
      let a:seen[m.text] = 1
      call add(a:found, {'word': m.text, 'icase': 1})
    endif
  endfor
endfunction
" words of this file, the nearest first, then of the other open ones
function! s:Words(word) abort
  let pat = '\c\<' . a:word . '\k\+'
  let [here, seen, found] = [line('.'), {}, []]
  let near = matchbufline('', pat, max([1, here - 500]), min([line('$'), here + 500]))
  call s:Add(found, seen, sort(near, {a, b -> abs(a.lnum - here) - abs(b.lnum - here)}))
  let places = [['', here + 501, min([line('$'), here + 5000])], ['', max([1, here - 5000]), here - 501]]
  for b in filter(getbufinfo({'buflisted': 1, 'bufloaded': 1}), 'v:val.bufnr != bufnr("") && getbufvar(v:val.bufnr, "&buftype") ==# ""')[: 19]
    call add(places, [b.bufnr, 1, min([b.linecount, 5000])])
  endfor
  for [buf, from, to] in places
    if len(found) < s:max && from <= to
      call s:Add(found, seen, matchbufline(buf, pat, from, to))
    endif
  endfor
  return found
endfunction

function! s:Show(at) abort
  let [word, items] = [a:at.word, []]
  let n = len(word)
  if s:has_snippets && word !=# ''
    let items = map(vimzip#snippets#Items(word), {_, i -> i.word ==# word ? [0, i] : [3, i]})
  endif
  let next = getline('.')[col('.') - 1]
  for i in s:list.items
    let start = strpart(i.word, 0, n)
    if start ==? word
      let i = copy(i)
      " (what closes it is there already: #include "x.h|")
      let i.word = next =~# '[">]' && i.word[-1 :] ==# next ? i.word[: -2] : i.word
      let i.menu = strcharlen(get(i, 'menu', '')) > 50 ? strcharpart(i.menu, 0, 49) . '…' : get(i, 'menu', '')
      let about = strcharpart(join(split(get(i, 'info', ''), "\n", 1)[: 11], "\n"), 0, 400)
      let i.info = about . (len(about) < len(get(i, 'info', '')) ? '…' : '')
      call add(items, [i.word ==# word ? 1 : start ==# word ? 2 : 3, i])
    endif
  endfor
  " (nothing but the word as it is: no list)
  if empty(filter(copy(items), 'v:val[1].word !=# word || get(v:val[1], "user_data", "") =~# "code_actions\\|vimzip_snippet"'))
    call s:Hide()
    return
  endif
  " (words that only stand in the files are not taken by Enter, which ends many a line)
  let first = s:list.server && get(g:, 'vimzip_complete_enter', 1)
  let &l:completeopt = 'menuone,noinsert' . (first ? '' : ',noselect') . (&g:completeopt =~# 'popup' ? ',popup' : '')
  let s:showing = 1
  call complete(col('.') - n, map(sort(items, {a, b -> a[0] - b[0]}), 'v:val[1]'))
  let s:showing = 0
  let s:own = 1
endfunction
function! s:Hide() abort
  if s:Ours()
    call complete(col('.'), [])
  endif
endfunction
let [s:showing, s:own] = [0, 0]
function! s:Done() abort
  if s:own && !s:showing
    setlocal completeopt<
    call timer_start(0, function('s:Over'))  " (ALE asks vimzip#complete#Took() after this)
  endif
endfunction
function! s:Over(_) abort
  let s:taken = 0
  let s:own = s:Ours()
endfunction
" whether a list that closes had its item put in, by a key or by going through it (see
" autoload/ale/completion.vim): not when it closed because the typing went on, or was made anew
function! vimzip#complete#Took(item) abort
  let word = get(a:item, 'word', '')
  return !s:own || !s:showing && word !=# '' && (s:taken || word !=# s:hand)
        \ && !empty(s:list) && strpart(getline('.'), len(s:list.lead), len(word)) ==# word
endfunction
let [s:hand, s:taken] = ['', 0]  " the word as typed; the one chosen was taken with Tab

function! s:Stop() abort
  call timer_stop(s:timer)
  let s:list = {}
  call s:SignClose()
endfunction

" Tab takes the one chosen, or the first; Shift+Tab goes back in the list. '' without a list
function! vimzip#complete#Tab(dir) abort
  if !pumvisible()
    return ''
  endif
  let s:taken = a:dir > 0
  return a:dir < 0 ? "\<C-p>" : complete_info(['selected']).selected >= 0 ? "\<C-y>" : "\<C-n>\<C-y>"
endfunction
" Enter: the one chosen; none, or the word as it stands: a new line as without a list (a:again: the
" key again, once it is closed). '' without a list of vimzip's
function! vimzip#complete#Enter() abort
  if !s:Ours()
    return ''
  endif
  let info = complete_info(['selected', 'items'])
  let word = info.selected >= 0 ? info.items[info.selected].word : ''
  let snippet = info.selected >= 0 && get(info.items[info.selected], 'user_data', '') is# 'vimzip_snippet'
  return word !=# '' && (snippet || word !=# s:Here().word) ? "\<C-y>" : "\<C-e>\<Cmd>call feedkeys(\"\\r\", 'mi')\<CR>"
endfunction

" ─── the hint of the parameters ──────────────────────────────────────────────────────────────────
" typed: the character; '': the cursor moved, with the hint open
function! s:SignLater(typed) abort
  if !vimzip#complete#On('signature') || !has_key(VimzipLspOn(), &filetype)
        \ || (!s:sign.id && (a:typed !~# '^[(,<{]$' || s:Inside() !=# ''))
    return
  endif
  call timer_stop(s:sign.timer)
  let s:sign.timer = timer_start(40, {-> s:SignAsk(s:sign.id ? '' : a:typed)})
endfunction
function! s:SignAsk(typed) abort
  if mode() !=# 'i' || !exists('g:loaded_ale')
    return
  endif
  let at = [bufnr(''), line('.'), col('.')]
  let s:sign.at = at
  for linter in ale#lsp_linter#GetEnabled(at[0])
    call ale#lsp_linter#StartLSP(at[0], linter, function('s:SignReady', [at, a:typed]))
    return
  endfor
endfunction
function! s:SignReady(at, typed, linter, details) abort
  let [id, ts] = [a:details.connection_id, a:linter.lsp ==# 'tsserver']
  let opens = ts ? ['(', ',', '<'] : ale#lsp#SignTriggers(id)
  if s:sign.at != a:at || bufnr('') != a:at[0] || empty(opens) || (a:typed !=# '' && index(opens, a:typed) < 0)
    return
  endif
  call ale#lsp#NotifyForChanges(id, a:at[0])
  call ale#lsp#RegisterCallback(id, function('s:SignAnswer'))
  let file = fnamemodify(bufname(a:at[0]), ':p')
  let s:sign.asked = ale#lsp#Send(id, ts
        \ ? [0, 'ts@signatureHelp', {'file': file, 'line': a:at[1], 'offset': a:at[2]}]
        \ : [0, 'textDocument/signatureHelp', {'textDocument': {'uri': ale#util#ToURI(file)},
        \    'position': {'line': a:at[1] - 1, 'character': a:at[2] - 1}}])
endfunction
function! s:SignAnswer(conn, response) abort
  let r = a:response
  if has_key(r, 'method') || !s:sign.asked || (get(r, 'id', 0) isnot s:sign.asked && get(r, 'request_seq', 0) isnot s:sign.asked)
    return
  endif
  let s:sign.asked = 0
  if mode() !=# 'i' || s:sign.at[: 1] != [bufnr(''), line('.')]
    return
  endif
  let all = has_key(r, 'request_seq') ? s:FromTs(get(r, 'body')) : s:FromLsp(get(r, 'result'))
  if empty(all)
    call s:SignClose()
  else
    call s:SignShow(all)
    " (typed on while the server thought: asked again, the call may be closed by now)
    if s:sign.at != [bufnr(''), line('.'), col('.')]
      call s:SignLater('')
    endif
  endif
endfunction
" both as [[text, start and length in bytes of the parameter being typed, about it], ...], the one meant first
function! s:FromLsp(result) abort
  let signs = type(a:result) == v:t_dict ? get(a:result, 'signatures') : []
  let signs = type(signs) == v:t_list ? signs : []
  let meant = s:Number(get(a:result is v:null || type(a:result) != v:t_dict ? {} : a:result, 'activeSignature'), 0)
  let all = []
  for s in signs
    let own = s:Number(get(s, 'activeParameter'), s:Number(get(a:result, 'activeParameter'), 0))
    let params = type(get(s, 'parameters')) == v:t_list ? s.parameters : []
    let p = own >= 0 ? get(params, own, {}) : {}
    let [at, len] = [0, 0]
    if type(get(p, 'label')) == v:t_list
      let at = byteidx(s.label, p.label[0], 1)
      let len = byteidx(s.label, p.label[1], 1) - at
    elseif type(get(p, 'label')) == v:t_string && p.label !=# ''
      " (each looked for after the one before it: "a" is in "char a" too)
      for q in params[: own]
        let at = max([0, stridx(s.label, q.label, at + len)])
        let len = len(q.label)
      endfor
    endif
    call add(all, [s.label, at, len, s:Doc(get(p, 'documentation', '')), len(params) > own || own <= 0])
  endfor
  return s:Meant(all, meant)
endfunction
function! s:FromTs(body) abort
  if type(a:body) != v:t_dict || !has_key(a:body, 'items')
    return []
  endif
  let all = []
  for i in a:body.items
    let [text, at, len, doc] = [s:Parts(i.prefixDisplayParts), 0, 0, '']
    for k in range(len(i.parameters))
      let text .= k ? s:Parts(i.separatorDisplayParts) : ''
      let p = s:Parts(i.parameters[k].displayParts)
      if k == a:body.argumentIndex || (get(i, 'isVariadic', 0) is v:true && k == len(i.parameters) - 1 && k < a:body.argumentIndex)
        let [at, len, doc] = [len(text), len(p), s:Parts(get(i.parameters[k], 'documentation', []))]
      endif
      let text .= p
    endfor
    call add(all, [text . s:Parts(i.suffixDisplayParts), at, len, s:Doc(doc), len || a:body.argumentIndex == 0])
  endfor
  return s:Meant(all, a:body.selectedItemIndex)
endfunction
function! s:Parts(parts) abort
  return join(map(copy(a:parts), 'v:val.text'), '')
endfunction
function! s:Number(value, default) abort
  return type(a:value) == v:t_number ? a:value : a:default
endfunction
function! s:Doc(doc) abort
  let text = type(a:doc) == v:t_dict ? get(a:doc, 'value', '') : type(a:doc) == v:t_string ? a:doc : ''
  return get(filter(split(text, '\n'), 'v:val =~# "\\S"'), 0, '')
endfunction
" (the others that take as many arguments under it, up to four in all)
function! s:Meant(all, meant) abort
  let first = get(a:all, a:meant, get(a:all, 0, []))
  let rest = filter(copy(a:all), 'v:val isnot first && v:val[4]')
  let first = empty(first) || first[4] || empty(rest) ? first : remove(rest, 0)
  return empty(first) ? [] : [first] + rest[: 2]
endfunction

function! s:SignShow(all) abort
  if empty(prop_type_get('vimzip_sign'))
    highlight default VimzipSign cterm=bold,underline gui=bold,underline ctermfg=75 guifg=#4fc1ff
    call prop_type_add('vimzip_sign', {'highlight': 'VimzipSign', 'combine': 1, 'priority': 10})
  endif
  let text = []
  for [label, at, len; _] in a:all
    let label = substitute(label, '[\n\t]', ' ', 'g')
    call add(text, {'text': label, 'props': len > 0 ? [{'type': 'vimzip_sign', 'col': at + 1, 'length': len}] : []})
  endfor
  if a:all[0][3] !=# ''
    call add(text, {'text': a:all[0][3]})
  endif
  " (it stays where it opened while its arguments are typed)
  if !s:sign.id || s:sign.lnum != line('.')
    let [s:sign.lnum, s:sign.col] = [line('.'), screenpos(win_getid(), line('.'), max([1, col('.') - 1])).col]
  endif
  let options = {'line': 'cursor-1', 'col': max([1, s:sign.col]), 'pos': 'botleft', 'maxwidth': max([20, min([100, &columns - 6])])}
  if s:sign.id
    call popup_settext(s:sign.id, text)
    call popup_move(s:sign.id, options)
  else
    let s:sign.id = popup_create(text, extend(options, {'border': [], 'padding': [0, 1, 0, 1], 'highlight': 'Pmenu', 'borderhighlight': ['Pmenu'],
          \ 'borderchars': ['─', '│', '─', '│', '╭', '╮', '╯', '╰'], 'zindex': 90, 'callback': {-> extend(s:sign, {'id': 0})}}))
  endif
endfunction
function! s:SignClose() abort
  call timer_stop(s:sign.timer)
  let s:sign.asked = 0
  if s:sign.id
    call popup_close(s:sign.id)
  endif
endfunction
" (turned off in the settings)
function! vimzip#complete#Close() abort
  call s:Stop()
endfunction
