" ALE's own file of this name, with its columns turned into the language servers' and back: they
" count UTF-16 units (a Hangul letter is 1), vim and ALE bytes (3). On a line with Korean before
" it, a rename wrote over other letters (in half a letter's middle too), gd and K asked about
" another word, and the problems' marks were off.
runtime pack/vimzip/start/ale/autoload/ale/lsp.vim

" the server numbers its own requests to vim from 0 too (pyright: "client/registerCapability" right
" after starting), and ALE took one with the same number as the answer to its request: the first gd
" / K / gr after opening a file said "No definitions found", and pyright's problems stayed as they
" were at first; vim's requests start far from theirs. (Here, not at SourcePost: that does not come
" for a file read inside another autocommand, which is when this one mostly is.)
let g:ale_lsp_next_message_id = 1000000

let s:Create = funcref('ale#lsp#CreateMessageData')
let s:Read = funcref('ale#lsp#ReadMessageData')
" the file each completion or diagnostics request was about: their answers do not say
let s:asked = {}

function! ale#lsp#CreateMessageData(message) abort
  let message = a:message
  let params = get(message, 2, {})
  if type(params) == v:t_dict && (has_key(params, 'position') || has_key(params, 'range') || has_key(params, 'offset') || has_key(params, 'startOffset'))
    let message = deepcopy(message)
    call s:Out(message[2])
    " (the uses with the definition, as VSCode asks: without it pyright left out the use at the cursor)
    if message[1] ==# 'textDocument/references'
      let message[2].context.includeDeclaration = v:true
    endif
  endif
  let [id, data] = s:Create(message)
  if message[1] ==# 'textDocument/completion' || message[1] ==# 'textDocument/diagnostic'
    let s:asked[id] = [message[1], message[2].textDocument.uri]
  endif
  return [id, data]
endfunction

" (the answer to completionItem/resolve is about this file; see autoload/ale/completion.vim)
function! ale#lsp#About(id, uri) abort
  let s:asked[a:id] = ['completionItem/resolve', a:uri]
endfunction
" A server that ends as it starts (a broken install), or again and again: each check, so each edit, began it
" anew, and gd, gr and K did nothing, without a word. It is tried twice (five times in three minutes when
" it ran before, as VSCode does), then said why, and left; :Lsp {language} on tries again
let s:ends = {}
let s:begun = {}
function! ale#lsp#Broken(conn_id) abort
  return get(get(s:ends, a:conn_id, {}), 'broken', 0)
endfunction
function! ale#lsp#Again() abort
  let s:ends = {}
endfunction
let s:Start = funcref('ale#lsp#StartProgram')
function! ale#lsp#StartProgram(conn_id, executable, command) abort
  if ale#lsp#Broken(a:conn_id)
    call s:Stop(a:conn_id)
    return 0
  endif
  if !has_key(get(ale#lsp#GetConnections(), a:conn_id, {}), 'job_id')
    let s:begun[a:conn_id] = reltime()
  endif
  return s:Start(a:conn_id, a:executable, a:command)
endfunction
let s:Stop = funcref('ale#lsp#Stop')
function! ale#lsp#Stop(conn_id) abort
  let conn = get(ale#lsp#GetConnections(), a:conn_id, {})
  let job = get(conn, 'job_id', 0)
  let died = job > 0 && !ale#job#IsRunning(job) && !v:exiting
  call s:Stop(a:conn_id)
  if !died
    return
  endif
  let end = get(s:ends, a:conn_id, {'at': []})
  let end.at = filter(end.at, 'localtime() - v:val < 180') + [localtime()]
  let s:ends[a:conn_id] = end
  let early = !conn.initialized || reltimefloat(reltime(get(s:begun, a:conn_id, reltime()))) < 5
  if len(end.at) >= (early ? 2 : 5)
    let end.broken = 1
    let why = ale#job#Said(job)
    call VimzipSay(fnamemodify(split(a:conn_id, ':')[0], ':t') . (early ? ' stops as it starts' : ' stopped five times')
          \ . (why ==# '' ? '' : ': ' . why) . ' (:Lsp)', 'WarningMsg')
  elseif bufnr('') > 0 && has_key(conn.open_documents, bufnr('')) || early
    call timer_start(300, {-> ale#Queue(0, 'lint_file', bufnr(''))})
  endif
endfunction

" servers that tell more of a completion when asked
let s:resolves = {}
function! ale#lsp#Resolves(conn_id) abort
  return has_key(s:resolves, a:conn_id)
endfunction
" the characters a server shows a call's parameters after; none when it does not
let s:signs = {}
function! ale#lsp#SignTriggers(conn_id) abort
  return get(s:signs, a:conn_id, [])
endfunction
let s:Capabilities = funcref('ale#lsp#UpdateCapabilities')
function! ale#lsp#UpdateCapabilities(conn_id, capabilities) abort
  let c = type(a:capabilities) == v:t_dict ? get(a:capabilities, 'completionProvider') : 0
  " (rust-analyzer says no where only the import is asked for later, not the documentation too, and
  " answers all the same)
  if type(c) == v:t_dict && (get(c, 'resolveProvider') is v:true || a:conn_id =~# 'rust-analyzer')
    let s:resolves[a:conn_id] = 1
  endif
  let c = type(a:capabilities) == v:t_dict ? get(a:capabilities, 'signatureHelpProvider') : 0
  if type(c) == v:t_dict
    let own = get(c, 'triggerCharacters')
    let s:signs[a:conn_id] = type(own) == v:t_list ? own : ['(', ',']
  endif
  return s:Capabilities(a:conn_id, a:capabilities)
endfunction

function! ale#lsp#ReadMessageData(data) abort
  let [rest, messages] = s:Read(a:data)
  let s:texts = {}
  for m in messages
    " (an answer of a shape not known here is left as it came)
    try
      call s:In(m)
    catch
    endtry
  endfor
  let s:texts = {}
  return [rest, messages]
endfunction

" the problems a server sent for a file, their columns in bytes
function! ale#lsp#DiagnosticsIn(diagnostics, uri) abort
  let s:texts = {}
  try
    call s:Items(a:diagnostics, a:uri)
  catch
  endtry
  let s:texts = {}
endfunction

" a file's lines, as in vim where it is open; none when it is all ASCII, where the columns agree
let s:texts = {}
function! s:Text(file) abort
  if !has_key(s:texts, a:file)
    let b = bufnr('^' . escape(a:file, '\*?[]{},$~ ') . '$')
    let lines = b > 0 && bufloaded(b) ? getbufline(b, 1, '$') : filereadable(a:file) ? readfile(a:file) : []
    let s:texts[a:file] = match(lines, '[^\x01-\x7f]') < 0 ? [] : lines
  endif
  return s:texts[a:file]
endfunction
function! s:Units(text, bytes) abort
  return utf16idx(a:text, min([a:bytes, len(a:text)]), 1) + max([0, a:bytes - len(a:text)])
endfunction
def s:Bytes(text: string, units: number): number
  var n = byteidxcomp(text, units, true)
  return n >= 0 ? n : len(text) + units - strutf16len(text, true)
enddef

" LSP: a range's places ({line, character} from 0); tsserver: {line, offset} from 1
" (compiled: called for each problem, twice)
def s:Range(lines: list<string>, range: any, How: func)
  if empty(lines) || type(range) != v:t_dict
    return
  endif
  for at in ['start', 'end']
    var p = get(range, at, {})
    if type(p) != v:t_dict
      continue
    elseif has_key(p, 'character') && p.line < len(lines)
      p.character = How(lines[p.line], p.character)
    elseif has_key(p, 'offset') && p.line <= len(lines)
      p.offset = How(lines[p.line - 1], p.offset - 1) + 1
    endif
  endfor
enddef

" ─── to the server ───────────────────────────────────────────────────────────────────────────────
function! s:Out(params) abort
  let p = a:params
  let s:texts = {}
  if has_key(p, 'textDocument')
    let lines = s:Text(ale#util#ToResource(p.textDocument.uri))
    call s:Range(lines, {'start': get(p, 'position', {})}, function('s:Units'))
    call s:Range(lines, get(p, 'range', {}), function('s:Units'))
    for d in get(get(p, 'context', {}), 'diagnostics', [])
      call s:Range(lines, get(d, 'range', {}), function('s:Units'))
    endfor
  elseif has_key(p, 'file')
    let lines = s:Text(p.file)
    call s:Range(lines, {'start': p}, function('s:Units'))
    for at in ['start', 'end']
      let l = get(p, at . 'Line', 0)
      if has_key(p, at . 'Offset') && l > 0 && l <= len(lines)
        let p[at . 'Offset'] = s:Units(lines[l - 1], p[at . 'Offset'] - 1) + 1
      endif
    endfor
  endif
  let s:texts = {}
endfunction

" ─── from the server ─────────────────────────────────────────────────────────────────────────────
function! s:In(message) abort
  let m = a:message
  if has_key(m, 'body')
    call s:TsIn(m.body, '')
  elseif get(m, 'method', '') ==# 'textDocument/publishDiagnostics'
    " (in ale/lsp_linter.vim, which leaves out the ones sent again)
  elseif get(m, 'method', '') ==# 'workspace/applyEdit'
    call s:Edit(m.params.edit)
  elseif !has_key(m, 'method') && has_key(m, 'result')
    let [method, uri] = has_key(s:asked, get(m, 'id', '')) ? remove(s:asked, m.id) : ['', '']
    if method ==# 'textDocument/diagnostic'
      let m.vimzip_uri = uri  " (as publishDiagnostics)
      return
    endif
    if type(m.result) == v:t_list
      call s:Items(m.result, uri)
    elseif type(m.result) == v:t_dict
      if has_key(m.result, 'changes') || has_key(m.result, 'documentChanges')
        call s:Edit(m.result)
      elseif type(get(m.result, 'items')) == v:t_list
        call s:Items(m.result.items, uri)
      else
        call s:Items([m.result], uri)
      endif
    endif
  endif
endfunction
" places (definitions, references, symbols), problems, code actions, completions
function! s:Items(items, uri) abort
  for i in a:items
    if type(i) != v:t_dict
      continue
    endif
    if has_key(i, 'targetUri')
      call s:In1(i.targetUri, [get(i, 'targetRange', {}), get(i, 'targetSelectionRange', {})])
    elseif has_key(i, 'range') && get(i, 'uri', a:uri) !=# ''
      call s:In1(get(i, 'uri', a:uri), [i.range])
    endif
    if type(get(i, 'location')) == v:t_dict && has_key(i.location, 'range')
      call s:In1(i.location.uri, [i.location.range])
    endif
    for r in type(get(i, 'relatedInformation')) == v:t_list ? i.relatedInformation : []
      call s:In1(r.location.uri, [r.location.range])
    endfor
    if type(get(i, 'edit')) == v:t_dict
      call s:Edit(i.edit)
    endif
    if a:uri !=# '' && type(get(i, 'additionalTextEdits')) == v:t_list
      call s:In1(a:uri, map(copy(i.additionalTextEdits), 'v:val.range'))
    endif
  endfor
endfunction
function! s:In1(uri, ranges) abort
  let lines = s:Text(ale#util#ToResource(a:uri))
  if !empty(lines)
    for r in a:ranges
      call s:Range(lines, r, function('s:Bytes'))
    endfor
  endif
endfunction
function! s:Edit(edit) abort
  for [uri, edits] in items(type(get(a:edit, 'changes')) == v:t_dict ? a:edit.changes : {})
    call s:In1(uri, map(copy(edits), 'v:val.range'))
  endfor
  let docs = get(a:edit, 'documentChanges', [])
  for d in type(docs) == v:t_list ? docs : [docs]
    if type(d) == v:t_dict && has_key(d, 'textDocument') && has_key(d, 'edits')
      call s:In1(d.textDocument.uri, map(copy(d.edits), 'v:val.range'))
    endif
  endfor
endfunction
" tsserver's: each place under the file it is in
function! s:TsIn(node, file) abort
  if type(a:node) == v:t_list
    for n in a:node
      call s:TsIn(n, a:file)
    endfor
  elseif type(a:node) == v:t_dict
    let file = get(a:node, 'file', get(a:node, 'fileName', a:file))
    if type(file) == v:t_string && file !=# '' && has_key(a:node, 'start')
      call s:Range(s:Text(file), a:node, function('s:Bytes'))
    endif
    for k in ['refs', 'locs', 'changes', 'textChanges', 'edits', 'diagnostics']
      if has_key(a:node, k)
        call s:TsIn(a:node[k], file)
      endif
    endfor
  endif
endfunction
