" Files inside a tar or a zip: listed, read and saved, instead of vim's own tar.vim and zip.vim (see
" autoload/tar.vim, autoload/zip.vim). There a save that failed left the file looking saved (the
" archive gone, a t.tar next to t.tar.gz, a name with folders in it: that one went to a folder
" "tarfile::a" on the disk), a second one within two seconds was left out of a zip, a script lost its x,
" a CRLF or CP949 file became LF and UTF-8, and what "tar czf x.tgz ." packs could not be saved at all.
" Here all is made in a folder of its own, and the archive written last.

" what a file is packed with, by how it begins (not its name: a .tar.gz that a browser unpacked)
let s:packs = [['1F8B', 'gzip'], ['1F9D', 'gzip'], ['425A68', 'bzip2'], ['425A3376', 'bzip3'], ['FD377A58', 'xz'],
      \ ['28B52FFD', 'zstd'], ['04224D18', 'lz4'], ['5D0000', 'lzma']]
function! s:Pack(file) abort
  let head = substitute(string(readblob(a:file, 0, 4)), '^0z\|\.', '', 'g')
  for [magic, prog] in s:packs
    if stridx(head, magic) == 0
      return prog
    endif
  endfor
  return ''
endfunction

function! s:Run(cmd) abort
  let out = system('sh -c ' . shellescape(a:cmd) . ' </dev/null 2>&1')
  let s:status = v:shell_error
  " (unzip's first line is "[the zip's name]")
  return s:status ? substitute(get(filter(split(out, "\n"), 'v:val !~# "^\\[.*\\]$"'), 0, 'failed'), '^\s*', '', '') : ''
endfunction

" macOS's and the BSDs' tar takes names for patterns, and has no --delete
function! s:Bsd() abort
  if !exists('s:bsd')
    let s:bsd = system('tar --version') =~? 'bsdtar'
  endif
  return s:bsd
endfunction
function! s:TarName(name) abort
  return shellescape(s:Bsd() ? escape(a:name, '\*?[') : a:name)
endfunction
function! s:ZipName(name) abort
  return shellescape(substitute(escape(substitute(a:name, '\[', '[[]', 'g'), '?*\'), '^-', '[-]', ''))
endfunction
function! s:Plain(archive) abort
  let pack = s:Pack(a:archive)
  return (pack ==# '' ? 'cat' : pack . ' -dc') . ' < ' . shellescape(a:archive)
endfunction

" [kind, archive, name] of a buffer's name
function! s:Parts(url) abort
  let m = matchlist(a:url, '^\(tar\|zip\)file://\(.\{-}\)::\(.*\)$')
  return empty(m) ? ['', '', ''] : m[1 : 3]
endfunction
function! s:Unsafe(name) abort
  return a:name =~# '^/' || a:name =~# '\%(^\|/\)\.\.\%(/\|$\)'
endfunction

" (after the window made for the file is drawn, which took the line away)
function! s:Say(msg) abort
  call timer_start(20, {-> VimzipSay(a:msg, 'WarningMsg')})
endfunction

" a zip's files under a password: asked once for each zip (unzip asked for it itself, on the terminal
" vim draws on: the screen stood still)
let s:keys = {}
function! s:Unzip(archive, args) abort
  " (1: a warning only)
  let args = a:args . ' || { r=$?; [ $r = 1 ] || exit $r; }'
  let why = s:Run('unzip -P ' . shellescape(get(s:keys, a:archive, '')) . ' ' . args)
  if s:status == 82 || why =~? 'password'
    call inputsave()
    let key = inputsecret('Password of ' . fnamemodify(a:archive, ':t') . ': ')
    call inputrestore()
    redraw
    let why = key ==# '' ? 'it needs a password' : s:Run('unzip -P ' . shellescape(key) . ' ' . args)
    if why ==# ''
      let s:keys[a:archive] = key
    elseif s:status == 82
      let why = 'not its password'
    endif
  endif
  return why
endfunction
function! s:Take(kind, archive, name, file) abort
  let to = ' > ' . shellescape(a:file)
  return !filereadable(a:archive) ? 'it cannot be read'
        \ : a:kind ==# 'zip' ? s:Unzip(a:archive, '-p ' . shellescape(a:archive) . ' ' . s:ZipName(a:name) . to)
        \ : s:Run(s:Plain(a:archive) . ' | tar -xOf - -- ' . s:TarName(a:name) . to)
endfunction

" a copy to look at, of a picture or a PDF
function! vimzip#archive#Copy(url) abort
  let [kind, archive, name] = s:Parts(a:url)
  let file = tempname() . '.' . fnamemodify(name, ':e')
  call s:Take(kind, archive, name, file)
  return file
endfunction

" (its own message for a program that is missing: "sh: 1: zstd: not found" says it well enough)
function! vimzip#archive#List(kind, archive) abort
  let archive = fnamemodify(a:archive, ':p')
  let out = tempname()
  let why = !filereadable(archive) ? 'cannot be read'
        \ : a:kind ==# 'zip' ? s:Run('unzip -Z1 -- ' . shellescape(archive) . ' > ' . out)
        \ : s:Run(s:Plain(archive) . ' | tar -tf - > ' . out)
  let names = filereadable(out) ? readfile(out) : []
  call delete(out)
  setlocal modifiable noreadonly noswapfile buftype=nofile bufhidden=hide nobuflisted nowrap
  let b:vimzip_archive = [a:kind, archive]
  let b:[a:kind . 'file'] = archive
  let head = ['" ' . fnamemodify(archive, ':~:.'),
        \ '" Enter: open the file, x: extract it into ' . fnamemodify(getcwd(), ':~')]
  if why !=# ''
    let head += ['" ' . (empty(names) ? 'Not a ' . a:kind . ' file, or a damaged one' : 'Damaged, there may be more') . ': ' . why]
  endif
  silent keepjumps %delete _
  call setline(1, head + [''] + names)
  let &l:filetype = a:kind
  if a:kind ==# 'zip'
    runtime! syntax/tar.vim
  endif
  call cursor(min([len(head) + 2, line('$')]), 1)
  setlocal nomodifiable nomodified readonly
  nnoremap <silent> <buffer> <CR> <Cmd>call vimzip#archive#Open()<CR>
  nnoremap <silent> <buffer> x <Cmd>call vimzip#archive#Extract()<CR>
  if &mouse !=# ''
    nnoremap <silent> <buffer> <LeftMouse> <LeftMouse><Cmd>call vimzip#archive#Open()<CR>
  endif
endfunction

function! vimzip#archive#Open() abort
  let name = getline('.')
  if name =~# '^"\|/$\|^$' || !exists('b:vimzip_archive')
    return
  endif
  let [kind, archive] = b:vimzip_archive
  try
    noswapfile new
    if !get(g:, kind . '_nomax', 0)
      wincmd _
    endif
  catch /^Vim\%((\a\+)\)\=:E36:/
    " (no room for one more: in this window)
  endtry
  execute 'noswapfile edit' fnameescape(kind . 'file://' . archive . '::' . name)
endfunction

" (tar's put it over a file of that name there, unasked)
function! vimzip#archive#Extract() abort
  let name = getline('.')
  if name =~# '^"\|^$' || !exists('b:vimzip_archive')
    return
  endif
  let [kind, archive] = b:vimzip_archive
  let there = getftype(substitute(name, '/$', '', '')) !=# '' && name !~# '^\./*$'
  let why = there ? 'it exists there already' : s:Unsafe(name) ? 'a name outside this folder'
        \ : kind ==# 'zip' ? s:Unzip(archive, '-n -qq ' . shellescape(archive) . ' ' . (name =~# '/$' ? substitute(s:ZipName(name), "'$", "*'", '') : s:ZipName(name)))
        \ : s:Run(s:Plain(archive) . ' | tar -x' . (name =~# '^\./*$' ? 'k' : '') . 'pf - -- ' . s:TarName(name))
  if why !=# ''
    call s:Say('Not extracted: ' . name . ': ' . why)
  else
    echo 'Extracted ' . name . ' into ' . fnamemodify(getcwd(), ':~')
  endif
endfunction

function! vimzip#archive#Read(url) abort
  let [kind, archive, name] = s:Parts(a:url)
  if name =~? '\.\%(png\|jpe\=g\|gif\|webp\|bmp\|tiff\=\|pdf\)$'
    return  " (see the vimrc's s:ViewFile)
  endif
  let dir = tempname()
  let file = dir . '/' . (s:Unsafe(name) ? 'file' : substitute(name, '^\%(\./\)\+', '', ''))
  call mkdir(fnamemodify(file, ':h'), 'p', 0700)
  let why = s:Take(kind, archive, name, file)
  " (one under a password would be put back without it)
  let fixed = why !=# '' || s:Unsafe(name) || has_key(s:keys, archive)
  if why ==# '' && kind ==# 'tar' && getfsize(file) <= 0
    let link = matchstr(system('sh -c ' . shellescape(s:Plain(archive) . ' | tar -tvf - -- ' . s:TarName(name)) . ' 2>/dev/null'), ' \zs\%(->\|link to\) [^\n]*')
    if link !=# ''
      let [why, fixed] = ['a link ' . substitute(link, '^->\|^link to', 'to', ''), 1]
    endif
  endif
  " (a file packed itself is shown unpacked, and not to be changed)
  let pack = filereadable(file) && getfsize(file) > 0 ? s:Pack(file) : ''
  if pack !=# '' && s:Run(pack . ' -dc < ' . shellescape(file) . ' > ' . shellescape(file . '.out')) ==# ''
    call rename(file . '.out', file)
    let fixed = 1
  endif
  if filereadable(file)
    " (as a file of its own: its encoding, line ends and kind found as for any other)
    try
      execute 'silent keepalt file' fnameescape(file)
      silent keepjumps edit!
      silent filetype detect
    finally
      execute 'silent keepalt file' fnameescape(a:url)
    endtry
  endif
  call delete(dir, 'rf')
  let &l:readonly = fixed
  setlocal nomodified noswapfile
  if why !=# ''
    call s:Say(name . ' in ' . fnamemodify(archive, ':t') . ': ' . why)
  endif
endfunction

" (for the autosave: an archive written again whole for each change)
function! vimzip#archive#Big(url) abort
  return getfsize(s:Parts(a:url)[1]) > 20000000
endfunction

function! vimzip#archive#Write(url) abort
  let [kind, archive, name] = s:Parts(a:url)
  let dir = tempname()
  let why = s:Write(kind, archive, name, dir)
  call delete(dir, 'rf')
  if why !=# ''
    call s:Say('Not saved: ' . why)
    return
  endif
  setlocal nomodified
  echo '"' . name . '" in ' . fnamemodify(archive, ':t') . ' ' . line('$') . 'L written'
endfunction
function! s:Write(kind, archive, name, dir) abort
  let tail = fnamemodify(a:archive, ':t')
  if !filereadable(a:archive)
    return tail . ' is no longer there'
  elseif has_key(s:keys, a:archive)
    return tail . ' is under a password'
  elseif !filewritable(a:archive)
    return tail . ' is read-only'
  elseif s:Unsafe(a:name)
    return 'a name outside the archive''s folder'
  endif
  let name = a:kind ==# 'zip' ? substitute(a:name, '^\%(\./\)\+', '', '') : a:name
  let file = simplify(a:dir . '/f/' . name)
  call mkdir(fnamemodify(file, ':h'), 'p', 0700)
  call mkdir(a:dir . '/old', 'p', 0700)
  try
    execute 'silent noautocmd keepalt write!' fnameescape(file)
  catch
    return substitute(v:exception, '^Vim(\a\+):', '', '')
  endtry
  let [from, d] = [shellescape(a:archive), shellescape(a:dir)]
  let pack = a:kind ==# 'zip' ? '' : s:Pack(a:archive)
  " its permissions
  call s:Run(a:kind ==# 'zip' ? 'unzip -P '''' -qq -o ' . from . ' ' . s:ZipName(a:name) . ' -d ' . d . '/old'
        \ : s:Plain(a:archive) . ' | tar -xpf - -C ' . d . '/old -- ' . s:TarName(a:name))
  let perm = getfperm(a:dir . '/old/' . name)
  call setfperm(file, perm =~# '^r' ? perm : 'rw-r--r--')
  if a:kind ==# 'zip'
    call writefile([name], a:dir . '/names')
    let why = s:Run('cp -- ' . from . ' ' . d . '/new.zip && cd ' . d . '/f && '
          \ . (name ==# a:name ? '' : 'zip -q -d ../new.zip ' . shellescape(a:name) . ' && ') . 'zip -q ../new.zip -@ < ../names')
    let new = a:dir . '/new.zip'
  else
    let add = 'tar -rf ' . d . '/tar -C ' . d . '/f -- ' . shellescape(a:name)
    let why = s:Run(s:Plain(a:archive) . ' > ' . d . '/tar && '
          \ . (s:Bsd() ? 'tar -cf ' . d . '/tar2 --exclude ' . shellescape('^' . escape(a:name, '\*?[') . '$') . ' @' . d . '/tar && mv ' . d . '/tar2 ' . d . '/tar && '
          \ : 'tar --delete -f ' . d . '/tar -- ' . shellescape(a:name) . ' && ')
          \ . add . (pack ==# '' ? '' : ' && ' . pack . ' -c < ' . d . '/tar > ' . d . '/new'))
    let new = a:dir . (pack ==# '' ? '/tar' : '/new')
  endif
  if why !=# ''
    return why
  endif
  " (written over, not put in its place: its owner, permissions and links stay; on a full disk the old
  " one goes back)
  let [new, old] = [shellescape(new), d . '/old.' . a:kind]
  let why = s:Run('cp -- ' . from . ' ' . old . ' && { cat ' . new . ' > ' . from . ' || { cat ' . old . ' > ' . from . '; false; }; }')
  if why ==# '' && name !=# a:name
    execute 'silent keepalt file' fnameescape('zipfile://' . a:archive . '::' . name)
  endif
  return why
endfunction
