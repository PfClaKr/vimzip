" Shortcuts of one's own (Space , "Shortcuts"): each action's keys, g:vimzip_key_ID, in vim's notation
" with a blank between two ('<F7> <Space>x', '' for none). What a key does is taken over from the
" mapping the vimrc made for it, in every mode it has one.

" [group, [[id, name, keys, other words to find it by, (only these modes)], ...]]
let s:groups = [
      \ ['Find', [
      \   ['files', 'File by name', ['<C-p>', '<Space>ff'], 'quick open'],
      \   ['find', 'Text in the project', ['<C-S-f>', '<Space>fs'], 'search grep'],
      \   ['find_word', 'Word under the cursor', ['<Space>fw'], 'search grep'],
      \   ['buffers', 'Open files', ['<Space>fb'], 'buffers'],
      \   ['recent', 'Recent files', ['<Space>fr'], 'history'],
      \   ['tags', 'Function or struct by name', ['<Space>ft'], 'tags symbol'],
      \   ['symbols', 'Symbol from the language server', ['<Space>fS'], ''],
      \   ['replace', 'Replace in the project', ['<C-S-h>', '<Space>fc'], ''],
      \   ['project', 'Open another project', ['<Space>fp'], 'folder']]],
      \ ['Files and panels', [
      \   ['save', 'Save', ['<C-s>'], 'write'],
      \   ['next_tab', 'Next tab', ['<Tab>'], 'buffer', 'n'],
      \   ['prev_tab', 'Previous tab', ['<S-Tab>'], 'buffer', 'n'],
      \   ['close_tab', 'Close the tab', ['<Space>q'], 'buffer'],
      \   ['tree', 'File tree', ['<F2>', '<C-S-e>', '<Space>e'], 'explorer sidebar'],
      \   ['outline', 'Outline', ['<F3>', '<Space>o'], 'functions tagbar'],
      \   ['terminal', 'Terminal', ['<F4>', '<Space>tt'], ''],
      \   ['terminal_below', 'New terminal below', ['<Space>ts'], 'split'],
      \   ['terminal_beside', 'New terminal beside', ['<Space>tv'], 'split'],
      \   ['ai', 'AI agent, or send it the selection', ['<C-M-i>', '<Space>a'], 'claude codex'],
      \   ['ai_line', 'Send the AI this line', ['<Space>ci'], 'claude codex'],
      \   ['left', 'To the window on the left', ['<C-h>'], 'focus', 'n'],
      \   ['down', 'To the window below', ['<C-j>'], 'focus', 'n'],
      \   ['up', 'To the window above', ['<C-k>'], 'focus', 'n'],
      \   ['right', 'To the window on the right', ['<C-l>'], 'focus', 'n']]],
      \ ['Code', [
      \   ['definition', 'Go to the definition', ['<F12>', 'gd'], ''],
      \   ['peek', 'Peek the definition', ['<M-F12>', '<Space>cd'], ''],
      \   ['references', 'References', ['gr'], ''],
      \   ['docs', 'Documentation', ['K'], 'hover'],
      \   ['open_link', 'Open the link or file', ['gx'], 'url'],
      \   ['comment', 'Comment the lines', ['<C-/>'], ''],
      \   ['line_up', 'Move the lines up', ['<M-Up>'], ''],
      \   ['line_down', 'Move the lines down', ['<M-Down>'], ''],
      \   ['cursors', 'Select the word, again: the next', ['<C-n>'], 'multiple cursors'],
      \   ['error', 'Error on this line in full', ['<Space>ce'], 'problem diagnostics'],
      \   ['error_next', 'Next problem in the file', [']e'], 'error diagnostics', 'n'],
      \   ['error_prev', 'Previous problem in the file', ['[e'], 'error diagnostics', 'n'],
      \   ['problems', 'Problems', ['<Space>cp'], 'errors diagnostics'],
      \   ['quick_fix', 'Quick fix', ['<C-.>', '<Space>ca'], 'code action'],
      \   ['rename', 'Rename everywhere', ['<Space>cr'], 'symbol'],
      \   ['format', 'Format', ['<Space>cf'], 'formatter'],
      \   ['build', 'Build', ['<C-S-b>', '<Space>cb'], 'compile'],
      \   ['test', 'Run the test at the cursor', ['<Space>ct'], ''],
      \   ['test_file', "Run the file's tests", ['<Space>cT'], ''],
      \   ['servers', 'Language servers', ['<Space>cl'], 'lsp'],
      \   ['snippets', 'Pick a snippet', ['<Space>cs'], ''],
      \   ['markdown', 'Markdown preview', ['<C-S-v>', '<Space>cv'], '']]],
      \ ['Git', [
      \   ['git', 'Git status', ['<Space>gs'], ''],
      \   ['git_commit', 'Commit of this line', ['<Space>gc'], ''],
      \   ['git_blame', 'Line blame on / off', ['<Space>gb'], ''],
      \   ['git_blame_file', 'Blame of the file', ['<Space>gB'], ''],
      \   ['git_file_log', 'History of the file', ['<Space>gh'], 'log'],
      \   ['git_log', 'All commits', ['<Space>gl'], 'log graph'],
      \   ['git_timeline', 'Timeline', ['<Space>gt'], ''],
      \   ['git_diff', 'Compare with the last commit', ['<Space>gd'], 'diff'],
      \   ['git_next', 'Next change', [']c'], 'hunk diff', 'n'],
      \   ['git_prev', 'Previous change', ['[c'], 'hunk diff', 'n'],
      \   ['git_change', 'Preview this change', ['<Space>gp'], 'hunk diff'],
      \   ['git_stage', 'Stage this change', ['<Space>ga'], 'hunk add'],
      \   ['git_undo', 'Undo this change', ['<Space>gu'], 'hunk revert'],
      \   ['git_branch', 'Switch branch', ['<Space>go'], 'checkout'],
      \   ['git_push', 'Push', ['<Space>gP'], ''],
      \   ['git_pull', 'Pull', ['<Space>gF'], ''],
      \   ['git_stash', 'Stashes', ['<Space>gz'], ''],
      \   ['merge_current', 'Conflict: keep the current', ['<Space>mc'], 'merge'],
      \   ['merge_incoming', 'Conflict: keep the incoming', ['<Space>mi'], 'merge'],
      \   ['merge_both', 'Conflict: keep both', ['<Space>mb'], 'merge'],
      \   ['merge_next', 'Next conflict', [']x'], 'merge'],
      \   ['merge_prev', 'Previous conflict', ['[x'], 'merge']]],
      \ ['Debugger', [
      \   ['debug', 'Start or continue', ['<F5>', '<Space>dd'], 'debug run'],
      \   ['debug_break', 'Breakpoint', ['<F9>', '<Space>db'], ''],
      \   ['debug_next', 'Next line', ['<F10>', '<Space>dn'], 'step over'],
      \   ['debug_into', 'Step into', ['<F11>', '<Space>di'], ''],
      \   ['debug_out', 'Step out', ['<S-F11>', '<Space>do'], 'finish'],
      \   ['debug_pause', 'Pause', ['<Space>dp'], 'stop'],
      \   ['debug_end', 'End debugging', ['<S-F5>', '<Space>dq'], 'stop quit']]],
      \ ['Help', [
      \   ['settings', 'Settings', ['<C-,>', '<Space>,'], 'preferences'],
      \   ['palette', 'Find an action and do it', ['<C-S-p>', '<Space>p'], 'command palette'],
      \   ['menu', 'Menu at the cursor', ['<S-F10>'], 'right click context'],
      \   ['keys', 'Every key and command', ['<F1>', '<Space>?'], 'help']]]]

let s:actions = {}
let s:order = []
for [s:group, s:rows] in s:groups
  for s:r in s:rows
    let s:actions[s:r[0]] = {'id': s:r[0], 'name': s:r[1], 'keys': s:r[2], 'modes': get(s:r, 4, 'nxit')}
    call add(s:order, s:r[0])
  endfor
endfor

function! vimzip#shortcuts#Groups() abort
  return s:groups
endfunction

" ─── keys as text ────────────────────────────────────────────────────────────────────────────────
" (a terminal sends Ctrl+/ as Ctrl+_ and Ctrl+Space as Ctrl+@, or not: both mapped, one shown)
let s:twins = {'<C-/>': '<C-_>', '<C-Space>': '<C-@>'}
" a key as the popup's filter has it -> '<C-p>'; '' for the mouse and vim's own events
function! vimzip#shortcuts#Key(key) abort
  if strlen(a:key) == 1 && char2nr(a:key, 0) >= 128
    " (Ctrl+Alt+i: one byte, the eighth bit set)
    let n = char2nr(a:key, 0) - 128
    return n < 32 ? '<M-C-' . nr2char(n + 64) . '>' : '<M-' . (nr2char(n) ==# '|' ? 'Bar' : nr2char(n)) . '>'
  endif
  let k = keytrans(a:key)
  if k ==# '' || k =~? 'mouse\|drag\|release\|scroll\|focus\|cursor\|ignore\|paste\|plug\|snr\|<cmd>'
    return ''
  endif
  return k ==# '<C-_>' ? '<C-/>' : k ==# '<Nul>' || k ==# '<C-@>' ? '<C-Space>' : k
endfunction
" '<C-S-F>' -> 'Ctrl+Shift+f', '<Space>ff' -> 'Space ff', as the help writes them
function! vimzip#shortcuts#Show(keys) abort
  let [out, plain] = ['', 0]
  for k in split(a:keys, '\%(<[^<> ]\+>\|.\)\zs')
    let [text, bare] = [k, 1]
    if k =~# '^<.\+>$'
      let [mods, name] = matchlist(k[1 : -2], '^\(\%([CSMAT]-\)*\)\(.\+\)$')[1 : 2]
      let name = get({'lt': '<', 'Bar': '|', 'Bslash': '\', 'CR': 'Enter', 'BS': 'Backspace'}, name, name)
      let text = (mods =~# 'C' ? 'Ctrl+' : '') . (mods =~# '[MAT]' ? 'Alt+' : '') . (mods =~# 'S' ? 'Shift+' : '')
            \ . (mods =~# 'C' && strchars(name) == 1 ? tolower(name) : name)
      let bare = mods ==# '' && strchars(name) == 1
    endif
    let out .= (out ==# '' || plain && bare ? '' : ' ') . text
    let plain = bare
  endfor
  return out
endfunction
" what vim keeps the key as: {raw, alt}; the same for two ways to write one
let s:raws = {}
function! s:Raw(lhs) abort
  if !has_key(s:raws, a:lhs)
    let s:raws[a:lhs] = {'raw': a:lhs, 'alt': ''}
    try
      execute 'lnoremap <buffer>' a:lhs '<Nop>'
      let m = maparg(a:lhs, 'l', 0, 1)
      execute 'lunmap <buffer>' a:lhs
      " (Ctrl+Shift+f is Ctrl+f as well to vim, which keeps its own meaning: see the vimrc)
      let s:raws[a:lhs] = {'raw': m.lhsraw, 'alt': a:lhs =~? '<[CMS-]*S-[CMS-]*.>' ? '' : get(m, 'lhsrawalt', ''), 'lhs': m.lhs}
    catch
    endtry
  endif
  return s:raws[a:lhs]
endfunction
function! s:Same(a, b) abort
  return s:Raw(a:a).raw ==# s:Raw(a:b).raw
endfunction
function! s:In(keys, key) abort
  return indexof(a:keys, {_, k -> s:Same(k, a:key)}) >= 0
endfunction

" ─── whose keys ──────────────────────────────────────────────────────────────────────────────────
function! s:Own(id) abort
  let own = get(g:, 'vimzip_key_' . a:id, v:null)
  return type(own) == v:t_string ? split(own) : v:null
endfunction
" {action: its keys now}: one's own, or vimzip's without those given to others
function! vimzip#shortcuts#All() abort
  let [all, taken] = [{}, {}]
  for id in s:order
    let own = s:Own(id)
    if own isnot v:null
      let all[id] = own
      call map(copy(own), {_, k -> extend(taken, {s:Raw(k).raw: 1})})
    endif
  endfor
  for id in s:order
    if !has_key(all, id)
      let all[id] = empty(taken) ? copy(s:actions[id].keys) : filter(copy(s:actions[id].keys), {_, k -> !has_key(taken, s:Raw(k).raw)})
    endif
  endfor
  return all
endfunction
function! vimzip#shortcuts#Of(id) abort
  return vimzip#shortcuts#All()[a:id]
endfunction
function! vimzip#shortcuts#Name(id) abort
  return s:actions[a:id].name
endfunction
" the other action with this key, '' for none
function! vimzip#shortcuts#Whose(key, id) abort
  let all = vimzip#shortcuts#All()
  return get(filter(copy(s:order), {_, i -> i !=# a:id && s:In(all[i], a:key)}), 0, '')
endfunction
" keys as the settings file keeps them, without the one given
function! vimzip#shortcuts#Without(id, key) abort
  return join(filter(copy(vimzip#shortcuts#Of(a:id)), {_, k -> !s:Same(k, a:key)}))
endfunction
function! vimzip#shortcuts#IsDefault(id, value) abort
  let [a, b] = [split(a:value), s:actions[a:id].keys]
  return len(a) == len(b) && empty(filter(copy(a), {_, k -> !s:In(b, k)}))
endfunction
" what is to know about a key just given: vim's own that goes, or one that now waits for a second key
function! vimzip#shortcuts#Note(key, id) abort
  let shown = vimzip#shortcuts#Show(a:key)
  let all = vimzip#shortcuts#All()
  for id in s:order
    for k in id ==# a:id ? [] : all[id]
      let [long, short] = strlen(s:Raw(k).raw) > strlen(s:Raw(a:key).raw) ? [k, a:key] : [a:key, k]
      if !s:Same(long, short) && stridx(s:Raw(long).raw, s:Raw(short).raw) == 0
        return vimzip#shortcuts#Show(short) . ' now waits a moment: ' . vimzip#shortcuts#Show(long) . ' begins with it'
      endif
    endfor
  endfor
  if a:key =~# '^\%([!-~]\|<lt>\|<Bar>\|<C-[ADFGIORUVWXY]>\)$'
    return "vim's own " . shown . ' does not work any more'
  endif
  return ''
endfunction

" ─── the mappings ────────────────────────────────────────────────────────────────────────────────
let s:undo = []  " [mode, key, the mapping it had or {}], the last one last
" {mode: {raw key: mapping}} of all but the buffers' own
function! s:Maps() abort
  let maps = {'n': {}, 'x': {}, 'i': {}, 't': {}}
  for m in maplist()
    if !m.buffer
      for mode in split(get({' ': 'nx', '': 'nx', '!': 'i'}, m.mode, substitute(m.mode, 'v', 'x', 'g')), '\zs')
        if has_key(maps, mode)
          let maps[mode][m.lhsraw] = m
        endif
      endfor
    endif
  endfor
  return maps
endfunction
" a mapping put at a key in one mode, or the key's taken away ({})
function! s:Put(maps, mode, key, map) abort
  let r = s:Raw(a:key)
  if empty(a:map)
    " (vim takes Ctrl+h away with Ctrl+Shift+h: put back)
    let plain = r.alt ==# '' ? substitute(a:key, '\cS-\ze[CM-]*.>$', '', '') : a:key
    let kept = plain ==# a:key ? {} : get(a:maps[a:mode], s:Raw(plain).raw, {})
    execute 'silent!' a:mode . 'unmap' a:key
    call s:Drop(a:maps, a:mode, r.raw)
    if !empty(kept)
      call mapset(a:mode, 0, kept)
    endif
    return
  endif
  let map = extend(copy(a:map), {'lhs': get(r, 'lhs', a:key), 'lhsraw': r.raw, 'buffer': 0})
  silent! unlet map.lhsrawalt
  if r.alt !=# ''
    let map.lhsrawalt = r.alt
  endif
  call mapset(a:mode, 0, map)
  let a:maps[a:mode][r.raw] = map
endfunction
function! s:Drop(maps, mode, raw) abort
  if has_key(a:maps[a:mode], a:raw)
    call remove(a:maps[a:mode], a:raw)
  endif
endfunction
function! s:Do(maps, mode, key, map) abort
  call add(s:undo, [a:mode, a:key, get(a:maps[a:mode], s:Raw(a:key).raw, {})])
  call s:Put(a:maps, a:mode, a:key, a:map)
endfunction
" a key typed as text or meant for the shell stays that while typing and in a terminal
function! s:Allowed(mode, key) abort
  if a:mode ==# 'i' || a:mode ==# 't'
    return a:key =~# '^<\%([CMSAT]-\)*F\d\+>' || a:key =~# (a:mode ==# 'i' ? '^<[CMAT]-' : '^<\%([CSMAT]-\)\{2,}\|^<M-')
  endif
  return 1
endfunction
function! s:Twins(keys) abort
  return flatten(map(copy(a:keys), {_, k -> has_key(s:twins, k) ? [k, s:twins[k]] : [k]}))
endfunction
" the mappings as the g:vimzip_key_ variables have them; sid: the vimrc's, whose mappings count
function! vimzip#shortcuts#Apply(sid) abort
  let [maps, s:told] = [s:Maps(), []]
  for [mode, key, old] in reverse(s:undo)
    call s:Put(maps, mode, key, old)
  endfor
  let s:undo = []
  let new = []
  let [maps, all] = [s:Maps(), vimzip#shortcuts#All()]
  for id in s:order
    let [act, keys] = [s:actions[id], all[id]]
    if s:Own(id) is v:null && len(keys) == len(act.keys)
      continue
    endif
    for mode in split(act.modes, '\zs')
      let had = filter(map(s:Twins(act.keys), {_, k -> [k, get(maps[mode], s:Raw(k).raw, {})]}), {_, h -> get(h[1], 'sid', -1) == a:sid})
      " (Ctrl+w deletes a word while typing: a Ctrl+letter counts there only for what had one there)
      let ctrl = mode !=# 'i' || !empty(filter(copy(had), {_, h -> h[0] =~# '^<C-.>$'}))
      for key in empty(had) ? [] : filter(s:Twins(keys), {_, k -> s:Allowed(mode, k) && (ctrl || k !~# '^<C-.>$') && !s:In(s:Twins(act.keys), k)})
        call add(new, [mode, key, had[0]])
      endfor
      " (an F-key of an action with normal mode's mapping only: typed as "<F6>" into the text otherwise)
      for key in empty(had) && mode =~# '[ix]' ? filter(s:Twins(keys), {_, k -> s:Allowed('t', k)}) : []
        call add(new, [mode, key, [key, {'rhs': '<Esc>' . key}]])
      endfor
      for [key, _] in had
        if !s:In(s:Twins(keys), key)
          call s:Do(maps, mode, key, {})
        endif
      endfor
    endfor
  endfor
  for [mode, key, had] in new
    try
      " (<Esc><F2>, to leave insert mode first: the key itself is in it)
      if substitute(had[1].rhs, 'C-M-', 'M-C-', '') ==? '<Esc>' . substitute(had[0], 'C-M-', 'M-C-', '')
        call add(s:undo, [mode, key, get(maps[mode], s:Raw(key).raw, {})])
        execute mode . 'map <silent>' key '<Esc>' . key
      else
        call s:Do(maps, mode, key, had[1])
      endif
    catch
      echomsg 'vimzip: ' . key . ': ' . v:exception
    endtry
  endfor
endfunction

" an action done as by its key, on the selection there was (visual); one left without a key too
function! vimzip#shortcuts#Run(id, visual) abort
  let mode = a:visual && stridx(s:actions[a:id].modes, 'x') >= 0 ? 'x' : 'n'
  let map = {}
  for key in vimzip#shortcuts#Of(a:id)
    let map = empty(map) ? maparg(key, mode, 0, 1) : map
  endfor
  for u in empty(map) ? s:undo : []
    let map = u[0] ==# mode && index(s:actions[a:id].keys, u[1]) >= 0 ? u[2] : map
  endfor
  if empty(map)
    return
  endif
  " (its mapping under another name: some terminals' Ctrl+Shift+v is a plain Ctrl+v, fed as one too)
  let raw = "\<Plug>(vimzip-run)"
  let map = extend(copy(map), {'lhs': '<Plug>(vimzip-run)', 'lhsraw': raw, 'buffer': 0})
  silent! unlet map.lhsrawalt
  call mapset(mode, 0, map)
  call feedkeys(mode ==# 'x' ? 'gv' : '', 'n')
  call feedkeys(raw, 'm')
endfunction

" ─── the help and the Space menu ─────────────────────────────────────────────────────────────────
" {'Ctrl+p': [keys shown in its place]}: vimzip's keys that are not theirs now
function! vimzip#shortcuts#Moved() abort
  let [moved, all] = [{}, vimzip#shortcuts#All()]
  for id in s:order
    let keys = all[id]
    if s:Own(id) is v:null && len(keys) == len(s:actions[id].keys)
      continue
    endif
    let now = empty(keys) ? ['(no key)'] : map(copy(keys), 'vimzip#shortcuts#Show(v:val)')
    for [i, k] in items(s:actions[id].keys)
      let moved[vimzip#shortcuts#Show(k)] = i ? [] : now
    endfor
  endfor
  return moved
endfunction
" a message that names a key ("Space cp lists them"), with the key that does it now
function! vimzip#shortcuts#Told(text) abort
  if empty(getcompletion('g:vimzip_key_', 'var'))
    return a:text
  endif
  if empty(s:told)
    call s:Tell()
  endif
  let now = s:told[1]
  return s:told[0] ==# '' ? a:text : substitute(a:text, s:told[0], '\=now[submatch(0)]', 'g')
endfunction
let s:told = []  " [pattern of the keys that are others now, {key: the one now}], until the next change
function! s:Tell() abort
  let [now, all] = [{}, vimzip#shortcuts#All()]
  for id in s:order
    let left = all[id]
    for k in s:actions[id].keys
      if !s:In(left, k)
        let now[vimzip#shortcuts#Show(k)] = empty(left) ? 'no key' : vimzip#shortcuts#Show(left[0])
      endif
    endfor
  endfor
  let keys = map(sort(keys(now), {a, b -> strlen(b) - strlen(a)}), 'escape(v:val, "\\")')
  let s:told = [empty(keys) ? '' : '\C\V\%(\[[:alnum:]+]\)\@<!\%(' . join(keys, '\|') . '\)\%(\[[:alnum:]]\)\@!', now]
endfunction
" {'x': name} for the keys under Space that are one's own
function! vimzip#shortcuts#Leader() abort
  let words = {}
  for id in s:order
    for k in s:Own(id) is v:null ? [] : s:Own(id)
      if k =~# '^<Space>.'
        let words[k[7 :]] = tolower(s:actions[id].name[0]) . s:actions[id].name[1 :]
      endif
    endfor
  endfor
  return words
endfunction
