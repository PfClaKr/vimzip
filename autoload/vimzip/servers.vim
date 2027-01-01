" Language servers installed by vimzip (bin/vimzip-lsp, into ~/.local/share/vimzip, no root): a file whose
" language has none brings up a question in the corner, which takes no key but its own; :Lsp (Space cl)
" and :Settings install them too. g:vimzip_lsp_install = 0: never asked.

let s:prog = $VIMZIP . '/bin/vimzip-lsp'
let s:can = ['c', 'rust', 'python', 'go', 'typescript', 'lua', 'bash', 'zig', 'cmake']
" (shell scripts and CMakeLists.txt are mostly opened for a quick change: installed from :Lsp only)
let s:quiet = ['bash', 'cmake']
let s:asked = {}
let s:busy = ''   " the language being installed
let s:id = 0      " the popup in the corner
let s:ask = {}    " what it asks: {id, name, types, server, size}

function! vimzip#servers#Can(id) abort
  return index(s:can, a:id) >= 0 && executable(s:prog)
endfunction
function! vimzip#servers#Busy(id) abort
  return s:busy ==# a:id
endfunction

" ─── the question ────────────────────────────────────────────────────────────────────────────────
function! s:Stamp(id) abort
  return g:vimzip_home . '/.cache/vimzip/.lsp-later-' . a:id
endfunction
function! vimzip#servers#Offer(id, name, types) abort
  if has_key(s:asked, a:id) || !get(g:, 'vimzip_lsp_install', 1) || index(s:quiet, a:id) >= 0 || !vimzip#servers#Can(a:id)
        \ || index(VimzipLspNever(), a:id) >= 0 || localtime() - getftime(s:Stamp(a:id)) < 86400
    return
  endif
  let s:asked[a:id] = 1
  let out = []
  " (what it would be, or nothing when it cannot be: no network, no Go)
  call timer_start(1000, {-> job_start([s:prog, 'plan', a:id], {'in_io': 'null', 'err_io': 'null', 'out_cb': {_, l -> add(out, l)},
        \ 'exit_cb': {_, st -> timer_start(50, {-> st == 0 && !empty(out) ? s:Wait({'id': a:id, 'name': a:name, 'types': a:types,
        \   'server': split(out[0], "\t")[0], 'size': split(out[0], "\t")[1]}, 0) : 0})}})})
endfunction
" asked once such a file is in front and nothing else is going on
function! s:Wait(ask, times) abort
  " (installed by another vim meanwhile)
  if VimzipLspHas(a:ask.id)
    call VimzipLspNew(a:ask.id, 1)
    return
  endif
  let free = mode(1) ==# 'n' && state('moxs') ==# '' && !s:id && s:busy ==# '' && reg_recording() . reg_executing() ==# ''
        \ && empty(filter(popup_list(), 'has_key(popup_getoptions(v:val), "filter")'))
        \ && index(a:ask.types, &filetype) >= 0 && &buftype ==# '' && bufname('') !=# '' && &modifiable && !&readonly && !&diff
  if free
    call s:Ask(a:ask)
  elseif a:times < 300
    call timer_start(2000, {-> s:Wait(a:ask, a:times + 1)})
  endif
endfunction
function! s:Ask(ask) abort
  let [s:ask, s:since, s:count] = [a:ask, reltime(), 0]
  let s:keys = [['Enter install', "\<CR>"], ['Esc later', "\<Esc>"], ['N never for ' . a:ask.name, 'N']]
  call s:Corner(['Install ' . a:ask.server . ' for ' . a:ask.name . '?', 'Completion, errors, go to definition (' . a:ask.size . ', no root)',
        \ join(map(copy(s:keys), 'v:val[0]'), '   ')], {'filter': function('s:Filter'), 'filtermode': 'n', 'time': 60000})
  augroup vimzip_servers
    autocmd!
    " (another file or window in front: asked again when this one is back)
    autocmd BufLeave,WinLeave * ++once call s:Away()
  augroup END
endfunction
function! s:Away() abort
  if s:id && !empty(s:ask)
    let ask = s:ask
    call s:Close()
    call timer_start(2000, {-> s:Wait(ask, 0)})
  endif
endfunction
function! s:Filter(id, key) abort
  let key = a:key
  if key ==# "\<LeftMouse>"
    let m = getmousepos()
    if m.winid != a:id
      return 0
    endif
    let [key, at] = ['', 1]
    for [text, k] in s:keys
      let key = m.line == 3 && m.column >= at && m.column < at + strlen(text) ? k : key
      let at += strlen(text) + 3
    endfor
    if key ==# ''
      return 1
    endif
  elseif key[0] ==# "\x80"
    " (an arrow, or vim's own events, such as the cursor resting)
    return 0
  else
    let [counted, s:count] = [s:count, key =~# '^\d$']
    " (theirs: the Enter of r, 5 or a macro, the N of a search, a key typed just as this came up)
    if counted || mode(1) !=# 'n' || state('mo') !=# '' || reg_recording() . reg_executing() !=# ''
          \ || key ==# 'N' && v:hlsearch && @/ !=# '' || reltimefloat(reltime(s:since)) < 0.5
      return 0
    endif
  endif
  let ask = s:ask
  if key ==# "\<CR>"
    call s:Close()
    if VimzipLspHas(ask.id)
      call VimzipLspNew(ask.id, 1)
    else
      call vimzip#servers#Install(ask.id, ask.name)
    endif
  elseif key ==# "\<Esc>"
    call s:Close()
    silent! call writefile([], s:Stamp(ask.id))
  elseif key ==# 'N'
    call s:Close()
    call VimzipLspNever(ask.id)
    call VimzipSay(ask.name . ': not asked again (:Lsp ' . ask.id . ' install gets one)')
  else
    return 0
  endif
  return 1
endfunction

" ─── the corner ──────────────────────────────────────────────────────────────────────────────────
function! s:Close() abort
  if s:id
    call popup_close(s:id)
  endif
  let [s:id, s:ask] = [0, {}]
endfunction
function! s:Place() abort
  return {'line': &lines - &cmdheight - 1, 'col': &columns - 1, 'maxwidth': max([10, &columns - 6])}
endfunction
function! s:Corner(lines, opts) abort
  let ask = s:ask
  call s:Close()
  let s:ask = ask
  let s:id = popup_create(a:lines, extend(extend(s:Place(), {'pos': 'botright', 'tabpage': -1, 'border': [], 'padding': [0, 1, 0, 1],
        \ 'borderchars': ['─', '│', '─', '│', '╭', '╮', '╯', '╰'], 'highlight': 'Normal', 'zindex': 200, 'wrap': 0,
        \ 'callback': function('s:Gone')}), a:opts))
endfunction
augroup vimzip_servers_place
  autocmd!
  autocmd VimResized * if s:id | call popup_move(s:id, s:Place()) | endif
augroup END
function! s:Gone(id, _) abort
  let s:id = s:id == a:id ? 0 : s:id
endfunction

" ─── the work ────────────────────────────────────────────────────────────────────────────────────
function! vimzip#servers#Install(id, name) abort
  if s:busy !=# ''
    call VimzipSay('Another language server is being installed: try again when it is done', 'WarningMsg')
    return
  endif
  let [s:busy, s:asked[a:id], out] = [a:id, 1, []]
  let log = g:vimzip_home . '/.cache/vimzip/lsp-install.log'
  let s:ask = {}
  call s:Corner([a:name . ': getting its language server...'], {})
  " (it goes on when vim quits, but not in try.sh's temporary copy)
  let job = job_start([s:prog, 'install', a:id], {'in_io': 'null', 'err_io': 'file', 'err_name': log, 'stoponexit': $VIMZIP_HOME ==# '' ? '' : 'term',
        \ 'out_cb': {_, l -> add(out, l) is out && s:busy ==# a:id ? s:Corner([a:name . ': ' . l . '...'], {}) : 0},
        \ 'exit_cb': {_, st -> timer_start(50, {-> s:Installed(a:id, a:name, out, st, log)})}})
  if job_status(job) ==# 'fail'
    call s:Installed(a:id, a:name, [], 1, log)
  endif
endfunction
function! s:Installed(id, name, out, status, log) abort
  let s:busy = ''
  let text = a:name . ': ' . get(a:out, -1, 'the install could not start')
  if a:status == 0
    call s:Corner([text], {'time': 5000})
    call VimzipLspNew(a:id, 1)
  else
    let why = getfsize(a:log) > 0 ? ['(more in ' . fnamemodify(a:log, ':~') . ')'] : []
    call s:Corner([text] + why, {'time': 15000, 'highlight': 'WarningMsg', 'wrap': 1})
  endif
  call vimzip#settings#Fresh()
endfunction
function! vimzip#servers#Remove(id, name) abort
  let said = vimzip#servers#Can(a:id) ? trim(system(shellescape(s:prog) . ' remove ' . a:id)) : 'vimzip did not install one'
  let failed = v:shell_error
  call VimzipLspNew(a:id, 0)
  call VimzipSay(a:name . ': ' . said, failed ? 'WarningMsg' : 'None')
endfunction
