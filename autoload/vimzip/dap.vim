" the debugger for Python (debugpy) and Go (delve), over the debug adapter protocol; gdb's is termdebug.
" F5 comes here from s:Debug() in the vimrc. While it runs, g:vimzip_dap is set and termdebug's
" commands (:Over, :Step, :Evaluate...) are here under the same names, so the keys are the same.

let s:s = {}  " the session: lang, run, ch, state (starting, running, paused), thread, frames...
let s:last = {}  " [folder, language]: what was debugged there
let s:signs = 'vimzip_break'

function! s:Say(msg, ...) abort
  call call('VimzipSay', [a:msg] + a:000)
endfunction
function! s:Get(name, default) abort
  return get(g:, 'vimzip_debug_' . a:name, a:default)
endfunction

" ─── what to run ─────────────────────────────────────────────────────────────────────────────────
" words as a shell reads them: quotes and backslashes
function! s:Words(text) abort
  let [words, rest] = [[], trim(a:text)]
  while rest !=# ''
    let word = matchstr(rest, '^\%(\\.\|"\%(\\.\|[^"\\]\)*"\|''[^'']*''\|[^[:space:]]\)\+')
    let rest = substitute(rest[len(word) :], '^\s\+', '', '')
    call add(words, substitute(word, '\\\(.\)\|"\(\%(\\.\|[^"\\]\)*\)"\|''\([^'']*\)''',
          \ '\=submatch(1) . substitute(submatch(2), ''\\\(["\\$`]\)'', ''\1'', "g") . submatch(3)', 'g'))
  endwhile
  return words
endfunction
function! s:Path(name) abort
  return fnamemodify(a:name =~# '^\~\%(/\|$\)' ? $HOME . a:name[1 :] : a:name, ':p')
endfunction
" a folder as Go names it: ./cmd/app
function! s:Package(dir) abort
  let dir = fnamemodify(a:dir, ':p:s?/$??')
  let here = getcwd()
  return dir ==# here ? '.' : fnameescape(stridx(dir, here . '/') == 0 ? './' . dir[len(here) + 1 :] : dir)
endfunction

" what F5 suggests: this file when it is a program or a test, else what was debugged here last
function! s:Suggest(lang) abort
  let last = get(s:last, getcwd() . "\n" . a:lang, '')
  let file = expand('%:p')
  if &filetype !=# a:lang || &buftype !=# '' || !filereadable(file)
    return last
  endif
  let name = fnameescape(fnamemodify(file, ':.'))
  if a:lang ==# 'python'
    let main = search('^if\s\+(\=\s*__name__\s*==', 'nw') > 0
    let test = !main && expand('%:t') =~# '^tests\=\.py$\|^test_.*\.py$\|_test\.py$'
    let own = name
    if test
      " (the test the cursor is in, as Space ct; by unittest where there is no pytest)
      let at = vimzip#test#Find('near', '', 1)
      let [names, pytest] = [get(at, 'names', []), get(at, 'pytest', 1)]
      let last_one = get(names, -1, '') =~# '^test' ? '' : '.*'
      let own = get(at, 'django', '') !=# '' ? fnameescape(fnamemodify(at.django . '/manage.py', ':.')) . ' test ' . matchstr(at.cmd, "test '\\zs[^']*") : pytest ? '-m pytest ' . join([name] + names, '::') : '-m unittest ' . (empty(names) ? '' : '-k *.' . join(names, '.') . last_one . ' ') . name
    endif
    " (the arguments it was given last time come with it)
    return !main && !test && last !=# '' || last ==# own || stridx(last, own . ' ') == 0 ? last : own
  endif
  if file =~# '_test\.go$'
    " (the one the cursor is in, as Space ct: a subtest too)
    let run = vimzip#test#Find('near', '', 1)
    let test = get(run, 'regex', '')
    let test = test =~# '[^[:alnum:]_^$/]' ? shellescape(test) : test
    return s:Package(expand('%:p:h')) . (test ==# '' ? ' -test.v' : run.names[0] =~# '^Benchmark' ? ' -test.run ^$ -test.bench ' . test : ' -test.run ' . test)
  endif
  " (a file left out of the package, "go:build ignore", is run by itself)
  let own = search('^//go:build ignore', 'nw') ? name : s:Package(expand('%:p:h'))
  let main = search('^package\s\+main\>', 'nw') > 0
  return !main && last !=# '' || last ==# own || stridx(last, own . ' ') == 0 ? last : main ? own : ''
endfunction

function! vimzip#dap#start(lang) abort
  let run = s:Suggest(a:lang)
  if run ==# '' || s:Get('ask', 1)
    let run = trim(input(a:lang ==# 'go' ? 'Debug (package and its arguments): ' : 'Debug (file or -m module, and its arguments): ', run, 'file'))
    redraw
  endif
  if run !=# ''
    call s:Start(a:lang, run)
  endif
endfunction
function! s:Start(lang, run) abort
  let words = s:Words(a:run)
  if empty(words)
    return
  endif
  let launch = a:lang ==# 'go' ? s:Go(words) : s:Python(words)
  if type(launch) == v:t_string
    call s:Say(launch, 'WarningMsg')
    return
  endif
  call extend(launch.args, {'request': 'launch', 'name': 'vimzip', 'stopOnEntry': s:Get('stop_at_start', 0) ? v:true : v:false})
  let s:last[getcwd() . "\n" . a:lang] = a:run
  " (the terminal of the one before; its panel is used again)
  call s:DropTerm()
  let s:s = {'lang': a:lang, 'run': a:run, 'state': 'starting', 'launch': launch, 'thread': 0, 'frames': [], 'at': 0,
        \ 'tree': [], 'n': 0, 'said': '', 'out': [], 'ids': {}, 'why': '', 'window': win_getid()}
  let g:vimzip_dap = a:lang
  call s:Commands()
  if a:lang ==# 'go'
    call s:Dlv()
  else
    let s:s.job = job_start(launch.adapter, {'mode': 'dap', 'cwd': '/', 'noblock': 1, 'err_mode': 'nl', 'callback': function('s:Message', [s:s]),
          \ 'err_cb': function('s:Error', [s:s]), 'exit_cb': function('s:AdapterGone', [s:s])})
    if job_status(s:s.job) !=# 'run'
      call s:End('The Python debugger did not start')
      return
    endif
    let s:s.ch = job_getchannel(s:s.job)
    call s:Hello()
  endif
endfunction

" ─── Python ──────────────────────────────────────────────────────────────────────────────────────
" the project's Python: the one set, the active environment, a .venv above the file, or the system's
function! s:PythonOf(dir) abort
  let set = s:Get('python', '')
  if set !=# ''
    return exepath(set =~# '/' ? s:Path(set) : set)
  endif
  for env in [$VIRTUAL_ENV] + map(finddir('.venv', vimzip#file#Up(a:dir), -1) + finddir('venv', vimzip#file#Up(a:dir), -1), 'fnamemodify(v:val, ":p")') + [$CONDA_PREFIX]
    if env !=# '' && executable(env . '/bin/python')
      return simplify(env . '/bin/python')
    endif
  endfor
  return exepath('python3') ?? exepath('python')
endfunction
" how to start debugpy: from the project's Python, or any other that has it (it debugs them all)
function! s:Debugpy(python) abort
  for p in uniq([a:python, exepath('python3'), exepath('python')])
    if p !=# ''
      call system('cd / && ' . shellescape(p) . ' -c ' . shellescape('import sys, importlib.util as u; sys.exit(not u.find_spec("debugpy"))'))
      if !v:shell_error
        return [p, '-m', 'debugpy.adapter']
      endif
    endif
  endfor
  for p in [exepath('debugpy-adapter'), expand('~/.local/bin/debugpy-adapter')]
    if executable(p)
      return [p]
    endif
  endfor
  return []
endfunction
function! s:Python(words) abort
  let module = a:words[0] ==# '-m'
  let file = module ? '' : s:Path(a:words[0])
  if module && len(a:words) < 2
    return 'Which module? -m name'
  elseif !module && !filereadable(file)
    return 'No such file: ' . a:words[0]
  endif
  " (tests run from the top of their project, as Space ct runs them: in a folder below it, or above, they
  " did not find the project's own modules, nor its .venv)
  let [words, dir] = [copy(a:words), getcwd()]
  if module && a:words[1] =~# '^\%(pytest\|unittest\)$'
    for i in range(2, len(words) - 1)
      let path = matchstr(words[i], '^.\{-}\ze\%(::\|$\)')
      let full = path =~# '^-' || path ==# '' ? '' : s:Path(path)
      if filereadable(full) && full =~# '\.py$'
        let dir = vimzip#test#PythonTop(full)
        let words[i] = (stridx(full, dir . '/') == 0 ? strpart(full, strlen(dir) + 1) : full) . strpart(words[i], strlen(path))
        break
      endif
    endfor
  endif
  let python = s:PythonOf(module ? dir : fnamemodify(file, ':h'))
  if python ==# ''
    return s:Get('python', '') !=# '' ? 'Not a Python: ' . s:Get('python', '') . ' (Space , debug)' : 'Python is not installed'
  endif
  let adapter = s:Debugpy(python)
  if empty(adapter)
    return 'Debugging Python needs debugpy: pip install debugpy (or pipx)'
  endif
  let args = {'type': 'python', 'cwd': dir, 'python': [python], 'args': words[module ? 2 : 1 :], 'console': 'integratedTerminal',
        \ 'justMyCode': s:Get('libraries', 0) ? v:false : v:true, 'subProcess': v:false, 'showReturnValue': v:true,
        \ 'variablePresentation': {'special': 'hide', 'function': 'hide', 'class': 'group', 'protected': 'inline'}}
  return {'adapter': adapter, 'args': extend(args, module ? {'module': a:words[1]} : {'program': file})}
endfunction

" ─── Go ──────────────────────────────────────────────────────────────────────────────────────────
function! s:Go(words) abort
  let at = s:Path(a:words[0])
  let args = a:words[1 :]
  if !isdirectory(at) && !filereadable(at)
    return 'No such package: ' . a:words[0]
  endif
  let dlv = ''
  for p in [exepath('dlv'), $GOBIN . '/dlv', split($GOPATH . ':', ':', 1)[0] . '/bin/dlv', expand('~/go/bin/dlv')]
    if p =~# '^/' && executable(p) && dlv ==# ''
      let dlv = p
    endif
  endfor
  if dlv ==# ''
    return 'Debugging Go needs delve: go install github.com/go-delve/delve/cmd/dlv@latest'
  endif
  let binary = !isdirectory(at) && at !~# '\.go$'
  if !binary && !executable('go')
    return 'Go is not installed'
  endif
  let dir = isdirectory(at) ? substitute(at, '\(.\)/$', '\1', '') : fnamemodify(at, ':h')
  let test = !binary && match(args, '^-test\.') >= 0
  if !test && isdirectory(at) && empty(filter(readdir(at, {n -> n =~# '\.go$' && n !~# '_test\.go$'}),
        \ {_, n -> match(readfile(at . '/' . n), '^package\s\+main\>') >= 0}))
    return 'Not a program (no package main): ' . a:words[0]
  endif
  " (a test runs in its package's folder, as go test does)
  let set = {'type': 'go', 'mode': binary ? 'exec' : test ? 'test' : 'debug', 'program': isdirectory(at) ? dir : at, 'args': args,
        \ 'cwd': test ? dir : getcwd()}
  if !binary
    let set.output = tempname()
    " (a test file left out without its tag)
    let tags = test && expand('%:p') =~# '_test\.go$' ? get(vimzip#test#Find('near', '', 1), 'tags', '') : ''
    let set.buildFlags = trim(s:Get('go_flags', '') . ' ' . (s:Get('go_flags', '') =~# '-tags' ? '' : tags))
  endif
  return {'adapter': [dlv, 'dap', '--listen=127.0.0.1:0'], 'cwd': dir, 'args': set}
endfunction
" delve runs in the program's terminal, which the program then has for itself; the port it listens on is
" in its first line
function! s:Dlv() abort
  if s:Term(s:s.launch.adapter, s:s.launch.cwd, {})
    call s:DlvPort(s:s, 100)
  endif
endfunction
function! s:DlvPort(s, tries, ...) abort
  if a:s isnot s:s || !has_key(a:s, 'term')
    return
  endif
  let text = join(map(range(1, 6), 'term_getline(a:s.term, v:val)'), '')
  let port = matchstr(text, 'listening at: *127\.0\.0\.1:\zs\d\+')
  if port ==# '' || get(a:s, 'port', '') !=# port
    " (twice the same: not half of it drawn)
    let a:s.port = port
    if a:tries > 0
      call timer_start(port ==# '' ? 100 : 20, function('s:DlvPort', [a:s, a:tries - 1]))
    else
      call s:End('delve did not start')
    endif
    return
  endif
  let a:s.ch = ch_open('127.0.0.1:' . port, {'mode': 'dap', 'waittime': 2000, 'callback': function('s:Message', [a:s]), 'close_cb': function('s:AdapterGone', [a:s])})
  if ch_status(a:s.ch) !=# 'open'
    call s:End('delve does not answer')
    return
  endif
  call s:Hello()
endfunction

" ─── the protocol ────────────────────────────────────────────────────────────────────────────────
" (an answer for a session that is over is dropped)
function! s:Ask(command, args, ...) abort
  if !has_key(s:s, 'ch') || ch_status(s:s.ch) !=# 'open'
    return
  endif
  call ch_sendexpr(s:s.ch, {'type': 'request', 'command': a:command, 'arguments': a:args},
        \ {'callback': function('s:Answer', [s:s, a:0 ? a:1 : 0])})
endfunction
function! s:Answer(s, Then, ch, msg) abort
  if a:s is s:s && type(a:Then) == v:t_func
    call a:Then(a:msg)
  endif
endfunction
function! s:Why(msg) abort
  let error = get(get(a:msg, 'body', {}), 'error', {})
  let text = type(error) == v:t_dict ? get(error, 'format', '') : ''
  for [name, value] in type(error) == v:t_dict ? items(get(error, 'variables', {}) ?? {}) : []
    let text = substitute(text, '{' . name . '}', escape(value, '\&~'), 'g')
  endfor
  return split(text ?? get(a:msg, 'message', '') ?? 'it failed', "\n")[0]
endfunction
function! s:Hello() abort
  call s:Ask('initialize', {'clientID': 'vimzip', 'clientName': 'vimzip', 'adapterID': s:s.lang ==# 'go' ? 'go' : 'debugpy', 'pathFormat': 'path',
        \ 'linesStartAt1': v:true, 'columnsStartAt1': v:true, 'supportsVariableType': v:true, 'supportsRunInTerminalRequest': v:true}, function('s:Launch'))
  call s:Say(s:s.lang ==# 'go' && s:s.launch.args.mode !=# 'exec' ? 'Building ...' : 'Starting the debugger ...')
endfunction
function! s:Launch(msg) abort
  let s:s.can = get(a:msg, 'body', {})
  call s:Ask('launch', s:s.launch.args, function('s:Launched'))
endfunction
function! s:Launched(msg) abort
  if !get(a:msg, 'success', v:false)
    let out = split(join(s:s.out, ''), "\n")
    let dir = get(s:s.launch, 'cwd', '')
    let errors = dir ==# '' ? [] : s:BuildErrors(out, dir)
    call s:End(empty(errors) ? 'Not started: ' . s:Why(a:msg) : 'It does not build: ' . len(errors) . (len(errors) == 1 ? ' error' : ' errors'))
    " (nothing ran in it)
    call s:DropTerm()
    if !empty(errors)
      call setqflist([], ' ', {'title': 'go build', 'items': errors})
      try
        execute 'botright copen' min([10, len(errors) + 1])
      catch /^Vim\%((\a\+)\)\=:E36:/
      endtry
    endif
  endif
endfunction
" what the Go compiler said, as a list to go through
function! s:BuildErrors(out, dir) abort
  let items = []
  for line in a:out
    let m = matchlist(line, '^\%(vet: \)\=\(\S.\{-}\.go\):\(\d\+\):\%(\(\d\+\):\)\= \(.*\)')
    if !empty(m)
      call add(items, {'filename': m[1] =~# '^/' ? m[1] : simplify(a:dir . '/' . m[1]), 'lnum': m[2], 'col': m[3], 'text': substitute(m[4], ' (exit status \d\+)$', '', ''), 'type': 'E'})
    endif
  endfor
  return items
endfunction

function! s:Message(s, ch, msg) abort
  if a:s isnot s:s || type(a:msg) != v:t_dict
    return
  endif
  let body = get(a:msg, 'body', {})
  if get(a:msg, 'type', '') ==# 'request'
    call s:Request(a:msg)
    return
  endif
  let event = get(a:msg, 'event', '')
  if event ==# 'initialized'
    call s:Configure()
  elseif event ==# 'stopped'
    call s:Stopped(body)
  elseif event ==# 'continued'
    call s:Running()
  elseif event ==# 'output' && get(body, 'category', 'console') !=# 'telemetry'
    " (the program's own goes to its terminal; this is what the debugger says)
    call add(s:s.out, get(body, 'output', ''))
    if len(s:s.out) > 200
      call remove(s:s.out, 0)
    endif
  elseif event ==# 'breakpoint'
    call s:Placed(get(s:s.ids, get(body.breakpoint, 'id', -1), []), body.breakpoint)
  elseif event ==# 'exited'
    let s:s.code = get(body, 'exitCode', 0)
  elseif event ==# 'terminated'
    " (exited may come right after it)
    call timer_start(150, {-> a:s is s:s ? s:Ended() : 0})
  endif
endfunction
" the adapter asks: only debugpy, for the program's terminal
function! s:Request(msg) abort
  let ok = v:false
  if a:msg.command ==# 'runInTerminal'
    let args = a:msg.arguments
    let env = filter(copy(get(args, 'env', {}) ?? {}), 'type(v:val) == v:t_string')
    let ok = s:Term(args.args, get(args, 'cwd', '') ?? getcwd(), env) ? v:true : v:false
  endif
  if has_key(s:s, 'ch')
    call ch_sendexpr(s:s.ch, {'type': 'response', 'request_seq': a:msg.seq, 'success': ok, 'command': a:msg.command, 'body': {}})
  endif
endfunction
function! s:Error(s, ch, msg) abort
  if a:s is s:s
    call add(s:s.out, a:msg . "\n")
  endif
endfunction
function! s:AdapterGone(s, ...) abort
  if a:s is s:s
    call timer_start(200, {-> a:s is s:s ? s:Ended() : 0})
  endif
endfunction

" ─── breakpoints ─────────────────────────────────────────────────────────────────────────────────
" they are the vimrc's signs (F9), sent when the program starts and as they change
function! s:Configure() abort
  for b in getbufinfo({'buflisted': 1})
    if !empty(sign_getplaced(b.bufnr, {'group': s:signs})[0].signs)
      call vimzip#dap#breaks(b.bufnr)
    endif
  endfor
  " (Python's uncaught exceptions; Go's panics and fatal errors)
  let filters = filter(copy(get(s:s.can, 'exceptionBreakpointFilters', []) ?? []), 's:Get("exceptions", 1) && v:val.filter =~# "^\\%(uncaught\\|unrecovered-panic\\|runtime-fatal-throw\\)$"')
  call s:Ask('setExceptionBreakpoints', {'filters': map(filters, 'v:val.filter')})
  call s:Ask('configurationDone', {})
  call s:Running()
endfunction
function! vimzip#dap#breaks(buf) abort
  let path = fnamemodify(bufname(a:buf), ':p')
  if empty(s:s) || s:s.state ==# 'starting' && !has_key(s:s, 'can') || path !~# (s:s.lang ==# 'go' ? '\.go$' : '\.pyw\=$') && getbufvar(a:buf, '&filetype') !=# s:s.lang
    return
  endif
  let signs = sign_getplaced(a:buf, {'group': s:signs})[0].signs
  call s:Ask('setBreakpoints', {'source': {'path': path, 'name': fnamemodify(path, ':t')}, 'breakpoints': map(copy(signs), '{"line": v:val.lnum}'),
        \ 'lines': map(copy(signs), 'v:val.lnum'), 'sourceModified': v:false}, function('s:Taken', [a:buf, map(signs, 'v:val.id')]))
endfunction
function! s:Taken(buf, ids, msg) abort
  let list = get(get(a:msg, 'body', {}), 'breakpoints', []) ?? []
  for i in range(min([len(list), len(a:ids)]))
    if has_key(list[i], 'id')
      let s:s.ids[list[i].id] = [a:buf, a:ids[i]]
    endif
    call s:Placed([a:buf, a:ids[i]], list[i])
  endfor
endfunction
" ● taken, at the line the debugger chose; ○ not (a line without code)
function! s:Placed(sign, at) abort
  if empty(a:sign) || !bufexists(a:sign[0])
    return
  endif
  let [buf, id] = a:sign
  let now = sign_getplaced(buf, {'group': s:signs, 'id': id})[0].signs
  if empty(now)
    return
  endif
  let ok = get(a:at, 'verified', v:true)
  let line = ok ? get(a:at, 'line', 0) ?? now[0].lnum : now[0].lnum
  if line != now[0].lnum && !empty(sign_getplaced(buf, {'group': s:signs, 'lnum': line})[0].signs)
    call sign_unplace(s:signs, {'buffer': buf, 'id': id})
    return
  endif
  if line != now[0].lnum  " (placed again at another line, it stays at the old one too)
    call sign_unplace(s:signs, {'buffer': buf, 'id': id})
  endif
  call sign_place(id, s:signs, ok ? 'vimzip_break' : 'vimzip_break_off', buf, {'lnum': line, 'priority': 120})
endfunction

" ─── running and stopping ────────────────────────────────────────────────────────────────────────
function! s:Running() abort
  let s:s.state = 'running'
  let s:s.n += 1
  let n = s:s.n
  " (a step is over at once: the line and the values stay until then, without a flicker)
  call timer_start(200, {-> get(s:s, 'n', 0) == n ? s:Blank() : 0})
endfunction
function! s:Blank() abort
  let [s:s.frames, s:s.tree, s:s.said] = [[], [], '']
  call sign_unplace('vimzip_pc')
  call s:Render()
endfunction
function! s:Stopped(body) abort
  let s:s.state = 'paused'
  let s:s.n += 1
  let s:s.thread = get(a:body, 'threadId', s:s.thread)
  let s:s.said = ''
  let s:s.why = get(a:body, 'reason', '')
  let n = s:s.n
  let reason = get(a:body, 'reason', '')
  if reason ==# 'exception' || reason =~# 'panic\|fatal'
    let s:s.said = split((get(a:body, 'text', '') ?? get(a:body, 'description', '')) . "\n", "\n", 1)[0]
    call s:Ask('exceptionInfo', {'threadId': s:s.thread}, function('s:Exception', [n]))
  endif
  call s:Ask('stackTrace', {'threadId': s:s.thread, 'startFrame': 0, 'levels': 50}, function('s:Frames', [n]))
endfunction
function! s:Exception(n, msg) abort
  let body = get(a:msg, 'body', {})
  if a:n == s:s.n && get(a:msg, 'success', v:false)
    let name = get(body, 'exceptionId', '')
    let what = split(get(body, 'description', '') . "\n", "\n", 1)[0]
    let s:s.said = name ==# '' || stridx(what, name) == 0 ? what : what ==# '' ? name : name . ': ' . what
    call s:Render()
    call s:Say(s:s.said, 'WarningMsg')
  endif
endfunction
function! s:Frames(n, msg) abort
  if a:n != s:s.n
    return
  endif
  let s:s.frames = get(get(a:msg, 'body', {}), 'stackFrames', []) ?? []
  " (the first one of the project's: a panic is raised inside Go's runtime, a pause mostly comes in a sleep)
  let own = s:s.why ==# 'pause' || s:s.why ==# 'exception' ? s:Own(s:s.frames) : -1
  if own < 0 && s:s.why ==# 'pause' && s:s.lang ==# 'go'
    call s:Ask('threads', {}, {msg -> s:Elsewhere(a:n, map(get(get(msg, 'body', {}), 'threads', []) ?? [], 'v:val.id')[: 49], {})})
    return
  elseif own < 0
    let own = indexof(s:s.frames, {_, f -> get(f, 'presentationHint', '') !=# 'subtle' && s:File(f) !=# ''})
  endif
  call s:Frame(own >= 0 ? own : 0)
endfunction
function! s:Own(frames) abort
  return indexof(a:frames, {_, f -> stridx(s:File(f), getcwd() . '/') == 0})
endfunction
" Go paused in its scheduler, as when every goroutine sleeps: the first goroutine with the project's code
function! s:Elsewhere(n, threads, msg) abort
  let frames = get(get(a:msg, 'body', {}), 'stackFrames', []) ?? []
  if a:n != s:s.n
    return
  elseif s:Own(frames) >= 0
    let [s:s.frames, s:s.thread] = [frames, s:s.asked]
    call s:Frame(s:Own(frames))
  elseif empty(a:threads)
    call s:Frame(0)
  else
    let s:s.asked = a:threads[0]
    call s:Ask('stackTrace', {'threadId': a:threads[0], 'startFrame': 0, 'levels': 50}, function('s:Elsewhere', [a:n, a:threads[1 :]]))
  endif
endfunction
function! s:File(frame) abort
  let path = get(get(a:frame, 'source', {}) ?? {}, 'path', '')
  return filereadable(path) ? path : ''
endfunction
" a frame of the call stack shown: its line, its variables
function! s:Frame(at) abort
  if s:s.state !=# 'paused' || empty(s:s.frames)
    return
  endif
  let s:s.at = max([0, min([len(s:s.frames) - 1, a:at])])
  let frame = s:s.frames[s:s.at]
  call s:Show(s:s, s:s.n, s:File(frame), frame.line, 20)
  call s:Scopes()
endfunction
function! s:Show(s, n, file, line, tries, ...) abort
  if a:s isnot s:s || a:n != s:s.n || a:file ==# ''
    return
  endif
  " (no window can be changed from a list in a popup or the command-line window: once it is closed)
  if win_gettype() ==# 'popup' || getcmdwintype() !=# '' || mode() ==# 'c'
    if a:tries > 0
      call timer_start(500, function('s:Show', [a:s, a:n, a:file, a:line, a:tries - 1]))
    endif
    return
  endif
  if mode() =~# '^[iR]'
    stopinsert
  endif
  try
    call VimzipEditWin()
    if resolve(expand('%:p')) !=# resolve(a:file)
      execute 'edit' fnameescape(a:file)
    endif
    normal! m'
    call cursor(a:line, 1)
    normal! ^zv
    if winline() < 4 || winline() > winheight(0) - 3
      normal! zz
    endif
    highlight default debugPC ctermbg=58 guibg=#4b4b18
    call sign_define('vimzip_pc', {'linehl': 'debugPC'})
    call sign_unplace('vimzip_pc')
    call sign_place(1, 'vimzip_pc', 'vimzip_pc', bufnr(''), {'lnum': a:line, 'priority': 110})
    call s:Buttons()
  catch
    call s:Say(substitute(v:exception, '^Vim\%((\a\+)\)\=:', '', ''), 'WarningMsg')
  endtry
  " (the bar as well: it kept the line the cursor was on before the first stop)
  redrawstatus
  redraw
  " ("Building ..." goes)
  call s:Say(s:s.said, s:s.said ==# '' ? 'None' : 'WarningMsg')
endfunction

function! s:Resume(command) abort
  if s:s.state !=# 'paused'
    call s:Say(s:s.state ==# 'starting' ? 'The debugger is starting' : 'The program is running: Space dp pauses it, Space dq ends it')
    return
  endif
  call s:Running()
  let n = s:s.n
  call s:Ask(a:command, {'threadId': s:s.thread}, {msg -> get(msg, 'success', v:false) || n != s:s.n ? 0 : s:Refused(msg)})
endfunction
function! s:Refused(msg) abort
  let s:s.state = 'paused'
  let s:s.n += 1
  call s:Say(s:Why(a:msg), 'WarningMsg')
  call s:Ask('stackTrace', {'threadId': s:s.thread, 'startFrame': 0, 'levels': 50}, function('s:Frames', [s:s.n]))
endfunction
function! s:Pause() abort
  if s:s.state ==# 'running'
    call s:Ask('threads', {}, {msg -> s:PauseIn(get(get(msg, 'body', {}), 'threads', []) ?? [])})
  endif
endfunction
function! s:PauseIn(threads) abort
  call s:Ask('pause', {'threadId': s:s.thread ? s:s.thread : get(get(a:threads, 0, {}), 'id', 1)})
endfunction

" ─── the end ─────────────────────────────────────────────────────────────────────────────────────
function! s:Ended() abort
  let code = get(s:s, 'code', 0)
  if s:s.state ==# 'starting'
    let why = filter(split(join(s:s.out, ''), "\n"), 'v:val =~# "\\S"')
    call s:End('The debugger did not start' . (empty(why) ? '' : ': ' . why[-1]))
  else
    call s:End('The program ended' . (code ? ' with exit code ' . code : '') . s:Closes(), code ? 'WarningMsg' : 'None')
  endif
endfunction
" its window closed, once it is over
function! vimzip#dap#close() abort
  let w = bufwinid(get(s:, 'term', -1))
  if w > 0
    call s:DropTerm()
    call VimzipBottomBack('debug')
  endif
  return w > 0
endfunction
" the key that ends it closes the window then: q did, in it, which nothing said
function! s:Closes() abort
  let keys = vimzip#shortcuts#Of('debug_end')
  return bufwinid(get(s:, 'term', -1)) > 0 && !empty(keys) ? ' (' . vimzip#shortcuts#Show(keys[0]) . ' closes its window)' : ''
endfunction
" ended by the user; the program too
function! vimzip#dap#quit() abort
  if !empty(s:s)
    let term = get(s:s, 'term', -1)
    call s:Ask('disconnect', {'restart': v:false, 'terminateDebuggee': v:true})
    call s:End('Debugging ended' . s:Closes(), 'None')
    " (one that did not listen)
    call timer_start(1500, {-> bufexists(term) && term_getstatus(term) =~# 'running' ? job_stop(term_getjob(term), 'kill') : 0})
  endif
endfunction
function! s:End(msg, ...) abort
  let old = s:s
  let s:s = {}
  unlet! g:vimzip_dap
  call sign_unplace('vimzip_pc')
  for name in s:names
    execute 'silent! delcommand' name
  endfor
  call s:ButtonsOff()
  " (asked for the next run again)
  for b in getbufinfo({'buflisted': 1})
    for sign in sign_getplaced(b.bufnr, {'group': s:signs})[0].signs
      call sign_place(sign.id, s:signs, 'vimzip_break', b.bufnr, {'lnum': sign.lnum, 'priority': 120})
    endfor
  endfor
  let panel = bufwinid(get(s:, 'panel', -1))
  if panel > 0
    call win_execute(panel, 'silent! close')
  endif
  if has_key(old, 'ch')
    " (delve goes when it is told to; debugpy's adapter once its last message is out)
    if s:Open(old.ch) && old.lang ==# 'go' && a:msg !~# '^Debugging ended'
      call ch_sendexpr(old.ch, {'type': 'request', 'command': 'disconnect', 'arguments': {'terminateDebuggee': v:true}}, {'callback': {-> 0}})
    endif
    call timer_start(1000, {-> s:Close(old)})
  endif
  " (after the windows are drawn again, which wiped it)
  let how = a:0 ? a:1 : 'WarningMsg'
  let s:again = 0
  call timer_start(60, {-> s:again ? 0 : s:Say(a:msg, how)})
endfunction
" vim left while debugging: the program is ended first (left to the hangup, a paused one sometimes stayed)
function! s:Leave() abort
  if !empty(s:s)
    call s:Ask('disconnect', {'restart': v:false, 'terminateDebuggee': v:true})
    let jobs = filter([get(s:s, 'job', v:null), bufexists(get(s:s, 'term', -1)) ? term_getjob(s:s.term) : v:null], 'type(v:val) == v:t_job')
    let s:s = {}
    for _ in range(20)
      " (the program's, the last one; debugpy's adapter only waits for another)
      if empty(jobs) || job_status(jobs[-1]) !=# 'run'
        break
      endif
      sleep 50m
    endfor
    for job in jobs
      call job_stop(job, 'kill')
    endfor
  endif
endfunction
augroup vimzip_dap
  autocmd!
  autocmd VimLeavePre * call s:Leave()
augroup END
function! s:Open(ch) abort
  return ch_status(a:ch) ==# 'open'
endfunction
function! s:Close(old) abort
  if s:Open(a:old.ch)
    call ch_close(a:old.ch)
  endif
  if has_key(a:old, 'job') && job_status(a:old.job) ==# 'run'
    call job_stop(a:old.job)
  endif
endfunction

" ─── windows ─────────────────────────────────────────────────────────────────────────────────────
function! s:DropTerm() abort
  let old = get(s:, 'term', -1)
  if bufexists(old)
    if term_getstatus(old) =~# 'running'
      call job_stop(term_getjob(old), 'kill')
    endif
    execute 'silent! bwipeout!' old
  endif
  let s:term = -1
endfunction
" the program's terminal, with the variables over it, beside the source; under it when it is narrow
function! s:Term(argv, cwd, env) abort
  let from = win_getid()
  call VimzipEditWin()
  call VimzipBottomAway('debug')
  let source = win_getid()
  let wide = winwidth(0) >= 90 || winwidth(0) >= 48 && winheight(0) < 16
  let [width, height] = [max([min([40, winwidth(0) / 2]), min([90, winwidth(0) * 2 / 5])]), max([5, min([&lines / 3, winheight(0) / 2])])]
  try
    execute wide ? 'rightbelow vertical ' . width . 'new' : 'rightbelow ' . height . 'new'
    let blank = bufnr('')
    let s:term = term_start(a:argv, {'curwin': 1, 'cwd': a:cwd, 'env': a:env, 'term_name': 'debugged-program', 'term_kill': 'hup'})
    if !s:term
      throw 'the program''s terminal did not start'
    endif
    let s:s.term = s:term
    call vimzip#dap#asks(s:term)
    if bufexists(blank) && blank != s:term
      execute 'silent! bwipeout' blank
    endif
    setlocal nobuflisted nonumber norelativenumber nocursorline signcolumn=no nolist
    nnoremap <buffer> <silent> q :<C-u>close <Bar> call VimzipEditWin()<CR>
    if s:Get('panel', 1)
      call s:Panel(wide)
    endif
  catch
    call win_gotoid(source)
    call s:End(v:exception =~# 'E36:' ? 'No room for the debugger: a bigger terminal, or a panel closed'
          \ : substitute(v:exception, '^Vim\%((\a\+)\)\=:', '', ''))
    return 0
  endtry
  call win_gotoid(source)
  call s:Buttons()
  if win_id2win(from) && getbufvar(winbufnr(from), '&buftype') ==# ''
    call win_gotoid(from)
  endif
  return 1
endfunction
" a program that wrote a question and waits for its answer: what was typed for it went into the code
function! vimzip#dap#asks(buf) abort
  let [s:asked, s:went] = ['', 0]
  call timer_stop(get(s:, 'asks', -1))
  let s:asks = timer_start(700, function('s:Asks', [a:buf, {}]), {'repeat': -1})
endfunction
function! s:Asks(buf, was, timer) abort
  if !bufexists(a:buf) || term_getstatus(a:buf) !~# 'running'
    return timer_stop(a:timer)
  endif
  let [row, col] = term_getcursor(a:buf)[0:1]
  let line = trim(term_getline(a:buf, row))
  let waits = col > 1 && line !=# '' && get(a:was, 'line', '') ==# line && s:asked !=# line
  let a:was.line = line
  if waits && bufnr('') != a:buf && mode() ==# 'n' && (empty(s:s) || s:s.state ==# 'running')
    let s:asked = line
    let keys = vimzip#shortcuts#Of('debug')
    call s:Say('The program waits for an answer: ' . (empty(keys) ? 'a click' : vimzip#shortcuts#Show(keys[0])) . ' goes to its window')
  endif
  if line !=# s:asked
    let s:asked = ''
  endif
  " (gdb stopped it: back to the code it stopped in, where the keys step on)
  if s:went && bufnr('') == a:buf && exists(':Source') == 2 && indexof(getbufinfo({'bufloaded': 1}), {_, b ->
        \ indexof(sign_getplaced(b.bufnr, {'group': 'TermDebug'})[0].signs, 'v:val.name ==# "debugPC"') >= 0}) >= 0
    let s:went = 0
    Source
  endif
endfunction
" into its window, when it waits (F5)
function! vimzip#dap#answer() abort
  let w = get(s:, 'asked', '') ==# '' ? 0 : bufwinid('^debugged-program$')
  if w <= 0 || w == win_getid() || term_getstatus(winbufnr(w)) !~# 'running'
    return 0
  endif
  call win_gotoid(w)
  let s:went = 1
  if mode() ==# 'n'
    normal! i
  endif
  return 1
endfunction
" (called in the terminal's window)
function! s:Panel(wide) abort
  if a:wide && winheight(0) < 9 || !a:wide && winwidth(0) < 60
    return
  endif
  execute a:wide ? 'aboveleft ' . (winheight(0) * 3 / 5) . 'new' : 'aboveleft vertical ' . (winwidth(0) / 2) . 'new'
  setlocal buftype=nofile bufhidden=wipe noswapfile nobuflisted nomodifiable nowrap nonumber norelativenumber nospell
        \ nocursorline signcolumn=no foldcolumn=0 nolist filetype=vimzipdebug
  let s:panel = bufnr('')
  syntax match VimzipDebugHead /^\%(CALL STACK\|VARIABLES\)$/
  syntax match VimzipDebugAt /^▶.*/
  syntax match VimzipDebugWhere /\S\+:\d\+$/
  syntax match VimzipDebugName /^\s\+\%([▸▾] \)\=\zs[^=]\{-}\ze = /
  syntax match VimzipDebugError /^! .*/
  highlight default link VimzipDebugHead Title
  highlight default link VimzipDebugAt Special
  highlight default link VimzipDebugWhere Comment
  highlight default link VimzipDebugName Identifier
  highlight default link VimzipDebugError WarningMsg
  nnoremap <buffer> <silent> <nowait> <CR> :<C-u>call <SID>Enter()<CR>
  nnoremap <buffer> <silent> <nowait> o :<C-u>call <SID>Enter()<CR>
  nnoremap <buffer> <silent> <2-LeftMouse> :<C-u>call <SID>Enter()<CR>
  nnoremap <buffer> <silent> <LeftRelease> <LeftRelease>:<C-u>call <SID>Enter(1)<CR>
  nnoremap <buffer> <silent> <nowait> K :<C-u>call <SID>Whole()<CR>
  nnoremap <buffer> <silent> <nowait> q :<C-u>close <Bar> call VimzipEditWin()<CR>
  call s:Render()
endfunction
" :Var: the panel again after q
function! s:Var() abort
  let w = bufwinid(get(s:, 'panel', -1))
  if w > 0
    call win_gotoid(w)
    return
  endif
  let t = bufwinid(get(s:s, 'term', -1))
  try
    if t > 0
      call win_gotoid(t)
      call s:Panel(winheight(0) >= 9)
    endif
  catch /^Vim\%((\a\+)\)\=:E36:/
  endtry
  if bufwinid(get(s:, 'panel', -1)) < 0
    call s:Say('No room for the variables: a bigger terminal, or a panel closed', 'WarningMsg')
  endif
endfunction

" ─── variables ───────────────────────────────────────────────────────────────────────────────────
" a node: name, value, ref (what is in it), path (kept open by it at the next stop), kids
let s:opened = {}
function! s:Scopes() abort
  let n = s:s.n
  let frame = s:s.at
  let s:s.tree = []
  call s:Render()
  call s:Ask('scopes', {'frameId': s:s.frames[frame].id}, {msg -> n == s:s.n && frame == s:s.at ? s:Scoped(get(get(msg, 'body', {}), 'scopes', []) ?? []) : 0})
endfunction
function! s:Scoped(scopes) abort
  let s:s.tree = map(copy(a:scopes), {i, v -> {'name': v.name, 'value': '', 'ref': v.variablesReference, 'path': v.name, 'kids': [],
        \ 'open': get(s:opened, v.name, i == 0)}})
  for node in s:s.tree
    call s:Load(node)
  endfor
  call s:Render()
endfunction
function! s:Load(node) abort
  if !a:node.open || !a:node.ref
    return
  endif
  let n = s:s.n
  let tree = s:s.tree
  let ask = {'variablesReference': a:node.ref}
  if get(a:node, 'indexed', 0) > 100
    call extend(ask, {'filter': 'indexed', 'start': 0, 'count': 100})
  endif
  call s:Ask('variables', ask, {msg -> n == s:s.n && tree is s:s.tree ? s:Loaded(a:node, get(get(msg, 'body', {}), 'variables', []) ?? []) : 0})
endfunction
function! s:Loaded(node, vars) abort
  let a:node.kids = map(a:vars[: 299], {_, v -> s:Node(a:node.path, v)})
  let more = max([len(a:vars), get(a:node, 'indexed', 0)]) - len(a:node.kids)
  if more > 0
    call add(a:node.kids, {'name': '… ' . more . ' more', 'value': '', 'ref': 0, 'path': '', 'kids': [], 'open': 0})
  endif
  for kid in a:node.kids
    call s:Load(kid)
  endfor
  call s:Render()
endfunction
function! s:Node(path, v) abort
  let path = a:path . "\n" . a:v.name
  return {'name': a:v.name, 'value': get(a:v, 'value', ''), 'ref': get(a:v, 'variablesReference', 0), 'indexed': get(a:v, 'indexedVariables', 0) ?? 0,
        \ 'path': path, 'kids': [], 'open': get(s:opened, path, 0)}
endfunction

function! s:Render() abort
  let buf = get(s:, 'panel', -1)
  if bufwinid(buf) < 0 || empty(s:s)
    return
  endif
  let [lines, s:rows] = [[], []]
  let state = s:s.state ==# 'paused' ? (s:s.said ==# '' ? '' : '! ' . s:s.said) : s:s.state ==# 'running' ? 'Running ...' : 'Starting ...'
  if state !=# ''
    call s:Row(lines, state, {})
  endif
  if !empty(s:s.frames)
    call s:Row(lines, 'CALL STACK', {})
    for i in range(len(s:s.frames))
      let f = s:s.frames[i]
      let path = get(get(f, 'source', {}) ?? {}, 'path', '')
      call s:Row(lines, (i == s:s.at ? '▶ ' : '  ') . f.name . (path ==# '' ? '' : '  ' . fnamemodify(path, ':t') . ':' . f.line), {'frame': i})
    endfor
    call s:Row(lines, 'VARIABLES', {})
    call s:Nodes(lines, s:s.tree, '  ')
  endif
  let w = bufwinid(buf)
  let view = win_execute(w, 'echon string(winsaveview())')
  call setbufvar(buf, '&modifiable', 1)
  silent call deletebufline(buf, len(lines) + 1, '$')
  call setbufline(buf, 1, lines)
  call setbufvar(buf, '&modifiable', 0)
  call win_execute(w, 'call winrestview(' . view . ')')
endfunction
function! s:Row(lines, text, what) abort
  call add(a:lines, substitute(a:text, '\n', '\\n', 'g'))
  call add(s:rows, a:what)
endfunction
function! s:Nodes(lines, nodes, indent) abort
  for node in a:nodes
    let text = a:indent . (node.ref ? (node.open ? '▾ ' : '▸ ') : '  ') . node.name . (node.value ==# '' ? '' : ' = ' . node.value)
    call s:Row(a:lines, strcharpart(text, 0, 500), {'node': node})
    if node.open
      call s:Nodes(a:lines, node.kids, a:indent . '  ')
    endif
  endfor
endfunction
" Enter: a frame gone to, a variable opened or closed (a click: only on the arrow or a frame)
function! s:Enter(...) abort
  let row = get(get(s:, 'rows', []), line('.') - 1, {})
  if empty(s:s) || s:s.state !=# 'paused'
    return
  elseif has_key(row, 'frame')
    call s:Frame(row.frame)
  elseif has_key(row, 'node') && row.node.ref && (!a:0 || strcharpart(getline('.'), charcol('.') - 1, 1) =~# '[▸▾]')
    let row.node.open = !row.node.open
    let s:opened[row.node.path] = row.node.open
    call s:Load(row.node)
    call s:Render()
  endif
endfunction
function! s:Whole() abort
  let node = get(get(get(s:, 'rows', []), line('.') - 1, {}), 'node', {})
  if get(node, 'value', '') !=# ''
    call s:Popup([node.name . ' = '] + split(node.value, "\n"))
  endif
endfunction

" ─── values ──────────────────────────────────────────────────────────────────────────────────────
function! s:Popup(lines) abort
  let lines = a:lines[0] =~# ' = $' && len(a:lines) == 2 ? [a:lines[0] . a:lines[1]] : a:lines
  call popup_atcursor(lines, {'border': [], 'borderchars': ['─', '│', '─', '│', '╭', '╮', '╯', '╰'], 'padding': [0, 1, 0, 1], 'highlight': 'Normal',
        \ 'maxwidth': max([20, min([100, &columns - 8])]), 'maxheight': max([3, &lines / 2]), 'moved': 'any', 'filter': 'VimzipPopupKey', 'filtermode': 'n'})
endfunction
" K while paused: the name under the cursor with what it belongs to (a.b.c up to the word), or the
" selection; 0: not for the debugger
function! vimzip#dap#value(selected) abort
  if empty(s:s) || s:s.state !=# 'paused' || &filetype !=# s:s.lang
    return 0
  endif
  if a:selected
    let expr = join(getregion(getpos("'<"), getpos("'>"), {'type': visualmode()}), ' ')
  else
    let line = getline('.')
    let to = matchend(line, '\k*', col('.') - 1)
    let expr = matchstr(line[: max([0, to - 1])], '\%(\k\+\%(\[[^][]*\]\)*\.\)*\k\+$')
  endif
  if expr =~# '\k'
    call s:Evaluate(expr, 'hover')
  endif
  return 1
endfunction
function! s:Evaluate(expr, how) abort
  if s:s.state !=# 'paused' || empty(s:s.frames)
    call s:Say('Values can be asked for while the program is paused')
    return
  endif
  let expr = a:expr ==# '' ? expand('<cexpr>') : a:expr
  let n = s:s.n
  call s:Ask('evaluate', {'expression': expr, 'frameId': s:s.frames[s:s.at].id, 'context': a:how}, {msg -> n == s:s.n ? s:Evaluated(expr, a:how, msg) : 0})
endfunction
function! s:Evaluated(expr, how, msg) abort
  if !get(a:msg, 'success', v:false)
    call s:Say(split(s:Why(a:msg) . "\n", "\n", 1)[0], 'WarningMsg')
    return
  endif
  let body = a:msg.body
  let lines = [a:expr . ' = '] + split(get(body, 'result', ''), "\n")
  if get(body, 'variablesReference', 0)
    let n = s:s.n
    let ask = {'variablesReference': body.variablesReference}
    if (get(body, 'indexedVariables', 0) ?? 0) > 100
      call extend(ask, {'filter': 'indexed', 'start': 0, 'count': 100})
    endif
    call s:Ask('variables', ask, {msg -> n == s:s.n ? s:Popup([join(lines[: 1], '')] + lines[2 :]
          \ + map(get(get(msg, 'body', {}), 'variables', [])[: 99], '"  " . v:val.name . " = " . substitute(v:val.value, "\n", "\\\\n", "g")')) : 0})
  elseif len(lines) > 1
    call s:Popup(lines)
  endif
  " (it may have changed something: x = 5)
  if a:how ==# 'repl'
    call s:Scopes()
  endif
endfunction

" ─── commands and buttons ────────────────────────────────────────────────────────────────────────
let s:names = ['RunOrContinue', 'Continue', 'Over', 'Step', 'Finish', 'Stop', 'Run', 'Evaluate', 'Up', 'Down', 'Var', 'Program', 'Source', 'Break', 'Clear']
function! s:Commands() abort
  command! RunOrContinue call s:Resume('continue')
  command! Continue call s:Resume('continue')
  command! Over call s:Resume('next')
  command! Step call s:Resume('stepIn')
  command! Finish call s:Resume('stepOut')
  command! Stop call s:Pause()
  command! Run call s:Again()
  command! -nargs=* Evaluate call s:Evaluate(<q-args>, 'repl')
  command! -count=1 Up call s:Frame(s:s.at + <count>)
  command! -count=1 Down call s:Frame(s:s.at - <count>)
  command! Var call s:Var()
  command! Program call win_gotoid(bufwinid(get(s:s, 'term', -1)))
  command! Source call VimzipEditWin()
  command! Break call s:Break(1)
  command! Clear call s:Break(0)
endfunction
function! s:Again() abort
  let [lang, run] = [s:s.lang, s:s.run]
  call vimzip#dap#quit()
  let s:again = 1  " (not said "Debugging ended" over the new one's start)
  call s:Start(lang, run)
endfunction
function! s:Break(on) abort
  let here = sign_getplaced(bufnr(''), {'group': s:signs, 'lnum': line('.')})[0].signs
  if a:on && empty(here)
    call sign_place(0, s:signs, 'vimzip_break', bufnr(''), {'lnum': line('.'), 'priority': 120})
  elseif !a:on
    for sign in here
      call sign_unplace(s:signs, {'buffer': bufnr(''), 'id': sign.id})
    endfor
  endif
  call vimzip#dap#breaks(bufnr(''))
endfunction
" termdebug's buttons over the source
let s:bars = []
function! s:Buttons() abort
  if !has('menu') || &mouse ==# '' || index(s:bars, win_getid()) >= 0 || &buftype !=# ''
    return
  endif
  nnoremenu <silent> WinBar.Step :Step<CR>
  nnoremenu <silent> WinBar.Next :Over<CR>
  nnoremenu <silent> WinBar.Finish :Finish<CR>
  nnoremenu <silent> WinBar.Cont :Continue<CR>
  nnoremenu <silent> WinBar.Pause :Stop<CR>
  nnoremenu <silent> WinBar.Quit :call vimzip#dap#quit()<CR>
  call add(s:bars, win_getid())
endfunction
function! s:ButtonsOff() abort
  for w in s:bars
    if win_id2win(w)
      call win_execute(w, 'silent! aunmenu WinBar')
    endif
  endfor
  let s:bars = []
endfunction
