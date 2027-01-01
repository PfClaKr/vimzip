" vimzip: a ready-to-use vim for any Linux server. Sections: basics, theme, code, git, timeline, search,
" tree, status bar, windows, panels, terminals, projects, git marks, keys, debugger.
set nocompatible
let &packpath = $VIMZIP . ',' . $VIMRUNTIME
let &runtimepath = $VIMZIP . ',' . $VIMRUNTIME . ',' . $VIMRUNTIME . '/after,' . $VIMZIP . '/after'
" (vim's own files for shell commands under a $TMPDIR with a blank or a quote in its name: not quoted for
" the shell, and every command failed, E282: searches, formatting, builds. Those go to /tmp)
if $TMPDIR =~# '[^[:alnum:]/._+,@%=:-]' && !v:vim_did_enter
  let s:tmpdir = $TMPDIR
  let $TMPDIR = '/tmp'
  call tempname()
  let $TMPDIR = s:tmpdir
endif
" where ~/.config/vimzip and ~/.cache/vimzip are: the home folder, or the temporary one of try.sh, which
" keeps vim's own files too, and then nothing is written in the home folder
let g:vimzip_home = $VIMZIP_HOME !=# '' ? $VIMZIP_HOME : expand('~')
if $VIMZIP_HOME !=# ''
  let &viminfofile = g:vimzip_home . '/viminfo'
  let g:NERDTreeBookmarksFile = g:vimzip_home . '/bookmarks'
endif
let s:cache = g:vimzip_home . '/.cache/vimzip'
function! s:CacheDirs() abort
  for d in ['undo', 'sessions', 'tags', 'systags', 'words', 'backup', 'cmake']
    silent! call mkdir(s:cache . '/' . d, 'p')
  endfor
endfunction
call s:CacheDirs()
" a home folder that cannot be written (a container's, a full or read-only disk): errors and Press
" ENTER at every start and file. Kept in vim's own temporary folder then, until vim closes
if filewritable(s:cache . '/tags') != 2
  autocmd VimEnter * ++once call timer_start(300, {-> s:Say('~/.cache/vimzip cannot be written: undo history and open tabs are not kept after closing', 'WarningMsg')})
  let s:cache = fnamemodify(tempname(), ':h') . '/cache'
  call s:CacheDirs()
endif
" ~/.cache emptied while vim runs (to get room back): each save stopped at "E482: Can't create file ...
" Press ENTER", which took the next key typed, and undo history and the session were not kept
augroup vimzip_cache
  autocmd!
  autocmd BufWritePre,BufReadPre,VimLeavePre * if !isdirectory(s:cache . '/tags') | call s:CacheDirs() | endif
  autocmd User VimCutOff if !isdirectory(s:cache . '/tags') | call s:CacheDirs() | endif
augroup END
" $SHELL naming a shell that is not there (a container started with the host's): the file list, search,
" git and the terminal all failed
if !executable(&shell) && !executable(matchstr(&shell, '^\S\+'))
  let &shell = executable('/bin/bash') ? '/bin/bash' : '/bin/sh'
  let $SHELL = &shell
endif
" a login shell that reads no sh commands (tcsh, nushell ...): searching, tests and stashes failed. Its own are
" the terminals, sh does the rest
let s:own_shell = ''
if &shell =~# '\%(^\|/\)\%(t\=csh\|nu\|elvish\|xonsh\|pwsh\|rc\|es\)\%(\s\|$\)'
  let s:own_shell = &shell
  let &shell = executable('/bin/bash') ? '/bin/bash' : '/bin/sh'
endif
" a cache file named after a path ('/' as '%'), or after a hash of it when that name would be too
" long for a file name (255 bytes, reached sooner with Korean; room left for a '.tmp')
function! s:CacheName(path, ext) abort
  let name = substitute(a:path, '[/\\:]', '%', 'g') . a:ext
  return strlen(name) <= 240 ? name : sha256(a:path) . a:ext
endfunction
" the folder a session file is for: its cd line, else from its name (from the name first, a folder
" with a % or : in its own name came back as another path, left out of Space fp's recent projects,
" and its session pruned as if the folder were gone)
function! s:SessionDir(file) abort
  let cd = matchstr(join(filter(readfile(a:file, '', 40), 'v:val =~# "^cd "')[: 0]), '^cd \zs.*')
  if cd !=# ''
    return substitute(cd, '\\\(.\)', '\1', 'g')
  endif
  let name = fnamemodify(a:file, ':t:r')
  return name =~# '%' ? substitute(name, '%', '/', 'g') : ''
endfunction

" (vim --noplugin: an error with each key, what vimzip does is done by its plugins)
set loadplugins

" built-in packages
let g:loaded_netrw = 1
let g:loaded_netrwPlugin = 1
" vim's plugins no one here uses (vimball archives, :GLVS, LogiPat, :TOhtml): not loaded at start
let [g:loaded_vimballPlugin, g:loaded_getscriptPlugin, g:loaded_logiPat, g:loaded_rrhelper] = [1, 1, 1, 1]
let g:loaded_2html_plugin = 'vim'
" (but read when it is asked for, and netrw's commands open the tree: "Not an editor command" they said)
command! -range=% -bar TOhtml call tohtml#Convert2HTML(<line1>, <line2>)
for s:k in ['Explore', 'Sexplore', 'Vexplore', 'Lexplore', 'Texplore']
  execute 'command! -bar -bang -nargs=? -complete=dir' s:k 'call s:Explore(<q-args>)'
endfor
" the plugins the first screen has no use for are read right after it is drawn, before any key is
" (see s:Later): a third of the time until the file showed. Not where a command on the command line
" may be one of theirs (-c, +cmd, -S), nor the tree when a folder is opened. (Which wait is set at the
" end, after ~/.config/vimzip/vimrc: one turned off there stays off.)
let s:later = []
" (an error as the file opens, an autocmd of the vimrc's or a plugin's, makes vim pass over VimEnter:
" none of these plugins came, nor the rest of what vimzip does then. It is sent after all)
function! s:Entered(...) abort
  if a:0 && (!v:vim_did_enter || mode() =~# '^r')
    call timer_start(50, function('s:Entered'))  " (still at that error's Press ENTER)
  elseif a:0 && !exists('s:entered')
    doautocmd <nomodeline> VimEnter
  elseif !a:0
    let s:entered = 1
  endif
endfunction
if !v:vim_did_enter
  autocmd VimEnter * call s:Entered()
  call timer_start(0, function('s:Entered'))
endif
function! s:Later() abort
  if empty(s:later)
    return
  endif
  call s:EmptyHints()
  redraw
  for [guard, _] in s:later
    execute 'unlet! g:' . guard
  endfor
  for file in uniq(map(copy(s:later), 'v:val[1]'))
    execute 'runtime!' file
  endfor
  " (SourcePost is not told of a script read in an autocommand: the lists had none of vimzip's settings)
  runtime autoload/fzf.vim
  let s:later = []
  call s:GvNames()
  call s:FastNERDTree()
  if exists('s:session')
    " (see s:Start)
    silent! autocmd! TagbarSession
  endif
  " (what they do as a file opens)
  silent! doautocmd <nomodeline> fzf_buffers BufWinEnter
  for b in getbufinfo({'bufloaded': 1})
    if exists('g:loaded_ale')
      call ale#events#ReadOrEnterEvent(b.bufnr)
    endif
  endfor
endfunction
packadd! comment
" (its keys: see autoload/vimzip/comment.vim)
if get(g:, 'comment_mappings', 1)
  let g:comment_mappings = 0
  nnoremap <silent> <expr> gc vimzip#comment#Toggle()
  xnoremap <silent> <expr> gc vimzip#comment#Toggle()
  nnoremap <silent> <expr> gcc vimzip#comment#Toggle() . '_'
  nnoremap <silent> <expr> gC vimzip#comment#Toggle() . '$'
  for s:k in ['inner', 'outer']
    execute 'omap' s:k[0] ==# 'i' ? 'ic' : 'ac' '<Plug>(comment-text-object-' . s:k . ')'
    execute 'xmap' s:k[0] ==# 'i' ? 'ic' : 'ac' '<Plug>(comment-text-object-' . s:k . ')'
  endfor
endif
packadd! editorconfig
packadd! matchit
" d% where nothing matches took out the letter under the cursor, >% moved the line: matchit's % is a : command,
" whose operator goes on. Nothing is done then, as in vim, and a macro stops
function! s:MatchOp(name, ...) abort
  let at = getpos('.')
  call call(a:name, a:000)
  if getpos('.') == at
    if mode() =~# "[vV\<C-v>]"
      execute "normal! \<Esc>"
    endif
    call interrupt()
  elseif v:operator ==# 'd' && mode() ==# 'v' && line('v') != line('.')
    " (from a { to a } with nothing else on their lines d takes the lines whole: matchit left an empty one)
    let [a, b] = sort([getpos('v')[1:2], getpos('.')[1:2]], {x, y -> x[0] - y[0]})
    if strpart(getline(a[0]), 0, a[1] - 1) !~# '\S' && strpart(getline(b[0]), b[1]) !~# '\S'
      normal! V
    endif
  endif
endfunction
function! s:MatchOps() abort
  " (in a line as long as a minified file matchit's % took minutes: vim's own there)
  nnoremap <silent> <expr> <Plug>(MatchitNormalForward) col('$') > 10000 ? '%' : ":\<lt>C-u>call matchit#Match_wrapper('', 1, 'n')\<lt>CR>"
  xnoremap <silent> <Plug>(vimzip-matchit) :<C-u>call matchit#Match_wrapper('', 1, 'v')<CR>:if line("''") != line('.') <Bar><Bar> col("''") != col('$') <Bar> execute "normal! m'" <Bar> endif<CR>gv``
  xnoremap <silent> <Plug>(vimzip-match) %
  xmap <silent> <expr> <Plug>(MatchitVisualForward) col('$') > 10000 ? "\<lt>Plug>(vimzip-match)" : "\<lt>Plug>(vimzip-matchit)"
  " (d50%, y3%: whole lines, up to that far into the file, as in vim)
  onoremap <silent> <expr> <Plug>(MatchitOperationForward) v:count <Bar><Bar> col('$') > 10000 ? '%' : ':<C-u>call <SID>MatchOp("matchit#Match_wrapper", "", 1, "o")<CR>'
  onoremap <silent> <Plug>(MatchitOperationBackward) :<C-u>call <SID>MatchOp('matchit#Match_wrapper', '', 0, 'o')<CR>
  onoremap <silent> <Plug>(MatchitOperationMultiBackward) :<C-u>call <SID>MatchOp('matchit#MultiMatch', 'bW', 'o')<CR>
  onoremap <silent> <Plug>(MatchitOperationMultiForward) :<C-u>call <SID>MatchOp('matchit#MultiMatch', 'W', 'o')<CR>
endfunction
autocmd SourcePost */plugin/matchit.vim ++once call s:MatchOps()

" Python inside brackets indented as black and VSCode do: one step in, and the closing one under
" the line that opened it (vim's own: two steps in, the closing one with the last line, so Enter in
" a {} that closed itself put the } at the items' depth)
let g:python_indent = {'open_paren': 'shiftwidth()', 'closed_paren_align_last_line': v:false}
" Vim script: vim gives up on finding a line's block after 0.1 s, and gg=G on a busy computer indented
" a tenth of the lines wrongly
let g:vim_indent = {'searchpair_timeout': 2000}
" files vim does not know, or takes for something else: they opened as plain text, without colors,
" indents and comments (before vim's own, whose setfiletype then leaves them)
let g:tex_flavor = get(g:, 'tex_flavor', 'latex')  " (a chapter without \documentclass was plain TeX)
function! s:FileType(ft, ...) abort
  " (a:1: what one of its first lines looks like)
  if !did_filetype() && (!a:0 || !empty(filter(getline(1, 60), 'v:val =~# a:1')))
    execute 'setfiletype' a:ft
  endif
endfunction
" settings.json.example: as settings.json
function! s:FileTypeOf(name) abort
  if !did_filetype() && fnamemodify(a:name, ':t') =~# '\.\|^[A-Z]'
    execute 'doautocmd <nomodeline> filetypedetect BufRead' fnameescape(a:name)
  endif
endfunction
" (one with a long licence above its #import was nroff)
let g:filetype_mm = get(g:, 'filetype_mm', 'objcpp')
if !v:vim_did_enter  " (once: they are in vim's own group, which reading this again does not clear)
augroup filetypedetect
  autocmd BufNewFile,BufRead *.service,*.timer,*.socket call s:FileType('systemd')
  autocmd BufNewFile,BufRead *.mount,*.automount,*.target,*.path,*.slice,*.network,*.netdev
        \ call s:FileType('systemd', '^\[\%(Unit\|Mount\|Automount\|Path\|Slice\|Match\|NetDev\|Install\)\]')
  autocmd BufNewFile,BufRead Podfile,Fastfile,Appfile,Matchfile,Deliverfile,Dangerfile,Guardfile,Berksfile,*.podspec,.pryrc call s:FileType('ruby')
  autocmd BufNewFile,BufRead *.j2,*.jinja2 call s:FileType('jinja')
  autocmd BufNewFile,BufRead *.lds,*.ld.S,*.lds.S call s:FileType('ld')
  autocmd BufNewFile,BufRead *.mdx call s:FileType('markdown')
  autocmd BufNewFile,BufRead *.wsgi call s:FileType('python')
  autocmd BufNewFile,BufRead *.coffee,Cakefile call s:FileType('coffee')
  autocmd BufNewFile,BufRead *.vh call s:FileType('verilog')
  autocmd BufNewFile,BufRead *.di call s:FileType('d')
  autocmd BufNewFile,BufRead *.h++ call s:FileType('cpp')
  autocmd BufNewFile,BufRead *.escript call s:FileType('erlang')
  autocmd BufNewFile,BufRead *.gvy,*.gy,*.gsh,*.jenkinsfile,Jenkinsfile.* call s:FileType('groovy')
  " (one without an #import was Matlab's)
  autocmd BufNewFile,BufRead *.m call s:FileType('objc', '^\s*@\%(interface\|implementation\|protocol\|class\)\>')
  autocmd BufNewFile,BufRead *.har,*.tsbuildinfo,*.tfstate,*.tfstate.backup,*.gltf,*.topojson,*.importmap,*.avsc,*.webapp
        \,.nycrc,.arcconfig,.jslintrc,.watchmanconfig,.all-contributorsrc,.c8rc,.bowerrc,Package.resolved call s:FileType('json')
  " (Gradle's module metadata: Virata's to vim)
  autocmd BufRead *.module call s:FileType('json', '^\s*{\s*$')
  " (pkg-config's: Pro*C to vim)
  autocmd BufNewFile,BufRead *.pc call s:FileType('conf', '^\%(Name\|Version\|prefix\)\s*[:=]')
  autocmd BufNewFile,BufRead *.sh.inc,*.bash.inc call s:FileType('sh')
  autocmd BufRead *.sub,*.guess,*.move,*.inc call s:FileType('sh', '^#!.*\<\%(ba\|da\|k\)\=sh\>')
  autocmd BufRead *.inc call s:FileType('cpp', '^\s*\%(//\|/\*\|#\%(include\|define\|if\|pragma\)\>\)')
  " (Google's Apps Script, a proxy's settings: GrADS and PL/M to vim)
  autocmd BufNewFile,BufRead *.gs call s:FileType('javascript', '^\s*\%(function\|var\|let\|const\|//\|/\*\)')
  autocmd BufNewFile,BufRead *.pac call s:FileType('javascript', '\<FindProxyForURL\>')
  autocmd BufNewFile,BufRead *.es6,*.jsb,*.jscad,*.jake,Jakefile,*.wxs call s:FileType(getline(1) =~# '^\s*<' ? 'xml' : 'javascript')
  autocmd BufNewFile,BufRead *.pcss,*.postcss,*.wxss,*.acss,*.qss call s:FileType('css')
  autocmd BufNewFile,BufRead *.wxml,*.axml call s:FileType('html')
  autocmd BufNewFile,BufRead *.ejs call s:FileType('ejs')
  autocmd BufNewFile,BufRead *.njk,*.nunjucks,*.volt call s:FileType('jinja')
  autocmd BufNewFile,BufRead *.jade call s:FileType('pug')
  autocmd BufNewFile,BufRead *.psql,*.pgsql,*.ddl,*.dml,*.prc,*.fnc,*.trg,*.hql call s:FileType('sql')
  autocmd BufNewFile,BufRead *.jbuilder,*.rabl,*.thor,Capfile,*.cap call s:FileType('ruby')
  autocmd BufNewFile,BufRead SConscript,*.vy call s:FileType('python')
  autocmd BufNewFile,BufRead *.fsscript call s:FileType('fsharp')
  autocmd BufNewFile,BufRead *.cnf,.flowconfig,.buckconfig,.gitlint,project.godot call s:FileType('dosini')
  autocmd BufNewFile,BufRead *.commonmark,*.markdn call s:FileType('markdown')
  autocmd BufNewFile,BufRead *.make call s:FileType('make')
  autocmd BufNewFile,BufRead *.matlab call s:FileType('matlab')
  autocmd BufNewFile,BufRead *.proto3 call s:FileType('proto')
  autocmd BufNewFile,BufRead *.nomad call s:FileType('hcl')
  autocmd BufNewFile,BufRead *.ypp call s:FileType('yacc')
  autocmd BufNewFile,BufRead *.lpp call s:FileType('lex')
  autocmd BufNewFile,BufRead *.reg call s:FileType('registry')
  autocmd BufNewFile,BufRead Podfile.lock call s:FileType('yaml')
  autocmd BufNewFile,BufRead .hgignore,.bazelignore,.slugignore,.cfignore,.syncignore,.jshintignore,.vercelignore,.nowignore,.containerignore
        \ call s:FileType('gitignore')
  autocmd BufNewFile,BufRead .curlrc,.yarnrc,.mailmap,.rspec,/etc/hosts call s:FileType('conf')
  autocmd BufNewFile,BufRead authorized_keys call s:FileType('sshauthorizedkeys')
  autocmd BufNewFile,BufRead known_hosts call s:FileType('sshknownhosts')
  autocmd BufNewFile,BufRead *.ndjson call s:FileType('jsonl')
  autocmd BufNewFile,BufRead *.code-workspace,*.code-snippets,*/vimzip/snippets/*.json,devcontainer.json call s:FileType('jsonc')
  autocmd BufNewFile,BufRead poetry.lock call s:FileType('toml')
  autocmd BufNewFile,BufRead .gemrc call s:FileType('yaml')
  autocmd BufNewFile,BufRead .flake8,my.cnf,.my.cnf call s:FileType('dosini')
  autocmd BufNewFile,BufRead *.inf call s:FileType('dosini', '^\[\w[^]]*\]')
  autocmd BufNewFile,BufRead .xinitrc,.xprofile,.xsession call s:FileType('sh')
  autocmd BufNewFile,BufRead .eslintignore,.helmignore,.stylelintignore,.gcloudignore call s:FileType('gitignore')
  autocmd BufNewFile,BufRead Makefile.inc call s:FileType('make')
  autocmd BufNewFile,BufRead wscript call s:FileType('python')
  autocmd BufNewFile,BufRead *.gotmpl call s:FileType('template')
  autocmd BufNewFile,BufRead *.txx,*.tpp,*.metal call s:FileType('cpp')
  autocmd BufNewFile,BufRead *.cl call s:FileType('opencl', '\<__\=\%(kernel\|global\|local\)\>')
  " (qmake's; vim took them for IDL)
  autocmd BufNewFile,BufRead *.pro,*.pri call s:FileType('conf', '^\s*\%(\%(QT\|CONFIG\|SOURCES\|HEADERS\|TEMPLATE\|TARGET\)\s*[-+*]\==\|include(\)')
  autocmd BufNewFile,BufRead *.xaml,*.launch,*.urdf,*.qrc,*.vcxproj,*.filters,*.props,*.targets,*.nuspec,*.resx,*.config,*.sdf
        \ call s:FileType('xml', '^\s*<[?!]\=[[:alpha:]-]')
  " (endings more than one language has: known by what is in the file)
  autocmd BufNewFile,BufRead *.as,*.cls,*.trigger,*.mo,*.fs,*.vs,*.gs,*.fsh,*.vsh,*.f,*.for,*.shader,*.ttl,*.d,*.i,*.tpl,*.conf,*.x,*.asc,*.pro,*.t,*.sc,*.mod
        \,*.inc,*.ms,*.yy,*.bb,*.ks,*.sp,*.mat,*.pkg,*.ll,*.cs,*.st,*.ftl,*.gd,*.g,*.gi,*.tst,*.sch,*.brd,*.gml,*.gst,*.msg,*.srv,*.pub,*.vcf,*.lp,*.hh,*.plt
        \,*.pbt,*.pri,*.hhi,*.pat,*.q,*.1m,*.3m,*.mdoc,*.1x,*.3x,*.3qt,*.workflow,*.tap,*.j,*.ecl
        \ let s:kind = did_filetype() ? '' : vimzip#files#Kind(expand('<amatch>')) | if s:kind !=# '' | call s:FileType(s:kind) | endif
  autocmd BufNewFile,BufRead *.example,*.sample,*.dist call s:FileTypeOf(expand('<amatch>:r'))
  autocmd BufRead * if getline(1) =~# '^#!.*\<\%(deno\|bun\|tsx\|ts-node\)\>' | call s:FileType('typescript') | endif
augroup END
endif
filetype plugin indent on
" (and by name those vim gives no type at the end of all this)
if !v:vim_did_enter
  autocmd filetypedetect BufNewFile,BufRead * if &filetype =~# '^\%(conf\)\=$' && !did_filetype() && &buftype ==# ''
        \ | let s:kind = vimzip#files#Named(expand('<amatch>')) | if s:kind !=# '' | call s:FileType(s:kind) | endif | endif
endif
" (before the colors are first worked out: set later, they were all worked out again)
set background=dark
syntax on
" and colors for those vim has none for, by a language that reads the same; for JSX, whose tags had none
" (typescriptreact's: JavaScript with tags is a part of it)
let s:colors_of = {'jsonl': 'json', 'terraform-vars': 'terraform', 'starlark': 'bzl', 'tiltfile': 'bzl', 'razor': 'html',
      \ 'ispc': 'c', 'earthfile': 'dockerfile', 'javascriptreact': 'typescriptreact', 'ejs': 'eruby'}
augroup vimzip_colors_of
  autocmd!
  execute 'autocmd FileType' join(keys(s:colors_of), ',') 'let &l:syntax = s:colors_of[expand("<amatch>")]'
  autocmd FileType javascript if match(getline(1, 400), '\<\%(from\|require(\)\s*[''"]react\>\|^\s*\%(return (\=\s*\)\=<\%(\a[^<>]*\)\=>') >= 0
        \ | let &l:syntax = 'typescriptreact' | endif
augroup END

" ─── basics ──────────────────────────────────────────────────────────────────────────────────────
" basics
set encoding=utf-8 fileencodings=ucs-bom,utf-8,cp949,latin1
" a file that ends without a newline keeps it so, like VSCode: saved automatically after any edit,
" it otherwise gained one, a change in git nobody made (.editorconfig's insert_final_newline wins)
set nofixendofline
" Ctrl+a on 007 gives 008, not octal 010 (defaults.vim, which -u skips, does the same)
set nrformats-=octal
set autoindent smarttab tabstop=4 shiftwidth=4
" indentation as the file already has it, like VSCode: spaces or tabs, and how many spaces (Tab
" and >> put tabs into a file indented with two spaces). An .editorconfig still decides (its
" plugin runs after this); Makefiles need their tabs.
function! s:DetectIndent() abort
  if &buftype !=# '' || exists('b:vimzip_view') || &filetype ==# 'make'
    return
  endif
  let [tabs, spaces, steps, prev, sure, begun] = [0, 0, {}, 0, {}, 0]
  " (the text of a long comment on top is not indented as code is)
  let comments = &comments =~# '/\*'
  let [inside, seen, close] = [0, 0, '']
  for l in getline(1, 5000)
    if inside
      let inside = stridx(l, close) < 0
      continue
    elseif l =~# '^\s*$' || comments && l =~# '^\s*//'
      continue
    elseif comments && l =~# '^\s*/\*' && stridx(l, '*/') < 0
      let [inside, close] = [1, '*/']
      continue
    " (C++'s " public:" one column in)
    elseif comments && l =~# '^ \%(public\|protected\|private\)\s*:'
      continue
    endif
    let seen += 1
    if seen > 1000
      break
    endif
    let lead = matchstr(l, '^[ \t]*')
    if lead[0] ==# "\t"
      let tabs += 1
      let prev = 0
      continue
    endif
    let n = len(lead)
    if n >= 2 && l[n] !=# '*'  " (not the ' * ' of a C comment)
      let spaces += 1
    endif
    if n > prev && n - prev <= 8
      let steps[n - prev] = get(steps, n - prev, 0) + 1
      " (after a "{" it is one step, elsewhere it may be a line that goes on)
      if begun
        let sure[n - prev] = get(sure, n - prev, 0) + 1
      endif
    endif
    if begun && n < prev && (n == 2 || n == 4)
      let sure[n] = get(sure, n, 0) + 1
    endif
    let begun = l =~# '{\s*$'
    let prev = n
    " (nor is that of a Python string of many lines)
    let close = &filetype ==# 'python' ? matchstr(l, '\%("\{3}\|''\{3}\)') : ''
    let inside = close !=# '' && count(l, close) == 1
  endfor
  if tabs > spaces
    setlocal noexpandtab
    return
  " (one line is enough if it is all there is: Enter gave a tab in a {"a": 1} of two spaces)
  elseif spaces > tabs && (spaces >= 2 || &filetype !~# '^\%(go\|make\|gitconfig\)$' && (has_key(steps, 2) || has_key(steps, 4)))
    let best = 0
    let steps = has_key(sure, 2) || has_key(sure, 4) ? sure : steps
    for n in [2, 4, 3, 8]
      if get(steps, n, 0) > get(steps, best, 0)
        let best = n
      endif
    endfor
    if best
      execute 'setlocal expandtab shiftwidth=' . best . ' softtabstop=' . best
      return
    endif
  endif
  " (nothing in it to tell: the project's .clang-format, as in a new file)
  if tabs == 0 && &filetype =~# '^\%(c\|cpp\|cuda\|objc\|objcpp\)$'
        \ && findfile('.clang-format', vimzip#file#Up(expand('%:p:h'))) . findfile('_clang-format', vimzip#file#Up(expand('%:p:h'))) !=# ''
    call vimzip#indent#ClangWidth()
  endif
endfunction
" a file read again as another program changed it (git checkout, a formatter), or given another file type: vim
" loads the type's settings after all this, and 2 spaces became 4, an .editorconfig's tabs spaces
function! s:IndentAgain() abort
  call s:DetectIndent()
  if exists(':EditorConfigReload') == 2 && &buftype ==# ''
    silent EditorConfigReload
  endif
endfunction
" (a new main.tf: vim took it for TinyFugue's until there was something in it)
" (PHP's case: a step in from its switch, as PSR-12 has it)
let g:PHP_vintage_case_default_indent = get(g:, 'PHP_vintage_case_default_indent', 1)
" (Ruby's @x ||= begin, x = if: what is in it a step in, not under the word begin)
let g:ruby_indent_assignment_style = get(g:, 'ruby_indent_assignment_style', 'variable')
let g:filetype_tf = get(g:, 'filetype_tf', 'terraform')
function! s:KeepIndent() abort
  if &buftype ==# '' && &l:indentexpr ==# '' && !&cindent && !&lisp && !&smartindent && &equalprg ==# ''
    let &l:indentexpr = 'vimzip#blocks#Keep()'
    let &l:indentkeys = vimzip#enter#Keys()
    let b:undo_indent = get(b:, 'undo_indent', 'exe') . ' | setlocal indentexpr< indentkeys<'
  endif
endfunction
augroup vimzip_indent
  autocmd!
  autocmd FileType yaml,ruby call vimzip#indent#Faster(expand('<amatch>'))
  autocmd FileType javascript,javascriptreact if &l:indentexpr ==# 'GetJavascriptIndent()'
        \ | setlocal indentexpr=vimzip#indent#Script() indentkeys+=0=</,0=/>,0=>,0.,0=... | endif
  autocmd FileType typescript,typescriptreact if &l:indentexpr ==# 'GetTypescriptIndent()'
        \ | setlocal indentexpr=vimzip#indent#Script() indentkeys+=0=</,0=/>,0=>,0.,0=... | endif
  autocmd FileType python if &l:indentexpr =~# '^python#GetIndent(' | setlocal indentexpr=vimzip#indent#Python() | endif
  autocmd FileType php if &l:indentexpr ==# 'GetPhpIndent()' | setlocal indentexpr=vimzip#indent#Php() | endif
  autocmd FileType perl if &l:indentexpr =~# '^GetPerlIndent(' | let &l:indentexpr = 'vimzip#indent#Perl("g:' . &l:indentexpr . '")' | endif
  autocmd FileType ruby if &l:indentexpr =~# '^GetRubyIndent(' | let &l:indentexpr = 'vimzip#indent#Ruby("g:' . &l:indentexpr . '")' | endif
  autocmd FileType vim if &l:indentexpr =~# '^\%(g:\)\=VimIndent()' | setlocal indentexpr=vimzip#indent#Vim() | endif
  autocmd FileType lisp,scheme,racket,clojure if &l:indentexpr ==# '' && &l:lisp || &l:indentexpr ==# 'GetClojureIndent()'
        \ | let &l:indentexpr = 'vimzip#lisp#Indent("' . substitute(&l:indentexpr, '^\ze\u', 'g:', '') . '")' | setlocal lispoptions=expr:1
        \ | let b:undo_indent = get(b:, 'undo_indent', 'exe') . ' | setlocal indentexpr< lispoptions<' | endif
  autocmd FileType html,vue if &l:indentexpr ==# 'HtmlIndent()' | setlocal indentexpr=vimzip#indent#Html() indentkeys+=0=</,0},0),0]
        \ | call vimzip#indent#HtmlTags() | endif
  autocmd FileType kotlin,swift,dart,scala,java,cs,groovy,solidity,zig,proto,rust,objc,objcpp if &l:indentexpr !~# '^vimzip#' | let b:vimzip_own_indent = substitute(&l:indentexpr, '^\ze\u', 'g:', '')
        \ | setlocal indentexpr=vimzip#indent#Braces() indentkeys+=0),0],0.,0=?.,0=...,0=get(,0=set(
        \ | if &filetype ==# 'java' | setlocal indentkeys+=0+,0=++,0-,0=--,0=throws | endif | endif
  autocmd FileType elixir if &l:indentexpr ==# '' | setlocal indentexpr=vimzip#indent#Elixir()
        \ indentkeys=0),0],0},!^F,o,O,0=end,0=else,0=rescue,0=catch,0=after,0=\\|>,=->,0=when
        \ | let b:undo_indent = get(b:, 'undo_indent', 'exe') . ' | setlocal indentexpr< indentkeys<' | endif
  autocmd FileType r,lua,scss,less,css,ps1,fish,sh,bash,zsh,nix,prisma,dot,cue,go,meson if &l:indentexpr !~# '^vimzip#' | setlocal indentexpr=vimzip#blocks#Indent()
        \ indentkeys=0{,0},0),0],!^F,o,O,e,0=end,0=until,0=elseif,0=then,0=and,0=or,0=..
        \ | if &filetype ==# 'fish' | setlocal indentkeys+=0=else,0=case | endif
        \ | if &filetype ==# 'go' | setlocal indentkeys=0},0),0],!^F,o,O,<:> | endif
        \ | if &filetype ==# 'meson' | setlocal indentkeys=0},0),0],!^F,o,O,0=elif,0=else,0=endif,0=endforeach | endif
        \ | if &filetype =~# '^\%(scss\|less\)$' | setlocal indentkeys+=0=> | endif
        \ | if &filetype =~# 'sh$' && &filetype !=# 'fish' | setlocal indentkeys=0{,0},0),!^F,o,O,e,0=fi,0=esac,0=done,0=then,0=else,0=elif,0=do,;; | endif
        \ | let b:undo_indent = get(b:, 'undo_indent', 'exe') . ' | setlocal indentexpr< indentkeys<' | endif
  autocmd FileType sql,rst,yaml,nix if &l:indentexpr !~# '^$\|KeepLines' | let b:vimzip_typed_indent = substitute(&l:indentexpr, '^\ze\u', 'g:', '')
        \ | setlocal indentexpr=vimzip#blocks#KeepLines() | endif
  autocmd FileType nix setlocal indentkeys+=0=in,0]
  autocmd FileType verilog,systemverilog let b:verilog_indent_modules = get(b:, 'verilog_indent_modules', 1)
  " (Python's own languages)
  autocmd FileType starlark,tiltfile,snakemake,kivy if &l:indentexpr ==# '' | setlocal indentexpr=vimzip#indent#Python() indentkeys=0{,0},0),0],!^F,o,O,e,<:>,=elif,=except
        \ | let b:undo_indent = get(b:, 'undo_indent', 'exe') . ' | setlocal indentexpr< indentkeys<' | endif
  autocmd FileType htmldjango,liquid,jinja,twig,nunjucks if &l:indentexpr =~# '^$\|^\%(HtmlIndent\|GetLiquidIndent\)()$'
        \ && expand('<afile>:t') !~? '\.\%(ya\=ml\|conf\|cfg\|ini\|sh\|json\|service\|env\|toml\|txt\|sql\|py\|properties\|js\|css\|md\)\>'
        \ | setlocal indentexpr=vimzip#markup#Indent() indentkeys=o,O,<>>,!^F,0=</,0),0],0},=end,=else,=elif,=elsif,=elseif,=empty
        \ | let b:undo_indent = get(b:, 'undo_indent', 'exe') . ' | setlocal indentexpr< indentkeys<' | endif
  autocmd FileType eruby if &l:indentexpr =~# '^GetErubyIndent(' && get(b:, 'eruby_subtype', 'html') =~# '^\%(html\|xhtml\|xml\|svg\|turbo_stream\)$'
        \ | setlocal indentexpr=vimzip#markup#Indent() indentkeys=o,O,<>>,!^F,0=</,0),0],0},=end,=else,=elsif,=rescue,=ensure,=when | endif
  " (not in an .ejs that makes a script)
  autocmd FileType svelte,ejs,astro if &l:indentexpr !~# '^vimzip#' && (&filetype !=# 'ejs' || line('$') < 3 || search('^\s*</\=\a', 'nw') > 0) | setlocal indentexpr=vimzip#markup#Indent()
        \ indentkeys=o,O,<>>,!^F,0=</,0),0],0},=/if,=/each,=/await,=/key,=/snippet,=:else,=:then,=:catch
        \ | let b:undo_indent = get(b:, 'undo_indent', 'exe') . ' | setlocal indentexpr< indentkeys<' | endif
  autocmd FileType julia if &l:indentexpr ==# 'GetJuliaIndent()' | setlocal indentexpr=vimzip#enter#Julia() | endif
  autocmd FileType,BufReadPost,BufNewFile * call s:KeepIndent()
  " (Enter after "/// text" put "//" there, without a space)
  autocmd FileType * if &l:comments =~# '\%(^\|,\)://\%(,\|$\)' && &l:comments !~# ':///' | let &l:comments = ':///,' . &l:comments | endif
  autocmd FileType make if &l:indentexpr ==# 'GetMakeIndent()' | setlocal indentexpr=vimzip#make#Indent() indentkeys=!^F,o,O,<:>,0=else,0=endif | endif
  autocmd FileType cmake if &l:indentexpr =~# '^CMakeGetIndent(' | setlocal indentexpr=vimzip#indent#Cmake() | endif
  autocmd BufReadPost * call s:DetectIndent()
  autocmd BufReadPre * unlet! b:vimzip_indented
  autocmd BufReadPost,BufNewFile * let b:vimzip_indented = 1
  autocmd FileType * if exists('b:vimzip_indented') | call s:IndentAgain() | endif
  autocmd FileType ruby,eruby,haml call s:TagsBack()
  " (vim's own set these for every file opened after one: gcc put // into a Makefile.am or a hosts file)
  autocmd FileType pascal,rmd,rnoweb setglobal commentstring& comments&
  " (the first time only did vim's own files set these)
  autocmd FileType jsonc unlet! b:did_ftplugin_jsonc
  autocmd FileType python setlocal indentkeys-=0#
  autocmd BufNewFile * if &filetype =~# '^\%(c\|cpp\|cuda\|objc\|objcpp\)$' | call vimzip#indent#ClangWidth() | endif
  " (f( and Enter: vim went two steps in, and put the ) there or under the bracket)
  autocmd FileType glsl,hlsl,d,arduino,opencl,ispc,awk if &cindent && &l:cinoptions ==# '' | setlocal cinoptions=(s,us,U1,m1,j1 | endif
  autocmd FileType c,cpp,cuda,objc,objcpp if &cindent && &l:indentexpr ==# '' | setlocal indentexpr=vimzip#indent#C()
        \ | let b:undo_indent = get(b:, 'undo_indent', 'setl cin<') . ' | setl inde< cino< | unlet! b:vimzip_cstyle' | endif
  " a file opened again starts where it was left (vim's defaults.vim does this, which -u skips);
  " not a commit message, which is new each time
  autocmd BufReadPost * if line("'\"") > 1 && line("'\"") <= line('$') && &filetype !~# '^git\(commit\|rebase\)$'
        \ && expand('<afile>') !~# '^\a\+://' | execute 'normal! g`"' | endif
augroup END
set number cursorline signcolumn=yes scrolloff=5 showmatch
set hidden mouse=a belloff=all splitright splitbelow
set laststatus=2 noshowmode showcmd noruler
" (a terminal under 4 lines refuses the tab line: the settings above are kept all the same, and
" the tab line comes once it is taller)
silent! set showtabline=2
let s:tabline_due = &showtabline != 2  " (not when it is one's own choice, set showtabline=0)
augroup vimzip_tabline
  autocmd!
  " (another file's tab closed, by :bdelete 2 or a menu: it stayed on the bar until the next key)
  autocmd BufDelete,BufAdd * if !exists('s:tabs_timer') | let s:tabs_timer = timer_start(0, {-> [execute('unlet! s:tabs_timer'), execute('redrawtabline')]}) | endif
  autocmd VimResized * if s:tabline_due | silent! set showtabline=2 | let s:tabline_due = &showtabline != 2 | endif
augroup END
" long lines wrap at word boundaries, continued under their own indent
set linebreak breakindent breakindentopt=shift:4
" except in minified or generated files (a 6 MB line of JSON): word wrap and the bracket match
" walk the whole line on every redraw, seconds per key
function! s:LongLines() abort
  if &buftype ==# '' && !empty(filter(range(1, min([line('$'), 100])), 'col([v:val, "$"]) > 3000'))
    setlocal nolinebreak nobreakindent
    let [b:matchparen_timeout, b:matchparen_insert_timeout] = [20, 20]
  endif
endfunction
augroup vimzip_long
  autocmd!
  autocmd BufWinEnter * call s:LongLines()
augroup END
set fillchars+=vert:│,fold:\ 
" windows side by side: scrolling one line redrew the whole window (5x the output, a lagging
" terminal while a key is held), unless the terminal has left/right margins (DECSLRM). It is asked
" as vim starts, and its answer, a key of no keyboard, turns them on: nothing waits for it (the vim
" script did, before starting vim: a round trip over SSH, 0.5 s in a terminal that does not answer).
" VIMZIP_DECSLRM=0 or 1 says it instead. This vim only: programs in its terminals may run under tmux,
" which has none.
function! s:Margins() abort
  let &t_CV = "\e[%i%p1%d;%p2%ds"
  let &t_ti .= "\e[?69h"
  let &t_te = "\e[?69l" . &t_te
endfunction
function! s:MarginsAnswer(n) abort
  for m in ['nvo', 'ic', 't']
    execute m ==# 'nvo' ? 'unmap' : m ==# 'ic' ? 'unmap!' : 'tunmap' '<t_V' . a:n . '>'
  endfor
  " (1, 2: it has them, on or off)
  if a:n =~# '[12]' && &t_CV ==# ''
    call s:Margins()
    call echoraw("\e[?69h")
  endif
endfunction
function! s:MarginsAsk() abort
  " (at the corner, drawn over right after: Apple's Terminal shows the end of the question, a p)
  call echoraw("\e7\e[H\e[?69$p\e8")
endfunction
if $VIMZIP_DECSLRM ==# '1'
  call s:Margins()
elseif $VIMZIP_DECSLRM ==# '' && $TMUX . $STY ==# '' && has('ttyin') && has('ttyout')
  " (set here and left set: once vim has started, setting one draws the whole screen again)
  for s:n in range(5)
    execute 'set t_V' . s:n . '=' . "\e[?69;" . s:n . '$y'
    for s:m in ['noremap', 'noremap!', 'tnoremap']
      execute s:m '<silent> <t_V' . s:n . '> <Cmd>call <SID>MarginsAnswer(' . s:n . ')<CR>'
    endfor
  endfor
  autocmd VimEnter * ++once call s:MarginsAsk()
endif
" opening or closing a window leaves the others as they are (vim would make them all equal)
set noequalalways
set incsearch hlsearch ignorecase smartcase
" exact-case tag lookups can binary-search the sorted tags file (gd 540 ms -> 1 ms on LLVM)
set tagcase=match
set backspace=indent,eol,start wildmenu wildoptions=pum display=lastline
set ttimeout ttimeoutlen=50 updatetime=300
set completeopt=menuone,popup noautocomplete shortmess+=c
" (a long list went down over the status bar and hid the code around the cursor)
set pumheight=12
" (what a completion is, beside the list: as the other popups, not in a blue double frame)
set completepopup=border:round,highlight:Pmenu,borderhighlight:Pmenu,close:off,resize:off
set undofile
" vim names an undo file after the whole path: for one longer than a file name may be, every save
" failed to write it (E828) and the history was lost. Those keep it under a hash of the path.
function! s:LongUndo(event, ...) abort
  let f = a:0 ? a:1 : expand('<afile>:p')
  if &buftype !=# '' || f ==# '' || strlen(f) <= 250
    return
  endif
  setlocal noundofile
  let u = s:cache . '/undo/' . sha256(f)
  if a:event ==# 'read' && filereadable(u)
    silent! execute 'rundo' fnameescape(u)
  elseif a:event ==# 'write' && !get(b:, 'vimzip_undo_due', 0)  " (else see s:UndoDue)
    silent! execute 'wundo!' fnameescape(u)
  endif
endfunction
augroup vimzip_undo
  autocmd!
  " (and none for a file of more than 64 MB, a log: vim summed all of it to match an undo file, 3 s
  " to open 260 MB, and again with each save)
  autocmd BufReadPre * if getfsize(expand('<afile>')) > 67108864 | setlocal noundofile | endif
  autocmd BufReadPost * call s:LongUndo('read')
  " (nor for what another program waits for, gone when it is done: `pass edit` and `sops` left the old
  " passwords in the cache; and one from memory, /dev/shm, leaves what was copied in it in no file)
  autocmd BufReadPost * if argc() && s:Handed(bufnr('')) | setlocal noundofile
        \ | if expand('<afile>:p') =~# '^/dev/shm/' | set viminfofile=NONE | endif | endif
  autocmd BufWritePre * call s:LongUndo('before')
  " (a file in an archive: see autoload/vimzip/archive.vim)
  autocmd BufReadCmd tarfile:///* call vimzip#archive#Read(expand('<amatch>'))
  autocmd BufWriteCmd tarfile:///* call vimzip#archive#Write(expand('<amatch>'))
  " (by address: see autoload/vimzip/net.vim)
  autocmd BufReadCmd file://*,http://*,https://*,ftp://*,sftp://*,scp://*,rsync://*,dav://*,davs://* ++nested call vimzip#net#Read(expand('<amatch>'))
  autocmd FileReadCmd file://*,http://*,https://*,ftp://*,sftp://*,scp://*,rsync://*,dav://*,davs://* call vimzip#net#Put(expand('<amatch>'))
  autocmd BufWriteCmd ftp://*,sftp://*,scp://*,rsync://*,dav://*,davs://* call vimzip#net#Write(expand('<amatch>'))
  autocmd BufReadCmd *.tbz2,*.tb2,*.taz call tar#Browse(expand('<amatch>'))
  autocmd BufWritePost * call s:LongUndo('write')
augroup END
let &undodir = s:cache . '/undo'
" (its own is in ~/.vim, which need not exist: :mkview and :GitGutterFold stopped at E739)
let &viewdir = s:cache . '/view'
" no swap files: changes are saved within a second or so anyway, and a swap file only gets in the way
" (the E325 prompt) when a project is open in two vims
set noswapfile
" a save writes the file in place, its safety copy in the cache: the project folder itself does not
" change, so the tree is not reread and its git colors not recomputed after every save (1 s each
" with 10000 changed files), and file watchers see one change, not a new file
set backupcopy=yes
let &backupdir = s:cache . '/backup//'

" autosave on leaving insert mode, after normal-mode changes, and on focus/buffer change
" saving a new file creates its folders, like VSCode
augroup vimzip_mkdir
  autocmd!
  autocmd BufWritePre * call s:CwdBack(!get(s:, 'autosaving', 0))
  autocmd BufWritePre * if &buftype ==# '' && expand('<afile>') !~# '^\a\+://' && !isdirectory(expand('<afile>:p:h'))
        \ | call mkdir(expand('<afile>:p:h'), 'p') | endif
augroup END
" the folder vim is in deleted and made again (a branch without it and back, a new clone): vim stayed in
" the deleted one, where nothing could be saved (E212), opened or found, until it was started again
let s:cwd = getcwd() !=# '' ? getcwd() : get(s:, 'cwd', '')
function! s:CwdBack(...) abort
  let d = getcwd()
  if d !=# ''
    let s:cwd = d
    return
  endif
  if a:0 && a:1 && !isdirectory(s:cwd)
    silent! call mkdir(s:cwd, 'p')
  endif
  if isdirectory(s:cwd)
    execute 'silent!' ['cd', 'lcd', 'tcd'][haslocaldir()] fnameescape(s:cwd)
    call timer_start(100, {-> s:GitRecheck()})
  endif
endfunction
augroup vimzip_cwd
  autocmd!
  autocmd VimEnter,DirChanged,FocusGained,CursorHold,CursorHoldI,WinEnter,CmdlineEnter,FileChangedShell * call s:CwdBack()
augroup END
" a file changed on disk while it has changes here (another vim, git, a formatter): no question
" (vim's OK / Load, then "really write? (y/n)"), which the autosave asked on leaving vim's window
" and the next keys typed answered: l loaded the file's version over the changes. A line says so,
" the autosave leaves the file alone, and Ctrl+s asks which to keep. Changed and not edited here:
" read again, as 'autoread' does.
function! s:DiskChanged() abort
  call s:CwdBack()
  let b = str2nr(expand('<abuf>'))
  let name = fnamemodify(bufname(b), ':~:.')
  if v:fcs_reason ==# 'conflict' && !getbufvar(b, 'vimzip_disk_changed', 0) && s:DiskSame(b)
    " (chmod +x on the script being edited, a git checkout there and back: another time or mode of the
    " same text; it was taken for a change, and what was typed after it not saved)
    " ("same": patches/vim, no "really write?" at the next save)
    let v:fcs_choice = 'same'
    return
  elseif v:fcs_reason ==# 'conflict' && s:DiskIsMine(b)
    " (:w !sudo tee %, or another vim that saved the same: it stayed "not saved", and :qa stopped at it)
    let v:fcs_choice = 'reload'
    call vimzip#reread#Before(b)
    return
  elseif v:fcs_reason ==# 'conflict'
    let v:fcs_choice = ''
    call setbufvar(b, 'vimzip_disk_changed', 1)
    let msg = name . ' changed on disk too: not saved by itself (Ctrl+s: keep yours or load that one)'
  elseif v:fcs_reason ==# 'created'
    " (a new file open here, made meanwhile by git, a generator, another vim: vim's question was not
    " even shown and took the next keys typed, and nothing was saved. "created": patches/vim)
    let v:fcs_choice = !getbufvar(b, '&modified') ? 'edit' : getfsize(fnamemodify(bufname(b), ':p')) == 0 ? 'same' : ''
    if v:fcs_choice !=# ''
      return
    endif
    call setbufvar(b, 'vimzip_disk_changed', 1)
    let msg = name . ' was made on disk too: not saved by itself (Ctrl+s: keep yours or load that one)'
  elseif v:fcs_reason ==# 'deleted'
    let v:fcs_choice = ''
    " (once: vim tells of it at every check, and the line covered every other message)
    if getbufvar(b, 'vimzip_disk_gone', 0)
      return
    endif
    call setbufvar(b, 'vimzip_disk_gone', 1)
    let msg = name . ' was deleted on disk (saving writes it again)'
  else
    " (another time only, touch or a checkout there and back: the next save asked "really write to it
    " (y/n)?" while typing)
    let v:fcs_choice = v:fcs_reason ==# 'time' ? 'same' : v:fcs_reason !~# '^\(changed\|mode\)$' || getbufvar(b, '&modified') ? ''
          \ : s:DiskOther(b) ? 'edit' : 'reload'
    if v:fcs_choice =~# '^\%(edit\|reload\)$'
      call vimzip#reread#Before(b)
    endif
    return
  endif
  " (shown once vim may draw: not from inside the check)
  call timer_start(0, {-> s:Say(msg, 'WarningMsg')})
endfunction
" whether it has other line ends or another encoding now (dos2unix, a formatter, a git checkout): vim
" reads a changed file as the one it had, with a ^M at each line's end or its Hangul broken, and the
" next save wrote the old ones back, or both mixed
function! s:DiskOther(b) abort
  let f = fnamemodify(bufname(a:b), ':p')
  if getbufvar(a:b, '&binary') || !filereadable(f) || getfsize(f) > 3000000
    return 0
  endif
  let [lines, dos] = [readfile(f, 'b'), getbufvar(a:b, '&fileformat') ==# 'dos']
  let last = len(lines) > 1 && lines[-1] ==# '' ? -2 : -1
  if !empty(lines) && (len(lines) > 1 || lines[0] !=# '')
        \ && (match(lines[: last], dos ? '[^\r]$\|^$' : '\%(\r\)\@1<!$') >= 0) == dos
    return 1
  endif
  " (all ASCII is all right in each)
  let text = join(filter(lines, {_, l -> l =~# '[^\x00-\x7f]'}), "\n")
  let utf8 = getbufvar(a:b, '&fileencoding') =~# '^\(utf-8\)\=$'
  return text !=# '' && getbufvar(a:b, '&fileencoding') !~# '^ucs\|^utf-\(16\|32\)' && (list2str(str2list(text)) ==# text) != utf8
endfunction
" what the file was on disk when it was read or written here: [time, size, mode, its text's sum (not of
" a big one: read again for it at each save)], to tell a file changed from one only touched
function! s:DiskStat(f) abort
  return [getftime(a:f), getfsize(a:f), getfperm(a:f)]
endfunction
function! s:DiskNote(b, stat) abort
  let f = fnamemodify(bufname(a:b), ':p')
  " (a moment after it was read: the start does not wait for it; not if it changed since)
  if bufexists(a:b) && a:stat[1] >= 0 && a:stat ==# s:DiskStat(f)
    call setbufvar(a:b, 'vimzip_disk_note', a:stat + [a:stat[1] < 300000 && filereadable(f) ? sha256(join(readfile(f, 'b'), "\n")) : ''])
  endif
endfunction
function! s:DiskIsMine(b) abort
  let f = fnamemodify(bufname(a:b), ':p')
  let [enc, end] = [getbufvar(a:b, '&fileencoding'), {'dos': "\r\n", 'mac': "\r"}->get(getbufvar(a:b, '&fileformat'), "\n")]
  if !filereadable(f) || getfsize(f) > 20000000 || getbufvar(a:b, '&bomb') || enc =~? '^\%(ucs\|utf-\=\%(16\|32\)\)'
    return 0
  endif
  let text = join(getbufline(a:b, 1, '$'), end)
  let text = enc ==# '' || enc ==? &encoding ? text : iconv(text, &encoding, enc)
  " (tee ends the last line always)
  let ends = getbufvar(a:b, '&endofline') || getbufvar(a:b, '&fixendofline') ? [end] : ['', end]
  return index(map(ends, 'text . v:val'), join(readfile(f, 'b'), "\n")) >= 0
endfunction
function! s:DiskSame(b) abort
  let f = fnamemodify(bufname(a:b), ':p')
  let [note, now] = [getbufvar(a:b, 'vimzip_disk_note', []), s:DiskStat(f)]
  if empty(note) || now[1] != note[1] || !filereadable(f)
    return 0
  endif
  return note[3] !=# '' ? sha256(join(readfile(f, 'b'), "\n")) ==# note[3] : now[0] == note[0] && now[2] !=# note[2]
endfunction
augroup vimzip_disk
  autocmd!
  " ('autoread' reads it again without asking s:DiskChanged; big ones, a log, are left to it)
  autocmd BufReadPost * if getfsize(expand('<afile>:p')) > 3000000 | setlocal autoread | endif
  autocmd FileChangedShell * call s:DiskChanged()
  autocmd FileChangedShellPost * if exists('*vimzip#reread#After') | call vimzip#reread#After(str2nr(expand('<abuf>'))) | endif
  autocmd BufReadPost,BufWritePost * unlet! b:vimzip_disk_changed b:vimzip_disk_gone b:vimzip_disk_note
  autocmd BufReadPost * let b:vimzip_was_file = 1
  autocmd BufReadPost * let b:vimzip_binary = &buftype ==# '' && match(getline(1, 50), "\n") >= 0
  autocmd BufReadPost * if &buftype ==# '' && expand('<afile>') !~# '^\a\+://'
        \ | call timer_start(200, function({b, stat, _ -> s:DiskNote(b, stat)}, [str2nr(expand('<abuf>')), s:DiskStat(expand('<afile>:p'))])) | endif
  autocmd BufWritePost * if &buftype ==# '' && expand('<afile>') !~# '^\a\+://' && !&modified
        \ | call s:DiskNote(str2nr(expand('<abuf>')), s:DiskStat(expand('<afile>:p'))) | endif
  " (a :w that fails for a character the encoding lacks: vim puts the file back but not its time, and
  " took it for changed by another program)
  autocmd BufWritePre * if s:NotInEncoding(str2nr(expand('<abuf>'))) !=# '' && filereadable(expand('<afile>'))
        \ | let s:time_of = [shellescape(expand('<afile>:p')), shellescape(tempname())]
        \ | call system('touch -r ' . s:time_of[0] . ' ' . s:time_of[1]) | endif
  autocmd BufWritePost * if exists('s:time_of') | if &modified
        \ | call system('touch -r ' . s:time_of[1] . ' ' . s:time_of[0]) | endif
        \ | call system('rm -f ' . s:time_of[1]) | unlet s:time_of | endif
augroup END
" (git's versions of a file other than the index's, a commit shown by :GV, cannot be written: one
" left open to changes, fugitive's loading of it cut short, said "Not saved: E212" after each edit)
" the first character that the file's encoding does not have (an emoji typed in a CP949 file), and its
" line: vim said "E513: conversion failed", then that the file had changed on disk, by its own try, and
" nothing was saved from then on
function! s:NotInEncoding(b) abort
  let [f, t] = [getbufvar(a:b, '&fileencoding'), &encoding]
  if f =~? '^\%(utf\|ucs\)\|^$' || f ==? t
    return ''
  endif
  let lines = getbufline(a:b, 1, '$')
  let text = join(lines, "\n")
  let there = iconv(text, t, f)
  if there ==# '' || iconv(there, f, t) ==# text
    return ''
  endif
  for l in range(len(lines))
    for c in iconv(iconv(lines[l], t, f), f, t) ==# lines[l] ? [] : split(lines[l], '\zs')
      if iconv(iconv(c, t, f), f, t) !=# c
        return toupper(f) . ' has no ' . c . ' (line ' . (l + 1) . ')'
      endif
    endfor
  endfor
  return ''
endfunction
" a file another program gave its editor and waits for: a commit message, bash's Ctrl+x Ctrl+e, crontab -e,
" kubectl edit, sudoedit. What is in it when vim ends is run, installed or sent, and with it saved while
" typing :q! did not cancel that. Known by its name, or by who started vim on a file in a temporary folder
function! s:Handed(b) abort
  if getbufvar(a:b, '&filetype') =~# '^\%(gitcommit\|gitrebase\|gitsendemail\|hgcommit\|svn\|jjdescription\)$'
    return 1
  endif
  let file = fnamemodify(bufname(a:b), ':p')
  let [of, is] = getbufvar(a:b, 'vimzip_handed', ['', 0])
  if of !=# file  " (:saveas: a file of one's own from then on)
    let is = file =~# '/\%(bash-fc[.-]\w\+\|command-line\.fish\|sudoers\.tmp\|\%(passwd\|shadow\|group\|gshadow\)\.edit\|ADD_EDIT\.patch'
          \ . '\|addp-hunk-edit\.diff\|svn-commit[^/]*\.tmp\|[A-Z]\+_EDITMSG\|\.#[^/]*\)$\|/sudoers\.d/[^/]*\.tmp$\|/\.ansible/tmp/'
    let top = filter(map([$TMPDIR, '/tmp', '/var/tmp', '/dev/shm', '/private/tmp', '/private/var/tmp'], 'substitute(v:val, "/*$", "/", "")'),
          \ {_, d -> d !=# '/' && stridx(file, d) == 0})
    let name = fnamemodify(file, ':t')
    if !is && (!empty(top) && file[len(top[0]) :] =~# '^[^/]\+\%(/[^/]\+\)\=$' || name =~# '\.tmp$')
          \ && index(map(v:argv[1 :], 'fnamemodify(v:val, ":t")'), name) >= 0
      " (the shells' own editing of a command, zsh's, fish's and nu's, and what mktemp and python name)
      let is = !empty(top) && name =~# '^zsh\w\{6}\|^tmp\.\w\{10}\%(\.\w\+\)\=$\|^tmp[a-z0-9_]\{8}\%(\.\w\+\)\=$\|\.nu$'
            \ || $SUDO_COMMAND =~# '^\S*sudoedit\>' || !s:FromShell()
    endif
    call setbufvar(a:b, 'vimzip_handed', [file, is])
  endif
  return is
endfunction
" was vim started by hand, from a shell? (not one running a script, or with -c, a program's command for it)
function! s:FromShell() abort
  let [pid, shell] = [getpid(), '^-\=\%(ba\|z\|fi\|da\|a\|k\|mk\|c\|tc\)\=sh$']
  for _ in range(5)
    let args = []
    if isdirectory('/proc/self')
      silent! let pid = str2nr(split(matchstr(readfile('/proc/' . pid . '/stat')[0], '.*)\zs.*'))[1])
      silent! let args = split(tr(join(readfile('/proc/' . pid . '/cmdline', 'b'), "\n"), "\n", "\1"), "\1")
    else
      let pid = str2nr(system('ps -o ppid= -p ' . pid))
      let args = split(trim(system('ps -o command= -p ' . pid)))
    endif
    let name = fnamemodify(get(args, 0, ''), ':t')
    if pid <= 1 || name !~# shell
      return pid <= 1 || name =~# '^\%(nu\|pwsh\|elvish\|xonsh\|sudo\|su\|tmux\|screen\|SCREEN\|script\)\>'
    elseif get(args, 1, '-') =~# '^[^-]'
      return 0
    elseif get(args, 1, '') !~# '^-\w*c$'
      return 1
    endif
  endfor
  return 1
endfunction
" (one argument: in a pause while typing; two: on leaving insert mode)
function! s:AutoSave(...) abort
  if expand('%') ==# ''
    call s:KeepUnnamed(bufnr(''))
    return
  endif
  call s:CwdBack()
  " (g:vimzip_autosave = 0: only Ctrl+s and :w save, and a terminal cut off)
  if !get(g:, 'vimzip_autosave', 1) && !exists('s:cutting')
    return
  endif
  if &modified && &buftype ==# '' && (getcwd() ==# '' || isdirectory(expand('%:p')))
    " (its folder deleted: not made again unasked; or a folder of its name there now)
    let f = getbufinfo('%')[0].name
    let why = f =~# '^\a\+://' ? '' : isdirectory(f) ? 'a folder has its name now' : !isdirectory(fnamemodify(f, ':h')) ? 'its folder was deleted (Ctrl+s makes it again)' : ''
    if why !=# ''
      if get(b:, 'vimzip_bad_said', '') !=# why
        let b:vimzip_bad_said = why
        call s:Say('Not saved: ' . why, 'WarningMsg')
      endif
      return
    endif
  endif
  " (:w! that failed leaves 'readonly' off: E505 after each edit, and twice at :qa)
  if &modified && &buftype ==# '' && !&readonly && filereadable(expand('%:p')) && !filewritable(expand('%:p'))
    setlocal readonly
  endif
  if &modified && &buftype ==# '' && &modifiable && !&readonly && expand('%') !=# ''
        \ && (expand('%') !~# '^fugitive://' || expand('%') =~# '^fugitive://.*//[0-3]/')
        \ && !isdirectory(expand('%')) && !s:Handed(bufnr('')) && !s:TooBigToAutoSave()
    " a failed save says so (no permission, disk full, an encoding that cannot be written):
    " silently the file stayed as it was while the tab looked saved
    try
      " (changed on disk meanwhile: see s:DiskChanged)
      checktime %
      if get(b:, 'vimzip_disk_changed', 0)
        return
      endif
      let bad = s:NotInEncoding(bufnr(''))
      if bad !=# ''
        if get(b:, 'vimzip_bad_said', '') !=# bad
          call s:Say('Not saved: ' . bad . '. Ctrl+s saves the file as UTF-8', 'WarningMsg')
        endif
        let b:vimzip_bad_said = bad
        return
      endif
      let bad = get(b:, 'vimzip_bad_said', '')
      unlet! b:vimzip_bad_said
      let s:autosaving = 1
      " (a file with thousands of problems: ALE took seconds after each save, vim frozen meanwhile,
      " 6 s with 20000; such a file is checked again on Ctrl+s, see s:AleMany)
      let lint = get(g:, 'ale_lint_on_save', 1)
      if a:0 == 1 || s:AleHeavy(bufnr(''))
        let g:ale_lint_on_save = 0
      endif
      " (its undo file is written after leaving insert mode: vim closes the undo step to write it, and
      " what was typed after it in that line was in none: u left it in the file; and a block's other
      " lines, Ctrl+v I, are typed by vim after InsertLeave: they took a second u)
      let undodir = &undodir
      if mode() =~# '^[iR]' || a:0 > 1
        set undodir=
        let b:vimzip_undo_due = 1
      endif
      " (the marks '[ and '] stay on the text just typed or put, `[v`] selects it: a write moves them
      " to the first and the last line)
      silent lockmarks update
      let b:vimzip_lint_due = a:0 == 1
      if bad !=# '' && !&modified
        call s:Say('Saved ' . expand('%:t'))
      endif
    catch /E565:/
      " (while a language server is waited for with Ctrl+x Ctrl+o: a moment later)
      call s:SaveSoon()
    catch
      echohl ErrorMsg
      echomsg (&modified ? 'Not saved: ' : 'Saved, but: ') . substitute(v:exception, '^Vim(\a\+):', '', '')
      echohl None
    finally
      let s:autosaving = 0
      if exists('undodir')
        let &undodir = undodir
      endif
      if exists('lint')
        let g:ale_lint_on_save = lint
      endif
    endtry
  endif
endfunction
" a file of more than 64 MB (a log, a dump): saved with Ctrl+s, not after each change, which froze
" vim for seconds each time (3 s for 260 MB); said once
" (nor a binary, a program or a picture looked at with :%!xxd: the hex text was saved over it, and :q!
" did not bring it back)
function! s:TooBigToAutoSave() abort
  let archive = expand('%') =~# '^\(tar\|zip\)file://' && vimzip#archive#Big(expand('%'))
  let net = get(b:, 'vimzip_net', 0)
  if !archive && !net && !get(b:, 'vimzip_binary', 0) && !&binary && line2byte(line('$') + 1) <= 67108864
    return 0
  endif
  if !get(b:, 'vimzip_big_said', 0)
    let b:vimzip_big_said = 1
    let msg = expand('%:t') . (&binary || get(b:, 'vimzip_binary', 0) ? ' is a binary, not saved by itself: Ctrl+s saves it'
          \ : net ? ' is on another machine, not saved by itself: Ctrl+s saves it'
          \ : ' is too big to save after each change: Ctrl+s saves it')
    call timer_start(0, {-> s:Say(msg, 'WarningMsg')})
  endif
  return 1
endfunction
" a second after the last change; typing on and on put it off for as long as that went on, and all of it
" was lost with the connection: after 5 s at most then (of more than 4 MB, a pause is waited for)
function! s:SaveSoon() abort
  call timer_stop(get(s:, 'save_timer', -1))
  if !exists('s:unsaved_since')
    let s:unsaved_since = reltime()
  endif
  let left = 5000 - float2nr(reltimefloat(reltime(s:unsaved_since)) * 1000)
  let s:save_timer = timer_start(left >= 1000 || line2byte(line('$') + 1) > 4194304 ? 1000 : max([left, 1]), function('s:SaveLater'))
endfunction
" the batched save waits while a prompt or the command line is up (:cdo ends at "Press ENTER", and
" the last file it changed stayed unsaved), a list of completions, a key of several half typed, or
" an edit of several places not applied yet. While typing too, after a pause: a connection lost in
" insert mode took all that was typed since it began. The code is checked on leaving insert mode.
function! s:SaveLater(...) abort
  unlet! s:unsaved_since
  if mode() ==# 'n'
    call s:AutoSave()
  elseif mode(1) =~# '^\%(i\|R\|Rv\)$' && state('moa') ==# '' && !exists('#vimzip_multi_edit#InsertLeave')
    " (more than 16 MB, a log: on leaving it, as each save stops the typing, 0.5 s for 60 MB)
    if line2byte(line('$') + 1) <= 16777216
      call s:AutoSave(1)
    endif
  else
    let s:save_timer = timer_start(500, function('s:SaveLater'))
  endif
endfunction
function! s:UndoDue(...) abort
  if get(b:, 'vimzip_undo_due', 0) && (!a:0 || mode() !~# '^[iR]')
    let b:vimzip_undo_due = 0
    if &undofile && !&modified && filereadable(expand('%:p'))
      silent! execute 'wundo!' fnameescape(undofile(expand('%:p')))
    elseif !&undofile && !&modified
      call s:LongUndo('write', expand('%:p'))
    endif
  endif
endfunction
" the terminal closed, an SSH connection cut: what was typed in the last second, not saved yet, was lost,
" and every window's column (patches/vim: vim has let go of the texts by VimLeavePre)
function! s:CutOff() abort
  let s:cutting = 1
  for b in getbufinfo({'bufmodified': 1})
    if b.bufnr == bufnr('')
      silent! call s:AutoSave(1)
      silent! call s:UndoDue()
    elseif !empty(b.windows)
      silent! call win_execute(b.windows[0], 'call s:AutoSave(1) | call s:UndoDue()')
    endif
  endfor
  silent! call s:SessionSave()
  unlet! s:session
endfunction
function! s:TypingDone(left) abort
  if get(b:, 'vimzip_undo_due', 0)
    if a:left
      call s:UndoDue()
    else
      call timer_start(0, function('s:UndoDue'))
    endif
  endif
  if exists('b:vimzip_cmake_due')
    let file = b:vimzip_cmake_due
    unlet b:vimzip_cmake_due
    call timer_start(0, {-> s:CMakeSaved(file)})
  endif
  if get(b:, 'vimzip_lint_due', 0)
    let b:vimzip_lint_due = 0
    if exists('*ale#Queue') && ale#Var(bufnr(''), 'enabled') && get(g:, 'ale_lint_on_save', 1) && !s:AleHeavy(bufnr(''))
      call ale#Queue(0, 'lint_file', bufnr(''))
    endif
  endif
endfunction
" a new file without a name cannot be saved: a copy of its text in the cache meanwhile, gone once it is
" saved, closed or vim quits. With the terminal closed or the machine down it is back as Untitled the
" next time vim starts in that folder.
let s:unnamed = {}
function! s:KeepUnnamed(b) abort
  if getbufvar(a:b, '&buftype') !=# '' || !getbufvar(a:b, '&buflisted') || a:b == bufnr('') && line2byte(line('$') + 1) > 16777216
    return
  endif
  let lines = getbufline(a:b, 1, '$')
  if !getbufvar(a:b, '&modified') || lines ==# ['']
    call s:DropUnnamed(a:b)
    return
  endif
  let f = get(s:unnamed, a:b, s:UnnamedDir() . '/' . getpid() . '-' . a:b)
  if getbufvar(a:b, 'vimzip_kept_tick', -1) == getbufvar(a:b, 'changedtick') && has_key(s:unnamed, a:b)
    return
  endif
  try
    call mkdir(fnamemodify(f, ':h'), 'p', 0700)
    " (aside first: one cut short while written would take the copy before it too)
    call writefile(lines, f . '.tmp')
    call rename(f . '.tmp', f)
    let s:unnamed[a:b] = f
    call setbufvar(a:b, 'vimzip_kept_tick', getbufvar(a:b, 'changedtick'))
  catch
  endtry
endfunction
function! s:DropUnnamed(b) abort
  if has_key(s:unnamed, a:b)
    let f = remove(s:unnamed, a:b)
    call delete(f)
    call delete(fnamemodify(f, ':h'), 'd')  " (the folder with the last one)
  endif
endfunction
function! s:UnnamedDir() abort
  return s:cache . '/unsaved/' . s:CacheName(getcwd(-1), '')
endfunction
" whether the vim that left a file behind is gone (this one has its number, in a container)
function! s:Dead(pid) abort
  return a:pid == getpid() || s:FirstLine('/proc/' . a:pid . '/cmdline') !~# 'vim'
endfunction
" (one of a vim still running is that vim's)
function! s:BackUnnamed() abort
  let back = []
  for f in glob(escape(s:UnnamedDir(), '[]*?{}\') . '/*', 1, 1)
    " (process-buffer, or process-buffer.process for one being taken over)
    let pid = matchlist(f, '/\(\d\+\)-\d\+\%(\.\(\d\+\)\)\=$')
    let pid = empty(pid) ? 0 : str2nr(pid[2] ==# '' ? pid[1] : pid[2])
    if !pid || !s:Dead(pid)
      continue
    endif
    let mine = substitute(f, '\.\d\+$', '', '') . '.' . getpid()
    if rename(f, mine)
      continue
    endif
    let b = bufadd('')
    call bufload(b)
    call setbufvar(b, '&buflisted', 1)
    " (as it is from the start: u does not take it away)
    call setbufvar(b, '&undolevels', -1)
    call setbufline(b, 1, readfile(mine))
    call setbufvar(b, '&undolevels', -123456)
    call s:KeepUnnamed(b)
    if has_key(s:unnamed, b)
      call delete(mine)
    endif
    call add(back, b)
  endfor
  if !empty(back)
    if expand('%') ==# '' && &buftype ==# '' && !&modified && line2byte(2) < 2
      let empty = bufnr('')
      execute 'buffer' back[0]
      execute 'silent! bwipeout' empty
    endif
    let n = len(back)
    call timer_start(0, {-> s:Say(n > 1 ? n . ' files without a name are back, as vim was cut off with them'
          \ : 'The file without a name is back, as vim was cut off with it')})
  endif
endfunction
" the files on screen follow the disk without a key too: a file changed by git or another vim while
" this one lay idle, in a terminal that does not tell of its focus, was still shown as it had been,
" and what was typed first was a conflict
function! s:CheckShown(...) abort
  if mode(1) =~# '^[nt]$' && state('moasx') ==# ''
    for b in uniq(sort(tabpagebuflist(), 'n'))
      if getbufvar(b, '&buftype') ==# '' && bufname(b) !=# '' && bufname(b) !~# '^\a\+://'
        silent! execute 'checktime' b
      endif
    endfor
  endif
endfunction
call timer_start(2000, function('s:CheckShown'), {'repeat': -1})
" a file moved with :GMove or :GRename: vim keeps a buffer of the old name (:saveas), whose tab opened
" an empty new file
function! s:OldName(name, ...) abort
  if a:name !=# '' && a:name !~# '^\a\+://' && !filereadable(a:name) && !isdirectory(a:name)
    for b in filter(getbufinfo({'buflisted': 1}), 'v:val.name ==# a:name && !v:val.loaded && !v:val.changed')
      execute 'silent! bwipeout' b.bufnr
    endfor
  endif
endfunction
" a buffer given a name, Ctrl+s in a new file or :saveas: it had no symbols of its project (gd, Space ft), and
" one saved as lib.js from lib.py was still Python
function! s:NewName(b, old, ...) abort
  if bufnr('') != a:b || &buftype !=# '' || expand('%') =~# '^\a\+://\|^$' || expand('%:p') ==# a:old
    return
  endif
  if a:old !=# '' && fnamemodify(a:old, ':e') !=# expand('%:e')
    silent! call ale#lsp#CloseDocument(a:b)
    silent filetype detect
  elseif a:old !=# ''
    silent! call ale#lsp#CloseDocument(a:b)
  endif
  if fnamemodify(a:old, ':h') !=# expand('%:p:h')
    unlet! b:gutentags_files b:gutentags_root
    setlocal tags<
  endif
  silent! call gutentags#setup_gutentags()
  if exists('b:gutentags_files') && !&modified && filereadable(expand('%:p'))
    execute 'silent! doautocmd <nomodeline> gutentags_buffer_' . a:b 'BufWritePost' fnameescape(expand('%:p'))
  endif
endfunction
" a new file's kind told by what is in it, a script without an extension (#!/usr/bin/env python3) or a Django
" template: vim looks when a file is opened, when there was nothing in it yet
function! s:KindNow() abort
  if &buftype ==# '' && !exists('b:vimzip_kind') && (&filetype ==# '' && getline(1) =~# '^#!.'
        \ || &filetype ==# 'html' && match(getline(1, 20), '{%-\=\s*\%(extends\|load\|block\|include\|if\|for\)\>') >= 0)
    let b:vimzip_kind = 1
    silent filetype detect
  endif
endfunction
augroup vimzip_autosave
  autocmd!
  autocmd BufWritePost * if str2nr(expand('<abuf>')) == bufnr('') | call s:KindNow() | endif
  autocmd BufFilePre * let s:old_name = expand('%:p')
  " (:w name in a buffer without one is no BufFilePost)
  autocmd BufWritePost * if !exists('b:vimzip_indented') && &buftype ==# '' && str2nr(expand('<abuf>')) == bufnr('')
        \ | call s:IndentAgain() | let b:vimzip_indented = 1 | call timer_start(0, function('s:NewName', [bufnr(''), ''])) | endif
  autocmd BufFilePost * if &buftype ==# '' && str2nr(expand('<abuf>')) == bufnr('') | let b:vimzip_indented = 1
        \ | call timer_start(0, function('s:NewName', [bufnr(''), get(s:, 'old_name', '')])) | endif
  autocmd BufFilePre * if &buftype ==# '' | call timer_start(0, function('s:OldName', [expand('%:p')])) | endif
  " ++nested: the write must fire BufWritePost, or linting, git signs and tags never see the save
  autocmd InsertLeave * ++nested call s:AutoSave(0, 1)
  autocmd FocusLost,BufLeave * ++nested call s:AutoSave()
  autocmd User VimCutOff call s:CutOff()
  autocmd InsertLeave * call s:TypingDone(0)
  autocmd BufLeave,VimLeavePre * call s:TypingDone(1)
  autocmd BufFilePost,BufWritePost,BufDelete,BufWipeout * call s:DropUnnamed(str2nr(expand('<abuf>')))
  autocmd ExitPre * let s:exiting = 1
  autocmd VimLeave * if exists('s:exiting') && !v:dying | call map(keys(s:unnamed), 's:DropUnnamed(v:val)') | endif
  " batch quick normal-mode edits (x, dd, ...) into one save, so linters and ctags run once
  autocmd TextChanged,TextChangedI * call s:SaveSoon()
  autocmd FocusGained,BufEnter,CursorHold * silent! checktime
augroup END

" ─── resources ─────────────────────────────────────────────────────────────────────────────────
" The CPUs and memory this vim may use: the CPUs it may run on, capped by a container's cgroup
" quota, and the free memory, capped by a cgroup limit (cgroup v2 or v1). Under 2 CPUs or 1 GB free
" vimzip runs light (see s:Light at the end); g:vimzip_lite = 1 / 0 or $VIMZIP_LITE forces it.
function! s:FirstLine(file) abort
  return filereadable(a:file) ? get(readfile(a:file, '', 1), 0, '') : ''
endfunction
function! s:Resources(cg) abort
  let cpus = 0
  for part in split(matchstr(join(filter(readfile('/proc/self/status'), 'v:val =~# "^Cpus_allowed_list"')), ':\s*\zs\S*'), ',')
    let [a, b] = (split(part, '-') + [part])[0 : 1]
    let cpus += str2nr(b) - str2nr(a) + 1
  endfor
  let cpus = cpus ? cpus * 1.0 : 1.0
  let quota = split(s:FirstLine(a:cg . '/cpu.max'))
  if len(quota) == 2 && quota[0] =~# '^\d\+$'
    let cpus = min([cpus, str2float(quota[0]) / str2float(quota[1])])
  elseif str2nr(s:FirstLine(a:cg . '/cpu/cpu.cfs_quota_us')) > 0
    let cpus = min([cpus, str2float(s:FirstLine(a:cg . '/cpu/cpu.cfs_quota_us'))
          \ / str2float(s:FirstLine(a:cg . '/cpu/cpu.cfs_period_us'))])
  endif
  let mem = str2nr(matchstr(join(filter(readfile('/proc/meminfo'), 'v:val =~# "^MemAvailable"')), '\d\+')) / 1024
  let mem = mem > 0 ? mem : 1000000
  for [limit, used] in [['/memory.max', '/memory.current'], ['/memory/memory.limit_in_bytes', '/memory/memory.usage_in_bytes']]
    let l = s:FirstLine(a:cg . limit)
    if l =~# '^\d\+$' && str2float(l) < 1.0e15  " a real limit, not 'max' or the v1 'no limit' number
      let mem = min([mem, float2nr((str2float(l) - str2float(s:FirstLine(a:cg . used))) / 1048576.0)])
      break
    endif
  endfor
  return {'cpus': cpus, 'mem': mem}
endfunction
let s:res = s:Resources('/sys/fs/cgroup')
" threads for rg: the CPUs vim may use, not every core of the host
let s:jobs = max([1, float2nr(ceil(s:res.cpus))])
let $VIMZIP_JOBS = s:jobs

" ─── theme ───────────────────────────────────────────────────────────────────────────────────────
" theme
" (TERM=xterm, as docker exec, PuTTY and some SSH clients set it, says 8 colors: the terminals behind
" it show 256, and with 8 the code had no colors and the status bar no background; tmux the same)
if &t_Co < 256 && ($TERM ==# 'xterm' || $TMUX !=# '' && $TERM ==# 'screen')
  set t_Co=256
endif
" (Linux's own console takes the same codes and draws the nearest color it has)
if $TERM ==# 'linux'
  let &t_AF = "\e[38;5;%dm"
  let &t_AB = "\e[48;5;%dm"
  set t_Co=256
endif
" (slanted text, the blame, was a bright bar in reverse: vim's stand-in where the terminal's entry
" has no code for it, and what tmux makes of it under TERM=screen*; there it is upright)
if $TERM ==# 'linux'
  let &t_ZH = "\e[3m"
  let &t_ZR = "\e[23m"
elseif $TMUX !=# '' && $TERM =~# '^screen'
  let &t_ZH = "\e[23m"
  let &t_ZR = "\e[23m"
endif
if $COLORTERM =~# 'truecolor\|24bit'
  set termguicolors
endif
" use the terminal's own background so its edge padding blends in (no side bars in fullscreen)
augroup vimzip_bg
  autocmd!
  autocmd ColorSchemePre * if v:vim_did_enter | let s:own_hl = s:OwnHl() | endif
  autocmd ColorScheme * if exists('s:own_hl') | call s:BackHl(remove(s:, 'own_hl')) | endif
  autocmd ColorScheme * for s:g in ['Normal', 'NonText', 'EndOfBuffer', 'SignColumn', 'LineNr', 'FoldColumn']
        \ | execute 'highlight' s:g 'ctermbg=NONE guibg=NONE' | endfor
augroup END
" another colorscheme (or 'background') while files are open cleared what syntax files and plugins had
" set, not the scheme: the problems' signs and underlines, bold and italic in Markdown, until the file
" was opened again. Those the new scheme leaves cleared are put back
function! s:OwnHl() abort
  let [own, name] = [[], '']
  for l in split(execute('verbose highlight'), "\n")
    if l =~# '^\S'
      let name = matchstr(l, '^\S\+')
    elseif name !=# '' && l =~# '^\s*Last set from ' && l !~# '/\%(colors\|themes\)/[^/]*$'
      call extend(own, filter(hlget(name), '!has_key(v:val, "cleared")'))
      let name = ''
    endif
  endfor
  return own
endfunction
function! s:BackHl(own) abort
  call hlset(filter(a:own, {_, h -> has_key(get(hlget(h.name), 0, {'cleared': 1}), 'cleared')}))
endfunction
function! s:Highlights() abort
  highlight VimzipTreeIgnored ctermfg=242 guifg=#666666
  highlight VimzipBlame ctermfg=243 guifg=#767676 cterm=italic gui=italic
  highlight link VimzipTimelineFile Title
  highlight link VimzipTimelineAge VimzipBlame
  highlight link VimzipTimelineDirty Special
  " status bar: built-in gray, or a theme file (themes/*.vim) picked by g:vimzip_theme
  highlight VimzipBar ctermfg=252 ctermbg=238 guifg=#d0d0d0 guibg=#444444 cterm=NONE gui=NONE
  highlight VimzipModeNormal ctermfg=235 ctermbg=250 guifg=#1c1c1c guibg=#bcbcbc cterm=bold gui=bold
  highlight VimzipModeInsert ctermfg=235 ctermbg=110 guifg=#1c1c1c guibg=#87afd7 cterm=bold gui=bold
  highlight VimzipModeVisual ctermfg=235 ctermbg=179 guifg=#1c1c1c guibg=#d7af5f cterm=bold gui=bold
  highlight VimzipModeReplace ctermfg=235 ctermbg=167 guifg=#1c1c1c guibg=#d75f5f cterm=bold gui=bold
  let f = filter(VimzipThemes(), 'fnamemodify(v:val, ":t:r") ==# get(g:, "vimzip_theme", "gray")')
  if !empty(f)
    execute 'source' fnameescape(f[0])
  endif
  highlight VimzipTitle ctermfg=250 ctermbg=235 guifg=#bbbbbb guibg=#252526 cterm=NONE gui=NONE
  highlight! link VimzipBarProblems VimzipBar
  highlight! link VimzipBarBranch VimzipBar
  " the word under the cursor elsewhere, brackets by depth, sticky lines, peek, Markdown preview
  highlight VimzipWord ctermbg=237 guibg=#343a40 cterm=NONE gui=NONE
  highlight VimzipSnippet ctermbg=238 guibg=#3a3d41 cterm=NONE gui=NONE
  highlight VimzipBracket1 ctermfg=220 guifg=#ffd700
  highlight VimzipBracket2 ctermfg=170 guifg=#da70d6
  highlight VimzipBracket3 ctermfg=39 guifg=#179fff
  highlight VimzipSticky ctermbg=235 guibg=#252526
  highlight VimzipPeekLine ctermbg=237 guibg=#2f3a45
  highlight VimzipMdH1 ctermfg=75 guifg=#4fc1ff cterm=bold gui=bold
  highlight VimzipMdH2 ctermfg=75 guifg=#4fc1ff cterm=bold gui=bold
  highlight VimzipMdH3 ctermfg=117 guifg=#9cdcfe cterm=bold gui=bold
  highlight VimzipMdH4 cterm=bold gui=bold
  highlight VimzipMdStrike cterm=strikethrough gui=strikethrough
  highlight VimzipMdQuote ctermfg=248 guifg=#a8a8a8
  highlight VimzipMdNote ctermfg=69 guifg=#4493f8 cterm=bold gui=bold
  highlight VimzipMdTip ctermfg=71 guifg=#3fb950 cterm=bold gui=bold
  highlight VimzipMdImportant ctermfg=141 guifg=#ab7df8 cterm=bold gui=bold
  highlight VimzipMdWarning ctermfg=178 guifg=#d29922 cterm=bold gui=bold
  highlight VimzipMdCaution ctermfg=203 guifg=#f85149 cterm=bold gui=bold
  highlight VimzipMdBold cterm=bold gui=bold
  highlight VimzipMdItalic cterm=italic gui=italic
  highlight VimzipMdCode ctermfg=174 ctermbg=236 guifg=#ce9178 guibg=#2d2d2d
  highlight VimzipMdLink ctermfg=75 guifg=#3794ff cterm=underline gui=underline
  highlight VimzipMdDim ctermfg=241 guifg=#5a5a5a
  highlight VimzipMdBlock ctermbg=235 guibg=#252526
  " several places at once (Ctrl+n), find and replace, merge conflicts
  highlight VimzipMulti ctermfg=231 ctermbg=24 guifg=#ffffff guibg=#264f78 cterm=NONE gui=NONE
  highlight VimzipReplaceOld ctermfg=210 ctermbg=52 guifg=#f48771 guibg=#4b1818 cterm=strikethrough gui=strikethrough
  highlight VimzipReplaceNew ctermfg=114 ctermbg=22 guifg=#9ccc65 guibg=#1f3a1f cterm=NONE gui=NONE
  highlight link VimzipReplaceHead Title
  highlight VimzipConflictMark ctermbg=237 guibg=#3c3c3c
  highlight VimzipConflictCurrent ctermbg=23 guibg=#1e3b33
  highlight VimzipConflictIncoming ctermbg=17 guibg=#1b2e4b
  highlight VimzipConflictHint ctermfg=245 guifg=#8a8a8a cterm=italic gui=italic
  " vim fills the cell where two bottom status lines meet with StatusLine(NC): the bar's colors
  " (the two must still differ, or vim draws ^ and = there; nocombine changes nothing visible)
  let id = hlID('VimzipBar')
  let c = map(['fg', 'bg'], 'synIDattr(id, v:val, "cterm")')
  let g = map(['fg#', 'bg#'], 'synIDattr(id, v:val, "gui")')
  let colors = printf('ctermfg=%s ctermbg=%s guifg=%s guibg=%s', c[0], c[1], g[0], g[1])
  let colors = substitute(colors, '=\ze\( \|$\)', '=NONE', 'g')
  execute 'highlight StatusLine' colors 'cterm=NONE gui=NONE'
  execute 'highlight StatusLineNC' colors 'cterm=nocombine gui=nocombine'
  for g in ['StatusLineTerm', 'StatusLineTermNC']
    execute 'highlight' g 'ctermfg=250 ctermbg=235 guifg=#bbbbbb guibg=#252526 cterm=NONE gui=NONE'
  endfor
  " thin window borders
  highlight VertSplit ctermfg=238 ctermbg=NONE guifg=#3a3a3a guibg=NONE cterm=NONE gui=NONE
  highlight VertSplitNC ctermfg=238 ctermbg=NONE guifg=#3a3a3a guibg=NONE cterm=NONE gui=NONE
  " git change marks at the right edge of each window
  highlight VimzipRuler ctermbg=NONE guibg=NONE
  highlight VimzipRulerAdd ctermfg=71 ctermbg=NONE guifg=#5faf5f guibg=NONE
  highlight VimzipRulerChange ctermfg=74 ctermbg=NONE guifg=#5fafd7 guibg=NONE
  highlight VimzipRulerDelete ctermfg=167 ctermbg=NONE guifg=#d75f5f guibg=NONE
  " git's marks beside the lines, and the lines of a diff, in the same colors (gitgutter took DiffAdd's
  " and DiffDelete's text colors: all of them gray)
  highlight! link GitGutterAdd VimzipRulerAdd
  highlight! link GitGutterChange VimzipRulerChange
  highlight! link GitGutterDelete VimzipRulerDelete
  highlight diffAdded ctermfg=71 ctermbg=NONE guifg=#5faf5f guibg=NONE
  highlight diffChanged ctermfg=74 ctermbg=NONE guifg=#5fafd7 guibg=NONE
  highlight diffRemoved ctermfg=167 ctermbg=NONE guifg=#d75f5f guibg=NONE
  highlight GitGutterAddIntraLine ctermfg=NONE ctermbg=22 guifg=NONE guibg=#1f5a2c gui=NONE cterm=NONE
  highlight GitGutterDeleteIntraLine ctermfg=NONE ctermbg=52 guifg=NONE guibg=#6e2525 gui=NONE cterm=NONE
endfunction
autocmd ColorScheme * call s:Highlights()
" theme files: ~/.config/vimzip/themes/*.vim first, then the bundled ones
function! VimzipThemes(...) abort
  let files = globpath(g:vimzip_home . '/.config/vimzip/themes' . ',' . $VIMZIP . '/themes', '*.vim', 0, 1)
  if !a:0
    return files
  endif
  let names = uniq(sort(map(files, 'fnamemodify(v:val, ":t:r")')))
  return a:0 == 3 ? filter(names, 'stridx(v:val, a:1) == 0') : names
endfunction
" :Theme lists themes, :Theme nord tries one (:Settings keeps it)
function! s:Theme(name) abort
  if empty(a:name)
    call s:Say('Now ' . get(g:, 'vimzip_theme', 'gray') . '. :Theme <name>: ' . join(VimzipThemes(1), '  '))
  elseif index(VimzipThemes(1), a:name) < 0
    call s:Say('No theme: ' . a:name, 'ErrorMsg')
  else
    let g:vimzip_theme = a:name
    call s:Highlights()
    redrawstatus!
  endif
endfunction
command! -bar -nargs=? -complete=customlist,VimzipThemes Theme call s:Theme(<q-args>)
" code in VSCode's Dark+ colors (colors/vimzip.vim); :colorscheme habamax (or any other) in
" ~/.config/vimzip/vimrc for vim's own look
silent! colorscheme vimzip

" what vim's syntax files leave alike, told apart as VSCode does: function names (before a
" parenthesis), members (after . or ->), types (CamelCase in languages with classes, t_x / x_t in
" C), CONSTANTS, and the other names as variables. Keywords stay keywords: vim's :syntax keyword
" always wins over a match.
let s:code_syntax = {'c': 'c', 'cpp': 'cpp', 'java': 'class', 'cs': 'pascal', 'kotlin': 'class',
      \ 'scala': 'class', 'swift': 'class', 'dart': 'class', 'php': 'class', 'python': 'class',
      \ 'rust': 'class', 'javascript': 'class', 'typescript': 'ts', 'javascriptreact': 'class',
      \ 'typescriptreact': 'ts', 'go': 'pascal', 'lua': '', 'zig': ''}
" words that are keywords there although the syntax file matches them some other way
let s:code_skip = {
      \ 'lua': 'and\|break\|do\|else\|elseif\|end\|false\|for\|function\|goto\|if\|in\|local\|nil\|not\|or\|repeat\|return\|then\|true\|until\|while',
      \ 'cs': 'class\|struct\|interface\|enum\|record\|namespace\|delegate\|event',
      \ 'zig': '[iuf]\d\+\|usize\|isize\|bool\|void\|type\|anyerror\|anytype\|noreturn\|comptime_int\|comptime_float',
      \ 'go': 'package\|import\|const\|var\|type\|func\|struct\|interface\|map\|chan\|go\|defer\|select\|range\|return\|if\|else\|for\|switch\|case\|default\|break\|continue\|goto\|fallthrough'}
" (first: in place of vim's own reading of the syntax file, which was then read twice)
function! s:CodeSyntax(first) abort
  let kind = get(s:code_syntax, &syntax, -1)
  if a:first
    let s:code_done = 0
    if kind ==# 'ts'
      return 0
    endif
  elseif s:code_done
    let s:code_done = 0
    return 0
  endif
  " (another colorscheme in the vimrc: vim's own look, as that scheme colors it)
  if kind is -1 || exists('b:vimzip_view') || get(g:, 'colors_name', '') !=# 'vimzip'
    return 0
  endif
  let s:code_done = a:first
  if kind ==# 'ts'
    " TypeScript's syntax names most things itself (see colors/vimzip.vim); its plain names and
    " properties are transparent, so the colors go inside them
    syntax match vimzipVariable /\<\h\w*\>/ display contained containedin=typescriptIdentifierName
    syntax match vimzipMember /\<\h\w*\>/ display contained containedin=typescriptProp
    syntax match vimzipFunction /\<\h\w*\ze\s*(/ display contained containedin=typescriptIdentifierName,typescriptProp,typescriptMember
    syntax match vimzipConstant /\<\u[A-Z0-9_]\+\>/ display contained containedin=typescriptIdentifierName,typescriptVariableDeclaration
    " (and its names for the methods and properties of the DOM, console, arrays...)
    for g in getcompletion('typescript', 'highlight')
      if g =~# '\a\(Method\|Prop\)$'
        let to = g =~# 'Method$' ? 'vimzipFunction' : 'vimzipMember'
        execute 'highlight! link' g to
      endif
    endfor
  else
    " defined before the syntax file's own items: where one of those starts at the same place (a
    " keyword written as a match, R"(raw)", f"{x}", a label, a macro!), it still wins
    syntax clear
    let skip = has_key(s:code_skip, &syntax) ? '\%(\<\%(' . s:code_skip[&syntax] . '\)\>\)\@!' : ''
    " (PHP: code only between <?php and ?>, not the page around it)
    let in = &syntax ==# 'php' ? ' contained containedin=phpRegion,phpRegionSc,phpRegionAsp' : ''
    execute 'syntax match vimzipVariable /' . skip . '\<\h\w*\>/ display' . in
    if kind ==# 'pascal'
      " (Go, C#: functions are CamelCase too; a call stays a function)
      execute 'syntax match vimzipType /\<\u\w*\l\w*\>/ display' . in
    endif
    execute 'syntax match vimzipMember /\%(\.\|->\)\s*\zs\h\w*\>/ display' . in
    execute 'syntax match vimzipFunction /' . skip . '\<\h\w*\ze\s*(/ display' . in
    if kind ==# 'class' || kind ==# 'cpp'
      execute 'syntax match vimzipType /\<\u\w*\l\w*\>/ display' . in
    endif
    if kind ==# 'c' || kind ==# 'cpp'
      syntax match vimzipType /\<\%([ts]_\h\w*\|\h\w*_t\)\>/ display
    endif
    if kind ==# 'cpp'
      syntax match vimzipType /\<\h\w*\ze::/ display
    endif
    execute 'syntax match vimzipConstant /\<\u[A-Z0-9_]\+\>/ display' . in
    unlet! b:current_syntax
    execute 'runtime! syntax/' . &syntax . '.vim syntax/' . &syntax . '/*.vim'
  endif
  return 1
endfunction
let s:code_done = 0
let s:p = getscriptinfo({'name': '/syntax/synload\.vim$'})
if len(s:p) == 1 && exists('*<SNR>' . s:p[0].sid . '_SynSet')
  autocmd! Syntax *
  execute 'autocmd Syntax * if !s:CodeSyntax(1) | call <SNR>' . s:p[0].sid . '_SynSet() | endif'
endif
" from which line a syntax is read: where it says too little, a jump into a comment or a string of many lines
" showed that as code (400 of vim's say nothing at all)
function! s:SyntaxSync() abort
  let sync = execute('syntax sync')
  if sync =~# 'no syncing\|syncing starts \d\{1,2} lines' || sync =~# 'sync items' && sync !~# 'minimal'
    if sync =~# 'grouphere NONE'
      syntax sync clear
    endif
    syntax sync minlines=300
  elseif &syntax =~# '^\%(java\|type\)script' && sync =~# 'the first line' && line('$') > 6000
    " (read from the first line: the end of 30000 lines of JavaScript took 2 s, and longer ones lost their colors)
    syntax sync clear
    syntax sync minlines=1000
  elseif &syntax ==# 'php' && sync =~# 'the first line' && line('$') > 6000
    syntax sync clear
    syntax sync match vimzipPhpSync grouphere phpRegion /^\s*\%(\%(abstract\|final\|public\|static\|private\|protected\)\s\+\)*\%(function\|class\)\s/
    syntax sync minlines=3000
  endif
endfunction
augroup vimzip_code
  autocmd!
  autocmd Syntax * call s:CodeSyntax(0)
  " (the languages vim has no colors for: autoload/vimzip/langs.colors)
  autocmd Syntax * if !exists('b:current_syntax') && expand('<amatch>') !~# '^\%(\|ON\|OFF\|text\|help\|qf\)$' | call vimzip#colors#Set(expand('<amatch>')) | endif
  autocmd Syntax * if exists('b:current_syntax') | call s:SyntaxSync() | endif
augroup END

" what is yanked also goes to the system's clipboard: by the terminal (OSC 52, over SSH too), and by
" the system's own command where there is one
" (always sent: vim's osc52 plugin did so only in a terminal that says it can, which many that can do
" not, and nothing was copied there; one that can't ignores it)
function! s:ClipCopy(reg, type, lines) abort
  let text = join(a:lines, "\n") . (a:type ==# 'V' ? "\n" : '')
  if text ==# ''
    return
  endif
  if $TERM !=# 'linux' && len(text) < 8000000
    call echoraw("\e]52;c;" . base64_encode(str2blob(split(text, "\n", 1))) . "\e\\")
  endif
  let cmds = []
  if $TMUX !=# '' && executable('tmux')
    " (tmux takes no OSC 52 from a program in it, as it is set up at first, but this)
    call add(cmds, ['tmux', 'load-buffer', '-w', '-'])
  endif
  if executable('clip.exe')
    call add(cmds, ['clip.exe'])
  elseif has('mac') && executable('pbcopy')
    call add(cmds, ['pbcopy'])
  elseif $WAYLAND_DISPLAY !=# '' && executable('wl-copy')
    call add(cmds, ['wl-copy'])
  elseif $DISPLAY !=# '' && executable('xclip')
    call add(cmds, ['xclip', '-selection', 'clipboard'])
  elseif $DISPLAY !=# '' && executable('xsel')
    call add(cmds, ['xsel', '-ib'])
  endif
  for cmd in cmds
    " (clip.exe reads UTF-16: Korean in UTF-8 came out broken)
    let blob = cmd[0] ==# 'clip.exe' ? 0zFFFE + str2blob(split(text, "\n", 1), {'encoding': 'utf-16le'})
          \ : str2blob(split(text, "\n", 1))
    try
      let job = job_start(cmd, {'stoponexit': '', 'in_mode': 'raw', 'out_io': 'null', 'err_io': 'null'})
      call ch_sendraw(job, blob)
      call ch_close_in(job)
    catch
    endtry
  endfor
endfunction
" copied by a menu or a click, not by y: to the system's clipboard, and to p (which takes it from "+ or
" "* with 'clipboard' unnamedplus or unnamed: it put what was copied before)
function! s:Copy(text) abort
  for reg in ['+'] + (&clipboard =~# '\<unnamed\>' ? ['*'] : []) + ['"']
    call setreg(reg, a:text)
  endfor
endfunction
let v:clipproviders['vimzip'] = {'available': {-> !has('gui_running')},
      \ 'copy': {'+': function('s:ClipCopy'), '*': function('s:ClipCopy')}}
set clipmethod=vimzip
augroup vimzip_clip
  autocmd!
  autocmd TextYankPost * if v:event.operator ==# 'y' && v:event.regname ==# ''
        \ && v:clipmethod ==# 'vimzip' | call setreg('+', getreg('"'), getregtype('"')) | endif
  " (what the terminal can do, asked once: pictures in sixel, see s:Pixels)
  autocmd VimEnter * if !has('gui_running') | call echoraw("\e[c") | endif
augroup END

let mapleader = ' '

" ─── code: linting, go to definition, tags ───────────────────────────────────────────────────────
" ALE runs the language servers (see "language servers" below) and plain checkers
let g:ale_linters = {}
let g:ale_lint_on_text_changed = 'never'
let g:ale_lint_on_insert_leave = 0
let g:ale_completion_enabled = 0
" a file of more than 1 MB (generated code, an amalgamation) is not checked: twenty thousand warnings
" took ALE 11 s to show, vim frozen, and again with each save
let g:ale_maximum_file_size = 1048576
" C and C++ in the version the compiler itself takes, where the build names none. (ALE's own are
" -std=c11 and c++14: strdup, usleep, popen and M_PI were unknown in any C file, and all of C++17 in any
" C++ file, also in a CMake project that asks for 17, as CMake leaves out what the compiler does anyway.
" clang++ before 16 takes 14, where the g++ of the same system takes 17)
let g:ale_c_cc_options = '-Wall'
let g:ale_cpp_cc_options = (executable('clang++') ? '-std=gnu++17 ' : '') . '-Wall'
let g:ale_cuda_nvcc_options = ''
" a long shell script without shellcheck's slowest part: nvm.sh, 8000 lines, was checked for more than
" 50 s at each save, a processor busy all that time and nothing shown (3 s without it)
augroup vimzip_shellcheck
  autocmd!
  autocmd FileType sh,bash if line('$') > 2000 | let b:ale_sh_shellcheck_options = get(g:, 'ale_sh_shellcheck_options', '')
        \ . ' --extended-analysis=false' | endif
augroup END
" (said once, for a language with a checker set up: not for a log or a text file)
autocmd BufWinEnter * if &buftype ==# '' && !exists('b:vimzip_too_large') && line2byte(line('$') + 1) > g:ale_maximum_file_size
      \ | let b:vimzip_too_large = 1 | if !empty(get(g:ale_linters, &filetype, []))
      \ | call timer_start(0, {-> s:Say(expand('%:t') . ': over 1 MB, not checked for problems')}) | endif | endif
" Space ce / K: details in a popup at the cursor instead of a split
let g:ale_detail_to_floating_preview = 1
let g:ale_hover_to_floating_preview = 1
let g:ale_floating_window_border = ['│', '─', '╭', '╮', '╯', '╰', '│', '─']
" gd / gr / K waiting for the server (seconds, the first time) when typing or a : command begins:
" their answer is not wanted any more. It jumped to the definition in the middle of the typing, the
" rest of which went into the code there
function! s:LspForget() abort
  for what in ['definition', 'references', 'hover']
    if exists('*ale#' . what . '#ClearLSPData')
      call call('ale#' . what . '#ClearLSPData', [])
    endif
  endfor
endfunction
" (only one typed: ALE says the problem of a line by running :echom, and K, gd or gr pressed at once
" after going to a line with a problem did nothing)
autocmd InsertEnter,CmdlineEnter * if expand('<stack>') =~# '^\%(Insert\|Cmdline\)Enter ' | call s:LspForget() | endif

" system headers: read-only, no linting
" and none for git's views of a file (fugitive://..., the history window "repo --follow -- x.c"):
" named like C files, they started a language server and were gone before it answered, an error
" (E680) when a git key was pressed right after vim started
let g:ale_pattern_options = {'^/usr/': {'ale_enabled': 0}, '^\a\+://': {'ale_enabled': 0},
      \ ' -- ': {'ale_enabled': 0}}
autocmd BufReadPost /usr/* setlocal readonly nomodifiable

" CMake projects: their include paths and defines come from CMake. A project that does not keep a
" compile_commands.json of its own (cmake -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=ON) gets one in
" the cache, made in the background the first time one of its C/C++ files opens, and again after a
" CMakeLists.txt is saved; the checks (ALE's cc) and clangd then find its headers, as VSCode's
" CMake Tools does. Other projects without one get their folders with headers as include paths.
" g:vimzip_cmake = 0 turns both off.
let s:cmake = {}
" the build folder vimzip makes for a project: named by the folder and a hash of its path, without
" the % the other cache files use for /, which ALE reads in a command (%s the file, %e, %t): clangd
" was given a path with the file's name in it and found no headers, in any project under a folder
" starting with s, e or t (src/, tools/...)
let s:cmake_names = {}
function! s:CMakeDir(root) abort
  " (the hash is kept in a file: vim's first sha256() tests itself, 5 ms, as a C file opened)
  if !has_key(s:cmake_names, a:root)
    let file = s:cache . '/cmake/names'
    for l in filereadable(file) ? readfile(file) : []
      let s:cmake_names[l[13 :]] = l[: 11]
    endfor
    if get(s:cmake_names, a:root, '') !~# '^\x\{12}$'
      let s:cmake_names[a:root] = sha256(a:root)[: 11]
      silent! call mkdir(s:cache . '/cmake', 'p')
      silent! call writefile([s:cmake_names[a:root] . ' ' . a:root], file, 'a')
    endif
  endif
  return s:cache . '/cmake/' . substitute(fnamemodify(a:root, ':t'), '[^A-Za-z0-9._-]', '_', 'g') . '-' . s:cmake_names[a:root]
endfunction
let s:cmake_later = []  " (files opened while vim starts: looked at once it has, see s:Started)
function! s:CMakeRoot(file) abort
  " the topmost folder with a CMakeLists.txt, up to the git work tree's root
  let dir = fnamemodify(a:file, ':p:h')
  let git = finddir('.git', vimzip#file#Up(dir))
  let git = git !=# '' ? git : findfile('.git', vimzip#file#Up(dir))
  let stop = git !=# '' ? fnamemodify(git, ':p:h:h') : '/'
  let found = ''
  while 1
    if filereadable(dir . '/CMakeLists.txt')
      let found = dir
    endif
    if dir ==# stop || dir ==# fnamemodify(dir, ':h')
      return found
    endif
    let dir = fnamemodify(dir, ':h')
  endwhile
endfunction
function! s:CMake(buf) abort
  let file = fnamemodify(bufname(a:buf), ':p')
  if !get(g:, 'vimzip_cmake', 1) || getbufvar(a:buf, '&buftype') !=# '' || file =~# '^/usr/'
    return
  endif
  " (a project with a compile_commands.json of its own needs neither; one vimzip made is not its own)
  if empty(getbufvar(a:buf, 'ale_c_build_dir_names')) && exists('g:loaded_ale')
        \ && !empty(ale#c#FindCompileCommands(a:buf)[1])
    return
  endif
  let root = executable('cmake') ? s:CMakeRoot(file) : ''
  if root ==# ''
    " no CMake: a project without a compile_commands.json gets its folders with headers as include
    " paths (clangd found none at all, ALE's checks only an include/ at the root)
    let git = finddir('.git', vimzip#file#Up(fnamemodify(file, ':h')))
    let git = git !=# '' ? git : findfile('.git', vimzip#file#Up(fnamemodify(file, ':h')))
    let root = git !=# '' ? fnamemodify(git, ':p:h:h') : stridx(file, getcwd() . '/') == 0 ? getcwd() : ''
    if root ==# '' || root ==# expand('~')
      return
    endif
    let dir = s:CMakeDir(root)
    if filereadable(dir . '/compile_commands.json')
      call s:CMakeUse(a:buf, dir)
    endif
    if !has_key(s:cmake, root)  " (made again once a session: new folders)
      let s:cmake[root] = {'job': s:GuessJob(root, dir)}
    endif
    return
  endif
  let dir = s:CMakeDir(root)
  if filereadable(dir . '/compile_commands.json')
    call s:CMakeUse(a:buf, dir)
  endif
  if s:CMakeStale(root, dir)
    call s:CMakeConfigure(root, dir)
  endif
endfunction
" whether the project changed since CMake last read it (looked at once a session: git pull, another
" editor; what is saved here is s:CMakeSaved's), any of the files it is made of: a folder's own
" CMakeLists.txt that came with git pull went unnoticed
function! s:CMakeSettings(dir) abort
  return filereadable(a:dir . '/vimzip-settings.cmake') ? readfile(a:dir . '/vimzip-settings.cmake') : []
endfunction
function! s:CMakeStale(root, dir) abort
  if has_key(s:cmake, a:root) && has_key(s:cmake[a:root], 'cmake')
    return 0
  endif
  let read = filereadable(a:dir . '/vimzip-read') ? str2nr(get(readfile(a:dir . '/vimzip-read'), 0, '')) : 0
  if !read || !filereadable(a:dir . '/compile_commands.json')
    return 1
  endif
  for f in vimzip#cmake#inputs(a:dir) + [a:root . '/CMakeLists.txt']
    if getftime(f) > read
      return 1
    endif
  endfor
  " (the project's own build folder configured another way since)
  if vimzip#cmake#settings(a:root) !=# s:CMakeSettings(a:dir)
    return 1
  endif
  let s:cmake[a:root] = {'cmake': 1}
  return 0
endfunction
function! s:CMakeUse(buf, dir) abort
  " (the project's own compile_commands.json, if it has one, still comes first)
  if exists('g:loaded_ale') && empty(getbufvar(a:buf, 'ale_c_build_dir_names'))
        \ && !empty(ale#c#FindCompileCommands(a:buf)[1])
    return
  endif
  call setbufvar(a:buf, 'ale_c_build_dir_names', [a:dir])
endfunction
" CMake 4 stopped configuring projects that ask for a CMake older than 3.5
" (cmake_minimum_required(VERSION 2.8), common in older projects and their bundled libraries):
" "Compatibility with CMake < 3.5 has been removed from CMake". VSCode's CMake Tools gave the same
" error. vimzip's CMake runs and builds set CMAKE_POLICY_VERSION_MINIMUM=3.5, which CMake 4 reads
" to configure them anyway, with 3.5's behaviour (earlier CMake ignores it). One set in the shell
" is kept.
function! s:CMakeEnv() abort
  return $CMAKE_POLICY_VERSION_MINIMUM ==# '' ? {'CMAKE_POLICY_VERSION_MINIMUM': '3.5'} : {}
endfunction
function! s:CMakeConfigure(root, dir) abort
  if has_key(get(s:cmake, a:root, {}), 'cmake') && job_status(get(s:cmake[a:root], 'job', test_null_job())) ==# 'run'
    let s:cmake[a:root].again = 1  " (saved once more while it ran: what it read is old, see s:CMakeDone)
    return
  endif
  call mkdir(a:dir, 'p')
  call vimzip#cmake#ask(a:dir)
  " (one that never came to its end starts over: what it had found and not found was kept)
  " (nor does one whose settings changed: another compiler)
  let settings = vimzip#cmake#settings(a:root)
  if !filereadable(a:dir . '/vimzip-made') || settings !=# s:CMakeSettings(a:dir)
    call delete(a:dir . '/CMakeCache.txt')
    call delete(a:dir . '/CMakeFiles', 'rf')
  endif
  let gen = filereadable(a:dir . '/CMakeCache.txt') ? '' : vimzip#cmake#generator()
  let log = a:dir . '/vimzip-cmake.log'
  call writefile(settings, a:dir . '/vimzip-settings.cmake')
  let cmd = (s:lite ? ['nice', '-n', '10'] : []) + ['cmake', '-C', a:dir . '/vimzip-settings.cmake', '-S', a:root, '-B', a:dir] + (gen ==# '' ? [] : ['-G', gen])
        \ + ['-DCMAKE_EXPORT_COMPILE_COMMANDS=ON', '-Wno-dev']
  let s:cmake[a:root] = {'cmake': 1, 'at': localtime(), 'job': job_start(cmd, {'in_io': 'null', 'out_io': 'file', 'out_name': log,
        \ 'err_io': 'out', 'env': s:CMakeEnv(), 'exit_cb': {_, status -> s:CMakeDone(a:root, a:dir, status)}})}
endfunction
" whether the file is this project's: one in a project inside it (a git repository of its own) took the
" outer one's flags when that was done last, unless the outer one builds it too
function! s:CMakeOwns(root, dir, file) abort
  let own = executable('cmake') ? s:CMakeRoot(a:file) : ''
  let json = a:dir . '/compile_commands.json'
  return own ==# '' || own ==# a:root
        \ || filereadable(json) && match(readfile(json), '\V"' . escape(a:file, '\') . '"') >= 0
endfunction
function! s:CMakeDone(root, dir, status) abort
  if has_key(get(s:cmake, a:root, {}), 'again')
    unlet s:cmake[a:root].again
    call timer_start(0, {-> s:CMakeConfigure(a:root, a:dir)})
    return
  endif
  let ran = has_key(get(s:cmake, a:root, {}), 'cmake')
  if ran
    " (when it began to read, noted at the end: vim quit before that stops it, and the next one starts it)
    call writefile([s:cmake[a:root].at], a:dir . '/vimzip-read')
  endif
  if a:status != 0 || !filereadable(a:dir . '/compile_commands.json')
    " (what it made before stays: a mistake in a CMakeLists.txt lost every file its flags until it
    " was mended)
    let kept = filereadable(a:dir . '/vimzip-made') && filereadable(a:dir . '/compile_commands.json')
    " (a package it needs is missing, ...): the project's folders with headers instead, as VSCode
    " does without one (${workspaceFolder}/**); :CMake tries again
    if !kept
      call delete(a:dir . '/vimzip-made')
    endif
    let guessed = !kept && s:GuessIncludes(a:root, a:dir)
    " (in full in :messages; on the screen cut to its width: this comes while typing, and a longer
    " line stopped it at "Press ENTER")
    let log = a:dir . '/vimzip-cmake.log'
    let why = get(filter(vimzip#cmake#errors(filereadable(log) ? readfile(log) : [], a:root), 'v:val =~# ":\\d\\+: error:"'), 0, '')
    let why = stridx(why, a:root . '/') == 0 ? why[len(a:root) + 1 :] : why
    let msg = 'CMake could not configure ' . fnamemodify(a:root, ':~') . (guessed ? ' (include paths guessed)' : '')
          \ . ': see ' . fnamemodify(a:dir, ':~') . '/vimzip-cmake.log, :CMake to retry'
    " (not :silent, which keeps it out of :messages; vim cuts it to the line itself, shortmess' T)
    " (and the short one after a redraw: two in a row left the line empty)
    echomsg msg
    redraw
    call s:Say(why ==# '' ? msg : 'CMake: ' . why, 'WarningMsg')
    if !guessed
      return
    endif
  elseif ran
    call writefile([], a:dir . '/vimzip-made')
  endif
  call s:HeaderEntries(a:root, a:dir . '/compile_commands.json')
  let again = []
  for b in getbufinfo({'bufloaded': 1})
    if getbufvar(b.bufnr, '&filetype') =~# '^\(c\|cpp\|objc\|objcpp\|cuda\)$' && stridx(b.name, a:root . '/') == 0
          \ && s:CMakeOwns(a:root, a:dir, b.name)
      call s:CMakeUse(b.bufnr, a:dir)
      call add(again, b.bufnr)
    endif
  endfor
  " a clangd started before this has the old flags: it starts again with the new ones
  silent! ALEStopLSP clangd
  " (ALE stops none that has not answered yet, as here right after the first file opened: a second one
  " ran next to it, with the memory of one)
  if exists('*ale#lsp#GetConnections')
    for id in filter(keys(ale#lsp#GetConnections()), 'v:val =~# "clangd[^/]*:/"')
      call ale#lsp#Stop(id)
    endfor
  endif
  for b in again
    silent! call ale#Queue(0, 'lint_file', b)
  endfor
endfunction
" a compile_commands.json with the folders that hold headers (and their parents, for "lib/x.h")
" as include paths, one entry per source folder (clangd and ALE use it for the folder's other files)
function! s:GuessJob(root, dir) abort
  let out = tempname()
  return job_start(['rg', '--no-config', '--files', '--sort', 'path', '-t', 'c', '-t', 'cpp', '-t', 'h', a:root], {'in_io': 'null', 'err_io': 'null',
        \ 'out_io': 'file', 'out_name': out, 'exit_cb': {_ -> s:Guessed(a:root, a:dir, out)}})
endfunction
function! s:Guessed(root, dir, out) abort
  let files = filereadable(a:out) ? readfile(a:out) : []
  call delete(a:out)
  " (the same files as when it was last made, in another session: kept. Each start made it again,
  " started clangd anew and had gcc check the file a second time, for the same paths)
  let list = a:dir . '/vimzip-files'
  if filereadable(a:dir . '/compile_commands.json') && filereadable(list) && readfile(list) ==# files
    return
  endif
  if s:GuessIncludes(a:root, a:dir, files)
    call s:CMakeDone(a:root, a:dir, 0)
    call writefile(files, list)
  endif
endfunction
function! s:GuessIncludes(root, dir, ...) abort
  let db = vimzip#cproj#Guess(a:root, a:0 ? a:1 : systemlist('rg --no-config --files -t c -t cpp -t h ' . shellescape(a:root)))
  if empty(db)
    return 0
  endif
  call mkdir(a:dir, 'p')
  call writefile([json_encode(db)], a:dir . '/compile_commands.json')
  return 1
endfunction
" a header opened in a folder without sources (include/uv.h) has no entry to take its flags from:
" each such folder gets the flags of the nearest source (ALE's checks; clangd guesses by itself)
function! s:HeaderEntries(root, json) abort
  if getfsize(a:json) <= 0 || getfsize(a:json) > 8000000
    return
  endif
  try
    let db = json_decode(join(readfile(a:json), ''))
  catch
    return
  endtry
  if vimzip#cproj#Headers(a:root, db)
    call writefile([json_encode(db)], a:json)
  endif
endfunction
" (again for a project vimzip configured, not one with a compile_commands.json of its own)
function! s:CMakeSaved(file) abort
  if mode() =~# '^[iR]'  " (saved in a pause while typing, half written: see s:TypingDone)
    let b:vimzip_cmake_due = a:file
    return
  endif
  let root = s:CMakeRoot(a:file)
  if root ==# '' || !get(g:, 'vimzip_cmake', 1) || !executable('cmake')
    return
  endif
  let dir = s:CMakeDir(root)
  if a:file =~# '\.in$' && index(vimzip#cmake#inputs(dir), a:file) < 0
    return
  endif
  " (or one whose files use what vimzip guessed, before it had a CMakeLists.txt)
  if filereadable(dir . '/CMakeCache.txt') || !empty(filter(getbufinfo({'bufloaded': 1}),
        \ 'stridx(v:val.name, root . "/") == 0 && !empty(getbufvar(v:val.bufnr, "ale_c_build_dir_names"))
        \ && getbufvar(v:val.bufnr, "&filetype") =~# "^\\(c\\|cpp\\|objc\\|objcpp\\|cuda\\)$"'))
    call s:CMakeConfigure(root, dir)
  endif
endfunction
function! s:CMakeHere() abort
  let root = s:CMakeRoot(expand('%:p'))
  if root ==# ''
    call s:Say('No CMakeLists.txt above this file')
    return
  elseif !executable('cmake')
    call s:Say('CMake is not installed (your system''s package manager, or pipx install cmake)', 'WarningMsg')
    return
  endif
  call s:CMakeConfigure(root, s:CMakeDir(root))
  call s:Say('CMake: configuring ' . fnamemodify(root, ':~') . ' for its include paths...')
endfunction
command! -bar CMake call s:CMakeHere()
" a .h with no C++ in its first lines is C to vim; in a project of mostly C++ sources it is C++
" (fmt's format.h: checked as C, "'type_traits' file not found")
let s:cpp_project = {}
function! s:CppHeader() abort
  let file = expand('<afile>:p')
  " (not system headers: those stay as vim tells)
  if expand('<afile>:e') !=# 'h' || &buftype !=# '' || file =~# '^/usr/'
    return
  endif
  let git = finddir('.git', vimzip#file#Up(fnamemodify(file, ':h')))
  let root = git !=# '' ? fnamemodify(git, ':p:h:h') : fnamemodify(file, ':h')
  if !has_key(s:cpp_project, root)
    let n = {}
    for ext in ['c', 'cpp']
      let n[ext] = len(systemlist('rg --no-config --files -t ' . ext . ' -g "!*.h" ' . shellescape(root) . ' | head -n 5000'))
    endfor
    let s:cpp_project[root] = n.cpp > n.c
  endif
  if s:cpp_project[root]
    setlocal filetype=cpp
  endif
endfunction
augroup vimzip_cmake
  autocmd!
  autocmd FileType c call s:CppHeader()
  autocmd FileType c,cpp,objc,objcpp,cuda if get(s:, 'bar_on', 0) | call s:CMake(str2nr(expand('<abuf>')))
        \ | else | call add(s:cmake_later, str2nr(expand('<abuf>'))) | endif
  autocmd BufWritePost CMakeLists.txt,*.cmake,*.in call s:CMakeSaved(expand('<afile>:p'))
augroup END

" tags for the system headers the current C/C++ file includes (via cc -M)
function! s:SysTags() abort
  let cxx = &filetype ==# 'cpp'
  let cc = get(filter(cxx ? ['c++', 'g++', 'clang++'] : ['cc', 'gcc', 'clang'], 'executable(v:val)'), 0, '')
  if cc ==# '' | return 0 | endif
  let src = expand('%:p')
  let dirs = uniq(sort([expand('%:p:h'), expand('%:p:h:h') . '/include', getcwd(), getcwd() . '/include']))
  " the build's own flags (compile_commands.json from CMake etc.) via ALE, then guessed dirs
  let flags = exists('g:loaded_ale') ? ale#c#GetCFlags(bufnr(''), []) : ''
  let out = system(cc . ' -M -MG -w ' . flags . ' ' . join(map(dirs, '"-I" . shellescape(v:val)')) . ' ' . shellescape(src))
  let hdrs = filter(split(out), 'v:val =~# "^/" && v:val !=# src')
  if empty(hdrs) | return 0 | endif
  let f = s:cache . '/systags/' . s:CacheName(src, '.tags')
  call system('ctags --languages=C,C++ --langmap=C:+.h --kinds-C=+px --kinds-C++=+px -L - -f '
        \ . shellescape(f), join(hdrs, "\n"))
  if v:shell_error | return 0 | endif
  let tags = empty(&l:tags) ? &g:tags : &l:tags
  if index(split(tags, ','), f) < 0
    let &l:tags = tags . ',' . escape(f, ',')
  endif
  return 1
endfunction

" the file an #include names: next to this one, in the project's include folders, then where the
" compiler looks (its list asked once)
function! s:IncludeFile(name) abort
  " (the folders the build gives this file, CMake's included: headers deeper in the project)
  " (cut as the shell does: a folder with a space in its name was two)
  let args = exists('g:loaded_ale') ? map(ale#c#ShellSplit(ale#c#GetCFlags(bufnr(''), [])), 'vimzip#cmake#bare(v:val)') : []
  let flags = []
  for i in range(len(args))
    let d = matchstr(args[i], '^-\%(I\|isystem\|iquote\|idirafter\)\zs.*')
    let d = d ==# '' && args[i] =~# '^-\%(I\|isystem\|iquote\|idirafter\)$' ? get(args, i + 1, '') : d
    if d !=# ''
      call add(flags, d)
    endif
  endfor
  let dirs = [expand('%:p:h')] + flags + [expand('%:p:h:h') . '/include', getcwd(), getcwd() . '/include']
  let lang = &filetype ==# 'cpp' ? 'c++' : 'c'
  if !has_key(get(s:, 'sys_include', {}), lang)
    let s:sys_include = get(s:, 'sys_include', {})
    let cc = get(filter(lang ==# 'c++' ? ['c++', 'g++', 'clang++'] : ['cc', 'gcc', 'clang'], 'executable(v:val)'), 0, '')
    let s:sys_include[lang] = cc ==# '' ? [] : map(filter(systemlist(cc . ' -E -Wp,-v -x ' . lang . ' /dev/null'),
          \ 'v:val =~# "^ /"'), 'trim(v:val)')
  endif
  for d in dirs + s:sys_include[lang]
    if filereadable(d . '/' . a:name)
      return simplify(d . '/' . a:name)
    endif
  endfor
  return ''
endfunction

" go to definition: the language server, else project tags, else (C/C++) included system headers;
" on an #include line, that file
" of tags with one name, those in the language of this file (their places in the list)
let s:kin = [['c', 'h', 'cc', 'cpp', 'cxx', 'hh', 'hpp', 'hxx', 'inl', 'ipp', 'm', 'mm', 'cu', 'ino', 'tpp', 'txx', 'cppm', 'ixx', 'c++', 'h++', 'cuh', 'C', 'H'],
      \ ['js', 'jsx', 'mjs', 'cjs', 'ts', 'tsx', 'mts', 'cts', 'vue', 'svelte', 'astro', 'es6'], ['py', 'pyi', 'pyx', 'pyw', 'pxd'],
      \ ['java', 'kt', 'kts', 'scala', 'groovy', 'gradle'], ['sh', 'bash', 'zsh', ''], ['ml', 'mli'], ['ex', 'exs'],
      \ ['erl', 'hrl'], ['clj', 'cljs', 'cljc'], ['fs', 'fsi', 'fsx']]
function! s:OwnTags(tags) abort
  let ext = expand('%:e')
  let kin = get(filter(copy(s:kin), 'index(v:val, ext) >= 0'), 0, [ext])
  let own = filter(range(len(a:tags)), {_, i -> index(kin, fnamemodify(a:tags[i].filename, ':e')) >= 0})
  " (a class, not its constructors beside it: gd on Foo asked which of the two)
  let types = filter(copy(own), {_, i -> !s:Constructor(a:tags[i], a:tags)})
  let own = empty(types) ? own : types
  " (one function's clauses are one place to go to)
  return ext !~# '^\%(exs\=\|erl\|hrl\)$' ? own : filter(copy(own), {n, i -> n == 0 || s:Whose(a:tags[own[n - 1]]) != s:Whose(a:tags[i])})
endfunction
function! s:Constructor(tag, all) abort
  let in = get(a:tag, 'class', get(a:tag, 'struct', get(a:tag, 'enum', get(a:tag, 'record', ''))))
  return a:tag.kind =~# '^[fmp]$' && (in !=# '' ? matchstr(in, '[^.:]*$') ==# a:tag.name
        \ : &filetype ==# 'ps1' && !empty(filter(copy(a:all), {_, t -> t.kind ==# 'c' && t.filename ==# a:tag.filename})))
endfunction
function! s:Whose(tag) abort
  return [a:tag.filename, a:tag.kind, get(a:tag, 'module', '')]
endfunction
" the definitions the tags have of a name (Ruby's a.val = 1 calls val=)
function! s:TagsOf(w) abort
  let tags = taglist('^\V' . escape(a:w, '\') . '\$', expand('%:p'))
  return empty(tags) && &filetype ==# 'ruby' ? taglist('^\V' . escape(a:w, '\') . '=\$', expand('%:p')) : tags
endfunction
function! s:GoDef() abort
  let c = &filetype =~# '^\(c\|cpp\)$'
  if s:LspHere('definition')
    let s:uses_of = s:Word()
    let s:def_at = [bufnr(''), line('.'), col('.')]
    ALEGoToDefinition
    return
  endif
  let inc = c ? matchstr(getline('.'), '^\s*#\s*include\s*[<"]\zs[^>"]\+') : ''
  if inc !=# ''
    let f = s:IncludeFile(inc)
    if f !=# ''
      execute 'edit' fnameescape(f)
      return
    endif
  endif
  call s:GoTag()
endfunction
" (the server knows of none: an import it could not find, a file it has not read. ALE's line for that was
" gone at once, under the server's next answer; the project's tags may have it)
function! VimzipNoDefinition() abort
  if exists('s:def_at') && remove(s:, 'def_at') == [bufnr(''), line('.'), col('.')] && mode() ==# 'n'
    call s:GoTag()
  else
    call s:Say('No definition found', 'WarningMsg')
  endif
endfunction
function! s:GoTag() abort
  let c = &filetype =~# '^\(c\|cpp\)$'
  let w = s:Word()
  if w ==# '' | return | endif
  " (on punctuation: no name; :tjump took a quote for a comment, E73, and | for the next command)
  if w !~# '\k'
    call s:Say('No definition found: ' . w, 'WarningMsg')
    return
  endif
  " (the word as it is, not a pattern: in Lisp *x* and a.b are words, and *x* was not found)
  let tags = s:TagsOf(w)
  let w = empty(tags) ? w : tags[0].name
  if empty(tags) && !(c && s:SysTags())
    " (no tags for this file, outside git or with no name: vim's own gd, in the file)
    let at = getpos('.')[1 : 2]
    if empty(tagfiles()) || bufname('') ==# '' || bufname('') =~# '^\a\+://'
      silent! keepjumps normal! gd
      nohlsearch
      if getpos('.')[1 : 2] != at
        let to = getpos('.')
        call cursor(at)
        normal! m'
        call cursor(to[1], to[2])
        normal! zv
        return
      endif
    endif
    call s:Say('No definition found: ' . w, 'WarningMsg')
    return
  endif
  try
    " (quietly with one place to go: "E435: Couldn't find tag, just guessing!" and Press ENTER, for a
    " definition edited since the tags were made, although it was found)
    " (nor asking which, when the others are of other languages)
    let own = s:OwnTags(tags)
    execute len(own) == 1 && len(tags) > 1 ? 'silent ' . (own[0] + 1) . 'tag' : len(tags) == 1 ? 'silent tjump' : 'tjump' w
    " (on the name: vim goes to the line's start, and gr or K next was about its "int")
    call search('\V\C\%(\<\|\k\@<!\)' . escape(w, '\') . '\%(\>\|\k\@!\)', 'c', line('.'))
  catch /E426\|E433/
    call s:Say('No definition found: ' . w, 'WarningMsg')
  catch /E16:\|E434/
    " (the file is open, but the line the tags have for it is gone: edited since they were made)
    if !search('\V\C\%(\<define\s\+\)\zs' . escape(w, '\') . '\>', 'cw') && !search('\V\C\<' . escape(w, '\') . '\>', 'cw')
      redraw  " (one line: with the file's own message it was Press ENTER)
      call s:Say(w . ' is not in ' . expand('%:t') . ' anymore', 'WarningMsg')
    endif
  endtry
  silent! normal! zv
endfunction

" ─── language servers ────────────────────────────────────────────────────────────────────────────
" Per language: id (for :Lsp and g:vimzip_lsp), name, filetypes, and the servers to try in order as
" [ALE linter, program, how to install]. One is on when installed (not under 1 GB free: s:Light);
" :Lsp lists them and turns one on or off, kept in ~/.config/vimzip/lsp.json.
" (those vimzip-lsp installed come last, after one's own: autoload/vimzip/servers.vim)
let $PATH .= stridx($PATH . ':', ':' . g:vimzip_home . '/.local/share/vimzip/bin:') < 0 ? ':' . g:vimzip_home . '/.local/share/vimzip/bin' : ''
let s:servers = [
  \ ['c', 'C/C++', ['c', 'cpp'], [['clangd', 'clangd', 'install clangd (apt, brew, ...)']]],
  \ ['rust', 'Rust', ['rust'], [['analyzer', 'rust-analyzer', 'rustup component add rust-analyzer']]],
  \ ['python', 'Python', ['python'], [['pyright', 'pyright-langserver', 'npm install -g pyright'],
  \                                  ['pylsp', 'pylsp', 'pipx install python-lsp-server']]],
  \ ['go', 'Go', ['go'], [['gopls', 'gopls', 'go install golang.org/x/tools/gopls@latest']]],
  \ ['dart', 'Dart/Flutter', ['dart'], [['analysis_server', 'dart', 'install the Dart or Flutter SDK']]],
  \ ['typescript', 'TypeScript/JS', ['typescript', 'javascript', 'typescriptreact', 'javascriptreact'],
  \   [['tsserver', 'tsserver', 'npm install -g typescript'], ['tsc', 'tsc', 'npm install -g typescript']]],
  \ ['lua', 'Lua', ['lua'], [['lua_language_server', 'lua-language-server', 'install lua-language-server']]],
  \ ['bash', 'Bash', ['sh'], [['language_server', 'bash-language-server', 'npm install -g bash-language-server']]],
  \ ['zig', 'Zig', ['zig'], [['zls', 'zls', 'install zls']]],
  \ ['cmake', 'CMake', ['cmake'], [['cmake_language_server', 'cmake-language-server', "pipx install cmake-language-server; pipx inject cmake-language-server 'pygls<2'"]]]]
" (ALE has no CMake server of its own: commands' help on K, completion, in CMakeLists.txt; it reads
" the targets from the build vimzip made for the project, see "CMake projects")
function! s:CMakeLspRoot(buffer) abort
  let root = s:CMakeRoot(fnamemodify(bufname(a:buffer), ':p'))
  return root !=# '' ? root : fnamemodify(bufname(a:buffer), ':p:h')
endfunction
" (the project's own build, if it keeps one with a compile_commands.json)
function! s:CMakeBuildDir(buffer) abort
  let own = exists('g:loaded_ale') ? ale#c#FindCompileCommands(a:buffer)[1] : ''
  return own !=# '' ? fnamemodify(own, ':h') : s:CMakeDir(s:CMakeLspRoot(a:buffer))
endfunction
" (made known to ALE when a CMake file first opens: at start, loading ALE's linter code took 1.4 ms)
function! s:CMakeLsp() abort
  silent! call ale#linter#Define('cmake', {'name': 'cmake_language_server', 'lsp': 'stdio',
        \ 'executable': 'cmake-language-server', 'command': '%e',
        \ 'project_root': function('s:CMakeLspRoot'),
        \ 'initialization_options': {b -> {'buildDirectory': s:CMakeBuildDir(b)}}})
endfunction
" TypeScript 7, which npm install -g typescript now brings, has no tsserver: its tsc is a language server
" itself (and ALE has no linter for it), so nothing knew TypeScript or JavaScript any more. The project's
" own typescript comes first, as in VSCode with "use workspace version"
function! s:TsServer() abort
  let up = vimzip#file#Up(index(['typescript', 'javascript', 'typescriptreact', 'javascriptreact'], &filetype) >= 0 ? expand('%:p:h') : getcwd())
  " (the project's needs Node.js: without one on this machine, vimzip's own tsc reads the project)
  for own in !executable('node') ? [] : finddir('.yarn/sdks/typescript', up, -1)[: 0] + finddir('node_modules/typescript', up, -1)[: 0]
    if filereadable(own . '/lib/tsserver.js')
      return 'tsserver'
    elseif filereadable(own . '/bin/tsc')
      return 'tsc'
    endif
  endfor
  return s:Installed('tsserver') ? 'tsserver' : s:Ts7(exepath('tsc')) ? 'tsc' : ''
endfunction
function! s:Ts7(tsc) abort
  if a:tsc ==# ''
    return 0
  endif
  let real = resolve(a:tsc)
  if a:tsc ==# g:vimzip_home . '/.local/share/vimzip/bin/tsc'
    return 1
  endif
  " (a script of pnpm's, volta's: asked)
  return real =~# '/typescript/bin/tsc$' ? !filereadable(real[: -8] . 'lib/tsserver.js')
        \ : str2nr(matchstr(system(shellescape(a:tsc) . ' --version'), '\d\+')) >= 7
endfunction
function! s:TscRoot(buffer) abort
  let up = vimzip#file#Up(fnamemodify(bufname(a:buffer), ':p:h'))
  let git = finddir('.git', up)
  let git = git ==# '' ? findfile('.git', up) : git
  let root = git ==# '' ? '' : fnamemodify(git, ':p:s?/$??:h')
  if root ==# '' || resolve(root) ==# resolve($HOME)
    let conf = findfile('tsconfig.json', up)
    let conf = conf ==# '' ? findfile('package.json', up) : conf
    let root = conf ==# '' ? '' : fnamemodify(conf, ':p:h')
  endif
  return root
endfunction
function! s:TscLsp() abort
  for ft in ['typescript', 'javascript']
    silent! call ale#linter#Define(ft, {'name': 'tsc', 'lsp': 'stdio',
          \ 'executable': {b -> executable('node') ? ale#path#FindExecutable(b, 'typescript_tsc', ['node_modules/.bin/tsc']) : g:ale_typescript_tsc_executable},
          \ 'command': '%e --lsp --stdio',
          \ 'initialization_options': {'vimzip_ts': 1, 'userPreferences': {'useAliasesForRenames': v:false, 'providePrefixAndSuffixTextForRename': v:false}},
          \ 'language': {b -> getbufvar(b, '&filetype')},
          \ 'project_root': function('s:TscRoot')})
  endfor
endfunction
let g:ale_typescript_tsc_executable = get(g:, 'ale_typescript_tsc_executable', 'tsc')
let g:ale_typescript_tsc_use_global = get(g:, 'ale_typescript_tsc_use_global', 0)
augroup vimzip_cmake_lsp
  autocmd!
  autocmd FileType typescript,javascript,typescriptreact,javascriptreact ++once call s:TscLsp()
  autocmd FileType cmake ++once call s:CMakeLsp()
augroup END
" plain checkers in place of a server that is off, or next to one (s:also); ALE skips missing ones
let s:checkers = {'c': ['cc'], 'cpp': ['cc'], 'sh': ['shellcheck'], 'python': ['ruff', 'flake8'],
  \ 'go': ['gofmt', 'govet'], 'rust': ['cargo', 'rustc'], 'lua': ['luacheck'], 'typescript': ['eslint'], 'javascript': ['eslint']}
" (a file ESLint is set not to look at is no problem in it: a warning on the first line of each)
let g:ale_javascript_eslint_suppress_eslintignore = get(g:, 'ale_javascript_eslint_suppress_eslintignore', 1)
let s:also = {'python': ['ruff'], 'typescript': ['eslint'], 'javascript': ['eslint']}
let s:lsp_file = g:vimzip_home . '/.config/vimzip/lsp.json'
let s:lsp_on = {}  " filetype: the ALE linter of its server, while on
function! s:LspSaved() abort
  try
    let d = json_decode(join(readfile(s:lsp_file), ''))
    return type(d) == v:t_dict ? d : {}
  catch
    return {}
  endtry
endfunction
" on PATH, and not one of rustup's stand-ins for a component it has not installed (rust-analyzer)
function! s:Installed(prog) abort
  let p = exepath(a:prog)
  let rustup = fnamemodify(p, ':h') . '/rustup'
  if p !=# '' && (resolve(p) =~# '/rustup$' || (executable(rustup) && getfsize(p) == getfsize(rustup)))
    let home = $RUSTUP_HOME !=# '' ? $RUSTUP_HOME : expand('~/.rustup')
    return !empty(glob(home . '/toolchains/*/bin/' . a:prog, 1, 1))
  endif
  return p !=# ''
endfunction
" [on/off/missing, program (or how to install), ALE linter]; :Lsp choices win over g:vimzip_lsp
function! s:LspState(lang) abort
  " (let g:vimzip_lsp = 0: none of them)
  let set = get(g:, 'vimzip_lsp', {})
  let want = get(extend(type(set) == v:t_dict ? copy(set) : {a:lang[0]: set}, s:LspSaved()), a:lang[0], -1)
  let servers = copy(a:lang[3])
  if type(want) == v:t_string  " a server by name: let g:vimzip_lsp = {'python': 'pylsp'}
    call filter(servers, 'v:val[0] ==# want')
    let want = 1
  endif
  let ts = a:lang[0] ==# 'typescript' ? s:TsServer() : ''
  let found = filter(copy(servers), a:lang[0] ==# 'typescript' ? 'v:val[0] ==# ts' : 's:Installed(v:val[1])')
  if empty(found)
    return ['missing', get(servers, 0, a:lang[3][0])[2], '']
  endif
  let on = want is -1 ? !(s:lite && s:res.mem < 1024) : !!want
  return [on ? 'on' : 'off', found[0][1], found[0][0]]
endfunction
" (not turned off ahead, nor on a machine too small for one)
function! s:LspWanted(id) abort
  let set = get(g:, 'vimzip_lsp', {})
  return !(get(type(set) == v:t_dict ? extend(copy(set), s:LspSaved()) : {a:id: set}, a:id, 1) is 0) && !(s:lite && s:res.mem < 1024)
endfunction
let s:lsp_done = {}
function! s:LspSetup() abort
  let s:lsp_on = {}
  for lang in s:servers
    let [state, _, linter] = s:LspState(lang)
    for ft in lang[2]
      let s:lsp_done[ft] = 1
      let g:ale_linters[ft] = state ==# 'on' ? [linter] + get(s:also, ft, []) : get(s:checkers, ft, [])
      if state ==# 'on'
        let s:lsp_on[ft] = linter
      endif
    endfor
  endfor
endfunction
" (one language at a time, the first time a file of it opens: all of them at start, each looked
" up on PATH, took 2 ms)
function! s:LspFor(ft) abort
  if has_key(s:lsp_done, a:ft)
    return
  endif
  let s:lsp_done[a:ft] = 1
  for lang in filter(copy(s:servers), 'index(v:val[2], a:ft) >= 0')
    let [state, _, linter] = s:LspState(lang)
    for ft in lang[2]
      let s:lsp_done[ft] = 1
      let g:ale_linters[ft] = state ==# 'on' ? [linter] + get(s:also, ft, []) : get(s:checkers, ft, [])
      if state ==# 'on'
        let s:lsp_on[ft] = linter
      else
        silent! call remove(s:lsp_on, ft)
      endif
    endfor
    if state ==# 'missing' && s:LspWanted(lang[0])
      call vimzip#servers#Offer(lang[0], lang[1], lang[2])
    endif
  endfor
endfunction
" (a:1: for this too, of ALE's names: CMake's server knows no definitions, uses or renaming, pylsp no
" symbols, and gd, gr and Space cr waited for an answer that did not come)
function! s:LspHere(...) abort
  call s:LspFor(&filetype)
  if !has_key(s:lsp_on, &filetype) || bufname('') ==# '' || bufname('') =~# '^\a\+://'
    return 0
  endif
  " (a file its server is not started for, as one with no name yet or a commit's: gd, gr and K did
  " nothing at all)
  for linter in exists('g:loaded_ale') ? ale#linter#Get(&filetype) : []
    if linter.name ==# s:lsp_on[&filetype]
      let root = ale#lsp_linter#FindProjectRoot(bufnr(''), linter)
      " (one that does not run, see autoload/ale/lsp.vim)
      let exe = ale#linter#GetExecutable(bufnr(''), linter)
      if type(exe) == v:t_string && ale#lsp#Broken(exe . ':' . root)
        return 0
      endif
      let names = ale#lsp_linter#GetLSPLinterMap()
      for conn in a:0 ? values(ale#lsp#GetConnections()) : []
        if conn.initialized && conn.root ==# root && get(get(names, conn.id, {}), 'name', '') ==# linter.name
              \ && !ale#lsp#HasCapability(conn.id, a:1)
          return 0
        endif
      endfor
      return linter.lsp ==# 'tsserver' || root !=# ''
    endif
  endfor
  return 1
endfunction
" (for autoload/vimzip/complete.vim)
function! VimzipLspOn() abort
  return s:lsp_on
endfunction
" the server's completion on Ctrl+x Ctrl+o
function! s:LspOmni(buf) abort
  if has_key(s:lsp_on, getbufvar(a:buf, '&filetype'))
    call setbufvar(a:buf, '&omnifunc', 'ale#completion#OmniFunc')
  elseif getbufvar(a:buf, '&omnifunc') ==# 'ale#completion#OmniFunc'
    call setbufvar(a:buf, '&omnifunc', '')
  endif
endfunction
" Python's server looked for modules in the file's own folder, where no pyproject.toml or the like says
" where the project begins: "from lib import x" in scripts/run.py was a problem ("could not be resolved"),
" gd and renaming did not reach the rest. The git repository's top, or vim's folder, is it (as VSCode's
" open folder is; not the home folder: it would read all of it)
function! VimzipPythonRoot(buffer) abort
  let root = ale#python#FindProjectRootIni(a:buffer)
  let dir = fnamemodify(bufname(a:buffer), ':p:h')
  if root ==# ''
    let git = finddir('.git', vimzip#file#Up(dir))
    let git = git ==# '' ? findfile('.git', vimzip#file#Up(dir)) : git
    let root = git !=# '' ? fnamemodify(git, ':p:s?/$??:h') : ''
    if (root ==# '' || resolve(root) ==# resolve($HOME)) && stridx(dir . '/', getcwd() . '/') == 0
      let root = getcwd()
    endif
  endif
  return root ==# '' || root ==# '/' || resolve(root) ==# resolve($HOME) ? ale#python#FindProjectRoot(a:buffer) : resolve(root)
endfunction
" (ALE took the folder above a Dart project's: all the projects next to it were read, and gd failed until
" they were; and "." for a file outside one)
function! s:DartRoot(buffer) abort
  let up = vimzip#file#Up(fnamemodify(bufname(a:buffer), ':p:h'))
  let specs = map(findfile('pubspec.yaml', up, -1), 'fnamemodify(v:val, ":p")')
  " (a member of a pub workspace: the workspace)
  let i = !empty(specs) && match(readfile(specs[0]), '^resolution:\s*workspace') >= 0
        \ ? indexof(specs, {_, f -> match(readfile(f), '^workspace:') >= 0}) : 0
  return empty(specs) ? '' : fnamemodify(specs[max([0, i])], ':h')
endfunction
let g:ale_root = extend({'analysis_server': function('s:DartRoot'), 'pyright': function('VimzipPythonRoot'), 'pylsp': function('VimzipPythonRoot')},
      \ type(get(g:, 'ale_root', {})) == v:t_dict ? get(g:, 'ale_root', {}) : {})
let g:ale_rust_ignore_secondary_spans = 1  " (what an error refers to was an error of its own)
augroup vimzip_lsp
  autocmd!
  autocmd FileType rust ++once runtime autoload/ale_linters/rust/cargo.vim
  autocmd FileType * call s:LspFor(&filetype) | call s:LspOmni(bufnr(''))
  " (ALE tells a buffer its server started when it is entered again, not quietly: a server that
  " started while the tree or a list was in front printed "No matching autocommands")
  autocmd User ALELSPStarted :
augroup END
" for :Settings: each language with its state, and the servers installed for it ([ALE linter, program])
function! VimzipLspList() abort
  let list = []
  for lang in s:servers
    let [state, server, linter] = s:LspState(lang)
    " (TypeScript's is chosen by the version installed)
    let servers = lang[0] ==# 'typescript' ? [] : map(filter(copy(lang[3]), 's:Installed(v:val[1])'), 'v:val[0 : 1]')
    call add(list, {'id': lang[0], 'name': lang[1], 'state': state, 'server': server, 'linter': linter, 'servers': servers})
  endfor
  return list
endfunction
" what is kept in lsp.json beside the choices: the languages not to ask about again
function! VimzipLspNever(...) abort
  let saved = s:LspSaved()
  let never = type(get(saved, 'never', [])) == v:t_list ? get(saved, 'never', []) : []
  if a:0
    let saved.never = uniq(sort(never + [a:1]))
    call mkdir(fnamemodify(s:lsp_file, ':h'), 'p')
    call writefile([json_encode(saved)], s:lsp_file)
  endif
  return never
endfunction
" one was installed or removed: what ran of it ends (its files are replaced or gone), and a new one is on,
" also where it was off: turned off before, or for lack of memory
function! VimzipLspNew(id, installed) abort
  let lang = filter(copy(s:servers), 'v:val[0] ==# a:id')[0]
  for server in lang[3]
    execute 'silent! ALEStopLSP!' server[0]
  endfor
  " (the one before gone first: its end took the new one along)
  call timer_start(300, {-> s:LspNew(lang, a:id, a:installed)})
endfunction
function! s:LspNew(lang, id, installed) abort
  let kept = get(s:LspSaved(), a:id, v:null)
  call VimzipLspKeep(a:id, kept is 0 && a:installed ? v:null : kept)
  if a:installed && s:LspState(a:lang)[0] ==# 'off'
    call VimzipLspKeep(a:id, 1)
  endif
endfunction
function! VimzipLspHas(id) abort
  return s:LspState(filter(copy(s:servers), 'v:val[0] ==# a:id')[0])[0] !=# 'missing'
endfunction
function! VimzipLspKept(id) abort
  return has_key(s:LspSaved(), a:id)
endfunction
" a choice kept (0, 1, a server's name, or v:null: none) and its open files checked again
function! VimzipLspKeep(id, value) abort
  let lang = filter(copy(s:servers), 'v:val[0] ==# a:id')[0]
  let before = s:LspState(lang)
  let saved = s:LspSaved()
  if a:value is v:null
    silent! call remove(saved, a:id)
  else
    let saved[a:id] = a:value
  endif
  call mkdir(fnamemodify(s:lsp_file, ':h'), 'p')
  call writefile([json_encode(saved)], s:lsp_file)
  call s:LspSetup()
  call ale#lsp#Again()
  let after = s:LspState(lang)
  if before[2] !=# '' && (after[0] !=# 'on' || after[2] !=# before[2])
    execute 'silent! ALEStopLSP!' before[2]
  endif
  for b in getbufinfo({'bufloaded': 1})
    if index(lang[2], getbufvar(b.bufnr, '&filetype')) >= 0
      call s:LspOmni(b.bufnr)
      silent! call ale#Queue(0, 'lint_file', b.bufnr)
    endif
  endfor
endfunction
" :Lsp {language} [on|off]: switch a server (no argument: the list); its open files are checked again
function! s:LspSet(id, ...) abort
  let lang = get(filter(copy(s:servers), 'v:val[0] ==# a:id'), 0, [])
  if empty(lang)
    call s:Say('Unknown language: ' . a:id . ' (' . join(map(copy(s:servers), 'v:val[0]'), ', ') . ')', 'WarningMsg')
    return
  endif
  if a:0 && a:1 =~? '^\(install\|remove\)$'
    call vimzip#servers#{a:1 =~? '^i' ? 'Install' : 'Remove'}(lang[0], lang[1])
    return
  endif
  if a:0 && a:1 !~? '^\(on\|off\|1\|0\)$'
    call s:Say('Lsp ' . a:id . ' on, off, install or remove (not ' . a:1 . ')', 'WarningMsg')
    return
  endif
  let [state, server, linter] = s:LspState(lang)
  " (one not installed yet can still be turned off ahead)
  if state ==# 'missing' && !(a:0 && a:1 =~? '^\(off\|0\)$')
    if vimzip#servers#Can(lang[0])
      call vimzip#servers#Install(lang[0], lang[1])
    else
      echohl WarningMsg | echo lang[1] . ': no language server installed. To get one: ' . server | echohl None
    endif
    return
  endif
  let on = a:0 ? a:1 =~? '^\(on\|1\)$' : state !=# 'on'
  call VimzipLspKeep(a:id, on ? 1 : 0)
  echo lang[1] . ': ' . (state ==# 'missing' ? 'stays off when a language server is installed' : server . (on ? ' on' : ' off'))
endfunction
" (q closes these too, as the other panels: vim's own menus know only Esc and x)
function! s:PopupMenuKey(id, key) abort
  return popup_filter_menu(a:id, a:key ==# 'q' ? "\<Esc>" : a:key)
endfunction
function! s:LspMenu(...) abort
  let lines = []
  for lang in s:servers
    let [state, server, _] = s:LspState(lang)
    call add(lines, printf('%s %-14s %s', state ==# 'on' ? '●' : state ==# 'off' ? '○' : ' ', lang[1],
          \ state ==# 'on' ? server : state ==# 'off' ? server . ' (off)' : vimzip#servers#Busy(lang[0]) ? 'being installed...'
          \ : vimzip#servers#Can(lang[0]) ? 'not installed: Enter installs it' : 'not installed: ' . server))
  endfor
  let id = popup_menu(lines, {'title': ' Language servers  Enter: on/off, install  Esc: close ', 'filter': function('s:PopupMenuKey'), 'callback': function('s:LspPicked'),
        \ 'border': [], 'borderchars': ['─', '│', '─', '│', '╭', '╮', '╯', '╰'], 'padding': [0, 1, 0, 1]})
  call win_execute(id, 'call cursor(' . get(a:, 1, 1) . ', 1)')
endfunction
function! s:LspPicked(id, result) abort
  if a:result > 0
    call s:LspSet(s:servers[a:result - 1][0])
    call s:LspMenu(a:result)
  endif
endfunction
function! VimzipLspComplete(lead, line, pos) abort
  let words = len(split(a:line[: a:pos - 1], ' ', 1)) <= 2 ? map(copy(s:servers), 'v:val[0]') : ['on', 'off', 'install', 'remove']
  return filter(words, 'stridx(v:val, a:lead) == 0')
endfunction
command! -nargs=* -complete=customlist,VimzipLspComplete Lsp
      \ if <q-args> ==# '' | call s:LspMenu() | else | call s:LspSet(<f-args>) | endif

" gutentags: keep tag files out of projects
let g:gutentags_cache_dir = s:cache . '/tags'
" index only source files (huge projects also skip test dirs): LLVM 474 MB -> 140 MB of tags
let g:gutentags_file_list_command = 'vimzip-files'
let g:gutentags_ctags_executable = 'vimzip-tags'
" (nor the names ctags makes up for the nameless, which completion then offered: anonymousObjecta4e9f68e0105)
let g:gutentags_ctags_extra_args = ['--extras=-{anonymous}']
" (its shell script takes a \ in the project's folder as an escape: no symbols are kept there)
function! VimzipTagsFor(path) abort
  try
    return stridx(gutentags#get_project_root(fnamemodify(a:path, ':h')), '\') < 0
  catch /^gutentags/
    return 0
  endtry
endfunction
let g:gutentags_init_user_func = 'VimzipTagsFor'
" (Ruby's own settings take the option back when a file is read again, after a git checkout or :e:
" gd and Space ft had no symbols from then on)
function! s:TagsBack() abort
  let file = get(get(b:, 'gutentags_files', {}), 'ctags', '')
  if file !=# '' && stridx(&l:tags, g:gutentags_cache_dir) < 0
    call gutentags#ctags#init(b:gutentags_root)
  endif
endfunction
" (its own looks in the folder's name for wildcards: E220 as a file opened in a template's folder,
" {{cookiecutter.name}} or x{a,b}, and no tags in one like x[1] or it's)
let g:gutentags_project_root_finder = 'VimzipTagsRoot'
function! VimzipTagsRoot(path) abort
  let dir = a:path
  while dir =~# '[][{}*?''"$`,;]'
    for m in g:gutentags_project_root
      if isdirectory(dir . '/' . m) || filereadable(dir . '/' . m)
        return dir
      endif
    endfor
    let dir = fnamemodify(dir, ':h')
  endwhile
  return gutentags#default_get_project_root(dir)
endfunction

" gitgutter: its first git calls block while vim starts, so turn it on after the first screen
let g:gitgutter_enabled = 0
" its :GitGutterEnable diffs every listed buffer, also a restored session's unloaded ones: they
" read as empty, so each diff is the whole file (30 big files froze vim for 4 s). Diff the visible
" ones; the rest are diffed when shown.
function! s:GitGutterOn() abort
  if !get(g:, 'vimzip_git_marks', 1)
    return
  endif
  for b in getbufinfo({'buflisted': 1})
    call gitgutter#utility#setbufvar(b.bufnr, 'enabled', !has_key(b.variables, 'vimzip_view'))
  endfor
  let g:gitgutter_enabled = 1
  call gitgutter#all(1)
endfunction
" its keys are set with the other git keys (Space g, ]c [c)
let g:gitgutter_map_keys = 0
" (a file named [id].tsx is that file, not a pattern)
let g:gitgutter_git_args = '--literal-pathspecs'
" Space gp: the hunk in a popup at the cursor
let g:gitgutter_preview_win_floating = 1
" (in a frame as the other popups: without one it read as part of the code beside it)
let g:gitgutter_floating_window_options = {'filter': 'VimzipPopupKey', 'filtermode': 'n', 'line': 'cursor+1', 'col': 'cursor', 'moved': 'any', 'maxheight': 12, 'title': ' Change ',
      \ 'border': [], 'borderchars': ['─', '│', '─', '│', '╭', '╮', '╯', '╰'], 'padding': [0, 1, 0, 1]}

" ─── git ─────────────────────────────────────────────────────────────────────────────────────────
" GitLens-like: blame of the current line shown faintly after its end (Space gb toggles)
let g:vimzip_blame = get(g:, 'vimzip_blame', 1)
silent! call prop_type_add('vimzip_blame', {'highlight': 'VimzipBlame'})
function! s:Ago(t) abort
  let d = localtime() - a:t
  for [n, unit] in [[31536000, 'year'], [2592000, 'month'], [604800, 'week'], [86400, 'day'], [3600, 'hour'], [60, 'minute']]
    if d >= n
      let k = d / n
      return k . ' ' . unit . (k > 1 ? 's' : '') . ' ago'
    endif
  endfor
  return 'just now'
endfunction
function! s:BlameClear() abort
  if exists('s:blame_at') && bufexists(s:blame_at[0])
    " (lines added or deleted above it moved it: then looked for in the whole file, 4 ms in 200000
    " lines; at the line where it was it stayed, and the next line's blame was a second one)
    let [buf, lnum, tick] = s:blame_at
    if getbufvar(buf, 'changedtick') == tick
      silent! call prop_remove({'type': 'vimzip_blame', 'bufnr': buf, 'all': 1}, lnum)
    else
      silent! call prop_remove({'type': 'vimzip_blame', 'bufnr': buf, 'all': 1})
    endif
  endif
  unlet! s:blame_at
endfunction
" a line deleted with its blame comes back with it on undo, which nothing knew of: away after a change
function! s:BlameChanged() abort
  if get(b:, 'vimzip_blamed', 0)
    silent! call prop_remove({'type': 'vimzip_blame', 'bufnr': bufnr(''), 'all': 1})
    if get(s:, 'blame_at', [0])[0] == bufnr('')
      unlet s:blame_at
    endif
  endif
endfunction
function! s:Blame() abort
  call s:BlameClear()
  if !g:vimzip_blame || &buftype !=# '' || &modified || exists('b:vimzip_view') || !filereadable(expand('%:p'))
        \ || empty(FugitiveGitDir())
    return
  endif
  if exists('s:blame_job') && job_status(s:blame_job) ==# 'run'
    call job_stop(s:blame_job)
  endif
  let [buf, lnum, out] = [bufnr(''), line('.'), []]
  let s:blame_gen = get(s:, 'blame_gen', 0) + 1
  let gen = s:blame_gen
  let s:blame_job = job_start(['git', '-C', expand('%:p:h'), 'blame', '--porcelain', '-L', lnum . ',' . lnum, '--', expand('%:t')],
        \ {'err_io': 'null', 'out_cb': {_, l -> add(out, l)}, 'close_cb': {_ -> s:BlameShow(buf, lnum, out, gen)}})
endfunction
function! s:BlameShow(buf, lnum, out, gen) abort
  " (only the latest request: a stopped one still reports, and the line got its text twice)
  if empty(a:out) || a:gen != s:blame_gen || bufnr('') != a:buf || line('.') != a:lnum || mode() !=# 'n'
        \ || &modified || exists('s:blame_at')
    return
  endif
  let info = {}
  for l in a:out[1:]
    let m = matchlist(l, '^\(author\|author-time\|summary\) \(.*\)$')
    if !empty(m)
      let info[m[1]] = m[2]
    endif
  endfor
  let text = a:out[0] =~# '^0\{40}' ? 'You • Uncommitted changes'
        \ : get(info, 'author', '?') . ', ' . s:Ago(str2nr(get(info, 'author-time', '0'))) . ' • ' . get(info, 'summary', '')
  call s:BlameText(a:buf, a:lnum, text)
endfunction
function! s:BlameText(buf, lnum, text) abort
  call prop_add(a:lnum, 0, {'type': 'vimzip_blame', 'bufnr': a:buf, 'text': a:text, 'text_align': 'after', 'text_padding_left': 4, 'text_wrap': 'truncate'})
  let s:blame_at = [a:buf, a:lnum, getbufvar(a:buf, 'changedtick')]
  let s:blame_text = a:text
  call setbufvar(a:buf, 'vimzip_blamed', 1)
endfunction
" after the line's problem, also when that came later (they changed places from one check to the next)
function! VimzipBlameLast(buf) abort
  if get(get(s:, 'blame_at', []), 0, -1) == a:buf && s:blame_at[2] == getbufvar(a:buf, 'changedtick')
    let lnum = s:blame_at[1]
    if prop_remove({'type': 'vimzip_blame', 'bufnr': a:buf, 'all': 1}, lnum)
      call s:BlameText(a:buf, lnum, s:blame_text)
    endif
  endif
endfunction
" the keys of a popup with something to read (K, Space ce, gc, gp): Esc or q closes it, and Ctrl+d,
" Ctrl+u and the like scroll a long one. (Esc closed only one of them, and q began to record a macro:
" the next Space gh did gh, Select mode, and what was typed then replaced the code.)
function! VimzipPopupKey(id, key) abort
  if index(["\<Esc>", 'q', "\<C-c>"], a:key) >= 0 && (a:key !=# 'q' || reg_recording() ==# '')
    call popup_close(a:id)
    return 1
  endif
  let pos = popup_getpos(a:id)
  let steps = {"\<C-d>": pos.core_height / 2, "\<C-u>": -pos.core_height / 2, "\<C-f>": pos.core_height, "\<C-b>": -pos.core_height}
  if has_key(steps, a:key) && (pos.firstline > 1 || pos.lastline < line('$', a:id))
    let last = max([1, line('$', a:id) - pos.core_height + 1])
    call popup_setoptions(a:id, {'firstline': max([1, min([last, pos.firstline + steps[a:key]])])})
    return 1
  endif
  return 0
endfunction
let s:popup_keys = {'filter': function('VimzipPopupKey'), 'filtermode': 'n'}
let g:ale_floating_preview_popup_opts = s:popup_keys
" commit of the current line in a popup (Space gc)
function! s:CommitPopup() abort
  " paths as they are, not quoted with octal escapes (Korean and other non-ASCII names)
  let git = 'git -c core.quotepath=false -C ' . shellescape(expand('%:p:h'))
  let out = systemlist(git . ' blame --porcelain -L ' . line('.') . ',' . line('.') . ' -- ' . shellescape(expand('%:t')))
  if v:shell_error || empty(out)
    " (a file added to git but never committed has no line in HEAD to blame)
    let out = ['0']
  endif
  let sha = matchstr(out[0], '^\x\+')
  let show = git . ' show --no-color --format=' . shellescape('%h  %an, %ar%n%n%B') . ' '
  if sha =~# '^0\+$'
    let lines = ['Uncommitted changes']
  else
    " --stat diffs every file: 12 s for a 190000-file import, so a big commit lists its first files
    let files = systemlist(git . ' show --no-color --format= --name-only ' . sha)
    let lines = len(files) <= 100 ? systemlist(show . '--stat ' . sha)
          \ : systemlist(show . '-s ' . sha) + map(files[:19], '" " . v:val') + [printf(' ... %d files changed', len(files))]
  endif
  " (one at a time: pressed again, a second one was put over the first)
  silent! call popup_close(get(s:, 'commit_popup', -1))
  let s:commit_popup = popup_atcursor(lines, extend({'border': [], 'borderchars': ['─', '│', '─', '│', '╭', '╮', '╯', '╰'],
        \ 'padding': [0, 1, 0, 1], 'moved': 'any', 'maxheight': 20}, s:popup_keys))
endfunction
" ─── timeline ────────────────────────────────────────────────────────────────────────────────────
" Timeline under the file tree, like VSCode (Space gt): commits that touched the current file.
" Enter opens that commit's change as a side-by-side diff; q in the diff goes back.
let s:tl = {'buf': -1, 'file': '', 'items': [], 'at': 0}
function! s:AgoShort(t) abort
  let d = localtime() - a:t
  for [n, unit] in [[31536000, 'y'], [2592000, 'mo'], [604800, 'w'], [86400, 'd'], [3600, 'h'], [60, 'm']]
    if d >= n | return (d / n) . unit | endif
  endfor
  return 'now'
endfunction
function! s:TreeGone() abort
  if exists('g:NERDTree') && !g:NERDTree.IsOpen() && bufwinnr(s:tl.buf) > 0
    " (the timeline the one window left, Ctrl+w o in it: a file shown first; closing it was E444)
    if winnr('$') == 1
      call s:QuitIfOnlyPanels()
    endif
    call s:ToggleTimeline()
    let s:timeline_hidden = 1
  endif
endfunction
function! s:TreeBack(...) abort
  if get(s:, 'timeline_hidden', 0) && exists('g:NERDTree') && g:NERDTree.IsOpen() && bufwinnr(s:tl.buf) < 0
    " (not while NERDTree is still making the tree: from a Press ENTER there, the timeline put the
    " cursor back in the file before NERDTree drew the tree, E121 b:NERDTree; a moment later)
    let tree = filter(range(1, winnr('$')), 'bufname(winbufnr(v:val)) =~# "^NERD_tree_"')
    if !empty(tree) && !has_key(getbufvar(winbufnr(tree[0]), ''), 'NERDTree') && get(a:, 1, 0) < 20
      call timer_start(50, {-> s:TreeBack(get(a:, 1, 0) + 1)})
      return
    endif
    let s:timeline_hidden = 0
    let here = win_getid()
    call s:ToggleTimeline()
    call win_gotoid(here)
  endif
endfunction
function! s:ToggleTimeline() abort
  if bufwinnr(s:tl.buf) > 0
    if get(s:tl, 'viewing', 0)
      call s:TimelineCloseDiff()
    endif
    execute bufwinnr(s:tl.buf) . 'close'
    let s:timeline_hidden = 0
    return
  endif
  call s:EditWin()
  let from = win_getid()
  if g:NERDTree.IsOpen()
    call win_gotoid(win_getid(g:NERDTree.GetWinNum()))
  else
    NERDTree
  endif
  if !s:Split('belowright split')
    call win_gotoid(from)
    return
  endif
  execute 'resize' s:PanelSize('timeline')
  setlocal winfixheight
  let s:set[win_getid()] = winheight(0)
  if bufexists(s:tl.buf)
    execute 'buffer' s:tl.buf
  else
    enew
    setlocal buftype=nofile bufhidden=hide noswapfile nobuflisted nonumber norelativenumber
    setlocal nowrap nospell signcolumn=no cursorline winfixwidth
    silent file [Timeline]
    setfiletype vimziptimeline
    let s:tl.buf = bufnr('')
    nnoremap <buffer> <silent> <CR> :<C-u>call <SID>TimelineOpen()<CR>
    nnoremap <buffer> <silent> o :<C-u>call <SID>TimelineOpen()<CR>
    nnoremap <buffer> <silent> <2-LeftMouse> :<C-u>call <SID>TimelineOpen()<CR>
  endif
  call win_gotoid(from)
  let s:tl.at = 0
  call s:TimelineUpdate()
endfunction
function! s:TimelineUpdate() abort
  if bufwinnr(s:tl.buf) < 0 || &buftype !=# '' || expand('%') =~# '^\a\+://'
    return
  endif
  let f = expand('%:p')
  let s:tl.want = f
  if f ==# s:tl.file && localtime() - s:tl.at < 2
    return
  endif
  let s:tl.at = localtime()
  if !filereadable(f)
    return
  endif
  if empty(FugitiveGitDir())
    call s:TimelineRender(f, [])
    return
  endif
  let [dir, name, out] = [shellescape(fnamemodify(f, ':h')), shellescape(fnamemodify(f, ':t')), []]
  " (no optional locks: a status refreshing the index right after a save made a git commit typed in
  " the terminal at that moment fail with index.lock)
  " (literal: to git [id].tsx is a pattern, which d.tsx beside it matched too)
  let cmd = 'cd ' . dir . ' && export GIT_LITERAL_PATHSPECS=1 && GIT_OPTIONAL_LOCKS=0 git status --porcelain -- ' . name . '; echo @@; git -c core.quotepath=false log --follow -n 300 --name-only'
        \ . ' --format=%x01%h%x09%at%x09%an%x09%s -- ' . name
  call job_start(['sh', '-c', cmd], {'err_io': 'null', 'out_cb': {_, l -> add(out, l)},
        \ 'close_cb': {_ -> s:TimelineRender(f, out)}})
endfunction
function! s:TimelineRender(file, out) abort
  " (an older file's history arriving last, after Tab moved on to another, is not shown)
  if !bufexists(s:tl.buf) || a:file !=# get(s:tl, 'want', a:file)
    return
  endif
  let sep = index(a:out, '@@')
  let [items, lines] = [[], [fnamemodify(a:file, ':t')]]
  if sep > 0 && a:out[0] !~# '^??'
    call add(items, {'sha': ''})
    call add(lines, '*    Uncommitted changes')
  endif
  for l in a:out[sep + 1 :]
    if l[0] ==# "\x01"
      let [sha, t, author; subject] = split(l[1:], "\t", 1)
      call add(items, {'sha': sha, 'path': ''})
      call add(lines, printf('%-4s %s', s:AgoShort(str2nr(t)), join(subject, "\t")))
    elseif l !=# '' && !empty(items) && items[-1].sha !=# ''
      let items[-1].path = l
    endif
  endfor
  if len(lines) == 1
    call add(lines, filereadable(a:file) ? '     No history yet' : '     No file')
  endif
  " the same file again (drawn anew on going back to it, also by Enter on a commit): the list stays
  " at the commit it was on, not back at its top
  let w = bufwinid(s:tl.buf)
  let keep = a:file ==# s:tl.file && w > 0 ? [line('.', w), getwininfo(w)[0].topline] : []
  call setbufvar(s:tl.buf, '&modifiable', 1)
  silent call deletebufline(s:tl.buf, 1, '$')
  call setbufline(s:tl.buf, 1, lines)
  call setbufvar(s:tl.buf, '&modifiable', 0)
  if !empty(keep)
    let at = keep[0] < 2 ? -1 : index(map(copy(items), 'v:val.sha'), get(get(s:tl.items, keep[0] - 2, {}), 'sha', "\x01"))
    let lnum = at >= 0 ? at + 2 : keep[0]
    call win_execute(w, printf('call winrestview({"lnum": %d, "topline": %d})', lnum, max([1, keep[1] + lnum - keep[0]])))
  endif
  let [s:tl.file, s:tl.items] = [a:file, items]
endfunction
function! s:TimelineOpen() abort
  let i = line('.') - 2
  if i < 0 || i >= len(s:tl.items)
    return
  endif
  let it = s:tl.items[i]
  if get(s:tl, 'viewing', 0)
    call s:TimelineCloseDiff()  " one comparison at a time
  endif
  let w = bufwinid(s:BufOf(s:tl.file))
  if w < 0
    wincmd p
    call s:EditWin()
    execute 'edit' fnameescape(s:tl.file)
    let w = win_getid()
  endif
  call win_gotoid(w)
  let s:tl.diffwin = w
  let s:tl.viewing = 1
  try
    if it.sha ==# ''
      call s:DiffSplit('', 'HEAD')
    else
      let path = it.path !=# '' ? it.path : expand('%')
      execute 'Gedit' fnameescape(it.sha . ':' . path)
      " the commit that added the file has nothing to compare with: show the file as it was
      " (one that renamed it: with the name it had before, the next commit's in the list)
      let old = get(filter([path, get(get(s:tl.items, i + 1, {}), 'path', '')], {_, p -> p !=# '' && [system('git -C '
            \ . shellescape(fnamemodify(s:tl.file, ':h')) . ' cat-file -e ' . shellescape(it.sha . '~1:' . p)), v:shell_error][1] == 0}), 0, '')
      if old !=# ''
        call s:DiffSplit('leftabove', it.sha . '~1' . (old ==# path ? '' : ':' . fnameescape(old)))
      else
        setlocal nobuflisted
        nnoremap <buffer> <silent> q :<C-u>call <SID>TimelineCloseDiff()<CR>
      endif
    endif
  catch
    call s:Say('Timeline: ' . v:exception, 'WarningMsg')
  endtry
  " old on the left, new on the right, like VSCode; past versions stay out of the tab bar
  for d in filter(range(1, winnr('$')), 'getwinvar(v:val, "&diff") || win_getid(v:val) == s:tl.diffwin')
    call setwinvar(d, 'vimzip_tl', 1)
    call win_execute(win_getid(d), 'nnoremap <buffer> <silent> q :<C-u>call <SID>TimelineCloseDiff()<CR>')
    if bufname(winbufnr(d)) =~# '^fugitive://'
      call setbufvar(winbufnr(d), '&buflisted', 0)
    endif
  endfor
  call lightline#update()
endfunction
" a:1: keep the current window as it is (the comparison was left by opening another file there)
function! s:TimelineCloseDiff(...) abort
  let s:tl.viewing = 0
  let keep = a:0 ? win_getid() : get(s:tl, 'diffwin', 0)
  diffoff!
  for w in reverse(range(1, winnr('$')))
    if win_getid(w) != keep && (bufname(winbufnr(w)) =~# '^fugitive://' || getwinvar(w, 'vimzip_tl', 0))
      execute w . 'close'
    endif
  endfor
  for w in range(1, winnr('$'))
    call setwinvar(w, 'vimzip_tl', 0)
  endfor
  if !a:0 && win_gotoid(get(s:tl, 'diffwin', 0))
    execute 'edit' fnameescape(s:tl.file)
  endif
  for b in getbufinfo()
    if getbufvar(b.bufnr, '&buftype') ==# '' || b.name =~# '^fugitive://'
      call win_execute(get(b.windows, 0, -1), 'silent! nunmap <buffer> q')
    endif
  endfor
  for b in getbufinfo()
    if b.name =~# '^fugitive://' && empty(b.windows)
      execute 'silent! bwipeout' b.bufnr
    endif
  endfor
endfunction
" only side panels left (the last editor window closed): show a file again, or leave vim after :q
" Space gB: the commits in colors of their own (fugitive's way took 0.4 s: see autoload/vimzip/blame.vim)
let s:blame_colors = get(g:, 'fugitive_dynamic_colors', 1)
let g:fugitive_dynamic_colors = 0
" (:Git diff and :Git status wrote the name 한글.txt as "\355\225\234...", and :Ggrep led to no file)
let g:fugitive_git_executable = ['git', '-c', 'core.quotepath=false']
augroup vimzip_blame_colors
  autocmd!
  autocmd Syntax fugitiveblame call s:BlameColors()
  autocmd ColorScheme * if s:blame_colored | call vimzip#blame#Highlight() | endif
augroup END
let s:blame_colored = 0
function! s:BlameColors() abort
  let flags = get(fugitive#Result(bufnr('')), 'flags', [])
  " (with --color-lines fugitive colors them itself)
  if s:blame_colors && index(flags, '--color-lines') < 0 && index(flags, '--no-color-lines') < 0
    let s:blame_colored = 1
    call vimzip#blame#Colors()
  endif
endfunction
" Space gB's blame goes with its file: left alone (the file's window closed, or another file opened
" in it) it scrolled with nothing, and its keys to blame an older version (- s u ~ P) stopped at
" E1513, fugitive opening that version in the blame window, which it keeps for the blame
function! s:BlameAlone() abort
  if getcmdwintype() !=# '' || win_gettype() ==# 'popup'
    return
  endif
  for w in filter(range(winnr('$'), 1, -1), 'getbufvar(winbufnr(v:val), "&filetype") ==# "fugitiveblame"')
    " (not one of :Git blame file, shown in place of a file, without one beside it)
    let origin = get(FugitiveResult(winbufnr(w)), 'origin_bufnr', -1)
    if winnr('$') > 1 && origin > 0 && bufwinnr(origin) < 0
      execute w . 'close'
    elseif winnr('$') == 1 && origin > 0 && bufexists(origin)
      " (Ctrl+w o in it: the blame alone, no file beside it, and its keys failed there, E1513): the
      " file in its place
      call win_execute(win_getid(w), 'setlocal nowinfixbuf | buffer ' . origin)
    endif
  endfor
endfunction
" a buffer wiped (an empty one a window was opened with, a version from git, ...) that Tagbar kept as
" the one before: it is told again, from a window of the editor (with only the panels left, its :bd
" went back to the wiped one: E86)
function! s:TagbarAlt(...) abort
  let alt = tagbar#inspect('last_alt_bufnr')
  if alt == -1 || bufexists(alt)
    return
  endif
  for w in range(1, winnr('$'))
    if bufname(winbufnr(w)) !~# '^__Tagbar__'
      call win_execute(win_getid(w), 'silent! doautocmd <nomodeline> TagbarAutoCmds BufEnter')
      return
    endif
  endfor
endfunction
" a file's last window closed by :bdelete with Tagbar open: Tagbar shows a file again in the window
" the cursor is in, which, fugitive's blame, cannot change (E1513 in Tagbar): the cursor goes first
" to one that can (runs before Tagbar's own, made later)
function! s:TagbarFixbuf() abort
  if !&winfixbuf || !exists('t:tagbar_buf_name') || bufwinnr(t:tagbar_buf_name) < 0
    return
  endif
  let wins = range(1, winnr('$'))
  " (Tagbar's own test of a file left: a listed buffer, not a special one, not the preview)
  if !empty(filter(copy(wins), 'buflisted(winbufnr(v:val)) && getwinvar(v:val, "&buftype") ==# "" && !getwinvar(v:val, "&previewwindow")'))
    return
  endif
  let free = filter(copy(wins), '!getwinvar(v:val, "&winfixbuf") && bufname(winbufnr(v:val)) !~# "^__Tagbar__"')
  call sort(free, {a, b -> (getwinvar(a, '&buftype') !=# '') - (getwinvar(b, '&buftype') !=# '')})
  if !empty(free)
    noautocmd execute free[0] . 'wincmd w'
  endif
endfunction
function! s:QuitIfOnlyPanels() abort
  if getcmdwintype() !=# '' || mode() !=# 'n' && mode() !=# 't'
    return
  endif
  for w in range(1, winnr('$'))
    let b = winbufnr(w)
    " (the Markdown preview, the replace list and a preview window, such as the list of places gd
    " found in ALE's, belong to the file, as panels do)
    if index(['nerdtree', 'tagbar', 'vimziptimeline', 'vimzipmdpreview', 'vimzipreplace', 'vimzipdebug'], getbufvar(b, '&filetype')) < 0
          \ && index(['terminal', 'quickfix'], getbufvar(b, '&buftype')) < 0 && b != s:tl.buf
          \ && !getwinvar(w, '&previewwindow')
      return
    endif
  endfor
  let unsaved = filter(getbufinfo({'bufmodified': 1}), 'getbufvar(v:val.bufnr, "&buftype") ==# ""')
  " (files only: a listed panel or terminal shown again left only panels, and each try added a window)
  let files = sort(filter(getbufinfo({'buflisted': 1}), 'getbufvar(v:val.bufnr, "&buftype") ==# ""'),
        \ {a, b -> b.lastused - a.lastused})
  if get(s:, 'quitting', 0) && empty(unsaved)
    " :q in the last file. (A program in a terminal that did not end in the second vim gives it after
    " the hangup: E947, and vim stayed with the panels alone; it is killed.)
    try
      qall
    catch /^Vim\%((\a\+)\)\=:E947:/
      for t in term_list()
        call job_stop(term_getjob(t), 'kill')
      endfor
      sleep 200m
      qall!
    endtry
  endif
  let s:quitting = 0
  " only panels are left (the last editor window was closed): show a file again, the unsaved one
  " first, rather than leaving vim
  let tree = filter(range(1, winnr('$')), 'getbufvar(winbufnr(v:val), "&filetype") ==# "nerdtree"')
  if !empty(tree)
    noautocmd call win_gotoid(win_getid(tree[0]))
    rightbelow vertical new
  else
    topleft vertical new
  endif
  let blank = bufnr('')
  if !empty(unsaved) || !empty(files)
    execute 'buffer' (empty(unsaved) ? files[0].bufnr : unsaved[0].bufnr)
    execute 'silent! bwipeout' blank
  endif
  call s:Layout()
  if !empty(unsaved)
    call s:Say('No write since last change (:w name to save, :q! to discard)', 'ErrorMsg')
  endif
endfunction

augroup vimzip_blame
  autocmd!
  autocmd BufEnter,BufWritePost * call s:TimelineUpdate()
  autocmd FileType vimziptimeline syntax match VimzipTimelineFile /\%1l.*/
        \ | syntax match VimzipTimelineAge /^\%>1l\S\+/ | syntax match VimzipTimelineDirty /^\*.*/
  autocmd CursorHold * call s:Blame()
  autocmd CursorMoved,CursorMovedI,InsertEnter,BufLeave * if exists('s:blame_at') | call s:BlameClear() | endif
  autocmd TextChanged * call s:BlameChanged()
augroup END

" ─── search ──────────────────────────────────────────────────────────────────────────────────────
" fzf
" (--no-config, here and at each call of rg: one's own ~/.ripgreprc with --heading, --glob or -w in it broke
" the lists, or nothing was found)
let s:fzf_command = 'rg --no-config -j ' . s:jobs . ' --files --hidden --glob "!.git"'

" project search: run rg only while there is a query (fzf.vim's :RG greps every line on an empty one)
function! s:Find(query, bang, ...) abort
  " a:1: match the text as typed (no regex)
  " a:2: a name in the code, in its own case (gr on cart listed every Cart too)
  let name = get(a:, 2, 0)
  let rg = 'rg --no-config -j ' . s:jobs . ' --column --line-number --no-heading --color=always ' . (name ? '--case-sensitive' : '--smart-case') . ' --hidden --glob "!.git" '
  " a query that is no valid regex (foo( or a[i), or that finds nothing as one ($name, call(1, 2)):
  " found as typed. (rg's 2 is also a folder it may not read, with all the rest found.) By sh, as fzf
  " runs it in the user's own shell: fish knows no { }, and nothing was found.
  let reload = 'sh -c ''[ -n "$1" ] || exit 0; ' . (get(a:, 1, 0) ? ''
        \ : rg . '-- "$1" 2>/dev/null; case $? in 0) exit;; 1) case $1 in *[!A-Za-z0-9_]*);; *) exit;; esac;; '
        \ . '*) rg --no-config -q -- "$1" /dev/null 2>/dev/null; [ $? = 2 ] || exit 0;; esac; ')
        \ . rg . '-F -- "$1" 2>/dev/null; :'' sh {q}'
  call fzf#vim#grep(':', fzf#vim#with_preview({'options': ['--disabled', '--query', a:query,
    \ '--prompt', name ? 'Uses> ' : 'Find> ', '--bind', 'start:reload:' . reload, '--bind', 'change:reload:' . reload]}), a:bang)
endfunction
command! -bang -nargs=* Find call s:Find(<q-args>, <bang>0)
" (fzf.vim's, asking for a File> as the others for theirs, not after the folder in short: /h/u/w/shop/)
command! -bang -nargs=? -complete=dir Files call fzf#vim#files(<q-args>, fzf#vim#with_preview(<q-args> ==# '' ? {'options': ['--prompt', 'File> ']} : {}), <bang>0)
" quoted for sh, which fzf runs a list's command with: shellescape() quotes for the user's shell, and in
" fish that doubled each \ (Space ft had no symbols)
function! s:Sh(text) abort
  return "'" . substitute(a:text, "'", "'\\\\''", 'g') . "'"
endfunction
" the project's symbols from its tags (fzf.vim's :Tags with each file's path from the project: its
" full path was cut off before the file's name; without ctags' names for the nameless,
" anonymousObject9568768e0105; and without perl)
function! s:Tags(query, bang) abort
  let files = map(tagfiles(), 'fnamemodify(v:val, ":p")')
  if empty(files)
    " (fzf.vim asked to write a tags file in the project)
    call s:Say(getcwd() =~# '\\' ? 'No symbols: none are kept in a folder with \ in its name'
          \ : gutentags#inprogress() == [] ? 'No symbols: they are kept for projects (folders with git)'
          \ : 'The project''s symbols are still being read: again in a moment', 'WarningMsg')
    return
  endif
  " (in a folder of the project: the others' from there, ../web/app.js)
  let git = finddir('.git', vimzip#file#Up(getcwd())) ?? findfile('.git', vimzip#file#Up(getcwd()))
  let root = git ==# '' ? '' : fnamemodify(git, ':p:s?/$??:h')
  let up = root !=# '' && stridx(getcwd(), root . '/') == 0 ? repeat('../', len(split(getcwd()[len(root) :], '/'))) : ''
  let list = 'LC_ALL=C awk ' . s:Sh('/^!/ { next } /^(__anon|[Aa]nonymous[A-Za-z]*)[0-9a-f]+\t/ { next } '
        \ . '{ i = index($0, "\t"); r = substr($0, i + 1); t = FILENAME; '
        \ . 'if (substr(r, 1, n) == d) { r = substr(r, n + 1); t = d "tags" } '
        \ . 'else if (m && substr(r, 1, m) == e) { r = u substr(r, m + 1); t = d "tags" } '
        \ . 'printf "%-24s\t%s\t%s\n", substr($0, 1, i - 1), r, t }')
        \ . ' n=' . (len(getcwd()) + 1) . ' d=' . s:Sh(escape(getcwd(), '\') . '/')
        \ . ' m=' . (up ==# '' ? 0 : len(root) + 1) . ' e=' . s:Sh(escape(root, '\') . '/') . ' u=' . up . ' ' . join(map(files, 's:Sh(v:val)'))
  let path = $PATH
  if !executable('perl')
    " (fzf.vim gives up without one)
    let $PATH .= ':' . $VIMZIP . '/autoload/fzf/without-perl'
  endif
  try
    call fzf#vim#tags('', fzf#vim#with_preview({'source': list, 'placeholder': '--tag {2}:{-1}:{3..}',
          \ 'options': ['--query', a:query, '--prompt', 'Symbol> ']}), a:bang)
  finally
    let $PATH = path
  endtry
endfunction
command! -bang -nargs=* Tags call s:Tags(<q-args>, <bang>0)
" search for the selection / the word under the cursor, as plain text
function! s:FindText(text) abort
  let text = get(split(a:text, "\n"), 0, '')
  call s:EditWin()
  if text =~# "\t"
    " fzf turns a tab in the query into a space: the tab goes as a regex \t instead
    call s:Find(substitute(escape(text, '\.^$|?*+()[]{}'), "\t", '\\t', 'g'), 0)
  else
    call s:Find(text, 0, 1)
  endif
endfunction

" ─── file tree ───────────────────────────────────────────────────────────────────────────────────
" nerdtree
let g:NERDTreeHijackNetrw = 0
let g:NERDTreeShowHidden = 1
let g:NERDTreeMinimalUI = 1
let g:NERDTreeIgnore = ['^\.git$']
let g:NERDTreeWinSize = 30
" a file renamed, moved or deleted in the tree (m) takes its open tab along, like VSCode, with no
" (yN) question whose key could be lost to a background event, leaving a tab on a file that is gone
let g:NERDTreeAutoDeleteBuffer = 1
" the tree's git colors: not recomputed whenever the cursor rests (a git status of the whole project
" every 0.3 s, 0.5 s of vim each time with 10000 changed files); after a save, and when the folders
" or git's index or HEAD change (a commit in the terminal, see s:TreeSyncHere)
let g:NERDTreeGitStatusUpdateOnCursorHold = 0
" a failed background status (any line on git's stderr) is not an error message in the middle of
" typing: the colors are redone at the next save, or within 30 s
let g:NERDTreeGitStatusLogLevel = 4
" and its parsing of `git status`, three function calls a line (0.5 s for 10000 changed files),
" done again in one loop once its file is loaded: the same result, several times faster
let s:git_keys = {'DD': 'Unmerged', 'AU': 'Unmerged', 'UD': 'Unmerged', 'UA': 'Unmerged',
      \ 'DU': 'Unmerged', 'AA': 'Unmerged', 'UU': 'Unmerged', '??': 'Untracked', '!!': 'Ignored'}
function! s:GitKey(x, y) abort
  let xy = a:x . a:y
  if !has_key(s:git_keys, xy)
    let s:git_keys[xy] = a:y ==# 'M' ? 'Modified' : a:y ==# 'D' ? 'Deleted' : a:y =~# '[RC]' ? 'Renamed'
          \ : a:x ==# 'D' ? 'Deleted' : a:x =~# '[MA]' ? 'Staged' : a:x =~# '[RC]' ? 'Renamed' : 'Unknown'
  endif
  return s:git_keys[xy]
endfunction
" (a compiled :def function: the same loop in legacy script took 0.3 s for 10000 lines)
def VimzipGitStatusLines(root: string, lines: list<string>, opts: dict<any>): dict<string>
  var result: dict<string> = {}
  # (the plugin passes g:, where these can be strings such as '2')
  var v2 = str2nr(get(opts, 'NERDTreeGitStatusPorcelainVersion', 2) .. '') == 2
  var dirty_only = str2nr(get(opts, 'NERDTreeGitStatusDirDirtyOnly', 1) .. '') != 0
  var is_rename = false
  var key = ''
  var path = ''
  for line in lines
    if is_rename
      [path, key, is_rename] = [root .. '/' .. line, 'Dirty', false]
    else
      # the fields before the path are ASCII, so character and byte offsets agree there; the
      # object names, from column 31 (38 for u), 40 long, or 64 in a SHA-256 repository (its
      # paths were read from inside the names, the tree's colors all gone)
      var hash = line[0] == 'u' ? 38 : 31
      var step = v2 && line[0] =~ '[12u]' ? stridx(line, ' ', hash) - hash + 1 : 0
      if !v2
        [key, path] = [s:GitKey(line[0], line[1]), strpart(line, 3)]
      elseif line[0] == '1'
        [key, path] = [s:GitKey(line[2], line[3]), strpart(line, hash + 2 * step)]
      elseif line[0] == '2'
        path = strpart(line, hash + 2 * step)
        [key, path] = ['Renamed', strpart(path, stridx(path, ' ') + 1)]
      elseif line[0] == 'u'
        [key, path] = ['Unmerged', strpart(line, hash + 3 * step)]
      elseif line[0] == '?'
        [key, path] = ['Untracked', strpart(line, 2)]
      elseif line[0] == '!'
        [key, path] = ['Ignored', strpart(line, 2)]
      else
        throw '[nerdtree_git_status] unknown status: ' .. line
      endif
      path = root .. '/' .. path
      if path =~ '/$'
        path = strpart(path, 0, strlen(path) - 1)
      endif
      is_rename = key == 'Renamed'
      result[path] = key
    endif
    # the folders above it: Dirty, or (dirty_only off) their files' state while they agree
    if get(result, path, '') == 'Ignored'
      continue
    endif
    var dir = strpart(path, 0, strridx(path, '/'))
    while dir != root && strlen(dir) > strlen(root)
      var have = get(result, dir, '')
      if have == ''
        result[dir] = dirty_only ? 'Dirty' : key
      elseif dirty_only || have == 'Dirty' || have == key
        break
      else
        result[dir] = 'Dirty'
      endif
      dir = strpart(dir, 0, strridx(dir, '/'))
    endwhile
  endfor
  return result
enddef
let g:NERDTreeStatusline = -1
let g:tagbar_no_status_line = 1
let g:tagbar_compact = 2
" no pause key (t): with the status line hidden nothing shows the outline stopped following files,
" and resuming on a file without symbols is an error
let g:tagbar_map_togglepause = ''
" at most 1000 symbols: thousands took seconds each (see vimzip-ctags); none for files over 3 MB,
" which ctags alone takes seconds to read
let g:tagbar_ctags_bin = $VIMZIP . '/bin/vimzip-ctags'
let g:tagbar_file_size_limit = 3000000
" % between {% if %}, {% else %} and {% endif %} (Jinja, Django), {{#if}} and {{/if}} (Handlebars)
function! s:MatchTags() abort
  " (if and for by themselves: with a \1 in the end, % on an else found nothing)
  let own = &filetype =~# 'handlebars\|mustache'
        \ ? join(map(['if', 'unless', 'each', 'with'], {_, w -> '{{\~\=#\s*' . w . '\>:{{\~\=\s*else\>:{{\~\=/\s*' . w . '\>'}), ',')
        \   . ',{{\~\=[#^]>\=\s*\(\%(if\|unless\|each\|with\)\>\)\@![[:alnum:]_.-]\+:{{\~\=/'
        \ : join(map(['if', 'for'], {_, w -> '{%[-+]\=\s*' . w . '\>:{%[-+]\=\s*\%(elif\|else\|empty\)\>:{%[-+]\=\s*end' . w . '\>'}), ',')
        \   . ',{%[-+]\=\s*\(block\|macro\|call\|filter\|with\|raw\|trans\|autoescape\|blocktrans\|comment\|ifchanged\)\>:{%[-+]\=\s*end\1\>'
  if stridx(get(b:, 'match_words', ''), own) < 0
    let b:match_words = own . (get(b:, 'match_words', '') ==# '' ? '' : ',' . b:match_words)
  endif
endfunction
augroup vimzip_match
  autocmd!
  autocmd FileType jinja,htmldjango,*handlebars*,*mustache* call s:MatchTags()
augroup END
augroup vimzip_kinds
  autocmd!
  autocmd SourcePre */tagbar/autoload/tagbar.vim ++once call vimzip#outline#Kinds()
  " (a moment later: a new terminal is an empty file first)
  autocmd BufEnter,FileType,BufWritePost * if exists('t:tagbar_buf_name') | call timer_start(0, {-> vimzip#outline#None()}) | endif
augroup END
" fzf preview beside the list, or above it when it would be under 40 columns wide (a narrow screen)
let g:fzf_preview_window = ['right,50%,<40(up,50%)', 'ctrl-/']
" the same keys as in the tree, the problems and a peeked definition: Enter opens, Ctrl+v beside,
" Ctrl+x below (Ctrl+t's vim tab page left out: vimzip's tabs are the files)
let g:fzf_action = {'ctrl-v': 'vsplit', 'ctrl-x': 'split'}
" a taller popup than fzf.vim's 60%, so the preview shows more of the file
let g:fzf_layout = {'window': {'width': 0.9, 'height': 0.8}}
" scrolling the preview (the file on the right) like vim: Ctrl+d / Ctrl+u half a page, Ctrl+f / Ctrl+b
" a page, Shift+Up / Down a line (the mouse wheel over it works too)
" (Tab marks a result and goes on to the next, upwards: fzf's goes down, from the first, at the
" bottom, nowhere, and a second Tab took the mark off again; before the user's own options, which win)
" (but for those that change what fzf gives back: with -1 -0 or --print-query for the shell a list of one
" opened by itself, and Enter opened nothing)
" (Enter waits for the search: a name typed fast and Enter, or both at once over a slow SSH line, opened
" the first file of the list as it was before, and Space fs closed with nothing)
" (all this only while a list of vimzip's starts: a shell in F4 had it as well, and one's own fzf and its
" Ctrl+R there got vimzip's keys and command in place of one's own)
let s:fzf_own_command = $FZF_DEFAULT_COMMAND
function! VimzipFzfRun(Run, args) abort
  let env = environ()
  if s:own_shell !=# ''
    let $SHELL = &shell
  endif
  let $FZF_DEFAULT_OPTS = trim('--bind=tab:toggle-out,enter:wait+accept ' . $FZF_DEFAULT_OPTS . ' --bind=ctrl-d:preview-half-page-down,ctrl-u:preview-half-page-up'
        \ . ',ctrl-f:preview-page-down,ctrl-b:preview-page-up,shift-down:preview-down,shift-up:preview-up'
        \ . ' --no-select-1 --no-exit-0 --no-print-query --no-print0 --no-expect --no-header-lines')
  " (fzf.vim sets the command itself for some lists)
  if $FZF_DEFAULT_COMMAND ==# s:fzf_own_command
    let $FZF_DEFAULT_COMMAND = s:fzf_command
  endif
  try
    return call(a:Run, a:args)
  finally
    for name in ['FZF_DEFAULT_OPTS', 'FZF_DEFAULT_COMMAND', 'SHELL']
      if has_key(env, name)
        call setenv(name, env[name])
      else
        call setenv(name, v:null)
      endif
    endfor
  endtry
endfunction
augroup vimzip_fzf
  autocmd!
  autocmd SourcePost */plugin/fzf.vim runtime autoload/fzf.vim
augroup END
let g:NERDTreeGitStatusConcealBrackets = 1
let g:NERDTreeGitStatusShowIgnored = 1
let g:NERDTreeGitStatusIndicatorMapCustom = {
  \ 'Modified': 'M', 'Staged': 'A', 'Untracked': 'U', 'Renamed': 'R', 'Unmerged': 'C',
  \ 'Deleted': 'D', 'Dirty': '~', 'Ignored': nr2char(160), 'Clean': ' ', 'Unknown': '?'}
" gitignored entries are drawn dimmed like VSCode; their indicator is a no-break space, so it
" shows as blank yet can be matched
function! s:TreeIgnoredSyntax() abort
  execute 'syntax match VimzipTreeIgnored #\[ *\%d160 *\]\%d' . char2nr(g:NERDTreeNodeDelimiter) . '.*#'
        \ . ' contains=NERDTreeFlags containedin=NERDTreeFile,NERDTreeExecFile,NERDTreeDir,NERDTreeLinkFile,NERDTreeLinkDir'
endfunction

" NERDTree sorts with a vimscript comparator (N log N calls): a 5500-file folder took 14 s.
" Sort on one precomputed key per entry with vim's built-in sort instead; same order.
function! s:NERDTreeSortChildren() dict
  if g:NERDTreeNaturalSort || join(g:NERDTreeSortOrder) =~# '\[\['
    return call(s:nerdtree_sort, [], self)
  endif
  if count(g:NERDTreeSortOrder, '*') < 1
    call add(g:NERDTreeSortOrder, '*')
  endif
  let kids = self.children
  let keys = []
  for i in range(len(kids))
    let k = kids[i].path.getSortKey()
    call add(keys, printf('%04d', k[0]) . "\t" . k[-1] . "\t" . printf('%08d', i))
  endfor
  let self.children = map(sort(keys), {_, k -> kids[str2nr(matchstr(k, '\d\+$'))]})
  let g:NERDTreeOldSortOrder = g:NERDTreeSortOrder
endfunction
" Read again (a file made or deleted in it, a git pull), it looked for each file with some ten of those
" comparisons and asked the disk for all of it twice: vim stood still for 3.5 s in a folder of 2000 files.
" The nodes there are by their path instead, and of a file only what changed.
function! s:NERDTreeRefresh() dict
  let tree = self.getNerdtree()
  call self.path.refresh(tree)
  if !self.isOpen && empty(self.children)
    return
  endif
  let [dir, had, kids, bad] = [substitute(self.path.str(), '/$', '', '') . '/', {}, [], []]
  for k in self.children
    let had[k.path.getLastPathComponent(0)] = k
  endfor
  for i in self._glob('*', 1) + self._glob('.*', 0)
    let name = fnamemodify(i, i[-1 :] ==# '/' ? ':h:t' : ':t')
    let node = get(had, name, {})
    try
      if !empty(node) && node.path.isDirectory == isdirectory(dir . name)
        if node.path.isDirectory || node.path.isSymLink || getftype(dir . name) !=# 'file'
          call node.refresh()
        else
          let node.path.isReadOnly = !filewritable(dir . name)
          let node.path.isExecutable = getfperm(dir . name) =~# 'x'
          call g:NERDTreePathNotifier.NotifyListeners('refresh', node.path, tree, {})
          call node.path.cacheDisplayString()
        endif
      else
        let node = g:NERDTreeFileNode.New(g:NERDTreePath.New(i), tree)
        let node.parent = self
        call g:NERDTreePathNotifier.NotifyListeners('init', node.path, tree, {})
      endif
      call add(kids, node)
    catch /^NERDTree.\(InvalidArguments\|InvalidFiletype\)Error/
      call add(bad, i)
    endtry
  endfor
  let self.children = kids
  call self.sortChildren()
  if !empty(bad)
    call nerdtree#echoWarning(len(bad) . ' Invalid file(s): ' . join(bad, ', '))
  endif
endfunction
" It also renders by appending to one string, which copies it once per line; collect a list.
function! s:NERDTreeRender(depth, drawText) dict
  let out = []
  call s:NERDTreeRenderInto(self, a:depth, a:drawText, out)
  return empty(out) ? '' : join(out, "\n") . "\n"
endfunction
function! s:NERDTreeRenderInto(node, depth, drawText, out) abort
  if a:drawText ==# 1
    call add(a:out, repeat('  ', a:depth - 1)
          \ . (a:node.path.isDirectory || g:NERDTreeDirArrowExpandable ==# '' ? '' : '  ') . a:node.displayString())
  endif
  if a:node.path.isDirectory ==# 1 && a:node.isOpen ==# 1
    let kids = a:node.getVisibleChildren()
    " (only a folder with one thing in it can be: the visible ones were looked for twice)
    if len(kids) == 1 && a:depth > 0 && a:node.isCascadable()
      call s:NERDTreeRenderInto(kids[0], a:depth, 0, a:out)
    else
      for k in kids
        call s:NERDTreeRenderInto(k, a:depth + 1, 1, a:out)
      endfor
    endif
  endif
endfunction
function! s:NERDTreePathStr(...) dict abort
  return a:0 && !empty(a:1) ? call(s:nerdtree_str, a:000, self) : '/' . join(self.pathSegments, '/')
endfunction
function! s:FastNERDTree() abort
  if exists('*nerdtree#echo') && !exists('s:nerdtree_echo')
    let s:nerdtree_echo = 1
    " (it redrew the whole screen to clear the command line after reading each folder: 4 ms as vim
    " started, and a flash at each folder opened)
    function! nerdtree#echo(msg) abort
      if a:msg ==# ''
        " (after its "Please wait..." though: O and r stopped at Press ENTER each time)
        if get(s:, 'nerdtree_waits', 0)
          redraw
        endif
        echo ''
      else
        redraw
        echomsg 'NERDTree: ' . a:msg
      endif
      let s:nerdtree_waits = a:msg =~# '\.\.\.$'
    endfunction
  endif
  if exists('*nerdtree#slash') && exists('g:NERDTreePath') && !exists('s:nerdtree_str')
    " (each path was put together again some six times a file, each time asking whether this is
    " Windows: a third of opening a folder)
    let s:nerdtree_str = g:NERDTreePath.str
    let g:NERDTreePath.str = function('s:NERDTreePathStr')
    function! nerdtree#slash() abort
      return '/'
    endfunction
    function! nerdtree#runningWindows() abort
      return 0
    endfunction
  endif
  if exists('g:NERDTreeDirNode') && exists('g:NERDTreeFileNode') && !exists('s:nerdtree_sort')
    let s:nerdtree_sort = g:NERDTreeDirNode.sortChildren
    let g:NERDTreeDirNode.sortChildren = function('s:NERDTreeSortChildren')
    let g:NERDTreeDirNode.refresh = function('s:NERDTreeRefresh')
    let g:NERDTreeDirNode._renderToString = function('s:NERDTreeRender')
    let g:NERDTreeFileNode._renderToString = function('s:NERDTreeRender')
  endif
  " the git colors arriving while typing wait for the typing to stop: putting them in went to the
  " tree's window and back, which put the cursor one letter back or ended insert mode (a save
  " just before, Ctrl+s or the autosave on Esc, then typing again at once)
  if exists('g:NERDTreePathNotifier') && !exists('s:tree_git_ui')
    for L in g:NERDTreePathNotifier.GetListenersForEvent('init')
      " (get() with a default gives the default here, not the partial's dictionary)
      let d = type(L) == v:t_func ? get(L, 'dict') : {}
      if type(d) == v:t_dict && has_key(d, 'TryUpdateNERDTreeUI')
        let s:tree_git_ui = d.TryUpdateNERDTreeUI
        let d.TryUpdateNERDTreeUI = function('s:TreeGitUI')
      endif
    endfor
  endif
  if exists('g:NERDTreeMenuItem')
    let ours = {'NERDTreeAddNode': 'VimzipTreeAdd', 'NERDTreeMoveNode': 'VimzipTreeMove', 'NERDTreeCopyNode': 'VimzipTreeCopy',
          \ 'NERDTreeDeleteNode': 'VimzipTreeDelete', 'NERDTreeCopyPath': 'VimzipTreePath'}
    " (in plain words: "add a childnode", "list the current node")
    let names = {'a': '(a) new file or folder', 'm': '(m) rename or move', 'd': '(d) delete', 'c': '(c) copy',
          \ 'p': '(p) copy its path', 'l': '(l) details (ls -l)', 'C': '(C) permissions (chmod)', 's': '(s) run a command here',
          \ 'r': '(r) show in the file manager', 'o': '(o) open in the system viewer'}
    function! g:NERDTreeMenuController._echoPrompt() abort
      echo 'Type a letter, or j / k and Enter (Esc: cancel)'
      echo ''
      for i in range(len(self.menuItems))
        echo (self.selection == i ? '> ' : '  ') . self.menuItems[i].text
      endfor
    endfunction
    for item in g:NERDTreeMenuItem.All()
      if type(get(item, 'callback', 0)) == v:t_string && item.callback =~# '^NERDTree'
        let item.text = get(names, item.shortcut, item.text)
        let item.callback = get(ours, item.callback, item.callback)
      endif
    endfor
  endif
endfunction
function! s:TreeGitUI() dict abort
  " (the reading of git's status cut short by a Ctrl+c: -1, not a list; the next one has it)
  if type(self.next) != v:t_dict
    let self.next = self.current
  endif
  if mode() !=# 'n'
    " (until back in normal mode: Esc after typing, or leaving the terminal; insert mode alone
    " was waited for, and colors that came while in the terminal never showed)
    let s:tree_git_wait = self
    augroup vimzip_tree_git_later
      autocmd!
      autocmd ModeChanged *:n* ++once call timer_start(0, {-> s:tree_git_wait.TryUpdateNERDTreeUI()})
    augroup END
    return
  endif
  call call(s:tree_git_ui, [], self)
endfunction
" a file or folder of the tree moved, the tabs open on it with it: the same buffers under their new
" names, their undo, cursor and place among the tabs kept. (NERDTree opened new ones in their place,
" and for a folder looked for every file right in it: one from a folder further down came up empty
" under a path that is not there, and saving it made a second file)
function! s:TreeMoveTo(node, old, new) abort
  let failed = s:MoveWith(a:old, a:new, {-> a:node.rename(a:new)})
  if failed < 0
    return
  endif
  let g:NERDTreeOldSortOrder = []
  call b:NERDTree.root.refresh()
  call NERDTreeRender()
  call a:node.putCursorHere(1, 0)
  call s:BarRefresh()
  redraw!
  if failed
    call s:Say(s:Count(failed, 'open file') . ' kept under the old name', 'WarningMsg')
  endif
endfunction
" a module renamed by the language server (Rust's: mod util; is util.rs), see autoload/ale/code_action.vim
function! VimzipMoveFile(old, new) abort
  if filereadable(a:new) || isdirectory(a:new)
    call s:Say('Not renamed: ' . fnamemodify(a:new, ':~:.') . ' is there already', 'WarningMsg')
    return 0
  endif
  call mkdir(fnamemodify(a:new, ':h'), 'p')
  let ok = s:MoveWith(a:old, a:new, {-> rename(a:old, a:new) ? execute('throw "it could not be renamed"') : 0}) >= 0
  call s:BarRefresh()
  return ok
endfunction
" (how many open files could not follow; -1: not moved)
function! s:MoveWith(old, new, Move) abort
  let bufs = filter(getbufinfo(), {_, b -> (b.name ==# a:old || stridx(b.name, a:old . '/') == 0) && getbufvar(b.bufnr, '&buftype') ==# ''})
  " (not read yet, a tab of the last session: read now, or vim holds the file under its new name for
  " another one, and refuses to save it)
  for b in bufs
    if !b.loaded
      noautocmd call popup_close(popup_create(b.bufnr, {'hidden': 1}))
    endif
  endfor
  redraw
  try
    call a:Move()
  catch
    call s:Say('Not moved: ' . (v:exception =~# '^NERDTree' ? fnamemodify(a:old, ':~:.') : v:exception), 'ErrorMsg')
    return -1
  endtry
  let failed = 0
  for b in bufs
    try
      call s:BufMoved(b, a:new . b.name[strlen(a:old) :])
    catch
      let failed += 1
    endtry
  endfor
  return failed
endfunction
function! s:BufMoved(b, new) abort
  let b = a:b.bufnr
  " (one left on the new name by a file that was there once)
  let there = bufnr('^' . escape(fnamemodify(a:new, ':p'), '*?[{\\,') . '$')
  if there > 0 && there != b && !getbufvar(there, '&modified')
    execute 'silent! bwipeout' there
  endif
  if exists('*ale#lsp#CloseDocument')
    " (the language servers told that the old file is closed, before the name goes)
    silent! call ale#lsp#CloseDocument(b)
  endif
  let cmd = a:b.loaded ? '' : 'noautocmd '
  let w = get(a:b.windows, 0)
  let pop = 0
  if !w
    noautocmd let pop = popup_create(b, {'hidden': 1})
    let w = pop
  endif
  try
    call win_execute(w, cmd . 'silent keepalt file ' . fnameescape(a:new))
    " (vim takes a renamed buffer for one never read from that file, and :w for a mistake, E13,
    " until it wrote it once. A move changes nothing in the file: its own bytes are put back where vim
    " wrote others (an encoding it can only read, a last line without an end)
    let edited = getbufvar(b, '&modified')
    if !getbufvar(b, 'vimzip_disk_changed', 0) && !getbufvar(b, '&readonly') && filereadable(a:new)
          \ && !(edited && s:NotInEncoding(b) !=# '')
      let [fix, enc] = [getbufvar(b, '&fixendofline'), getbufvar(b, '&fileencoding')]
      let bytes = edited ? 0z : readblob(a:new)
      call win_execute(w, ['setlocal nofixendofline', 'silent! noautocmd keepjumps write!', 'let &l:fixendofline = ' . fix])
      if !edited && readblob(a:new) != bytes
        call writefile(bytes, a:new)
        call win_execute(w, 'noautocmd setlocal nomodified fileencoding=' . enc)
        let ar = &g:autoread
        set autoread
        execute 'silent! noautocmd checktime' b
        let &g:autoread = ar
      endif
    endif
    if a:b.loaded
      if exists('*FugitiveDetect')
        call win_execute(w, 'silent! call FugitiveDetect(expand("%:p"))')
      endif
      if fnamemodify(a:new, ':e') !=# fnamemodify(a:b.name, ':e') || fnamemodify(a:new, ':t') !~# '\.'
        call win_execute(w, 'filetype detect')
      endif
      " (checked under its new name)
      if exists('*ale#Queue')
        silent! call ale#Queue(0, 'lint_file', b)
      endif
    endif
  finally
    if pop
      call popup_close(pop)
    endif
  endtry
  if !a:b.loaded
    execute 'silent! noautocmd bunload!' b
    call setbufvar(b, '&buflisted', a:b.listed)
  endif
  " (vim keeps a buffer of the old name)
  for o in filter(getbufinfo(), {_, x -> x.name ==# a:b.name && x.bufnr != b})
    execute 'silent! noautocmd bwipeout!' o.bufnr
  endfor
endfunction
" the tree's m menu (add, move / rename, copy): a path typed without its folder is taken in the
" selected node's folder (calc2.c: renamed where it is, new.c: created in the selected folder), not
" from the project's root; for a move that was broken input, leaving the tab on the old name. A
" move or copy to a folder (one that is there, or a name ending in /) goes into it, as mv and cp; a
" move onto a file that is there asks again here (NERDTree failed the first, and for the second
" asked its own question, the old full path in it and a short name taken from the project's root)
function! s:TreeMenu(node, prompt, default, Then) abort
  let add = a:Then is# function('NERDTreeAddNode')
  let old = a:node.path.str()
  let typed = a:default
  while 1
    let new = trim(input(a:prompt, typed, 'file'))
    if new ==# '' || new ==# a:default
      return
    endif
    let typed = new
    let base = a:node.path.isDirectory && add ? old : fnamemodify(old, ':h')
    let dir = new =~# '/$'
    let new = s:Home(new)
    let new = simplify(fnamemodify(new =~# '^/' ? new : base . '/' . new, ':p'))
    let new = substitute(new, '/$', '', '') . (dir ? '/' : '')
    if add
      break
    endif
    let new = substitute(new, '/$', '', '')
    if (dir || isdirectory(new)) && new !=# old
      let new .= '/' . fnamemodify(old, ':t')
    endif
    if new ==# old
      return
    endif
    " (a rename to other capitals of its own name, on a Mac's disk, is not onto another file)
    if a:Then isnot# function('NERDTreeMoveNode') || !filereadable(new) && !isdirectory(new) || new ==? old
      break
    endif
    redraw
    call s:Say(fnamemodify(new, ':~:.') . ' is there already: another name', 'WarningMsg')
  endwhile
  if a:Then is# function('NERDTreeMoveNode')
    return s:TreeMoveTo(a:node, old, new)
  endif
  " NERDTree's own action, its path question answered with the full path
  call feedkeys("\<C-u>" . new . "\<CR>", 'ni')
  call a:Then()
  if add
    " (a new file opens, as VSCode's, a folder is where the tree's cursor goes: it stayed closed,
    " the cursor on whatever took the line)
    if isdirectory(new)
      let new = substitute(new, '/$', '', '')
      if !s:TreeAt(new)
        call s:TreeFind(new)
      endif
    elseif filereadable(new)
      call s:EditWin()
      execute 'edit' fnameescape(fnamemodify(new, ':~:.'))
    endif
  endif
endfunction
" (one question, and the file's tab goes with it: NERDTree had a page of text, then a second question)
function! VimzipTreeDelete() abort
  let node = g:NERDTreeFileNode.GetSelected()
  if empty(node) || s:TreeIsProject(node)
    return
  endif
  let path = node.path.str()
  let name = fnamemodify(path, ':~:.')
  let full = node.path.isDirectory && !node.path.isSymLink && !empty(readdir(path, 1, {'sort': 'none'}))
  let c = confirm(full ? 'Delete the folder ' . name . ' and everything in it?' : 'Delete ' . name . '?', "&Yes\n&No", 2)
  redraw
  if c != 1
    return
  endif
  try
    call node.delete()
    call NERDTreeRender()
  catch /^NERDTree/
    call s:Say('Not deleted: ' . name, 'ErrorMsg')
    return
  endtry
  let tree = win_getid()
  for b in getbufinfo({'buflisted': 1})
    if (b.name ==# path || stridx(b.name, path . '/') == 0) && !b.changed
      call s:EditWin()
      call s:BufClose(b.bufnr, '')
    endif
  endfor
  call win_gotoid(tree)
  redraw
  call s:Say('Deleted ' . name)
endfunction
function! VimzipTreePath() abort
  let node = g:NERDTreeFileNode.GetSelected()
  if !empty(node)
    let path = node.path.str()
    call s:Copy(path)
    redraw
    call s:Say('Copied ' . path)
  endif
endfunction
function! VimzipTreeAdd() abort
  let node = g:NERDTreeDirNode.GetSelected()
  if !empty(node)
    call s:TreeMenu(node, 'New file (a folder: end with /): ', node.path.str() . '/', function('NERDTreeAddNode'))
  endif
endfunction
" (the tree's top line, the project itself: renamed or deleted under vim's feet, every open file and
" the tree lost their folder; VSCode has neither)
function! s:TreeIsProject(node) abort
  let path = a:node.path.str()
  if stridx(getcwd() . '/', substitute(path, '/$', '', '') . '/') != 0
    return 0
  endif
  redraw!
  call s:Say(fnamemodify(path, ':~') . ' is the open project: not from here', 'WarningMsg')
  return 1
endfunction
function! VimzipTreeMove() abort
  let node = g:NERDTreeFileNode.GetSelected()
  if !empty(node) && !s:TreeIsProject(node)
    call s:TreeMenu(node, 'Rename or move to: ', node.path.str(), function('NERDTreeMoveNode'))
  endif
endfunction
function! VimzipTreeCopy() abort
  let node = g:NERDTreeFileNode.GetSelected()
  if !empty(node)
    call s:TreeMenu(node, 'Copy to: ', node.path.str(), function('NERDTreeCopyNode'))
  endif
endfunction

" termdebug, loaded when first used (at start it took 2.7 ms)
" (gdb given 10 s to start, not 3: on a busy machine, or reading a big program, it took longer and
" the debugger did not start)
let g:termdebug_config = {'wide': 1, 'timeout': 1000, 'sign': '●'}
function! s:TermdebugLoad(cmd) abort
  silent! delcommand Termdebug
  silent! delcommand TermdebugCommand
  if exists('g:vimzip_dap')  " (its commands have the same names)
    call vimzip#dap#quit()
  endif
  packadd termdebug
  try
    execute a:cmd
  catch /^Vim\%((\a\+)\)\=:E36:/
    " (the screen made smaller since Space dd asked for the program: termdebug's split for gdb
    " failed half way, the cursor left in the program's terminal; termdebug can start again)
    for b in filter(map(getbufinfo(), 'v:val.bufnr'), 'bufname(v:val) =~# "^\\%(debugged-program\\|gdb communication\\)$"')
      execute 'silent! bwipeout!' b
    endfor
    call s:Say('No room for the debugger: a bigger terminal, or a panel closed', 'WarningMsg')
  endtry
endfunction
" (its commands, standing in until then, are made after ~/.config/vimzip/vimrc is read: one that
" loads termdebug itself got E174 "Command already exists")

" ─── tab bar and status bar ──────────────────────────────────────────────────────────────────────
" lightline draws only the tab bar; the status bar is ours (below)
let g:lightline = {
  \ 'colorscheme': 'vimzip',
  \ 'enable': {'statusline': 0, 'tabline': 1},
  \ 'separator': {'left': '', 'right': ''}, 'subseparator': {'left': '', 'right': ''},
  \ 'tabline': {'left': [['buffers']], 'right': [[]]},
  \ 'component_expand': {'buffers': 'VimzipTabs'},
  \ 'component_type': {'buffers': 'tabsel'}}
let g:lightline#bufferline#clickable = 1
let g:lightline#bufferline#unnamed = 'Untitled'
let g:lightline#bufferline#min_buffer_count = 1
let g:lightline.component_raw = {'buffers': 1}
" (from the tree or a terminal the file edited is still the current tab: none was, and with many open
" the bar went to its end, that file out of sight)
function! VimzipTabs() abort
  let w = &buftype ==# '' ? 0 : s:EditorWin()
  if !w || w == win_getid()
    return lightline#bufferline#buffers()
  endif
  call win_execute(w, 'let s:tabs = lightline#bufferline#buffers()')
  return s:tabs
endfunction
" clicking a tab opens that file: Vim's tabline has no click handlers for buffers (only Neovim),
" so read the name under the mouse and find its buffer (names shown as 's/util.c' when duplicated)
function! s:Click() abort
  " (the command-line window keeps the keys: vim's own click, not one opening a tab there, E11)
  if getcmdwintype() !=# ''
    return "\<LeftMouse>"
  endif
  let s:user_resize = reltime()  " a press may start dragging a window edge
  let m = getmousepos()
  " a click on the git marks at a window's right edge: to that change, or, between marks, to that
  " part of the file (like clicking a scrollbar)
  let ruler = get(get(s:, 'ruler_info', {}), m.winid, {})
  if !empty(ruler)
    let r = m.winrow - 1
    let lnum = get(ruler.target, r, r * ruler.n / ruler.h + 1)
    return ":\<C-u>call win_gotoid(" . ruler.win . ")|call cursor(" . lnum . ", 1)|normal! ^zz\<CR>"
  endif
  " a sticky line over a window's top: to that line (as VSCode)
  let sticky = get(get(s:, 'sticky_at', {}), m.winid, [])
  if !empty(sticky)
    let lnum = get(sticky[1], m.winrow - 1, sticky[1][-1])
    return ":\<C-u>call win_gotoid(" . sticky[0] . ")|call cursor(" . lnum . ", 1)|normal! ^zt\<CR>"
  endif
  if m.screenrow != 1 || m.winid
    return "\<LeftMouse>"
  endif
  let b = s:TabAt(m)
  return b ? ":\<C-u>call " . expand('<SID>') . "Buf('buffer " . b . "')\<CR>" : ''
endfunction
" the file whose tab is under the mouse, 0 for none
function! s:TabAt(m) abort
  let m = a:m
  " the row as text, with the screen column each character starts at (wide characters take two)
  let [row, cols] = ['', []]
  for c in range(1, &columns)
    let ch = screenstring(1, c)
    if ch !=# ''
      let row .= ch
      call add(cols, c)
    endif
  endfor
  for b in getbufinfo({'buflisted': 1})
    " the label is the file name, or with part of its path when two tabs share a name (s/util.c)
    let parts = split(fnamemodify(b.name, ':.'), '/')
    for n in range(len(parts), 1, -1)
      let label = n == 1 ? parts[-1] : pathshorten(join(parts[-n :], '/'))
      let at = stridx(row, ' ' . label . ' ')
      if at >= 0
        let first = cols[strchars(row[: at]) - 1]
        let last = cols[min([strchars(row[: at + strlen(label)]), len(cols)]) - 1]
        if m.screencol >= first && m.screencol <= last
          return b.bufnr
        endif
        break
      endif
    endfor
  endfor
  return 0
endfunction
nnoremap <silent> <expr> <LeftMouse> <SID>Click()
function! s:InsertClick() abort
  let w = getmousepos().winid
  return has_key(get(s:, 'ruler_info', {}), w) || has_key(get(s:, 'sticky_at', {}), w) ? "\<Esc>" . s:Click() : "\<LeftMouse>"
endfunction
inoremap <silent> <expr> <LeftMouse> <SID>InsertClick()
" in a terminal: a click on the tab bar opens that file, as in the editor (vim went to the next tab
" page); outside a file or branch list's popup, the list closes, as VSCode's (vim went to another
" tab page, the list left running hidden there: every other list then failed, E861)
function! s:TermClick() abort
  let m = getmousepos()
  if win_gettype() ==# 'popup'
    return m.winid == win_getid() ? "\<LeftMouse>" : "\<Esc>"
  endif
  if m.screenrow == 1 && !m.winid
    let k = s:Click()
    return k =~# '^:' ? "\<C-w>" . k : ''
  endif
  return "\<LeftMouse>"
endfunction
tnoremap <silent> <expr> <LeftMouse> <SID>TermClick()
" (and while selecting: the click there did nothing)
xnoremap <silent> <expr> <LeftMouse> <SID>InsertClick()
let g:NERDTreeMouseMode = 3
" a right click: the menu of what is there (autoload/vimzip/menu.vim); Shift+F10 at the cursor
function! s:RightClick(visual, mouse) abort
  let m = a:mouse ? getmousepos() : {'screenrow': screenrow(), 'screencol': screencol(), 'winid': win_getid(), 'line': line('.'), 'column': col('.')}
  if getcmdwintype() !=# '' || a:mouse && m.winid && win_gettype(m.winid) ==# 'popup'
    return
  endif
  if m.screenrow == 1 && !m.winid
    let b = s:TabAt(m)
    let items = !b ? [] : [['Close', '', {-> s:BufClose(b, '')}], ['Close the others', '', {-> VimzipCloseOthers(b)}], [],
          \ ['Copy its path', '', {-> [s:Copy(fnamemodify(bufname(b), ':p')), s:Say('Copied: ' . fnamemodify(bufname(b), ':p'))]}]]
    return vimzip#menu#Open(items, m.screenrow, m.screencol)
  endif
  if !m.winid || !m.line
    return
  endif
  let kind = getbufvar(winbufnr(m.winid), '&filetype')
  if getbufvar(winbufnr(m.winid), '&buftype') !=# '' && kind !=# 'nerdtree' && !(a:visual && m.winid == win_getid())
    return
  endif
  " (inside the selection it is about that, else about the place clicked)
  let [first, last] = [getpos("'<")[1 : 2], getpos("'>")[1 : 2]]
  let inside = a:visual && m.winid == win_getid() && (!a:mouse || m.line >= first[0] && m.line <= last[0]
        \ && (visualmode() ==# 'V' || (m.line > first[0] || m.column >= first[1]) && (m.line < last[0] || m.column <= last[1])))
  call win_gotoid(m.winid)
  if !inside
    call cursor(m.line, m.column)
  endif
  redraw
  call vimzip#menu#Open(kind ==# 'nerdtree' ? vimzip#menu#Tree() : vimzip#menu#Code(inside), m.screenrow, m.screencol)
endfunction
function! VimzipRightClick() abort
  call s:RightClick(0, 1)
endfunction
for [s:k, s:how] in [['<RightMouse>', 1], ['<S-F10>', 0]]
  execute 'nnoremap <silent>' s:k ':<C-u>call <SID>RightClick(0, ' . s:how . ')<CR>'
  execute 'inoremap <silent>' s:k '<Esc>:call <SID>RightClick(0, ' . s:how . ')<CR>'
  execute 'xnoremap <silent>' s:k ':<C-u>call <SID>RightClick(1, ' . s:how . ')<CR>'
endfor
" (from a terminal: over another window; in its own it is the program's)
tnoremap <silent> <expr> <RightMouse> win_gettype() ==# 'popup' <Bar><Bar> getmousepos().winid == win_getid() ? "\<lt>RightMouse>" : "\<lt>C-w>:call VimzipRightClick()\<lt>CR>"
for s:k in ['<RightDrag>', '<RightRelease>', '<2-RightMouse>', '<3-RightMouse>', '<4-RightMouse>']
  execute 'noremap <silent>' s:k '<Nop>'
  execute 'inoremap <silent>' s:k '<Nop>'
endfor
function! VimzipCloseOthers(...) abort
  let keep = a:0 ? a:1 : winbufnr(s:EditorWin())
  call s:Buf('buffer ' . keep)
  for b in filter(map(getbufinfo({'buflisted': 1}), 'v:val.bufnr'), 'v:val != keep && getbufvar(v:val, "&buftype") ==# ""')
    call s:BufClose(b, '')
  endfor
endfunction

" smooth scrolling with the mouse wheel or a touchpad (g:vimzip_smooth_scroll = 0: as vim does): the
" steps add up, and the window under the mouse moves a third of what is left every 16 ms. A
" touchpad's steps come unevenly (Konsole: 0 to 5 in a frame), and the text jumped 0 to 15 lines.
" (in Normal mode; popups, terminal windows, the other modes scroll as vim does)
let s:wheel = {}
let s:wheel_clock = reltime()
let s:wheel_last = [0, -1.0]
" (over the sticky lines, the git marks' ruler or the tree's line shown whole: the window under
" them; vim scrolled nothing there, a popup that cannot scroll)
function! s:WheelWin(w) abort
  if has_key(get(s:, 'sticky_at', {}), a:w)
    return s:sticky_at[a:w][0]
  elseif has_key(get(s:, 'ruler_info', {}), a:w)
    return s:ruler_info[a:w].win
  elseif a:w && a:w == get(s:, 'hover', 0) && exists('g:NERDTree') && g:NERDTree.IsOpen()
    return win_getid(g:NERDTree.GetWinNum())
  endif
  return a:w
endfunction
function! s:Wheel(lines, key) abort
  let under = getmousepos().winid
  let w = s:WheelWin(under)
  " (steps coming one after the other are for the window they began in, as in VSCode: a touchpad
  " goes on after the fingers leave it, and the pointer passing over the tree meanwhile scrolled
  " the tree too)
  let now = reltimefloat(reltime(s:wheel_clock))
  if s:wheel_last[0] && w != s:wheel_last[0] && now - s:wheel_last[1] < 0.3 && win_id2win(s:wheel_last[0])
    let w = s:wheel_last[0]
  endif
  let s:wheel_last = [w, now]
  if !get(g:, 'vimzip_smooth_scroll', 1) || !w || win_gettype(w) !=# ''
        \ || getbufvar(winbufnr(w), '&buftype') ==# 'terminal'
    if w != under && w && win_gettype(w) ==# '' && getbufvar(winbufnr(w), '&buftype') !=# 'terminal'
      " (vim would scroll what is under the pointer)
      call win_execute(w, 'normal! ' . abs(a:lines) . (a:lines > 0 ? "\<C-e>" : "\<C-y>"))
    else
      call feedkeys(a:key, 'n')
    endif
    return
  endif
  " (the other way: what was left of this one goes)
  let left = get(s:wheel, w, 0)
  let s:wheel[w] = (left * a:lines > 0 ? left : 0) + a:lines
  if get(s:, 'wheel_timer', -1) < 0
    let s:wheel_due = reltimefloat(reltime(s:wheel_clock))
    call s:WheelFrame(0)
  endif
endfunction
function! s:WheelFrame(timer) abort
  let s:wheel_timer = -1
  let start = reltimefloat(reltime(s:wheel_clock))
  for [id, n] in items(s:wheel)
    let w = str2nr(id)
    let step = (abs(n) + 2) / 3 * (n > 0 ? 1 : -1)
    let top = line('w0', w)
    if win_id2win(w)
      call win_execute(w, 'normal! ' . abs(step) . (step > 0 ? "\<C-e>" : "\<C-y>"))
      " the bracket colors and the sticky lines in the same frame: a moment later, they drew the
      " screen once more (a frame 66 ms instead of 16 at full speed)
      call s:Brackets(w)
      call s:Sticky(w)
      call s:AleNear(w, 0)
    endif
    " (at the end of the file, or the window gone: no more of it)
    let s:wheel[id] = win_id2win(w) && line('w0', w) != top ? n - step : 0
  endfor
  call filter(s:wheel, 'v:val != 0')
  " (the bar's line and column too, drawn in this frame)
  call s:BarRefresh('moved')
  if !empty(s:wheel)
    " (the next frame 16 ms after this one was due, not 16 ms after this one and the screen were
    " done: 20 ms; behind, 13 ms after this one: Konsole shows the screen 10 ms after output stops,
    " two frames closer than that were shown as one)
    let now = reltimefloat(reltime(s:wheel_clock))
    let s:wheel_due = s:wheel_due + 0.016 > start + 0.013 ? s:wheel_due + 0.016 : start + 0.013
    let s:wheel_timer = timer_start(max([1, float2nr(1000 * (s:wheel_due - now))]), function('s:WheelFrame'))
  endif
endfunction
nnoremap <silent> <ScrollWheelDown> <Cmd>call <SID>Wheel(3, "\<lt>ScrollWheelDown>")<CR>
nnoremap <silent> <ScrollWheelUp> <Cmd>call <SID>Wheel(-3, "\<lt>ScrollWheelUp>")<CR>
" while typing or selecting, as vim does, but over the sticky lines, the ruler or the tree's line
" too (nothing scrolled there)
function! s:WheelTyping(lines, key) abort
  let under = getmousepos().winid
  let w = s:WheelWin(under)
  if w != under && win_id2win(w)
    call win_execute(w, 'normal! ' . abs(a:lines) . (a:lines > 0 ? "\<C-e>" : "\<C-y>"))
  else
    call feedkeys(a:key, 'n')
  endif
endfunction
for s:m in ['i', 'v']
  execute s:m . 'noremap <silent> <ScrollWheelDown> <Cmd>call <SID>WheelTyping(3, "\<lt>ScrollWheelDown>")<CR>'
  execute s:m . 'noremap <silent> <ScrollWheelUp> <Cmd>call <SID>WheelTyping(-3, "\<lt>ScrollWheelUp>")<CR>'
endfor
" a touchpad's sideways steps (a swipe a little slanted sends them too): not the side panels, as in
" VSCode, whose lines are not wrapped: the tree went blank, its names scrolled out of sight
function! s:WheelSide(key) abort
  let w = getmousepos().winid
  if !w || index(['nerdtree', 'tagbar', 'vimziptimeline'], getbufvar(winbufnr(w), '&filetype')) < 0
    call feedkeys(a:key, 'n')
  endif
endfunction
for s:k in ['ScrollWheelLeft', 'ScrollWheelRight']
  for s:m in ['n', 'i', 'v']
    execute s:m . 'noremap <silent> <' . s:k . '> <Cmd>call <SID>WheelSide("\<lt>' . s:k . '>")<CR>'
  endfor
endfor

" One status bar for the whole screen (vim has no laststatus=3 as Neovim does).
" The status lines along the bottom edge together draw the bar for the current window: its
" left part in the leftmost one, its right part in the rightmost, plain bar in between.
" A window with another window below it gets a thin title row naming that lower window, like
" VSCode's panel headers (TIMELINE, TERMINAL, ...).
set laststatus=2 statusline=%!VimzipStatus()
" the bar may sit in another window's status line, so redraw them all as the cursor or mode changes
augroup vimzip_status
  autocmd!
  autocmd CursorMoved,CursorMovedI * call s:BarRefresh('moved')
  autocmd ModeChanged,WinEnter,BufEnter * call s:BarRefresh()
  autocmd TextChanged,TextChangedI * call s:BarRefresh('text')
  autocmd WinResized,VimResized * call s:BarRefresh()
  " ++nested: the tree stepping aside (or back) takes the timeline under it along
  autocmd VimResized * ++nested call s:Layout()
  " (once the popup is gone and vim is back in the window it was in)
  autocmd WinEnter * if get(s:, 'layout_later', 0) && win_gettype() !=# 'popup' && getcmdwintype() ==# ''
        \ | let s:layout_later = 0 | call timer_start(0, {-> s:Layout()}) | endif
  autocmd WinResized * call s:Resized()
augroup END
let s:modes = {'n': ['NORMAL', 'Normal'], 'i': ['INSERT', 'Insert'], 'R': ['REPLACE', 'Replace'],
  \ 'v': ['VISUAL', 'Visual'], 'V': ['V-LINE', 'Visual'], "\<C-v>": ['V-BLOCK', 'Visual'],
  \ 's': ['SELECT', 'Visual'], 'S': ['S-LINE', 'Visual'], "\<C-s>": ['S-BLOCK', 'Visual'], 'c': ['COMMAND', 'Normal'], 't': ['TERMINAL', 'Insert']}
let s:languages = {'c': 'C', 'cpp': 'C++', 'python': 'Python', 'sh': 'Shell Script', 'bash': 'Shell Script',
  \ 'zsh': 'Shell Script', 'make': 'Makefile', 'cmake': 'CMake', 'markdown': 'Markdown', 'vim': 'Vim Script',
  \ 'json': 'JSON', 'yaml': 'YAML', 'javascript': 'JavaScript', 'typescript': 'TypeScript', 'go': 'Go',
  \ 'rust': 'Rust', 'java': 'Java', 'lua': 'Lua', 'html': 'HTML', 'css': 'CSS', 'xml': 'XML', 'sql': 'SQL',
  \ 'dockerfile': 'Dockerfile', 'gitcommit': 'Git Commit', 'gitrebase': 'Git Rebase', 'gitignore': 'Ignore', 'text': 'Plain Text',
  \ 'cs': 'C#', 'php': 'PHP', 'typescriptreact': 'TypeScript JSX', 'javascriptreact': 'JavaScript JSX',
  \ 'objc': 'Objective-C', 'objcpp': 'Objective-C++', 'cuda': 'CUDA C++', 'toml': 'TOML', 'scss': 'SCSS',
  \ 'dosini': 'Ini', 'tex': 'LaTeX', 'gitconfig': 'Git Config', 'jsonc': 'JSON with Comments',
  \ 'vimzipimage': 'Image', 'vimzippdf': 'PDF', 'ocaml': 'OCaml', 'dosbatch': 'Batch', 'ps1': 'PowerShell', 'proto': 'Protocol Buffers',
  \ 'postscr': 'PostScript', 'systemverilog': 'SystemVerilog', 'vhdl': 'VHDL', 'sbt': 'Scala', 'bzl': 'Starlark', 'rst': 'reStructuredText',
  \ 'fsharp': 'F#', 'graphql': 'GraphQL', 'glsl': 'GLSL', 'hlsl': 'HLSL', 'wgsl': 'WGSL', 'gdscript': 'GDScript', 'csv': 'CSV', 'tsv': 'TSV',
  \ 'hcl': 'HCL', 'cue': 'CUE', 'dot': 'DOT', 'asm': 'Assembly', 'nasm': 'Assembly', 'asciidoc': 'AsciiDoc', 'conf': 'Config', 'json5': 'JSON5',
  \ 'dts': 'Device Tree', 'ld': 'Linker Script', 'llvm': 'LLVM IR', 'objdump': 'Object Dump', 'pyrex': 'Cython', 'rmd': 'R Markdown', 'jinja': 'Jinja',
  \ 'htmldjango': 'Django HTML', 'eruby': 'ERB', 'gomod': 'Go Module', 'gosum': 'Go Checksums', 'gowork': 'Go Work', 'gotmpl': 'Go Template',
  \ 'sshconfig': 'SSH Config', 'systemd': 'systemd', 'matlab': 'MATLAB', 'elm': 'Elm', 'awk': 'AWK', 'svg': 'SVG', 'less': 'Less', 'requirements': 'Pip Requirements'}
function! VimzipProblems(...) abort
  let b = a:0 ? a:1 : bufnr('')
  if getbufvar(b, '&buftype') !=# '' || !exists('g:loaded_ale') && string(s:later) !~# 'ale\.vim' | return '' | endif
  let c = ale#statusline#Count(b)
  let [e, w] = [c.error + c.style_error, c.total - c.error - c.style_error]
  " (and the last build's or test's, as in the list a click opens: a failed test beside "E 0")
  if !empty(s:build_problems)
    let there = map(filter(copy(s:ProblemItems()), 'v:val.bufnr == b'), 'v:val.type ==? "E"')
    let [e, w] = [count(there, 1), count(there, 0)]
  endif
  return printf('E %d  W %d', e, w)
endfunction
function! s:Title(w) abort
  let b = winbufnr(a:w)
  let ft = getbufvar(b, '&filetype')
  return ft ==# 'nerdtree' ? 'EXPLORER' : ft ==# 'vimziptimeline' ? 'TIMELINE' : ft ==# 'tagbar' ? 'OUTLINE' : ft ==# 'vimzipdebug' ? 'DEBUG'
        \ : b == get(s:, 'build', -1) ? (bufname(b) =~# '^Test: ' ? 'TEST' : 'BUILD')
        \ : b == get(s:, 'git_panel', -1) ? (bufname(b) =~# 'git pull' ? 'GIT PULL' : 'GIT PUSH')
        \ : getbufvar(b, '&buftype') ==# 'terminal'
        \   ? get({'gdb': 'DEBUGGER (gdb)', 'debugged-program': 'PROGRAM'}, bufname(b), 'TERMINAL')
        \ : getbufvar(b, '&buftype') ==# 'quickfix' ? (get(getwininfo(a:w)[0], 'loclist') ? 'LOCATION LIST'
        \   : get(getqflist({'context': 0}), 'context', '') is# 'vimzip_problems'
        \     ? 'PROBLEMS  ' . (getqflist({'size': 0}).size ?? 'none')
        \   : get(getqflist({'context': 0}), 'context', '') is# 'vimzip_uses' ? getqflist({'title': 0}).title : 'QUICKFIX')
        \ : bufname(b) ==# '[Replace]' ? 'REPLACE' : getbufvar(b, '&buftype') ==# 'help' ? 'HELP' : ft ==# 'man' ? 'MANUAL'
        \ : ft ==# 'fugitive' ? 'GIT' : ft ==# 'gitcommit' ? 'COMMIT MESSAGE'
        \ : (bufname(b) !=# '' ? fnamemodify(bufname(b), ':t') : '[No Name]') . (getbufvar(b, '&modified') ? ' +' : '')
endfunction
" the keys of a panel whose keys are its own (git's), after its title
let s:title_keys = {'fugitive': ['s stage', 'u unstage', '= diff', 'cc commit', 'X discard', 'Enter open', 'q close'],
      \ 'gitcommit': [':wq commit', ':q! cancel']}
" that title over the window with id u, as wide as it: over it may be several windows (the tree and
" a file), so this is the part above window w; no key is cut at an edge between two of them
function! s:TitleOver(w, u) abort
  let [row, first] = win_screenpos(a:u)
  let [above, col] = win_screenpos(a:w)
  let edges = []
  for n in range(1, winnr('$'))
    let [r, c] = win_screenpos(n)
    if r < row && c + winwidth(n) > first && r + winheight(n) >= above + winheight(a:w)
      call add(edges, c + winwidth(n))
    endif
  endfor
  let line = ' ' . s:Title(a:u) . ' '
  for key in s:title_keys[getbufvar(winbufnr(a:u), '&filetype')]
    let at = first + len(line) + 2
    for e in sort(copy(edges), 'n')
      if at <= e && e <= at + len(key)
        let at = e + 2
      endif
    endfor
    if at + len(key) > first + winwidth(a:u)
      break
    endif
    let line .= repeat(' ', at - first - len(line)) . key
  endfor
  return strpart(line, max([0, col - first]), winwidth(a:w))
endfunction
function! s:Esc(text) abort
  return substitute(a:text, '%', '%%', 'g')
endfunction
" the editor the bar describes: the current window, or the last file window when a panel has focus
" (a %! expression runs in the current window's context, so read everything through this id)
function! s:EditorWin() abort
  if &buftype ==# ''
    let s:editor = win_getid()
  endif
  let e = get(s:, 'editor', 0)
  if win_id2win(e) && getbufvar(winbufnr(e), '&buftype') ==# ''
    return e
  endif
  let files = filter(range(1, winnr('$')), 'getbufvar(winbufnr(v:val), "&buftype") ==# ""')
  return empty(files) ? 0 : win_getid(files[0])
endfunction
" the window's status line is on the screen's last row (a winbar, like the debugger's, adds a row)
" (no window under it; not getwininfo(), which lays out the window's lines: 11 ms each in a long one)
function! s:AtBottom(w) abort
  let [row, col] = win_screenpos(a:w)
  let right = col + winwidth(a:w)
  for n in range(1, winnr('$'))
    let [r, c] = win_screenpos(n)
    if r > row && c < right && c + winwidth(n) > col
      return 0
    endif
  endfor
  return 1
endfunction
" the window that starts right under this one's status line, in the same column (or, with its
" keys in the title, around it)
function! s:Below(w) abort
  let [row, col] = win_screenpos(a:w)
  let [below, top] = [0, &lines]
  for n in range(1, winnr('$'))
    let [r, c] = win_screenpos(n)
    if r > row && r < top && (c == col || c < col && col < c + winwidth(n)
          \ && has_key(s:title_keys, getbufvar(winbufnr(n), '&filetype')))
      let [below, top] = [win_getid(n), r]
    endif
  endfor
  return below
endfunction
function! VimzipStatus() abort
  " (asked for two or three times for one key, for each window: once is enough)
  let w = g:statusline_winid
  if !s:BarKept()
    return s:Status(w)
  endif
  if !has_key(s:bar_drawn, w)
    let s:bar_drawn[w] = s:Status(w)
  endif
  return s:bar_drawn[w]
endfunction
function! s:BarKept() abort
  return exists('s:bar_drawn') && reltimefloat(reltime(s:bar_time)) < 0.05
endfunction
function! s:Status(w) abort
  let w = a:w
  let [row, col] = win_screenpos(w)
  if !s:AtBottom(w)
    " a title row is the header of the window below it, like VSCode's panel headers on top
    let below = s:Below(w)
    if below && has_key(s:title_keys, getbufvar(winbufnr(below), '&filetype'))
      return '%#VimzipTitle#' . s:Esc(s:TitleOver(w, below))
    endif
    " (two panels side by side under it: a title over each)
    let line = ' ' . (below ? s:Title(below) : '')
    for n in range(1, winnr('$'))
      let [r, c] = win_screenpos(n)
      if c > col && c < col + winwidth(w) && r == row + winheight(w) + 1 + !empty(getwininfo(w)[0].winbar)
        let line .= repeat(' ', c - col - strwidth(line)) . ' ' . s:Title(win_getid(n))
      endif
    endfor
    return '%#VimzipTitle#' . s:Esc(line)
  endif
  " this window's columns of the bar
  let [first, last] = [col, col + winwidth(w) - 1]
  let out = '%#VimzipBar#'
  let pos = first
  for [x, cells, group] in s:BarLayout()
    let [start, stop] = [max([x, first]), min([x + len(cells) - 1, last])]
    if start <= stop
      let part = cells[start - x : stop - x]
      " half of a wide character cut off by the window's edge
      if part[0] ==# '' | let part[0] = ' ' | endif
      if get(cells, stop - x + 1, 'x') ==# '' | let part[-1] = ' ' | endif
      let click = !has('statusline_click') ? '' : group ==# 'VimzipBarProblems' ? '%[VimzipProblemsClick]'
            \ : group ==# 'VimzipBarBranch' ? '%[VimzipBranchClick]' : ''
      let unclick = click !=# '' ? '%[]' : ''
      let out .= repeat(' ', start - pos) . click . '%#' . group . '#' . s:Esc(join(part, '')) . '%#VimzipBar#' . unclick
      let pos = stop + 1
    endif
  endfor
  " pad to the window's edge ourselves: vim would fill with 'fillchars' (set to a bar letter, see s:BarJoins)
  return out . repeat(' ', last - pos + 1)
endfunction

" the bar laid out for the whole screen width: [[column, text, group], ...]
" Items are lists of screen cells (a wide character such as Hangul is the character and an empty
" second cell), so each window can cut out exactly its columns.
function! s:BarCells(x, text, joins) abort
  if a:text !~# '[^ -~]'
    return split(a:text, '\zs')  " plain ASCII: one cell per character
  endif
  let cells = []
  for ch in split(a:text, '\zs')
    if strwidth(ch) == 2
      " the cell where two status lines meet holds one narrow character: move a wide one past it
      while index(a:joins, a:x + len(cells)) >= 0 || index(a:joins, a:x + len(cells) + 1) >= 0
        call add(cells, ' ')
      endwhile
      call extend(cells, [ch, ''])
    else
      call add(cells, strwidth(ch) == 1 ? ch : '?')
    endif
  endfor
  return cells
endfunction
" the branch, read from git's HEAD file (kept until it changes): FugitiveHead() loads all of
" fugitive (7 ms at start) and took 0.7 ms for each of the status line's many redraws
let s:heads = {}
function! s:Head(b) abort
  let dir = exists('*FugitiveActualDir') ? FugitiveActualDir(a:b) : ''
  if dir ==# ''
    return ''
  endif
  let f = dir . '/HEAD'
  if !filereadable(f)
    return ''
  endif
  let stamp = [getftime(f), getfsize(f)]
  let known = get(s:heads, dir, [[], ''])
  if known[0] ==# stamp
    return known[1]
  endif
  let line = get(readfile(f, '', 1), 0, '')
  " (a detached HEAD: its commit, short, as VSCode shows)
  let head = line =~# '^ref: refs/heads/' ? line[16 :] : line =~# '^ref: ' ? line[5 :] : line[: 6]
  let s:heads[dir] = [stamp, head]
  return head
endfunction
" the cursor's column as VSCode counts it: a tab to the next stop, any letter 1 (virtcol() gave 2 on
" a Hangul letter at the line's start, and a tab's end; it also took 90 ms deep in a 6 MB line)
function! s:BarCol(win, buf, ts) abort
  let c = col('.', a:win)
  let before = c > 2000 ? '' : strpart(get(getbufline(a:buf, line('.', a:win)), 0, ''), 0, c - 1)
  if before !~# '[^\x20-\x7e]'
    return c
  endif
  let n = 0
  for ch in split(before, '\zs')
    let n += ch ==# "\t" ? a:ts - n % a:ts : 1
  endfor
  return n + 1
endfunction
function! s:BarLayout() abort
  if exists('s:bar_now') && (!exists('s:bar_drawn') || s:BarKept())
    return s:bar_now  " computed once per key for all the status lines (see s:BarRefresh)
  endif
  let joins = []
  for n in range(1, winnr('$'))
    let j = win_screenpos(n)[1] + winwidth(n)
    if j <= &columns && s:AtBottom(win_getid(n))
      call add(joins, j)
    endif
  endfor
  let e = s:EditorWin()
  let b = e ? winbufnr(e) : bufnr('')
  " (r: Press ENTER, where a check that ends meanwhile draws the bar: it said R, also afterwards)
  let [name, group] = get(s:modes, mode() ==# 'r' ? 'n' : mode(), [toupper(mode()), 'Normal'])
  let placed = [[1, s:BarCells(1, ' ' . name . ' ', joins), 'VimzipMode' . group]]
  let x = len(placed[0][1]) + 3
  for item in [s:Head(b), VimzipProblems(b)]
    if item !=# ''
      " (clicked: the branch switches branch, E / W opens the problems)
      call add(placed, [x, s:BarCells(x, item, joins), item =~# '^E \d' ? 'VimzipBarProblems' : 'VimzipBarBranch'])
      let x += len(placed[-1][1]) + 2
    endif
  endfor
  if !e
    return placed
  endif
  let [et, sw, ts] = [getbufvar(b, '&expandtab'), getbufvar(b, '&shiftwidth'), getbufvar(b, '&tabstop')]
  let [fenc, ff, ft] = [getbufvar(b, '&fileencoding'), getbufvar(b, '&fileformat'), getbufvar(b, '&filetype')]
  let items = [printf('Ln %d, Col %d', line('.', e), s:BarCol(e, b, ts)),
        \ et ? 'Spaces: ' . (sw ? sw : ts) : 'Tab Size: ' . ts,
        \ toupper(fenc !=# '' ? fenc : &encoding),
        \ get({'unix': 'LF', 'dos': 'CRLF', 'mac': 'CR'}, ff, ff),
        \ ft ==# '' ? 'Plain Text' : get(s:languages, ft, toupper(ft[0]) . ft[1:])]
  if !empty(getbufvar(b, 'vimzip_view'))
    let items[1 : 3] = ['', '', '']  " a picture or PDF: no indent, encoding or line endings
  endif
  " right-aligned with one space at the end; drop the least useful items first when short of room
  for drop in [0, 1, 2, 3, 4]
    if drop
      let items[drop] = ''
      if drop == 2 | let items[3] = '' | endif
    endif
    let right = join(filter(copy(items), 'v:val !=# ""'), '  ')
    let at = &columns - strwidth(right)
    if at > x
      return placed + [[at, s:BarCells(at, right, []), 'VimzipBar']]
    endif
  endfor
  return placed
endfunction

" vim draws the cell where two bottom status lines meet itself, with 'fillchars' stl/stlnc:
" set that window-locally to the bar's character there so the bar reads as one line
function! s:BarJoins() abort
  let layout = s:BarLayout()
  for n in range(1, winnr('$'))
    let [r, c] = win_screenpos(n)
    let j = c + winwidth(n)
    if !s:AtBottom(win_getid(n)) || j > &columns
      " not on the bottom edge (any more): back to the global value
      if getwinvar(n, '&fillchars') !=# &g:fillchars
        call setwinvar(n, '&fillchars', '')
      endif
      continue
    endif
    let ch = ' '
    for [x, cells, _] in layout
      if j >= x && j < x + len(cells)
        let ch = cells[j - x]
      endif
    endfor
    " (a comma as its code: the option's own separator; "Ln 1  Col 1" read there)
    let ch = ch ==# ',' ? '\x2c' : ch ==# '\' ? '\x5c' : ch =~# '^$\|[[:cntrl:]]' || strwidth(ch) != 1 ? ' ' : ch
    let fcs = substitute(&g:fillchars, ',\=stl\(nc\)\=:[^,]*', '', 'g') . ',stl:' . ch . ',stlnc:' . ch
    " (the option itself: opening a file brings back the one its last window had, and the bar read
    " "S aces: 4" beside a diff)
    if getwinvar(n, '&fillchars') !=# fcs
      call setwinvar(n, '&fillchars', fcs)
    endif
  endfor
endfunction
function! s:BarRefresh(...) abort
  " (while vim starts, the session and the tree opening asked 7 times: once, when it has started)
  if !get(s:, 'bar_on', 0)
    return
  endif
  " (a key that changed the text moved the cursor first: that is laid out already)
  if a:0 == 0 || a:1 !=# 'text' || !s:BarKept()
    unlet! s:bar_now
  endif
  unlet! s:bar_drawn
  let s:bar_now = s:BarLayout()
  " (the cursor moved, the bar as it was: not drawn again. A wheel's frame moves the cursor, and
  " drew the bar and the window edges a moment after it, which Konsole waited for: 30 frames a second)
  if a:0
    let [s:bar_time, s:bar_drawn] = [reltime(), {}]
  endif
  if a:0 && a:1 ==# 'moved' && s:bar_now ==# get(s:, 'bar_shown', [])
    return
  endif
  let s:bar_shown = s:bar_now
  call s:BarJoins()
  " mark every status line for the next screen update: :redrawstatus! updates the whole screen now,
  " once more per event (0.4 s each in a 6 MB minified line)
  let &g:statusline = &g:statusline
  " (kept for the drawing that comes right after these events, for a moment; others, as BufEnter, come
  " before a file's type is known)
  if !a:0
    unlet! s:bar_now
  endif
endfunction

" ─── windows, tabs and quitting ──────────────────────────────────────────────────────────────────
" switch/close buffers without touching the tree or terminal windows
" the place on this line of a list (problems, search results) beside or below the editor
function! s:QfEmpty() abort
  return get(getwininfo(win_getid())[0], 'loclist') ? getloclist(0, {'size': 0}).size == 0
        \ : getqflist({'size': 0}).size == 0
endfunction
function! s:QfOpen(how) abort
  let loc = getwininfo(win_getid())[0].loclist
  let items = loc ? getloclist(0) : getqflist()
  let it = get(items, line('.') - 1, {})
  if !get(it, 'bufnr', 0)
    return
  endif
  if !loc
    call setqflist([], 'a', {'idx': line('.')})
  endif
  call s:EditWin()
  execute a:how
  execute 'buffer' it.bufnr
  call cursor(it.lnum, max([1, it.col]))
  normal! zvzz
endfunction
function! s:EditWin() abort
  if &buftype !=# '' || exists('b:NERDTree')
    let e = s:EditorWin()
    if e
      call win_gotoid(e)
    else
      wincmd p
      " (not one whose buffer is fixed, fugitive's blame beside :GV's log: Tab, Space fS... gave
      " E1513 there)
      if &winfixbuf
        let free = filter(range(1, winnr('$')), '!getwinvar(v:val, "&winfixbuf")')
        if !empty(free)
          execute free[0] 'wincmd w'
        endif
      endif
    endif
  endif
endfunction
" when a window closes (a terminal exits, a split is closed) and vim lands in a side panel,
" go back to the editor
" (not out of a tree that has just taken the place of the closed one: :NERDTree dir with a tree open)
function! s:AfterClose(closed) abort
  if index(['nerdtree', 'tagbar', 'vimziptimeline'], &filetype) >= 0 && mode() ==# 'n' && &filetype !=# a:closed
    call s:EditWin()
  endif
  " (only side panels left, Ctrl+w o in one: a file shown again beside them, as after the last
  " file's window closed)
  call s:QuitIfOnlyPanels()
  if get(s:, 'tree_hidden', 0)
    call s:Layout()
  endif
endfunction
" the buffer of this file, or -1: bufnr() and bufwinid() take a name as a pattern, so [id].tsx was
" found as i.tsx when that was open too (and the project replace changed that one)
function! s:BufOf(file) abort
  let path = fnamemodify(a:file, ':p')
  let b = bufnr(path)
  if b > 0 && fnamemodify(bufname(b), ':p') ==# path
    return b
  endif
  return get(map(filter(getbufinfo(), 'v:val.name ==# path'), 'v:val.bufnr'), 0, -1)
endfunction
function! s:Buf(cmd) abort
  call s:EditWin()
  " (in a commit message with text in it, which vim does not leave: E37 and Press ENTER, or a file picked
  " and not opened; the lists open it in the window beside)
  if &modified && &bufhidden ==# 'wipe'
    let other = filter(range(1, winnr('$')), 'getwinvar(v:val, "&buftype") ==# "" && v:val != winnr()')
    if a:cmd =~# '^b' || empty(other)
      return s:NotSaved(bufnr(''))
    endif
    execute other[0] 'wincmd w'
  endif
  execute a:cmd
endfunction
function! s:CloseBuf() abort
  call s:EditWin()
  call s:BufClose(bufnr(''), '')
endfunction
" can :w! write it: a file of one's own, or one in a folder that can be written (vim puts a new file in its
" place). For /etc/hosts it was offered, and failed (E212)
function! s:CanForce(name) abort
  let f = fnamemodify(a:name, ':p')
  if f =~# '^\a\+://' || filewritable(f) || filewritable(fnamemodify(f, ':h')) == 2
    return 1
  endif
  call system('test -O ' . shellescape(f))
  return !v:shell_error
endfunction
" why a tab cannot close: changes that were not saved, and how to save or drop them
function! s:NotSaved(b, ...) abort
  let drop = a:0 ? a:1 : ':q!'
  let name = bufname(a:b)
  if name !=# '' && s:Handed(a:b)
    let ft = getbufvar(a:b, '&filetype')
    let commit = ft =~# 'commit$\|^svn$'
    " (bash runs a command left as it was, git add -p stages the hunk: not cancelled)
    call s:Say((ft ==# 'gitrebase' ? 'The rebase list' : commit ? 'The commit message' : fnamemodify(name, ':t'))
          \ . ' is not saved: :wq goes on with it, :q! ' . (commit ? 'cancels it' : 'leaves it as it was'), 'WarningMsg')
  elseif name ==# ''
    call s:Say('No write since last change (Ctrl+s to save, ' . drop . ' to discard)', 'ErrorMsg')
  elseif getbufvar(a:b, '&readonly') || !filewritable(name) && filereadable(name)
    call s:Say(fnamemodify(name, ':t') . (s:CanForce(name) ? ' is read-only: changes not saved (:w! to save anyway, '
          \ : ' is not yours to write: changes not saved (:w !sudo tee %:S saves it as root, ') . drop . ' to discard)', 'ErrorMsg')
  else
    let bad = s:NotInEncoding(a:b)
    call s:Say(fnamemodify(name, ':t') . ': changes not saved ('
          \ . (bad ==# '' ? get(g:, 'vimzip_autosave', 1) ? ':w to retry, ' : 'Ctrl+s to save, ' : bad . ': Ctrl+s saves it as UTF-8, ') . drop . ' to discard)', 'ErrorMsg')
  endif
endfunction
" close a tab (buffer): every window showing it shows another tab first, or one empty tab, since
" :bdelete closes those windows (the same file open in two splits lost one of them)
function! s:OtherTabs(b) abort
  return !empty(filter(getbufinfo({'buflisted': 1}), 'v:val.bufnr != a:b'))
endfunction
function! s:BufClose(b, bang) abort
  if a:bang ==# '' && a:b == bufnr('') && expand('%') !=# ''
    call s:AutoSave()
  endif
  if a:bang ==# '' && getbufvar(a:b, '&modified')
    " (one that cannot be saved: no name, read-only; :bdelete refused it silently, its tab stayed)
    call s:NotSaved(a:b)
    return
  endif
  let blank = -1
  for w in win_findbuf(a:b)
    if s:OtherTabs(a:b)
      " (a version from git, no tab itself: back to the file it was opened from)
      call win_execute(w, buflisted(a:b) ? 'bprevious' : 'execute buflisted(bufnr("#")) ? "buffer #" : "bprevious"')
    elseif blank < 0
      call win_execute(w, 'enew')
      let blank = winbufnr(w)
    else
      call win_execute(w, 'buffer ' . blank)
    endif
  endfor
  execute 'silent! bdelete' . a:bang a:b
endfunction

" :q closes the current tab (buffer) like VSCode while other tabs are open; the last one quits.
" Splits and special windows (tree, terminal, help, ...) keep the usual :q.
function! s:Quit(bang) abort
  if get(s:tl, 'viewing', 0) && (&diff || bufname('') =~# '^fugitive://')
    call s:TimelineCloseDiff()  " :q in a timeline comparison goes back to the file, like q
    return
  endif
  if &buftype ==# '' && !a:bang && expand('%') !=# ''
    call s:AutoSave()  " (changed less than a second ago: "changes not saved" it said)
  endif
  let editwins = len(filter(range(1, winnr('$')), 'getwinvar(v:val, "&buftype") ==# ""'))
  " (or one that cannot stay hidden, a commit message being written: :quit stopped at "E37: No
  " write since last change" and Press ENTER)
  if &buftype ==# '' && &modified && !a:bang && (editwins < 2
        \ || len(win_findbuf(bufnr(''))) < 2 && (!&hidden || &bufhidden =~# '^\%(wipe\|delete\|unload\)$'))
    " an unsaved buffer (named ones are saved automatically, unless read-only): closing its only
    " window would leave vim with just the panels
    call s:NotSaved(bufnr(''))
    return
  endif
  if &buftype ==# '' && a:bang
    setlocal nomodified  " discard: keep autosave (on leaving the buffer) from writing it
  endif
  if &buftype ==# '' && editwins < 2 && tabpagenr('$') > 1
    " the last file of one of vim's tab pages (:tabnew): that tab page closes (and an empty
    " buffer it had leaves no empty tab behind)
    let bufs = tabpagebuflist()
    execute 'tabclose' . (a:bang ? '!' : '')
    for b in bufs
      if bufname(b) ==# '' && getbufvar(b, '&buftype') ==# '' && !getbufvar(b, '&modified') && empty(win_findbuf(b))
        execute 'silent! bwipeout' b
      endif
    endfor
    return
  endif
  if &buftype !=# '' || editwins > 1 || !s:OtherTabs(bufnr(''))
    let s:quitting = &buftype ==# '' && editwins < 2  " the last file: leave vim
    execute 'quit' . (a:bang ? '!' : '')
    return
  endif
  call s:BufClose(bufnr(''), a:bang ? '!' : '')
  redrawtabline
endfunction
" :qa saves what the autosave had not yet, and shows the file that cannot be saved, with one line on
" how to go on (E37, E162 and Press ENTER it was, whichever file it was about)
function! s:QuitAll(bang) abort
  if !a:bang
    if &buftype ==# '' && expand('%') !=# ''
      call s:AutoSave()
    endif
    let left = filter(getbufinfo({'bufmodified': 1}), 'index(["", "acwrite"], getbufvar(v:val.bufnr, "&buftype")) >= 0')
    if !empty(left)
      let b = index(map(copy(left), 'v:val.bufnr'), bufnr('')) >= 0 ? bufnr('') : left[0].bufnr
      if b != bufnr('')
        call s:EditWin()
        execute 'silent! buffer' b
      endif
      call s:NotSaved(b, ':qa!')
      return
    endif
  endif
  execute 'qall' . (a:bang ? '!' : '')
endfunction
command! -bang VimzipQuitAll call s:QuitAll(<bang>0)
command! -bang VimzipWriteQuitAll silent! wall | call s:QuitAll(<bang>0)
" (echo: the command :q stands for stayed on the line below, ":VimzipQuit")
command! -bang VimzipQuit echo "" | call s:Quit(<bang>0)
" (a new file with no name is asked for one, as Ctrl+s does: "E32: No file name" it was)
function! s:NoName() abort
  return &buftype ==# '' && bufname('') ==# '' && &modified
endfunction
function! s:WriteQuit(bang) abort
  if s:NoName()
    call s:Save()
    if s:NoName()
      return
    endif
  endif
  try
    execute 'update' . (a:bang ? '!' : '')
  catch
    call s:Say(substitute(v:exception, '^Vim(\a\+):', '', ''), 'ErrorMsg')
    return
  endtry
  call s:Quit(a:bang)
endfunction
command! -bang VimzipWriteQuit call s:WriteQuit(<bang>0)
command! VimzipWrite call s:Save()
cnoreabbrev <expr> w getcmdtype() ==# ':' && getcmdline() ==# 'w' && <SID>NoName() ? 'VimzipWrite' : 'w'
nnoremap <silent> <C-w>q :<C-u>VimzipQuit<CR>
nnoremap <silent> <C-w><C-q> :<C-u>VimzipQuit<CR>
nnoremap <silent> <C-w>c :<C-u>VimzipQuit<CR>
nnoremap <silent> ZZ :<C-u>VimzipWriteQuit<CR>
nnoremap <silent> ZQ :<C-u>VimzipQuit!<CR>
cnoreabbrev <expr> q getcmdtype() ==# ':' && getcmdline() ==# 'q' ? 'VimzipQuit' : 'q'
cnoreabbrev <expr> wq getcmdtype() ==# ':' && getcmdline() ==# 'wq' ? 'VimzipWriteQuit' : 'wq'
for [s:k, s:c] in [['qa', 'VimzipQuitAll'], ['qall', 'VimzipQuitAll'], ['wqa', 'VimzipWriteQuitAll'],
      \ ['wqall', 'VimzipWriteQuitAll'], ['xa', 'VimzipWriteQuitAll'], ['xall', 'VimzipWriteQuitAll']]
  execute printf('cnoreabbrev <expr> %s getcmdtype() ==# ":" && getcmdline() ==# "%s" ? "%s" : "%s"', s:k, s:k, s:c, s:k)
endfor
cnoreabbrev <expr> x getcmdtype() ==# ':' && getcmdline() ==# 'x' ? 'VimzipWriteQuit' : 'x'

" ─── panels: terminal, AI agent, sizes ───────────────────────────────────────────────────────────
" bottom terminal panel
" a panel's window hidden, its terminal still running; the only window left (the others closed):
" the file before in it, as :hide could not (E444)
function! s:HidePanel(w) abort
  if winnr('$') > 1 || tabpagenr('$') > 1
    execute a:w . 'hide'
    return
  endif
  let files = filter(getbufinfo({'buflisted': 1}), 'v:val.name !=# "" && getbufvar(v:val.bufnr, "&buftype") ==# ""')
  if empty(files)
    enew
  else
    execute 'buffer' sort(files, {a, b -> b.lastused - a.lastused})[0].bufnr
  endif
endfunction
" a terminal closed while in Normal mode (Ctrl+w N, to copy) and opened again: ready to type in, as
" a new one. It came back in Normal mode, and the first letter typed was lost
function! s:TermResume() abort
  if term_getstatus(bufnr('')) =~# 'normal'
    normal! i
  endif
endfunction
" where a panel at the bottom opens: beside the one there (terminal, build), not over it, which left the
" code a few lines
function! s:Bottom(buf, vertical, under) abort
  let w = bufwinid(a:buf)
  if w > 0 && winwidth(w) >= 80
    call win_gotoid(w)
    return a:vertical
  endif
  return a:under
endfunction
" on a low screen the terminal and the build give their place to the debugger or the problems, and come back
" (each brings back what it put away itself: closing the problems does not end the debugger's)
let s:put_away = {}
augroup vimzip_bottom
  autocmd!
augroup END
function! VimzipBottomAway(who) abort
  if &lines >= 45
    return
  endif
  let from = win_getid()
  for b in [get(s:, 'term', -1), get(s:, 'build', -1)]
    let w = bufwinnr(b)
    if w > 0 && winnr('$') > 1 && win_getid(w) != from
      let s:put_away[a:who] = add(get(s:put_away, a:who, []), b)
      execute w . 'hide'
    endif
  endfor
  call win_gotoid(from)
endfunction
function! VimzipBottomBack(who) abort
  let away = has_key(s:put_away, a:who) ? remove(s:put_away, a:who) : []
  let from = win_getid()
  for b in filter(uniq(sort(away)), 'bufexists(v:val) && bufwinid(v:val) < 0')
    if b == get(s:, 'term', -1)
      call s:ToggleTerm()
    elseif b == get(s:, 'build', -1) && s:Split('silent ' . s:Bottom(get(s:, 'term', -1), 'rightbelow vertical', 'botright') . ' sbuffer ' . b)
      setlocal winfixheight
      let s:set[win_getid()] = winheight(0)
      call s:Layout()
    endif
    call win_gotoid(from)
  endfor
endfunction
function! s:ToggleTerm() abort
  let t = get(s:, 'term', -1)
  let w = bufwinnr(t)
  if w > 0
    call s:HidePanel(w)
    call win_gotoid(get(s:, 'term_from', 0))
    return
  endif
  call s:EditWin()
  let s:term_from = win_getid()
  if bufexists(t) && term_getstatus(t) =~# 'running'
    if !s:Split('silent ' . s:Bottom(get(s:, 'build', -1), 'leftabove vertical', 'botright') . ' sbuffer ' . t)
      return
    endif
    execute 'resize' s:PanelSize('term')
    call s:TermResume()
  else
    if !s:Split(s:Bottom(get(s:, 'build', -1), 'leftabove vertical terminal', 'botright terminal ++rows=' . s:PanelSize('term')) . ' ++kill=hup ++close ' . s:own_shell)
      return
    endif
    call s:TermKeys()
    let s:term = bufnr('')
  endif
  setlocal winfixheight
  let s:set[win_getid()] = winheight(0)
  call s:Layout()  " the split took rows from the windows above (the timeline): give them back
endfunction

" AI agent on the right (Ctrl+Alt+I / Space a): g:vimzip_ai, $VIMZIP_AI, or the first agent CLI found
function! s:ToggleAi() abort
  let t = get(s:, 'ai', -1)
  let w = bufwinnr(t)
  if w > 0
    call s:HidePanel(w)
    call win_gotoid(get(s:, 'ai_from', 0))
    call s:Layout()
    return
  endif
  let cmd = get(g:, 'vimzip_ai', '')
  let cmd = cmd ==# '' ? $VIMZIP_AI : cmd
  if cmd ==# ''
    let cmd = get(filter(['claude', 'codex', 'gemini', 'aider', 'opencode'], 'executable(v:val)'), 0, '')
  endif
  if cmd ==# '' && !bufexists(t)
    call s:Say('No AI agent found. Type its command at "Agent" in the settings (Space ,)', 'WarningMsg')
    return
  endif
  call s:EditWin()
  let s:ai_from = win_getid()
  call s:Layout('ai')
  let width = s:PanelWidths('ai').ai
  if bufexists(t) && term_getstatus(t) =~# 'running'
    if !s:Split('silent botright vertical sbuffer ' . t)
      call s:Layout()
      return
    endif
    call s:TermResume()
    execute 'vertical resize' width
  else
    if !s:Split('botright vertical ' . width . 'new')
      call s:Layout()
      return
    endif
    let blank = bufnr('')
    " (closed when the agent is done; one that failed, not installed or a mistyped name, stays to
    " say why: it went as soon as it came, with nothing said)
    let buf = -1  " (there before the lambda, which then sees it set)
    let buf = term_start([s:own_shell ?? &shell, &shellcmdflag, cmd], {'curwin': 1, 'term_kill': 'hup', 'term_name': 'AI: ' . cmd,
          \ 'out_cb': {_, msg -> vimzip#ai#output(buf, msg)},
          \ 'exit_cb': {_, status -> timer_start(100, {-> s:AiDone(buf, status)})}})
    if bufexists(t) && t != buf
      execute 'silent! bwipeout!' t
    endif
    let s:ai = buf
    if bufexists(blank) && blank != s:ai
      execute 'silent! bwipeout' blank
    endif
  endif
  setlocal winfixwidth
  call s:Layout()
endfunction
function! s:AiDone(buf, status) abort
  call vimzip#ai#gone(a:buf)
  if !bufexists(a:buf)
    return
  endif
  if a:status == 0
    execute 'silent! bwipeout!' a:buf
    call s:Layout()
  else
    call s:Say('The AI agent stopped (exit ' . a:status . '): see the panel on the right (Space a closes it)', 'WarningMsg')
  endif
endfunction
" Space a on a selection, Space ci on the line: into the agent's prompt, with its place and problems
" (autoload/vimzip/ai.vim); the panel is opened, and the agent started, where it is not yet
function! s:AiSend(selected) abort
  if get(g:, 'vimzip_ai_send', 'code') is 0
    if a:selected
      call s:ToggleAi()
    else
      call s:Say('Sending code to the AI agent is off (Space ,)', 'WarningMsg')
    endif
    return
  endif
  let b = bufnr('')
  if b == get(s:, 'ai', -1)
    call s:Say('This is the AI agent''s own panel: select in a file', 'WarningMsg')
    return
  endif
  let [first, last] = a:selected ? [line("'<"), line("'>")] : [line('.'), line('.')]
  let file = &buftype ==# '' && bufname(b) !=# '' && bufname(b) !~# '^\a\+://' ? fnamemodify(bufname(b), ':p') : ''
  let from = {'file': file, 'first': first, 'last': last, 'filetype': &filetype, 'modified': &modified || !filereadable(file),
        \ 'lines': a:selected ? s:SelectedLines() : [getline('.')],
        \ 'problems': get(g:, 'vimzip_ai_problems', 1) && file !=# ''
        \   ? filter(s:ProblemItems(), 'get(v:val, "bufnr", 0) == b && v:val.lnum >= first && v:val.lnum <= last') : []}
  if match(from.lines, '\S') < 0
    call s:Say('Nothing to send: ' . (a:selected ? 'the selection' : 'this line') . ' is empty')
    return
  endif
  let here = win_getid()
  let old = get(s:, 'ai', -1)
  let running = bufexists(old) && term_getstatus(old) =~# 'running'
  if bufwinnr(old) > 0 && running
    call win_gotoid(bufwinid(old))
    call s:TermResume()
  else
    " (one that failed is still shown: closed first, then a new one)
    if bufwinnr(old) > 0
      call s:ToggleAi()
    endif
    call s:ToggleAi()
  endif
  let t = get(s:, 'ai', -1)
  if bufwinnr(t) < 0 || term_getstatus(t) !~# 'running'
    return
  endif
  let [text, said] = vimzip#ai#text(from, s:TermCwd(t))
  if text ==# '' || !get(g:, 'vimzip_ai_focus', 1)
    call win_gotoid(here)
  endif
  if text ==# ''
    call s:Say(said, 'WarningMsg')
  else
    call vimzip#ai#paste(t, text, said, !running)
  endif
endfunction

" Panel sizes: the size you gave a panel (dragging its edge, Ctrl+w < >) is kept, otherwise a
" default that follows the screen. Side panels shrink on small screens so the editor keeps 40
" columns (on a very narrow one the tree steps aside until there is room again). Runs on resize,
" panel toggles and when windows open or close; Ctrl+w = goes back to the defaults.
let s:pref = {}
let s:set = {}
function! s:Kind(n) abort
  let b = winbufnr(a:n)
  let ft = getbufvar(b, '&filetype')
  return ft ==# 'nerdtree' ? 'tree' : ft ==# 'tagbar' ? 'tagbar' : ft ==# 'vimziptimeline' ? 'timeline'
        \ : b == get(s:, 'ai', -1) ? 'ai'
        \ : index([get(s:, 'term', -1), get(s:, 'build', -1), get(s:, 'git_panel', -1)], b) >= 0 ? 'term' : ''
endfunction
function! s:PanelSize(kind) abort
  let default = {'tree': min([30, max([20, &columns / 4])]), 'tagbar': min([40, max([24, &columns * 3 / 10])]),
        \ 'ai': min([100, max([30, &columns * 2 / 5])]), 'term': max([6, (&lines - 4) * 3 / 10]),
        \ 'timeline': max([6, (&lines - &cmdheight - 3) * 2 / 5])}[a:kind]
  let most = a:kind ==# 'term' || a:kind ==# 'timeline' ? (&lines - 4) * 2 / 3
        \ : a:kind ==# 'ai' ? &columns * 3 / 5 : min([60, &columns / 3])
  " (the size set in Space , may take half the screen; one given by dragging comes before it)
  let own = get(g:, s:size_vars[a:kind], 0)
  if own > 0 && !has_key(s:pref, a:kind)
    return max([6, min([own, max([most, &columns / 2 * (a:kind =~# '^t\%(ree\|agbar\)$')])])])
  endif
  return max([6, min([get(s:pref, a:kind, default), most])])
endfunction
let s:size_vars = {'tree': 'vimzip_tree_width', 'tagbar': 'vimzip_outline_width', 'ai': 'vimzip_ai_width',
      \ 'term': 'vimzip_terminal_height', 'timeline': 'vimzip_timeline_height'}
" (for the settings window: what a panel has now)
function! VimzipPanelSize(kind) abort
  return s:PanelSize(a:kind)
endfunction
" a panel whose size changed from what vim was told keeps that size from now on
function! s:Resized() abort
  " a window opened or closed (vim gave its room to a neighbour, maybe a panel): put the panels
  " back to their sizes; only a resize with the same windows is the user's own
  let shape = string(map(range(1, winnr('$')), 'win_getid(v:val)'))
  if shape !=# get(s:, 'shape', '')
    let s:shape = shape
    call timer_start(0, {-> s:Layout()})
    return
  endif
  let by_user = reltimefloat(reltime(get(s:, 'user_resize', [0, 0]))) < 1.5
  let moved = 0
  for id in get(v:event, 'windows', [])
    let n = win_id2win(id)
    let kind = n ? s:Kind(n) : ''
    if kind !=# '' && has_key(s:set, id)
      let size = kind ==# 'term' || kind ==# 'timeline' ? winheight(n) : winwidth(n)
      if size != s:set[id]
        if by_user
          let s:pref[kind] = size
          let s:set[id] = size
        else
          let moved = 1
        endif
      endif
    endif
  endfor
  if moved
    call timer_start(0, {-> s:Layout()})  " vim moved a panel's edge by itself: put it back
  endif
endfunction
" the user resizes: dragging an edge with the mouse, or Ctrl+w + - < > _ |
function! s:UserResize(keys) abort
  let s:user_resize = reltime()
  return a:keys
endfunction
" (also while typing and in a terminal: there the panel went back to its old size once let go)
for s:k in ['<LeftDrag>', '<LeftRelease>']
  for s:m in ['n', 'i', 't']
    execute s:m . 'noremap <expr>' s:k '<SID>UserResize("\' . s:k . '")'
  endfor
endfor
" (:resize 14, :vertical resize 45 typed: kept as well)
augroup vimzip_user_resize
  autocmd!
  autocmd CmdlineLeave : if getcmdline() =~# '\%(^\|[|: ]\)\%(vert\%[ical]\s\+\)\=res\%[ize]\>' | let s:user_resize = reltime() | endif
augroup END
for s:k in ['+', '-', '<', '>', '_', '<Bar>']
  " (a count typed before stays in front of the keys: 5 Ctrl+w >)
  execute 'nnoremap <expr> <C-w>' . s:k '<SID>UserResize("\<C-w>' . s:k . '")'
  execute 'tnoremap <expr> <C-w>' . s:k '<SID>UserResize("\<C-w>' . s:k . '")'
endfor
function! s:PanelWidths(...) abort
  " a:1: a panel about to open ('ai' or 'tagbar'), counted as open
  let opening = get(a:, 1, '')
  let ft = map(range(1, winnr('$')), 'getbufvar(winbufnr(v:val), "&filetype")') + [opening]
  let ai = bufwinnr(get(s:, 'ai', -1)) > 0 || opening ==# 'ai'
  let tree = index(ft, 'nerdtree') >= 0 || get(s:, 'tree_hidden', 0)
  for pass in [0, 1]
    let want = {'tree': tree ? s:PanelSize('tree') : 0,
          \ 'tagbar': index(ft, 'tagbar') >= 0 ? s:PanelSize('tagbar') : 0,
          \ 'ai': s:PanelSize('ai')}
    " shrink the outline first, then the tree, then the agent, until the editor has 40 columns
    for [k, least] in [['tagbar', 24], ['tree', 20], ['ai', 30], ['tagbar', 20]]
      let over = want.tree + want.tagbar + (ai ? want.ai : 0) - (&columns - 43)
      if over > 0 && want[k] && (k !=# 'ai' || ai)
        let want[k] = max([min([least, want[k]]), want[k] - over])
      endif
    endfor
    " an editor under 30 columns is not usable: the tree steps aside for the right-hand panels
    let want.fits = want.tree + want.tagbar + (ai ? want.ai : 0) <= &columns - 33
    if want.fits || !tree || !(want.tagbar || ai)
      let want.fits = 1
      break
    endif
    let tree = 0
  endfor
  let want.fits = tree || !(index(ft, 'nerdtree') >= 0 || get(s:, 'tree_hidden', 0))
  return want
endfunction
function! s:Layout(...) abort
  " (from a terminal in a popup, the file and text search, or from the command-line window: the tree
  " could neither close nor open there, E121 from NERDTree; done once it closes)
  if win_gettype() ==# 'popup' || getcmdwintype() !=# ''
    let s:layout_later = 1
    return
  endif
  let here = win_getid()
  let want = s:PanelWidths(get(a:, 1, ''))
  let g:NERDTreeWinSize = s:PanelSize('tree')
  let tree = filter(range(1, winnr('$')), 'getbufvar(winbufnr(v:val), "&filetype") ==# "nerdtree"')
  if !empty(tree)
    let s:tree_hidden = 0
    if !want.fits
      " (the bottom terminal under everything goes back there when the tree returns)
      let t = bufwinid(get(s:, 'term', -1))
      let s:term_full = t > 0 && winwidth(t) == &columns
      NERDTreeClose
      let s:tree_hidden = 1
    endif
  elseif get(s:, 'tree_hidden', 0) && want.fits
    let s:tree_hidden = 0
    NERDTreeToggle
    let t = bufwinid(get(s:, 'term', -1))
    if get(s:, 'term_full', 0) && t > 0
      call win_execute(t, 'wincmd J')
    endif
  endif
  let s:shape = string(map(range(1, winnr('$')), 'win_getid(v:val)'))
  for n in range(1, winnr('$'))
    let kind = s:Kind(n)
    let id = win_getid(n)
    if kind ==# 'tree' || kind ==# 'tagbar' || kind ==# 'ai'
      call win_execute(id, 'vertical resize ' . want[kind])
      let s:set[id] = winwidth(n)
    elseif kind ==# 'timeline' && winnr(n . 'k') != n
      let column = winheight(winnr(n . 'k')) + winheight(n) + 1
      call win_execute(id, 'resize ' . min([s:PanelSize(kind), column / 2]))
      let s:set[id] = winheight(n)
    elseif kind ==# 'term' && (winnr(n . 'k') != n || winnr(n . 'j') != n)
      " only with a window above or below to trade rows with: resizing a full-height window
      " would hand the rows to the command line
      call win_execute(id, 'resize ' . s:PanelSize(kind))
      let s:set[id] = winheight(n)
    endif
  endfor
  if &cmdheight > 1
    set cmdheight=1
  endif
  call win_gotoid(here)
endfunction
" a new side panel is opened only after the others made room for it, so the editor is not squeezed
" to a sliver first
function! s:Outline() abort
  if index(map(range(1, winnr('$')), 'getbufvar(winbufnr(v:val), "&filetype")'), 'tagbar') < 0
    call s:Layout('tagbar')
    let g:tagbar_width = s:PanelWidths('tagbar').tagbar
  endif
  TagbarToggle
  " tagbar closes itself when it is the last window from a WinEnter autocmd, which vim 9.2 refuses
  " (E1312); s:QuitIfOnlyPanels takes care of that case
  silent! autocmd! TagbarAutoCmds WinEnter *
  " its update after a pause (CursorHold) runs ctags while vim waits: Ctrl+c typed then stopped the
  " shell, and vim's E282 (no output to read) stopped at a page of errors; the next pause redoes it
  let sid = get(getscriptinfo({'name': 'tagbar/autoload/tagbar\.vim$'}), 0, {'sid': 0}).sid
  if sid && exists('#TagbarAutoCmds#CursorHold#*')
    autocmd! TagbarAutoCmds CursorHold,CursorHoldI *
    execute 'autocmd TagbarAutoCmds CursorHold,CursorHoldI * silent! call <SNR>' . sid . '_do_delayed_update()'
    execute 'autocmd TagbarAutoCmds CursorHold * silent! call <SNR>' . sid
          \ . "_AutoUpdate(fnamemodify(expand('<afile>'), ':p'), 0)"
  endif
  call vimzip#outline#None()
  call s:Layout()
endfunction
" (after dd, p or u the pause came first and the save after it: the outline still had the function
" that was gone until the next key)
function! s:OutlineSaved(...) abort
  if mode() ==# 'n' && bufwinnr(get(t:, 'tagbar_buf_name', "\n")) > 0
    silent! doautocmd <nomodeline> TagbarAutoCmds CursorHold
  endif
endfunction
augroup vimzip_outline
  autocmd!
  autocmd BufWritePost * if exists('t:tagbar_buf_name') | call timer_start(0, function('s:OutlineSaved')) | endif
augroup END
function! s:Equalize() abort
  let s:pref = {}
  wincmd =
  call s:Layout()
endfunction
nnoremap <silent> <C-w>= :<C-u>call <SID>Equalize()<CR>

" ─── tree sync, completion, terminals ────────────────────────────────────────────────────────────
" files created or removed outside vim (in the terminal, by git or a build) show up in the tree by
" themselves: the open folders whose modification time changed are read again
let s:tree_mtime = {}
let s:tree_gitdir = {}
function! s:TreeSync(...) abort
  if exists('g:NERDTree') && g:NERDTree.IsOpen() && mode() ==# 'n'
    " NERDTree's own functions only work from inside its window
    call win_execute(win_getid(g:NERDTree.GetWinNum()), 'call s:TreeSyncHere()')
    if get(s:, 'head_moved', 0)
      let s:head_moved = 0
      call s:GitAfter([])
    endif
  endif
endfunction
" (inside the tree's window) the path on line "l" of the tree, and back to its line
function! s:TreePathAt(l) abort
  try
    let p = b:NERDTree.ui.getPath(a:l)
    return empty(p) ? '' : p.str()
  catch
    return ''
  endtry
endfunction
function! s:TreeLineOf(path) abort
  try
    let node = a:path ==# '' ? {} : b:NERDTree.root.findNode(g:NERDTreePath.New(a:path))
    return empty(node) ? 0 : b:NERDTree.ui.getLineNum(node)
  catch
    return 0
  endtry
endfunction
function! s:TreeKeep(top, cur) abort
  let [top, cur] = [s:TreeLineOf(a:top), s:TreeLineOf(a:cur)]
  if cur > 0
    call cursor(cur, col('.'))
  endif
  if top > 0
    call winrestview({'topline': top})
  endif
endfunction
function! s:TreeSyncHere() abort
  if !exists('b:NERDTree')
    return
  endif
  let changed = 0
  let todo = [b:NERDTree.root]
  while !empty(todo)
    let node = remove(todo, 0)
    let dir = node.path.str()
    let t = getftime(dir)
    " (the project's folder moved or deleted from outside: an error at every pause)
    if t < 0
      continue
    endif
    if get(s:tree_mtime, dir, t) != t
      call node.refresh()
      let changed = 1
    endif
    let s:tree_mtime[dir] = t
    call extend(todo, filter(copy(node.children), 'v:val.path.isDirectory && v:val.isOpen'))
  endwhile
  " git's own state: a commit, an add or a checkout done in a terminal
  let gitdir = get(s:tree_gitdir, getcwd(), '')
  if gitdir ==# '' && exists('*FugitiveExtractGitDir')
    let gitdir = FugitiveExtractGitDir(getcwd())
    let s:tree_gitdir[getcwd()] = gitdir
  endif
  let git = gitdir ==# '' ? [] : [getftime(gitdir . '/index'), getftime(gitdir . '/HEAD')]
  let git_changed = get(s:, 'tree_git', git) != git
  " (another branch checked out in the terminal: the open files read again, see s:TreeSync)
  let s:head_moved = get(s:, 'head_moved', 0) || get(s:, 'tree_git', git)[1 :] != git[1 :]
  let s:tree_git = git
  if changed
    " (the tree kept where it was by what is on its lines, not their numbers: a file added or
    " removed above the view moved every line under them, and the tree seemed to scroll by itself)
    let [top, cur] = [s:TreePathAt(line('w0')), s:TreePathAt(line('.'))]
    call b:NERDTree.render()
    call s:TreeKeep(top, cur)
  endif
  " (and every 30 s at most otherwise: the plugin drops a result that arrives while the tree is
  " being reopened, which the next look then puts right)
  if changed || git_changed || localtime() - get(s:, 'tree_git_at', 0) >= 30
    let s:tree_git_at = localtime()
    silent! doautocmd <nomodeline> User FugitiveChanged
  endif
endfunction
augroup vimzip_treesync
  autocmd!
  autocmd CursorHold,FocusGained * call s:TreeSync()
  autocmd BufWritePost * call timer_start(0, function('s:TreeSync'))
  autocmd WinLeave * let s:from_term = &buftype ==# 'terminal'
  " (back from a terminal, where files may have been changed: their git colors asked for again,
  " not after up to 30 s)
  autocmd WinEnter * if get(s:, 'from_term', 0) | let s:tree_git_at = 0 | call timer_start(50, function('s:TreeSync')) | endif
  autocmd WinEnter * if exists('b:NERDTree') && getwinvar(winnr('#'), '&winfixbuf') | call s:TreeFrom() | endif
augroup END
" the tree opens files and folders in the window it was entered from: not one whose buffer is fixed,
" fugitive's blame (e on a folder, a split from it: E1513), but a file's window beside it
function! s:TreeFrom() abort
  let free = filter(range(1, winnr('$')), '!getwinvar(v:val, "&winfixbuf") && getwinvar(v:val, "&buftype") ==# ""')
  if !empty(free)
    let tree = win_getid()
    noautocmd execute free[0] 'wincmd w'
    noautocmd call win_gotoid(tree)
  endif
endfunction

" a path for NERDTree's commands, which put it between ''
function! s:TreeArg(path) abort
  return fnameescape(substitute(a:path, "'", "''", 'g'))
endfunction
" the tree on a file or folder, opened if it is not
function! s:Explore(dir) abort
  if a:dir !=# '' && !isdirectory(expand(a:dir))
    call s:Say('No such folder: ' . a:dir, 'WarningMsg')
  elseif a:dir ==# '' && &buftype ==# '' && filereadable(expand('%'))
    call s:TreeFind(expand('%:p'))
  else
    execute 'NERDTree' s:TreeArg(a:dir ==# '' ? getcwd() : fnamemodify(expand(a:dir), ':p'))
    NERDTreeFocus
  endif
endfunction
function! s:TreeFind(path) abort
  let find = 'silent! NERDTreeFind ' . s:TreeArg(a:path)
  " (a linked file or one in a linked folder, where it is in the project: the plugin looks where the link
  " leads, and the tree became that folder's)
  let [top, Resolve] = [g:NERDTree.ExistsForTab() ? g:NERDTree.ForCurrentTab().root.path.str() : getcwd(), g:NERDTreePath.Resolve]
  let once = [a:path]  " (the plugin's first question; the next are which files are links)
  if stridx(a:path, substitute(top, '/\=$', '/', '')) == 0
    let g:NERDTreePath.Resolve = {path -> path ==# get(once, 0, '') ? remove(once, 0) : Resolve(path)}
  endif
  try
    execute find
    if exists('b:NERDTree') && !s:TreeAt(a:path)
      " (one in folders made since the tree was read, by a save as :e new/dir/x.c or in a terminal:
      " NERDTree looked for them in what it had read before, and failed)
      call b:NERDTree.root.refresh()
      let once = [a:path]
      execute find
    endif
  finally
    let g:NERDTreePath.Resolve = Resolve
  endtry
endfunction
" is the tree's cursor on the file? (v:errmsg said no after a harmless error too, and the whole tree
" was read again, 0.3 s in a large project)
function! s:TreeAt(path) abort
  let n = g:NERDTreeFileNode.GetSelected()
  return !empty(n) && resolve(n.path.str()) ==# resolve(fnamemodify(a:path, ':p'))
endfunction

" the current file's path for the tree: in a linked folder of the project by that folder ('%:p' says where
" the link leads)
function! s:TreePath() abort
  let [f, n] = [expand('%:p'), bufname('')]
  return stridx(f, getcwd() . '/') == 0 || n ==# '' || n =~# '^/\|^\~\|^\.\./\|^\a\+://' ? f : getcwd() . '/' . n
endfunction
" keep the open tree pointed at the current file, like VSCode's explorer (focus stays in the editor)
function! s:RevealInTree() abort
  if &buftype !=# '' || !exists('g:NERDTree') || !g:NERDTree.IsOpen()
    return
  endif
  " (a file saved while typing, Ctrl+s: going to the tree and back ended insert mode, and the next
  " letters typed ran as commands; shown once the typing stops)
  if mode() !=# 'n'
    augroup vimzip_reveal_later
      autocmd!
      autocmd InsertLeave * ++once call timer_start(0, {-> s:RevealInTree()})
    augroup END
    return
  endif
  let f = s:TreePath()
  try
    let root = g:NERDTree.ForCurrentTab().root.path.str()
  catch
    return
  endtry
  if f ==# get(s:, 'revealed', '') || !filereadable(f) || stridx(f, root . '/') != 0
    return
  endif
  let s:revealed = f
  let w = win_getid()
  let view = getwininfo(win_getid(g:NERDTree.GetWinNum()))
  call s:TreeFind(f)
  " (a file the tree did not show: in the middle of it, as VSCode; vim scrolled only until it
  " showed, at the tree's top or bottom edge)
  if exists('b:NERDTree') && !empty(view) && (line('.') < view[0].topline || line('.') > view[0].botline)
    normal! zz
  endif
  call win_gotoid(w)
endfunction

" file tree like VSCode Ctrl+Shift+E: open and focus, focus, or close
function! s:Explorer() abort
  if exists('b:NERDTree')
    NERDTreeClose
  elseif g:NERDTree.IsOpen()
    NERDTreeFocus
  elseif getcwd() ==# ''
    " (the tree of / opened, and stayed when the folder was back)
    call s:Say('The folder was deleted: ' . fnamemodify(s:cwd, ':~'), 'WarningMsg')
  elseif &buftype ==# '' && stridx(s:TreePath(), getcwd() . '/') == 0 && filereadable(expand('%:p'))
    " (not a new file not saved yet: NERDTree did not find it and made the project's parent folder
    " the tree's top, or in a new folder did not open at all)
    call s:TreeFind(s:TreePath())
  else
    NERDTreeFocus
  endif
endfunction

" Ctrl+N: also offer words from the git project's source files. rg collects them in the background
" into a sorted file and each completion greps it, so vim's memory stays flat on huge projects.
let s:src_types = ' -t c -t cpp -t h -t py -t sh -t cmake -t make -t go -t rust -t java -t js -t ts -t lua -t vim -t md'
      \ . ' -t dart -t zig -t kotlin -t swift -t ruby -t php -t csharp -t scala -t elixir -t haskell -t perl'
function! s:Words() abort
  if (exists('s:words_job') && job_status(s:words_job) ==# 'run') || localtime() - get(s:, 'words_at', 0) < 60
    return
  endif
  if !executable('rg') | return | endif
  let s:words_at = localtime()
  let f = s:cache . '/words/' . s:CacheName(getcwd(), '.txt')
  if filereadable(f)
    call s:UseWords(f)
  endif
  let cmd = 'root=$(git -C ' . shellescape(getcwd()) . ' rev-parse --show-toplevel 2>/dev/null) || exit 1; '
        \ . (s:lite ? 'nice -n 10 ' : '') . 'rg --no-config -j ' . s:jobs
        \ . ' --no-filename --no-line-number --only-matching --max-filesize 1M' . s:src_types
        \ . ' "[A-Za-z_][A-Za-z0-9_]{2,39}\b" "$root" | LC_ALL=C sort -u > ' . shellescape(f . '.tmp')
        \ . ' && mv ' . shellescape(f . '.tmp') . ' ' . shellescape(f)
  let s:words_job = job_start(['sh', '-c', cmd], {'exit_cb': {j, s -> s ? 0 : s:UseWords(f)}})
endfunction
function! s:UseWords(f) abort
  let s:words_file = a:f
  if stridx(&complete, 'FVimzipWords') < 0
    set complete+=FVimzipWords
  endif
endfunction
" (not from every window: the file tree's and a panel's words, home and user, stood among the code's;
" the open files' come all the same)
set complete-=w
function! VimzipWords(findstart, base) abort
  if a:findstart
    return match(col('.') > 1 ? getline('.')[: col('.') - 2] : '', '\k*$')
  endif
  if len(a:base) < 2 || !filereadable(get(s:, 'words_file', ''))
    call s:Words()  " light mode builds the list only when it is first wanted
    return []
  endif
  let hits = systemlist('grep -m 200 ' . (&ignorecase ? '-i ' : '') . '-e '
        \ . shellescape('^' . escape(a:base, '.*[]\^$')) . ' ' . shellescape(s:words_file))
  return map(filter(hits, 'v:val !=# a:base'), {_, w -> {'word': w, 'menu': '[project]'}})
endfunction

" extra terminal next to the current window (below or right)
function! s:NewTerm(vert) abort
  if index(s:panels, &filetype) >= 0
    call s:EditWin()  " (beside the editor, not splitting the tree or the outline)
  endif
  let [from, height] = [win_getid(), &buftype ==# 'terminal' ? winheight(0) : 0]
  if !s:Split((a:vert ? 'vertical ' : '') . 'terminal ++kill=hup ++close ' . s:own_shell)
    return
  endif
  call s:TermKeys()
  if height && !a:vert
    " below another terminal: as high as that one, the rows from the editor while it has some (it was
    " half of it, 4 rows, and the next one 1)
    setlocal winfixheight
    call win_execute(from, 'setlocal winfixheight | resize ' . height)
    let files = filter(range(1, winnr('$')), 'getwinvar(v:val, "&buftype") ==# ""')
    let spare = max(map(files, 'winheight(v:val)')) - 6
    if spare > 0 && winheight(0) < height
      execute 'resize' min([height, winheight(0) + spare])
    endif
  endif
endfunction

" paste like VSCode's terminal: copy with Ctrl+w N (or a mouse drag) then y / Ctrl+C,
" paste with Ctrl+V, or p while still selecting. Only in vimzip's own shells: the AI panel
" (image paste) and fzf popups use Ctrl+V themselves.
function! s:TermKeys() abort
  tnoremap <buffer> <silent> <C-v> <C-w>""
  nnoremap <buffer> <silent> p i<C-w>""
  " Ctrl+s from habit saves the files: the shell took it as "pause the output" (XOFF), and the
  " terminal looked frozen until Ctrl+q
  tnoremap <buffer> <silent> <C-s> <C-w>:call <SID>TermSave()<CR>
endfunction
function! s:TermSave() abort
  let n = len(getbufinfo({'bufmodified': 1, 'buflisted': 1}))
  silent! wall
  call s:Say(n ? 'Saved ' . s:Count(n, 'file') : 'All files are saved')
endfunction

" ─── sessions and projects ───────────────────────────────────────────────────────────────────────
" per-folder session, used when started as `vim <dir>`
function! s:SessionFile() abort
  return s:cache . '/sessions/' . s:CacheName(getcwd(), '.vim')
endfunction
set sessionoptions=buffers,curdir,folds,tabpages,winsize

" the open files as they come and go: vim killed (out of memory, the machine down) writes no session,
" and the project opened empty. Taken when there is one, from a vim not running anymore.
function! s:OpenFiles(...) abort
  if !exists('s:session') || !empty(getcmdwintype())
    return
  endif
  let lines = []
  " (getcurpos(), not line(): with the terminal gone, an SSH connection cut, vim has let go of the texts
  " by now, and line() put the cursor of a window in another tab page in its first column)
  for b in getbufinfo({'buflisted': 1})
    if b.name !=# '' && b.name !~# '^\a\+://' && getbufvar(b.bufnr, '&buftype') ==# ''
      call add(lines, 'badd +' . max([empty(b.windows) ? b.lnum : getcurpos(b.windows[0])[1], 1]) . ' ' . fnameescape(b.name))
    endif
  endfor
  let here = bufnr('')
  if bufname(here) !=# '' && bufname(here) !~# '^\a\+://' && getbufvar(here, '&buftype') ==# ''
    let s:open_here = 'edit ' . fnameescape(fnamemodify(bufname(here), ':p'))
  endif
  " (quit from the tree or the help soon after opening it: the session was empty)
  if !exists('s:open_here')
    let named = filter(getbufinfo({'buflisted': 1}), 'v:val.name !=# "" && v:val.name !~# "^\\a\\+://" && getbufvar(v:val.bufnr, "&buftype") ==# "" && v:val.lastused')
    if empty(named)
      return
    endif
    let s:open_here = 'edit ' . fnameescape(fnamemodify(sort(named, {a, b -> b.lastused - a.lastused})[0].name, ':p'))
  endif
  let lines = ['cd ' . fnameescape(getcwd(-1))] + lines + [s:open_here]
  if lines !=# get(s:, 'open_was', [])
    let s:open_was = lines
    silent! call writefile(lines, s:session . '.' . getpid() . '.open')
  endif
endfunction
function! s:LoadSession() abort
  " (each vim has its own: the last one cut off counts, not one still running in the same folder)
  let cut = filter(glob(escape(s:session, '[]*?{}\') . '.*.open', 1, 1), {_, f -> s:Dead(str2nr(matchstr(f, '\d\+\ze\.open$')))})
  call sort(cut, {a, b -> getftime(b) - getftime(a)})
  if !empty(cut) && getftime(cut[0]) >= getftime(s:session)
    let empty = bufnr('')
    execute 'silent! source' fnameescape(cut[0])
    if bufname(empty) ==# '' && !getbufvar(empty, '&modified') && empty(win_findbuf(empty))
      execute 'silent! bwipeout' empty
    endif
  elseif filereadable(s:session)
    execute 'silent! source' fnameescape(s:session)
  else
    let none = 1
  endif
  call map(cut, 'delete(v:val)')
  if exists('none')
    return 0
  endif
  call s:DropGone()
  return 1
endfunction
augroup vimzip_open
  autocmd!
  autocmd BufWinEnter,BufDelete,BufWritePost,CursorHold * call timer_stop(get(s:, 'open_timer', -1))
        \ | let s:open_timer = timer_start(500, function('s:OpenFiles'))
augroup END
function! s:DropBlank(b) abort
  if bufexists(a:b) && bufname(a:b) ==# '' && !getbufvar(a:b, '&modified') && empty(win_findbuf(a:b))
        \ && getbufvar(a:b, '&buftype') ==# '' && (!bufloaded(a:b) || getbufline(a:b, 1, 2) ==# [''])
    execute 'silent! bwipeout' a:b
    call s:BarRefresh()
  endif
endfunction
function! s:Start() abort
  if argc() > 1
    call s:StartMany()
    return
  endif
  if argc() != 1 || !isdirectory(argv(0))
    " (not over what came in on a pipe, vim -)
    if !argc() && expand('%') ==# '' && !&modified && line2byte(2) < 2
      call s:BackUnnamed()
    endif
    " (the empty tab vim starts with goes once a file is there: :edit took its place, but vim -q, :cnext
    " and a mark in another file left it beside the file)
    if !argc()
      let first = min(map(getbufinfo({'buflisted': 1}), 'v:val.bufnr'))
      if first && bufname(first) ==# ''
        execute printf('autocmd vimzip_open BufHidden <buffer=%d> call timer_start(0, {-> s:DropBlank(%d)})', first, first)
        call s:DropBlank(first)
      endif
    endif
    return
  endif
  let dirbuf = bufnr('')
  execute 'cd' fnameescape(argv(0))
  silent! argdelete *
  let s:session = s:SessionFile()
  if get(g:, 'vimzip_session', 1) && (filereadable(s:session) || !empty(glob(escape(s:session, '[]*?{}\') . '.*.open', 1)))
    " (lightline worked out its colors again after a session loaded: 7 ms, for colors that had not
    " changed)
    silent! autocmd! lightline SessionLoadPost
    " (and tagbar loaded all of itself, 3 ms, to bring back an outline the session never has)
    silent! autocmd! TagbarSession
    if !s:LoadSession()
      enew
    endif
  else
    enew
  endif
  if bufexists(dirbuf) && bufnr('') != dirbuf
    execute 'silent! bwipeout' dirbuf
  endif
  call s:BackUnnamed()
  NERDTree
  wincmd p
  call s:Layout()
endfunction

" several arguments, a folder among them (vim ~/proj main.c, as VSCode's code ~/proj main.c): the
" first folder is the project, as a folder alone is, with the files given open in it (not its saved
" tabs, nor saved for it on quit); the folders had stayed tabs of empty buffers, the first shown,
" where typing could not be saved
function! s:StartMany() abort
  let dirs = filter(argv(), 'isdirectory(v:val)')
  if empty(dirs)
    return
  endif
  let root = substitute(fnamemodify(dirs[0], ':p'), '.\zs/$', '', '')
  let dirbufs = map(filter(getbufinfo({'buflisted': 1}), 'v:val.name !=# "" && isdirectory(v:val.name)'), 'v:val.bufnr')
  if index(dirbufs, bufnr('')) >= 0
    let files = filter(getbufinfo({'buflisted': 1}), 'index(dirbufs, v:val.bufnr) < 0')
    execute empty(files) ? 'enew' : 'buffer ' . files[0].bufnr
  endif
  for b in dirbufs
    execute 'silent! bwipeout' b
  endfor
  for d in dirs
    execute 'silent! argdelete' fnameescape(d)
  endfor
  execute 'cd' fnameescape(root)
  NERDTree
  wincmd p
  call s:Layout()
endfunction

" files of a restored session deleted since then do not come back as tabs (typing in one would
" save it, and its folders, again); the last one gives way to an empty tab
function! s:DropGone() abort
  for gone in filter(getbufinfo({'buflisted': 1}), 'v:val.name !=# "" && !filereadable(v:val.name) && !v:val.changed')
    if len(getbufinfo({'buflisted': 1})) > 1
      for w in gone.windows
        call win_execute(w, 'bprevious')
      endfor
    elseif !empty(gone.windows)
      call win_execute(gone.windows[0], 'enew')
      for w in gone.windows[1:]
        call win_execute(w, 'buffer ' . winbufnr(gone.windows[0]))
      endfor
    endif
    execute 'silent! bwipeout' gone.bufnr
  endfor
endfunction

" (s:SessionSave, not s:Save: Ctrl+s's function took that name and sessions stopped being saved)
function! s:SessionSave() abort
  if !exists('s:session') | return | endif
  " (a vim with no file opened since its start keeps the session of the one before, or of another
  " vim in the same folder)
  call s:OpenFiles()
  if !exists('s:open_here')
    call delete(s:session . '.' . getpid() . '.open')
    return
  endif
  " in every tab page (:tabnew): another one's terminal came back as an empty buffer
  let here = tabpagenr()
  for t in range(1, tabpagenr('$'))
    execute 'noautocmd tabnext' t
    silent! NERDTreeClose
    silent! diffoff!
    for w in reverse(range(1, winnr('$')))
      " panels and git's views of a file (diffs, old versions) are not part of the session, nor a
      " new file not saved yet, whose text the session cannot keep: it came back an empty window
      " (nor a preview window, :pedit's: it came back an ordinary split)
      if winnr('$') > 1 && (getwinvar(w, '&buftype') !=# '' || bufname(winbufnr(w)) =~# '^\a\+://\|^$'
            \ || getwinvar(w, '&previewwindow'))
        execute w . 'close'
      endif
    endfor
  endfor
  " and tab pages without a file (:tabnew, or the empty one vim started with, also typed into): the
  " session keeps nothing for them, and the first came back showing another tab's file, or empty
  " and the one vim started on
  for t in reverse(range(1, tabpagenr('$')))
    let bufs = filter(tabpagebuflist(t), 'getbufvar(v:val, "&buftype") ==# ""')
    if tabpagenr('$') > 1 && empty(filter(bufs, 'bufname(v:val) !=# ""'))
      execute 'silent! tabclose' t
      let here -= t < here
    endif
  endfor
  execute 'noautocmd tabnext' min([here, tabpagenr('$')])
  " (the last one left on a new file: the file used last instead)
  if winnr('$') == 1 && bufname('') ==# '' && &buftype ==# ''
    let named = filter(getbufinfo({'buflisted': 1}), 'v:val.name !=# "" && getbufvar(v:val.bufnr, "&buftype") ==# ""')
    if !empty(named)
      execute 'noautocmd silent! buffer' sort(named, {a, b -> b.lastused - a.lastused})[0].bufnr
    endif
  endif
  " (written aside, then put in place: one cut short, a full disk or vim killed while quitting, came
  " back as half a session that left windows able to shrink to nothing)
  let tmp = s:session . '.tmp'
  execute 'mksession!' fnameescape(tmp)
  call rename(tmp, s:session)
  call timer_stop(get(s:, 'open_timer', -1))
  call delete(s:session . '.' . getpid() . '.open')
  unlet! s:open_was
endfunction

" a path typed or listed with ~ or $HOME (a variable) at its start: only that replaced (expand()
" also took a$b's $b for a variable, a{1,2} for two names, dropped a \ and ran `backquotes`)
function! s:Home(path) abort
  let p = substitute(a:path, '^\~\ze\%(/\|$\)', '\=$HOME', '')
  return substitute(p, '^\$\(\h\w*\)\ze\%(/\|$\)', '\=exists("$" . submatch(1)) ? eval("$" . submatch(1)) : submatch(0)', '')
endfunction
" switch project in place (Space fp / :Project): save this one's tabs, close its tabs, terminals
" and AI panel, then open the other folder and restore its tabs
function! s:OpenProject(dir) abort
  let dir = fnamemodify(s:Home(trim(a:dir)), ':p')
  let dir = dir =~# '.\/$' ? dir[:-2] : dir
  if !isdirectory(dir)
    call s:Say('Not a folder: ' . a:dir, 'WarningMsg')
    return
  endif
  silent! wall
  call s:SessionSave()
  for b in term_list()
    execute 'silent! bwipeout!' b
  endfor
  silent! %bwipeout
  " and its language servers: ALE keeps one per project root running until vim quits
  silent! ALEStopAllLSPs
  execute 'cd' fnameescape(dir)
  let s:session = s:SessionFile()
  unlet! s:open_here
  call s:LoadSession()
  execute 'NERDTree' s:TreeArg(getcwd())
  wincmd p
  unlet! s:words_file
  let s:words_at = 0
  call s:Words()
  call lightline#update()
endfunction

" Space fp: the projects listed in ~/.config/vimzip/projects (added with Ctrl+a, typed or picked in
" a folder tree, or by editing the file with Ctrl+e: one folder per line, in that order), then the
" recent ones (folders with a saved session, newest first). Ctrl+d takes one off the list (out of the file, and hidden from the
" recent ones until it is opened again).
let s:projects_file = g:vimzip_home . '/.config/vimzip/projects'
let s:projects_hidden = s:cache . '/projects-hidden'
function! s:ReadList(file) abort
  return filereadable(a:file) ? map(filter(readfile(a:file), 'v:val !~# "^\\s*\\(#\\|$\\)"'), 'fnamemodify(s:Home(trim(v:val)), ":p:s?/$??")') : []
endfunction
function! s:WriteList(file, dirs) abort
  call mkdir(fnamemodify(a:file, ':h'), 'p')
  let head = a:file ==# s:projects_file ? ['# vimzip projects (Space fp): one folder per line, listed first in this order'] : []
  call writefile(head + map(copy(a:dirs), 'fnamemodify(v:val, ":~")'), a:file)
endfunction
function! s:RecentProjects() abort
  let listed = s:ReadList(s:projects_file)
  let hidden = s:ReadList(s:projects_hidden)
  let files = glob(s:cache . '/sessions/*.vim', 0, 1)
  call sort(files, {a, b -> getftime(b) - getftime(a)})
  let recent = filter(map(files, {_, f -> s:SessionDir(f)}), {_, d -> index(listed, d) < 0 && index(hidden, d) < 0})
  return map(filter(listed + recent, {_, d -> isdirectory(d) && d !=# getcwd()}), {_, d -> fnamemodify(d, ':~')})
endfunction
function! s:PickProject() abort
  call fzf#run(fzf#wrap({'source': s:RecentProjects(), 'sink*': function('s:PickedProject'),
        \ 'options': ['--prompt', 'Project> ', '--print-query', '--expect', 'ctrl-a,ctrl-d,ctrl-e',
        \   '--header', 'Enter open (or a typed path)   Ctrl+a add (a folder tree)   Ctrl+d remove   Ctrl+e edit the list',
        \   '--bind', 'enter:wait+accept-or-print-query']}))
endfunction
function! s:PickedProject(lines) abort
  let [query, key] = [get(a:lines, 0, ''), get(a:lines, 1, '')]
  let picked = filter(a:lines[2:], 'v:val !=# ""')
  " a typed folder wins over the entry it happens to match ("~/work/ap" picked ~/work/api)
  let typed = fnamemodify(s:Home(trim(query)), ':p:s?/$??')
  if key ==# 'ctrl-a'
    if query =~# '\S' && isdirectory(typed)
      call s:AddProject(typed)
      call timer_start(0, {-> s:PickProject()})  " the list again, changed
    else
      " the folder picked in a tree, from the typed path's nearest folder, or home
      let start = query =~# '\S' ? typed : expand('~')
      while !isdirectory(start) && fnamemodify(start, ':h') !=# start
        let start = fnamemodify(start, ':h')
      endwhile
      call timer_start(0, {-> s:FolderTree(start)})
    endif
    return
  endif
  if key ==# '' && query =~# '^\s*[~./]' && isdirectory(typed)
    let picked = [query]
  endif
  let dirs = map(empty(picked) ? (query ==# '' ? [] : [query]) : picked, 'fnamemodify(s:Home(trim(v:val)), ":p:s?/$??")')
  if key ==# 'ctrl-e'
    if !filereadable(s:projects_file)
      call s:WriteList(s:projects_file, [])
    endif
    call s:Buf('edit ' . fnameescape(s:projects_file))
    return
  elseif key ==# 'ctrl-d'
    let listed = s:ReadList(s:projects_file)
    let hidden = s:ReadList(s:projects_hidden)
    for d in dirs
      call filter(listed, 'v:val !=# d')
      call add(hidden, d)
    endfor
    call s:WriteList(s:projects_file, listed)
    call s:WriteList(s:projects_hidden, uniq(sort(hidden)))
    call timer_start(0, {-> s:PickProject()})  " the list again, changed
    return
  endif
  if !empty(dirs)
    " (opened again: no longer hidden)
    let hidden = s:ReadList(s:projects_hidden)
    if index(hidden, dirs[0]) >= 0
      call s:WriteList(s:projects_hidden, filter(hidden, 'v:val !=# dirs[0]'))
    endif
    call s:OpenProject(dirs[0])
  endif
endfunction
function! s:AddProject(dir) abort
  call s:WriteList(s:projects_file, filter(s:ReadList(s:projects_file), 'v:val !=# a:dir') + [a:dir])
  let hidden = s:ReadList(s:projects_hidden)
  if index(hidden, a:dir) >= 0
    call s:WriteList(s:projects_hidden, filter(hidden, 'v:val !=# a:dir'))
  endif
endfunction
" the folder tree of Space fp's Ctrl+a: Enter (l, h) opens and closes a folder, a adds the one at
" the cursor, - goes up from the top folder, . shows hidden folders, Esc goes back to the list
let s:ftree = {}
function! s:FolderTree(start) abort
  let s:ftree = {'root': a:start, 'open': {a:start: 1}, 'hidden': 0, 'rows': []}
  let s:ftree.id = popup_create([], {'title': ' Add a project: Enter open/close  a add  - up  . hidden  Esc back ',
        \ 'border': [], 'borderchars': ['─', '│', '─', '│', '╭', '╮', '╯', '╰'], 'padding': [0, 1, 0, 1],
        \ 'cursorline': 1, 'mapping': 0, 'filter': function('s:FolderTreeKey'), 'zindex': 300,
        \ 'minwidth': min([70, &columns - 8]), 'maxwidth': &columns - 8,
        \ 'minheight': min([20, &lines - 8]), 'maxheight': &lines - 8})
  call s:FolderTreeDraw(1)
endfunction
function! s:FolderTreeDirs(dir) abort
  let base = a:dir ==# '/' ? '' : a:dir
  try
    let names = readdir(a:dir, {n -> (s:ftree.hidden || n[0] !=# '.') && isdirectory(base . '/' . n)})
  catch  " (a folder it may not read)
    return []
  endtry
  return map(sort(names, 'i'), 'base . "/" . v:val')
endfunction
function! s:FolderTreeRows(dir, depth, rows) abort
  for d in s:FolderTreeDirs(a:dir)
    call add(a:rows, [d, a:depth])
    if get(s:ftree.open, d) && len(a:rows) < 5000
      call s:FolderTreeRows(d, a:depth + 1, a:rows)
    endif
  endfor
endfunction
function! s:FolderTreeDraw(lnum) abort
  let rows = [[s:ftree.root, 0]]
  call s:FolderTreeRows(s:ftree.root, 1, rows)
  let s:ftree.rows = rows
  let lines = map(copy(rows), {_, r -> repeat('  ', r[1]) . (get(s:ftree.open, r[0]) ? '▾ ' : '▸ ')
        \ . (r[1] ? fnamemodify(r[0], ':t') : substitute(fnamemodify(r[0], ':~'), '/$', '', '')) . '/'})
  call popup_settext(s:ftree.id, lines)
  call win_execute(s:ftree.id, 'call cursor(' . max([1, min([a:lnum, len(rows)])]) . ', 1)')
endfunction
function! s:FolderTreeRow(dir) abort
  return index(map(copy(s:ftree.rows), 'v:val[0]'), a:dir) + 1
endfunction
function! s:FolderTreeKey(id, key) abort
  let n = line('.', a:id)
  let dir = s:ftree.rows[n - 1][0]
  if index(['j', "\<Down>", "\<C-n>", "\<Tab>"], a:key) >= 0
    call win_execute(a:id, 'normal! j')
  elseif index(['k', "\<Up>", "\<C-p>", "\<S-Tab>"], a:key) >= 0
    call win_execute(a:id, 'normal! k')
  elseif index(['G', "\<End>", "\<PageDown>", "\<C-f>", "\<C-d>"], a:key) >= 0
    call win_execute(a:id, 'normal! ' . (a:key ==# 'G' || a:key ==# "\<End>" ? 'G' : '10j'))
  elseif index(['g', "\<Home>", "\<PageUp>", "\<C-b>", "\<C-u>"], a:key) >= 0
    call win_execute(a:id, 'normal! ' . (a:key ==# 'g' || a:key ==# "\<Home>" ? 'gg' : '10k'))
  elseif index(["\<CR>", 'o', 'l', "\<Right>"], a:key) >= 0
    if get(s:ftree.open, dir) && n > 1 && index(["\<CR>", 'o'], a:key) >= 0
      call remove(s:ftree.open, dir)
    else
      let s:ftree.open[dir] = 1
    endif
    call s:FolderTreeDraw(n)
  elseif index(['h', "\<Left>"], a:key) >= 0
    if get(s:ftree.open, dir) && n > 1
      call remove(s:ftree.open, dir)
      call s:FolderTreeDraw(n)
    elseif n > 1
      call win_execute(a:id, 'call cursor(' . s:FolderTreeRow(fnamemodify(dir, ':h')) . ', 1)')
    endif
  elseif index(['-', "\<BS>", 'u'], a:key) >= 0
    let up = fnamemodify(s:ftree.root, ':h')
    if up !=# s:ftree.root
      let s:ftree.open[up] = 1
      let s:ftree.root = up
      call s:FolderTreeDraw(1)
      call s:FolderTreeDraw(s:FolderTreeRow(dir))
    endif
  elseif a:key ==# '.'
    let s:ftree.hidden = !s:ftree.hidden
    call s:FolderTreeDraw(1)
    call s:FolderTreeDraw(max([1, s:FolderTreeRow(dir)]))
  elseif index(['a', ' ', "\<C-a>"], a:key) >= 0
    call popup_close(a:id)
    call s:AddProject(dir)
    call timer_start(0, {-> s:PickProject()})
  elseif index(["\<Esc>", 'q', "\<C-c>"], a:key) >= 0
    call popup_close(a:id)
    call timer_start(0, {-> s:PickProject()})
  endif
  return 1  " (every key is the tree's)
endfunction
command! -nargs=? -complete=dir Project if <q-args> ==# '' | call s:PickProject() | else | call s:OpenProject(<q-args>) | endif

function! s:TermOpen(buf) abort
  call setbufvar(a:buf, '&buflisted', 0)
  " any terminal, also one from :terminal, ends with vim, like vimzip's own (++kill=hup): :qa or
  " :q in the last file stopped at E947 "Job still running", leaving the tree and the terminal
  call term_setkill(a:buf, 'hup')
  if bufnr('') == a:buf
    setlocal nonumber nocursorline signcolumn=no nolist
  endif
endfunction

" ─── git marks at the window edge, tree hover ────────────────────────────────────────────────────
" git change marks at the right edge of each window, like VSCode's scrollbar: the whole file is
" scaled to the window height; one popup per window, transparent (masked) where there is no mark
for s:k in ['Add', 'Change', 'Delete']
  if empty(prop_type_get('vimzip_ruler_' . s:k))
    call prop_type_add('vimzip_ruler_' . s:k, {'highlight': 'VimzipRuler' . s:k})
  endif
endfor
let s:rulers = []
function! s:RulerLater(...) abort
  if get(s:, 'ruler_timer', -1) < 0
    let s:ruler_timer = timer_start(30, {-> s:Ruler()})
  endif
endfunction
function! s:Ruler() abort
  let s:ruler_timer = -1
  call map(s:rulers + filter(popup_list(), 'getwinvar(v:val, "vimzip_ruler", 0)'), 'popup_close(v:val)')
  let s:rulers = []
  let s:ruler_info = {}
  if !exists('g:loaded_gitgutter') | return | endif
  for w in gettabinfo(tabpagenr())[0].windows
    let b = winbufnr(w)
    let hunks = getbufvar(b, '&buftype') ==# '' ? gitgutter#hunk#hunks(b) : []
    let info = getwininfo(w)[0]
    if empty(hunks) || info.width < 20 | continue | endif
    let [h, n] = [info.height, max([info.height, getbufinfo(b)[0].linecount])]
    let [marks, target] = vimzip#view#RulerMarks(hunks, h, n)
    let text = []
    let mask = []
    for r in range(h)
      if marks[r] ==# ''
        call add(text, {'text': ' '})
        if !empty(mask) && mask[-1][3] == r
          let mask[-1][3] = r + 1
        else
          call add(mask, [1, 1, r + 1, r + 1])
        endif
      else
        call add(text, {'text': '▐', 'props': [{'col': 1, 'length': 3, 'type': 'vimzip_ruler_' . marks[r]}]})
      endif
    endfor
    call add(s:rulers, popup_create(text, {'line': info.winrow, 'col': info.wincol + info.width - 1,
          \ 'minwidth': 1, 'maxwidth': 1, 'minheight': h, 'maxheight': h, 'wrap': 0, 'zindex': 1,
          \ 'highlight': 'VimzipRuler', 'mask': mask}))
    call setwinvar(s:rulers[-1], 'vimzip_ruler', 1)
    let s:ruler_info[s:rulers[-1]] = {'win': w, 'h': h, 'n': n, 'target': target}
  endfor
endfunction
" (they stay while the text scrolls: vim scrolls it under popups, see
" patches/vim/scroll-beside-and-under-popups.patch)
augroup vimzip_ruler
  autocmd!
  autocmd User GitGutter call s:RulerLater()
  autocmd WinResized,VimResized,WinClosed,TabEnter,BufWinEnter * call s:RulerLater()
augroup END

" cache cleanup, at most once a day: regenerable caches (tags, words) go after 90 unused days,
" undo history and sessions after a year, or a month once their file or folder is gone
function! s:Prune(...) abort
  let stamp = s:cache . '/.pruned'
  if localtime() - getftime(stamp) < 86400 | return | endif
  call s:CacheDirs()
  silent! call writefile([], stamp)
  let day = 86400
  " (a hashed name, see s:CacheName, cannot be traced back to its file: it only ages)
  let Hashed = {f -> fnamemodify(f, ':t') !~# '%'}
  " (backup/: a save's safety copy is removed after it; one left over is from a save cut short)
  " (md/: the Markdown preview's pictures from the web, SVGs made PNGs: fetched again when needed)
  let rules = [['undo/*', 365, {f -> Hashed(f) || s:Unmangled(fnamemodify(f, ':t'), 'filereadable')}],
        \      ['sessions/*.vim', 365, {f -> isdirectory(s:SessionDir(f))}],
        \      ['words/*.txt', 90, {f -> Hashed(f) || s:Unmangled(fnamemodify(f, ':t:r'), 'isdirectory')}],
        \      ['systags/*.tags', 90, {f -> Hashed(f) || s:Unmangled(fnamemodify(f, ':t:r'), 'filereadable')}],
        \      ['tags/*-tags', 90, {f -> 1}],
        \      ['words/*.tmp', 1, {f -> 0}], ['tags/*.temp', 1, {f -> 0}], ['sessions/*.tmp', 1, {f -> 0}], ['sessions/*.open', 90, {f -> 1}],
        \      ['backup/*', 7, {f -> 0}], ['unsaved/*', 365, {f -> Hashed(f) || s:Unmangled(fnamemodify(f, ':t'), 'isdirectory')}],
        \      ['md/*', 30, {f -> 0}],
        \      ['cmake/*', 90, {f -> Hashed(f) || s:Unmangled(fnamemodify(f, ':t'), 'isdirectory')}]]
  for [pat, days, Exists] in rules
    for f in glob(s:cache . '/' . pat, 1, 1)
      let age = (localtime() - getftime(f)) / day
      if age > days || (age > min([days, 30]) && !Exists(f))
        call delete(f, isdirectory(f) ? 'rf' : '')
      endif
    endfor
  endfor
endfunction
" whether a path named with '/' as '%' (vim's undo files, s:CacheName) is there: a % in a folder's
" or file's own name reads as a '/' too, each way tried (all as '/', a 100%done folder's undo
" history and caches were removed as if gone)
function! s:Unmangled(name, test) abort
  return s:UnmangledIn('', split(a:name, '%', 1)[1 :], a:test)
endfunction
function! s:UnmangledIn(dir, parts, test) abort
  for i in range(1, len(a:parts))
    let path = a:dir . '/' . join(a:parts[: i - 1], '%')
    if i == len(a:parts) ? call(a:test, [path]) : isdirectory(path) && s:UnmangledIn(path, a:parts[i :], a:test)
      return 1
    endif
  endfor
  return 0
endfunction
" updates (update.sh): g:vimzip_update 'ask' says when a newer vimzip is out, 'auto' downloads it
" too (the next vim starts it), 0 never looks (also $VIMZIP_UPDATE=0). At most one look every
" g:vimzip_update_days (7), failed or not, and none without a network route.
function! s:UpdateMode() abort
  let mode = get(g:, 'vimzip_update', 'ask')
  return $VIMZIP_UPDATE ==# '0' || type(mode) != v:t_string || index(['ask', 'auto'], mode) < 0 ? '' : mode
endfunction
function! s:UpdateCheck(...) abort
  let note = s:cache . '/update-note'
  if filereadable(note)
    call s:Say(join(readfile(note)))
    call delete(note)
    " (installed as vim before there was `vimzip ssh`: the command for it)
    let bin = expand('~/.local/bin/')
    if resolve(bin . 'vim') ==# resolve($VIMZIP . '/vim') && getftype(bin . 'vimzip') ==# ''
      call system('ln -s ' . shellescape($VIMZIP . '/vim') . ' ' . shellescape(bin . 'vimzip'))
    endif
  endif
  let mode = s:UpdateMode()
  let stamp = s:cache . '/.update-checked'
  if mode ==# '' || !executable($VIMZIP . '/update.sh')
        \ || localtime() - getftime(stamp) < 86400 * get(g:, 'vimzip_update_days', 7)
    return
  endif
  call s:CacheDirs()
  silent! call writefile([], stamp)
  call s:UpdateRun(mode ==# 'auto' ? '--get' : '--check', 0)
endfunction
" update.sh in the background: its last line said when something is new, or always when asked
" (the exit a moment later: exit_cb can come before the last of the output). It goes on when vim
" quits: stopped with it, a download longer than the edit never finished, and no look again for a week
function! s:UpdateRun(arg, asked) abort
  let out = []
  call job_start([$VIMZIP . '/update.sh', a:arg], {'in_io': 'null', 'err_io': 'out', 'stoponexit': '',
        \ 'out_cb': {_, l -> add(out, l)},
        \ 'exit_cb': {_, st -> timer_start(100, {-> s:UpdateSay(out, st, a:arg, a:asked)})}})
endfunction
function! s:UpdateSay(out, status, arg, asked) abort
  if empty(a:out) || !(a:status == 0 || a:asked)
    return
  endif
  " (it wrote over "3 tests failed" or a name being typed: once that was read)
  let said = get(g:, 'vimzip_said', [])
  if !a:asked && (mode() !=# 'n' || popup_findinfo() || !empty(said) && reltimefloat(reltime(said[4])) < 10)
    call timer_start(5000, {-> s:UpdateSay(a:out, a:status, a:arg, a:asked)})
    return
  endif
  call s:Say(a:out[-1] . (a:status == 0 && a:arg ==# '--check' ? ': :VimzipUpdate gets it' : ''),
        \ a:status == 2 ? 'WarningMsg' : 'None')
endfunction
command! -bar VimzipUpdate call s:Say('vimzip: looking for an update...') | call s:UpdateRun('--get', 1)
function! s:CacheSize() abort
  let total = 0
  for f in glob(s:cache . '/*/*', 1, 1)
    let total += max([0, getfsize(f)])
  endfor
  return total / 1048576
endfunction

" a file opened in a side panel's window (:e or :b typed in the tree) took the panel's place: the
" panel goes back, the file to the editor
let s:panels = ['nerdtree', 'tagbar', 'vimziptimeline']
function! s:KeepPanel(win, buf) abort
  let prev = getbufvar(a:buf, '&buftype') ==# '' ? win_execute(a:win, 'echon bufnr("#")') : ''
  " (the bottom terminal, the build's and the agent's panels too: a file there took the panel)
  if win_getid() != a:win || winbufnr(0) != a:buf || prev ==# '' || prev < 1
        \ || index(s:panels, getbufvar(str2nr(prev), '&filetype')) < 0
        \ && (index(map(['term', 'build', 'git_panel', 'ai'], 'get(s:, v:val, -1)'), str2nr(prev)) < 0
        \   || !has_key(s:set, a:win))
    return
  endif
  " (only in a panel's window, its size fixed, and for this tab page's panel not on screen here: a
  " window of a tab opened from another tab's outline, tree or timeline had that as its other
  " buffer, and showed it in place of its file)
  let pname = bufname(str2nr(prev))
  if !getwinvar(a:win, '&winfixwidth') && !getwinvar(a:win, '&winfixheight') || bufwinnr(str2nr(prev)) > 0
        \ || getbufvar(str2nr(prev), '&filetype') ==# 'tagbar' && pname !=# get(t:, 'tagbar_buf_name', '')
        \ || getbufvar(str2nr(prev), '&filetype') ==# 'nerdtree' && pname !=# get(t:, 'NERDTreeBufName', '')
    return
  endif
  let editors = filter(range(1, winnr('$')), 'v:val != winnr() && getbufvar(winbufnr(v:val), "&buftype") ==# ""
        \ && index(s:panels, getbufvar(winbufnr(v:val), "&filetype")) < 0')
  if empty(editors)
    return
  endif
  let editor = index(map(copy(editors), 'win_getid(v:val)'), get(s:, 'editor', 0)) >= 0 ? s:editor : win_getid(editors[0])
  execute 'buffer' prev
  call win_gotoid(editor)
  execute 'buffer' a:buf
endfunction

" the tree's own buffer shown in the editor (:b 3): NERDTree gave the file its window back and made one
" more for the tree at the right. One is enough, the cursor in it.
function! s:OneTree() abort
  let trees = filter(range(1, winnr('$')), {_, w -> getwinvar(w, '&filetype') ==# 'nerdtree' && winbufnr(w) == bufnr(get(t:, 'NERDTreeBufName', ' '))})
  if len(trees) > 1 && winnr('$') > len(trees)
    let first = win_getid(trees[0])
    for w in reverse(trees[1:])
      execute 'noautocmd' w . 'close'
    endfor
    call win_gotoid(first)
    call popup_clear()
  endif
endfunction

" :e or :e! typed in a side panel, the Markdown preview or the replace list reloaded it: vim emptied
" it and listed it, a tab named after it (the tree's keys then split the screen into more trees,
" E36): it leaves the tabs and is drawn again
function! s:PanelReloaded() abort
  setlocal nobuflisted
  if line('$') > 1 || getline(1) !=# ''
    return
  endif
  let &l:filetype = &filetype  " (its highlighting went with the reload)
  if &filetype ==# 'nerdtree' && exists('b:NERDTree')
    call b:NERDTree.root.refresh()
    call b:NERDTree.render()
  elseif &filetype ==# 'tagbar'
    let f = tagbar#state#get_current_file(1)
    if !empty(f) && bufwinid(f.fpath) > 0
      call win_execute(bufwinid(f.fpath), 'call tagbar#ForceUpdate()')
    endif
  elseif &filetype ==# 'vimziptimeline' && bufwinid(s:BufOf(s:tl.file)) > 0
    let s:tl.at = 0
    call win_execute(bufwinid(s:BufOf(s:tl.file)), 'call s:TimelineUpdate()')
  elseif &filetype ==# 'vimzipmdpreview' && exists('b:vimzip_md_source')
    call s:MdUpdate(b:vimzip_md_source)
  elseif &filetype ==# 'vimzipreplace' && exists('b:vimzip_replace')
    " (the list made again: the project searched again)
    let [r, w] = [b:vimzip_replace, win_getid()]
    call timer_start(0, {-> [win_execute(w, 'close'), s:ReplaceList(r.find, r.with)]})
  endif
endfunction

" :e on a folder: that folder opened in the tree, not an empty tab named after it (whose autosave
" then failed: "is a directory")
function! s:OpenDir(buf) abort
  if !bufexists(a:buf) || !isdirectory(bufname(a:buf))
    return
  endif
  " (a file being edited, a folder in its place since, from another branch: its text was lost)
  if getbufvar(a:buf, '&modified') && getbufvar(a:buf, 'vimzip_was_file', 0)
    return
  endif
  " (a popup has the keys, fzf's: once it is closed; the tree cannot open from there, E994, and the
  " folder stayed an empty buffer that typing then marked as changed)
  if win_gettype() ==# 'popup'
    call timer_start(300, {-> s:OpenDir(a:buf)})
    return
  endif
  let dir = substitute(fnamemodify(bufname(a:buf), ':p'), '.\zs/$', '', '')
  " (typed into before this, it counted as changed: it stayed, a folder that cannot be saved)
  call s:BufClose(a:buf, '!')
  execute 'silent! bwipeout!' a:buf
  " under the project's root: shown open there; outside it: as the tree's root
  if dir ==# getcwd()
    NERDTreeFocus
  elseif stridx(dir, getcwd() . '/') == 0
    call s:TreeFind(dir . '/')
  else
    execute 'NERDTree' s:TreeArg(dir)
  endif
endfunction

" the command-line window (q:, typed for :q): Space's keys open or move to other windows, which it
" does not allow (E11, and a page of errors to Press ENTER through): one line says so instead, and
" the keys typed after Space are dropped (not run as vim's own there, c changing the command)
function! s:CmdwinSpace() abort
  let seq = ''
  while 1
    let c = getcharstr()
    if c ==# "\<Esc>" || c ==# "\<C-c>"
      return
    endif
    let seq .= c
    if maparg('<Space>' . seq, 'n') !=# '' || mapcheck('<Space>' . seq, 'n') ==# ''
      break
    endif
  endwhile
  call s:Say('Close the command-line window first (Ctrl+c, or :q)', 'WarningMsg')
endfunction
" (and the other keys that open or move to other windows: Tab, Ctrl+p, F3, F4, F5, gr, Ctrl+w v...)
function! s:CmdwinKeys() abort
  nnoremap <buffer> <nowait> <silent> <Space> :<C-u>call <SID>CmdwinSpace()<CR>
  " (Space's whole keys too: typed faster than vim read them, they won over Space alone)
  let space = map(filter(maplist(), {_, m -> m.mode =~# '^[n ]$' && !m.buffer && m.lhs =~# '^\%(<Space>\| \).'}),
        \ {_, m -> substitute(substitute(m.lhs, '^ ', '<Space>', ''), '|', '<Bar>', 'g')})
  for k in ['<Tab>', '<S-Tab>', '<C-p>', '<C-S-f>', '<C-S-e>', '<F2>', '<F3>', '<F4>', '<F5>', '<C-S-b>',
        \ '<C-M-i>', '<C-S-v>', '<C-S-h>', '<M-F12>', 'gr', 'K', '<C-LeftMouse>', '<C-w>n', '<C-w>v',
        \ '<C-w>s', '<C-w><C-n>', '<C-w><C-v>', '<C-w><C-s>'] + space
    execute 'nnoremap <buffer> <nowait> <silent>' k
          \ ':<C-u>call <SID>Say("Close the command-line window first (Ctrl+c, or :q)", "WarningMsg")<CR>'
  endfor
endfunction

function! s:CursorPopupsOff() abort
  for id in popup_list()
    if get(get(popup_getoptions(id), 'moved', []), 0) > 0
      call popup_close(id)
    endif
  endfor
endfunction
augroup vimzip
  autocmd!
  autocmd CmdwinEnter * call s:CmdwinKeys()
  autocmd BufEnter * if v:vim_did_enter && &buftype ==# '' && isdirectory(expand('<afile>'))
        \ | let s:dirbuf = str2nr(expand('<abuf>')) | call timer_start(0, {-> s:OpenDir(s:dirbuf)}) | endif
  autocmd BufEnter * let s:enter = [win_getid(), bufnr('')] | call timer_start(0, {-> s:KeepPanel(s:enter[0], s:enter[1])})
  autocmd BufEnter NERD_tree_* call timer_start(0, {-> s:OneTree()})
  autocmd BufEnter * if &buflisted && index(s:panels + ['vimzipmdpreview', 'vimzipreplace'], &filetype) >= 0 | call s:PanelReloaded() | endif
  autocmd VimEnter * call timer_start(5000, function('s:Prune'))
  autocmd VimEnter * call timer_start(3000, function('s:UpdateCheck'))
  autocmd VimEnter * call s:FastNERDTree()
  autocmd VimEnter * ++nested call s:Start()
  autocmd VimEnter * let s:bar_on = 1 | call s:BarRefresh()
  autocmd VimEnter * call s:Later()
  autocmd VimEnter * call timer_start(0, {-> s:Started()})
  autocmd VimEnter * call timer_start(0, {-> s:GitGutterOn()})
  autocmd VimEnter,BufWritePost * if !s:lite | call s:Words() | endif
  autocmd VimLeavePre * call s:SessionSave()
  autocmd TerminalOpen * call s:TermOpen(str2nr(expand('<abuf>')))
  " (a popup at the cursor closes when the cursor moves; vim compares line and column only, so one on
  " the first letter of a file, Space gc right after opening it, stayed over F4's terminal)
  autocmd ModeChanged *:t* call s:CursorPopupsOff()
  autocmd User ALELintPost call s:BarRefresh()
  autocmd BufEnter * call timer_start(0, {-> s:QuitIfOnlyPanels()})
  autocmd WinClosed * call timer_start(0, function({ft, t -> s:AfterClose(ft)}, [getwinvar(+expand('<amatch>'), '&filetype')]))
  " q closes fugitive's status and blame windows too (its own key is gq)
  autocmd FileType fugitive,fugitiveblame nmap <buffer> <silent> q gq
  " (and git's output, and a commit opened from the blame, where q began a recording)
  autocmd User FugitivePager if &filetype ==# 'git' && maparg('gq', 'n') !=# '' | nmap <buffer> <silent> <nowait> q gq| endif
  autocmd User FugitiveCommit,FugitiveTag nnoremap <buffer> <silent> <nowait> q :<C-u>call <SID>CloseBuf()<CR>
  autocmd WinClosed,BufWinEnter * call timer_start(0, {-> s:BlameAlone()})
  " Ctrl+w s / v from a side panel split the editor, not the panel (a second file tree)
  autocmd FileType nerdtree,tagbar,vimziptimeline for s:k in ['s', 'S', 'v', '<C-s>', '<C-v>']
        \ | execute 'nnoremap <buffer> <silent> <C-w>' . s:k ':call <SID>EditWin()<Bar>' . (s:k =~? 'v' ? 'vsplit' : 'split') . '<CR>'
        \ | endfor
  " git's versions of a file (diffs, blame, history) stay out of the tabs
  " (also one shown again: :split of a loaded buffer lists it, Space gd twice put git's copy in a tab)
  autocmd BufReadPost,BufWinEnter fugitive://* setlocal nobuflisted
  autocmd BufDelete * call s:TagbarFixbuf()
  autocmd BufWipeout * if exists('#TagbarAutoCmds#BufEnter') && tagbar#inspect('last_alt_bufnr') == expand('<abuf>')
        \ | call timer_start(0, function('s:TagbarAlt')) | endif
  " and so does the history (GV), a buffer named after git's log arguments (p --graph)
  autocmd FileType GV setlocal nobuflisted
  autocmd FileType GV nnoremap <buffer> <silent> gb :<C-u>call <SID>GvBrowse()<CR>
  " and so do the quickfix and location lists (Tab and Space q would show them in the editor)
  autocmd FileType qf setlocal nobuflisted
  autocmd FileType qf nnoremap <buffer> <silent> <C-v> :<C-u>call <SID>QfOpen('vsplit')<CR>
        \| nnoremap <buffer> <silent> <C-x> :<C-u>call <SID>QfOpen('split')<CR>
        \| nnoremap <buffer> <silent> q :<C-u>close<CR>
  " (Enter or a double click in an empty list, the problems with none: nothing, not "E42: No Errors")
  " (zv: from a mapping vim leaves the fold closed that the place is in)
  autocmd FileType qf nnoremap <buffer> <silent> <expr> <CR> <SID>QfEmpty() ? '' : "\<CR>zv"
        \| nnoremap <buffer> <silent> <expr> <2-LeftMouse> <SID>QfEmpty() ? '' : "\<2-LeftMouse>zv"
  " the timeline lives under the tree: it goes away and comes back with it
  autocmd BufWinLeave NERD_tree_* call timer_start(0, {-> s:TreeGone()})
  autocmd BufWinEnter NERD_tree_* call timer_start(0, {-> s:TreeBack()})
  " a timeline comparison left by opening another file in one of its windows (Tab, the tree, Ctrl+p)
  autocmd BufWinEnter * if get(s:tl, 'viewing', 0) && get(w:, 'vimzip_tl', 0) && bufname('') !~# '^fugitive://'
        \ && bufnr('') != s:BufOf(s:tl.file) | call timer_start(0, {-> s:TimelineCloseDiff(1)}) | endif
  autocmd BufEnter * call s:RevealInTree()
  autocmd BufWritePost * call timer_start(0, {-> s:RevealInTree()})
  " (open beside / below as in every list: the tree's own s / i keep working)
  autocmd FileType nerdtree nmap <buffer> <silent> <C-v> s| nmap <buffer> <silent> <C-x> i
  autocmd FileType nerdtree call s:TreeIgnoredSyntax()
  " long names stay on one line, cut with … (the selected one is shown whole, see s:TreeHover)
  autocmd FileType nerdtree setlocal nowrap list listchars=extends:…
augroup END

" the selected tree line, when too long for the tree, shown whole in a popup laid over it
function! s:TreeHoverClose() abort
  if get(s:, 'hover', 0)
    call popup_close(s:hover)
    let s:hover = 0
  endif
endfunction
function! s:TreeHover() abort
  call s:TreeHoverClose()
  let line = getline('.')
  " what is drawn: without the node delimiters and the git flag's brackets (concealed)
  let shown = substitute(substitute(line, '\[\([^\]]*\)\]', '\1', ''), g:NERDTreeNodeDelimiter, '', 'g')
  let info = getwininfo(win_getid())[0]
  if strdisplaywidth(shown) < info.width - info.textoff || winsaveview().leftcol
    return
  endif
  let s:hover = popup_create(line, {'line': info.winrow + winline() - 1, 'col': info.wincol + info.textoff,
        \ 'highlight': 'CursorLine', 'zindex': 50, 'wrap': 0, 'padding': [0, 1, 0, 0]})
  call win_execute(s:hover, 'setlocal syntax=nerdtree conceallevel=3 concealcursor=nvic | call s:TreeIgnoredSyntax()')
endfunction
augroup vimzip_hover
  autocmd!
  autocmd CursorMoved,TextChanged,WinScrolled,WinEnter * if &filetype ==# 'nerdtree' && win_gettype() ==# '' | call s:TreeHover() | endif
  autocmd WinLeave * call s:TreeHoverClose()
augroup END

" ─── images and PDFs ─────────────────────────────────────────────────────────────────────────────
" Opened like any file (tree, Ctrl+p, :e), in a read-only tab: a picture drawn with half blocks,
" two pixels a cell (bin/vimzip-view), redrawn to fit when the window changes size; a PDF as its
" text (pdftotext when installed, else vimzip-view), to read, search and copy. o opens the file
" in the system viewer.
let s:view = $VIMZIP . '/bin/vimzip-view'
let s:img_hl = {}  " highlight group: its definition, again after a :colorscheme
function! s:ViewOpen(buf, kind) abort
  if bufname(a:buf) =~# '^fugitive://'
    " a version from git (timeline, Space gd): after fugitive has read it, from a copy of it (not
    " from a timer: one ran while fugitive waited for git and locked the buffer it was reading
    " into, E21)
    let s:view_git = add(get(s:, 'view_git', []), [a:buf, a:kind])
    augroup vimzip_view_git
      autocmd!
      autocmd SafeState * ++once call s:ViewGitLater()
    augroup END
    return
  endif
  if bufname(a:buf) =~# '^\(tar\|zip\)file://'
    call setbufvar(a:buf, 'vimzip_src', vimzip#archive#Copy(bufname(a:buf)))
  endif
  let b:vimzip_view = a:kind
  setlocal buftype= noswapfile noundofile undolevels=-1 bufhidden= nomodeline
  let &l:filetype = 'vimzip' . a:kind
  silent! call gitgutter#buffer_disable(a:buf)
  nnoremap <buffer> <silent> o :<C-u>call <SID>ViewExternal()<CR>
  nnoremap <buffer> <silent> <C-l> :<C-u>call <SID>PixAgain()<CR>
  call s:ViewFill(a:buf, ['', '  Loading ' . expand('%:t') . ' ...'])
  if a:kind ==# 'pdf'
    nnoremap <buffer> <silent> t :<C-u>call <SID>PdfToggle()<CR>
    " (in the text: the keys as usual, n the next match)
    for [s:k, s:n] in [['n', 1], ['<PageDown>', 1], ['p', -1], ['<PageUp>', -1]]
      execute 'nnoremap <buffer> <silent> <expr>' s:k 'get(b:, "vimzip_page", 0) ? ":<C-u>call <SID>PdfPage(' . s:n
            \ . ' * v:count1)<CR>" : "' . substitute(s:k, '<', '\\<', '') . '"'
    endfor
    call s:PdfOpen(a:buf)
  else
    unlet! b:vimzip_size
    call s:ImgRender(a:buf)
  endif
endfunction
function! s:ViewGitLater() abort
  let [todo, s:view_git] = [get(s:, 'view_git', []), []]
  for [buf, kind] in todo
    if bufexists(buf)
      call s:ViewGit(buf, kind)
    endif
  endfor
endfunction
function! s:ViewGit(buf, kind) abort
  let [rev, dir] = FugitiveParse(bufname(a:buf))
  let tmp = tempname() . '.' . fnamemodify(bufname(a:buf), ':e')
  call system('git --git-dir=' . shellescape(dir) . ' cat-file blob ' . shellescape(rev) . ' > ' . shellescape(tmp))
  call setbufvar(a:buf, 'vimzip_view', a:kind)
  call setbufvar(a:buf, 'vimzip_src', v:shell_error ? '' : tmp)
  call setbufvar(a:buf, 'vimzip_rev', rev =~# '^:' ? 'staged' : 'at ' . rev[: 6])
  call setbufvar(a:buf, '&filetype', 'vimzip' . a:kind)
  call win_execute(bufwinid(a:buf), 'setlocal ' . s:view_opts)
  call s:ViewFill(a:buf, ['', '  Loading ...'])
  if a:kind ==# 'pdf'
    call s:PdfOpen(a:buf)
  else
    call s:ImgRender(a:buf)
  endif
endfunction
" the file to draw: the buffer's, or the copy taken from git
function! s:ViewFile(buf) abort
  return getbufvar(a:buf, 'vimzip_src', fnamemodify(bufname(a:buf), ':p'))
endfunction
function! s:ViewFill(buf, lines) abort
  call setbufvar(a:buf, '&modifiable', 1)
  silent call deletebufline(a:buf, 1, '$')
  call setbufline(a:buf, 1, a:lines)
  call setbufvar(a:buf, '&modifiable', 0)
  call setbufvar(a:buf, '&modified', 0)
endfunction
function! s:ViewHeader(buf, info) abort
  let size = getfsize(s:ViewFile(a:buf))
  let kb = size / 1024
  let name = fnamemodify(bufname(a:buf), ':t') . (getbufvar(a:buf, 'vimzip_rev') !=# '' ? ' (' . getbufvar(a:buf, 'vimzip_rev') . ')' : '')
  " (in bytes under 1 KB: an empty file said 1 KB)
  return printf('  %s   %s   %s   o: open in viewer', name, a:info,
        \ size < 1024 ? max([size, 0]) . ' B' : kb >= 1024 ? printf('%.1f MB', kb / 1024.0) : kb . ' KB')
endfunction
" pictures in real pixels where the terminal can draw them (g:vimzip_images: 'auto', or 'sixel',
" 'kitty', 'octants', 'blocks'): kitty and Ghostty by kitty's own way, the terminals that tell vim they draw
" sixel (Windows Terminal, Konsole, WezTerm, foot, xterm, VTE built with it) by sixel; not inside
" tmux. Elsewhere half blocks, two pixels a cell.
function! s:Pixels(buf) abort
  let want = get(g:, 'vimzip_images', 'auto')
  if want !=# 'auto' || getbufvar(a:buf, 'vimzip_pix_failed', 0)
    return want =~# '^\(sixel\|kitty\)$' && !getbufvar(a:buf, 'vimzip_pix_failed', 0) ? want : ''
  endif
  if has('gui_running') || $TMUX !=# '' || $TERM =~# '^screen'
    return ''
  endif
  if &termguicolors && ($KITTY_WINDOW_ID !=# '' || $TERM . $VIMZIP_TERM =~# 'kitty\|ghostty' || $TERM_PROGRAM ==# 'ghostty')
    return 'kitty'
  endif
  " (the answer to vim's question at start, DA1: 4 among its numbers is sixel)
  return v:termda1 =~# '[?;]4[;c]' ? 'sixel' : ''
endfunction
" without pixels, a cell split in 2 x 4 parts (the octants of Unicode 16) where the terminal draws
" those characters itself, as VTE 0.80 does (GNOME Terminal, Terminator...): four times finer than half
" blocks. g:vimzip_images = 'octants' for others whose font has them.
function! s:Octants() abort
  let want = get(g:, 'vimzip_images', 'auto')
  return want ==# 'octants' || want ==# 'auto' && str2nr($VTE_VERSION) >= 8000
endfunction
" a cell's size in screen pixels: the terminal's, or g:vimzip_cell_pixels
function! s:CellPixels() abort
  let c = get(g:, 'vimzip_cell_pixels', [])
  if type(c) == v:t_list && len(c) == 2
    return c
  endif
  " (Windows Terminal draws sixel as if its cells were 10 x 20, whatever the font)
  if $WT_SESSION !=# ''
    return [10, 20]
  endif
  let c = exists('*getcellpixels') ? getcellpixels() : []
  return len(c) == 2 && c[0] > 0 && c[1] > 0 ? c : [10, 20]
endfunction
" the window's size in cells for the picture, under the header line and a blank one
function! s:ImgRender(buf) abort
  let w = bufwinid(a:buf)
  let page = getbufvar(a:buf, 'vimzip_page', 0)
  if w < 0 || getbufvar(a:buf, 'vimzip_view') !=# 'image' && !page
    return
  endif
  let size = [max([4, winwidth(w) - 2]), max([2, winheight(w) - 3])]
  let kind = s:Pixels(a:buf)
  let key = size + [kind] + (page ? [page] : [])
  if page && kind ==# ''
    " (the terminal no longer draws pixels: the PDF's text)
    call setbufvar(a:buf, 'vimzip_page', 0)
    call s:PdfRead(a:buf)
    return
  endif
  if getbufvar(a:buf, 'vimzip_size', []) == key
    return
  endif
  call setbufvar(a:buf, 'vimzip_size', key)
  if !executable(s:view)
    call s:ViewFill(a:buf, ['', '  vimzip-view is missing from ' . fnamemodify(s:view, ':h') . ': o opens the picture elsewhere'])
    return
  endif
  let out = []
  if page
    " a PDF's page: drawn by pdftoppm at the size it is shown, fitted by vimzip-view
    let cell = s:CellPixels()
    let [pw, ph] = getbufvar(a:buf, 'vimzip_pdf_size', [612, 792])
    let [mw, mh] = [size[0] * cell[0], size[1] * cell[1]]
    let fit = mw * ph > mh * pw ? '-scale-to-x -1 -scale-to-y ' . mh : '-scale-to-x ' . mw . ' -scale-to-y -1'
    let cmd = ['sh', '-c', printf('pdftoppm -f %d -l %d -png %s -singlefile %s | %s %s - %d %d %d %d', page, page, fit,
          \ shellescape(s:ViewFile(a:buf)), shellescape(s:view), kind, size[0], size[1], cell[0], cell[1])]
    let Done = {-> s:PixShow(a:buf, out, key)}
  elseif kind !=# ''
    let cell = s:CellPixels()
    let cmd = [s:view, kind, s:ViewFile(a:buf), size[0], size[1], cell[0], cell[1]]
    let Done = {-> s:PixShow(a:buf, out, key)}
  else
    let cmd = [s:view, s:Octants() ? 'cells' : 'image', s:ViewFile(a:buf), size[0], size[1]] + (&termguicolors ? [] : ['256'])
    let Done = {-> s:ImgShow(a:buf, out, size)}
  endif
  " (the drawing for the size before is no longer wanted: dragging a border started one for each
  " step, a big picture's dozen at once took gigabytes)
  call s:ImgStop(a:buf)
  let s:img_gen = get(s:, 'img_gen', 0) + 1
  let gen = s:img_gen
  call setbufvar(a:buf, 'vimzip_gen', gen)
  call setbufvar(a:buf, 'vimzip_job', job_start(cmd, {'out_cb': {_, l -> add(out, l)},
        \ 'err_cb': {_, l -> add(out, 'error: ' . l)},
        \ 'close_cb': {_ -> bufexists(a:buf) && getbufvar(a:buf, 'vimzip_gen') == gen ? Done() : 0}}))
endfunction
function! s:ImgStop(buf) abort
  let job = getbufvar(a:buf, 'vimzip_job', '')
  if type(job) == v:t_job && job_status(job) ==# 'run'
    call job_stop(job, 'kill')
  endif
  " (and what it leaves is not shown)
  call setbufvar(a:buf, 'vimzip_gen', 0)
endfunction
function! s:ImgShow(buf, out, size) abort
  " (gone, or resized again while drawing: that drawing is not shown)
  if !bufexists(a:buf) || getbufvar(a:buf, 'vimzip_size', [])[: 1] != a:size
    return
  endif
  call s:PixForget(a:buf)
  if empty(a:out) || a:out[0] =~# '^error: '
    let msg = empty(a:out) ? 'no output' : substitute(a:out[0], '^error: \(vimzip-view: \)\=', '', '')
    call s:ViewFill(a:buf, [s:ViewHeader(a:buf, 'cannot be shown'), '', '  ' . msg])
    return
  endif
  let [dims, format] = split(a:out[0] . ' ?')[0 : 1]
  let [rows, props] = s:BlockRows(a:out[1 :], a:size[0])
  call s:ViewFill(a:buf, [s:ViewHeader(a:buf, format . ' ' . substitute(dims, 'x', ' x ', '')), ''] + rows)
  for [lnum, col, length, name] in props
    call prop_add(lnum + 2, col, {'length': length, 'type': name, 'bufnr': a:buf})
  endfor
endfunction
" vimzip-view's rows of half blocks: [lines, [[line, col, length, group], ...]], centered in width
function! s:BlockRows(rows, width) abort
  let [lines, props] = [[], []]
  let gui = &termguicolors
  for row in a:rows
    let runs = map(split(row), 'split(v:val, ":")')
    let width = eval(join(map(copy(runs), 'v:val[0]'), '+'))
    let text = repeat(' ', max([0, (a:width - width) / 2]) + 1)
    for run in runs
      " (half blocks: the upper half in the first color; octants: the character says which parts)
      let [n, top, bottom] = run[: 2]
      let ch = len(run) > 3 ? nr2char(str2nr(run[3], 16)) : '▀'
      " a group per color, not per pair of them (vim has room for about 20000 groups): one
      " property gives the upper half's color, another the lower's, and vim combines the two
      for [name, hl] in [['VimzipImgF_' . top, (gui ? 'guifg=#' : 'ctermfg=') . top],
            \            ['VimzipImgB_' . bottom, (gui ? 'guibg=#' : 'ctermbg=') . bottom]]
        call s:ImgGroup(name, hl)
        call add(props, [len(lines) + 1, len(text) + 1, str2nr(n) * len(ch), name])
      endfor
      let text .= repeat(ch, str2nr(n))
    endfor
    call add(lines, text)
  endfor
  return [lines, props]
endfunction
function! s:ImgGroup(name, hl) abort
  if !has_key(s:img_hl, a:name)
    let s:img_hl[a:name] = a:hl
    execute 'highlight' a:name a:hl
    call prop_type_add(a:name, {'highlight': a:name})
  endif
endfunction
" the picture from vimzip-view in pixels: its first line says the cells it takes
function! s:PixShow(buf, out, key) abort
  if !bufexists(a:buf) || getbufvar(a:buf, 'vimzip_size', []) != a:key
    return
  endif
  if len(a:out) < 2 || a:out[0] =~# '^error: ' || a:out[1] =~# '^error: '
    if len(a:key) > 3
      " (a page pdftoppm could not draw: the text)
      call setbufvar(a:buf, 'vimzip_page', 0)
      call s:PdfRead(a:buf)
      return
    endif
    " (a picture the terminal's way could not make: half blocks, which say why if they fail too)
    call setbufvar(a:buf, 'vimzip_pix_failed', 1)
    call setbufvar(a:buf, 'vimzip_size', [])
    call s:ImgRender(a:buf)
    return
  endif
  call s:PixForget(a:buf)
  let [dims, format, cols, rows] = split(a:out[0])
  let [cols, rows] = [str2nr(cols), str2nr(rows)]
  let pad = max([0, (a:key[0] - cols) / 2]) + 1
  let pages = getbufvar(a:buf, 'vimzip_pages', 0)
  let header = len(a:key) > 3 ? s:ViewHeader(a:buf, printf('page %d%s   n p: pages   t: text', a:key[3], pages ? ' of ' . pages : ''))
        \ : s:ViewHeader(a:buf, format . ' ' . substitute(dims, 'x', ' x ', ''))
  if a:key[2] ==# 'kitty'
    " sent once, then shown by the placeholders in the text, which vim scrolls and redraws as any
    " text (the image's number is their color)
    let id = 0xA000 + a:buf
    call s:KittySend(id, a:out[1], cols, rows)
    let name = 'VimzipKitty' . id
    call s:ImgGroup(name, printf('guifg=#%06x', id))
    let rows_text = a:out[2 :]
    call s:ViewFill(a:buf, [header, ''] + map(copy(rows_text), 'repeat(" ", pad) . v:val'))
    for i in range(len(rows_text))
      call prop_add(i + 3, pad + 1, {'length': len(rows_text[i]), 'type': name, 'bufnr': a:buf})
    endfor
    call setbufvar(a:buf, 'vimzip_pix', {'kind': 'kitty', 'id': id})
  else
    call s:ViewFill(a:buf, [header, ''] + repeat([''], rows))
    call setbufvar(a:buf, 'vimzip_pix', {'kind': 'sixel', 'items': [{'lnum': 3, 'data': a:out[1 :], 'col': pad}]})
    call s:PixDraw(1)
  endif
endfunction
function! s:KittySend(id, data, cols, rows) abort
  let [i, n] = [0, len(a:data)]
  while i < n
    let more = i + 4096 < n
    " (q=2: no answers, which vim would take for typed keys)
    let ctl = i == 0 ? printf('a=T,U=1,f=100,i=%d,c=%d,r=%d,q=2,m=%d', a:id, a:cols, a:rows, more) : 'm=' . more
    call echoraw("\e_G" . ctl . ';' . a:data[i : i + 4095] . "\e\\")
    let i += 4096
  endwhile
endfunction
" a picture shown before (another size, or the buffer goes): the terminal's copy let go
function! s:PixForget(buf) abort
  let p = getbufvar(a:buf, 'vimzip_pix', {})
  for id in get(p, 'kind', '') ==# 'kitty' ? get(p, 'ids', [get(p, 'id', 0)]) : []
    call echoraw(printf("\e_Ga=d,d=I,i=%d,q=2\e\\", id))
  endfor
  call setbufvar(a:buf, 'vimzip_pix', {})
endfunction
" sixel pictures are drawn over vim's screen, which does not know they are there: drawn again
" whenever the windows, their scrolling or a popup over them change (vim redraws everything first:
" what it drew over them as blank left pieces behind), and not while a popup covers them
let s:pix_sig = ''
let s:pix_shown = 0
function! s:PixDraw(force) abort
  let wins = gettabinfo(tabpagenr())[0].windows
  " each row of cells of each picture in view: [screen row, col, its sixel]
  let todo = []
  for w in wins
    let p = getbufvar(winbufnr(w), 'vimzip_pix', {})
    if get(p, 'kind', '') ==# 'sixel'
      let col = win_screenpos(w)[1]
      for it in p.items
        for r in range(len(it.data))
          let row = screenpos(w, it.lnum + r, 1).row
          if row && !s:PixCovered([row, col + it.col, 1, winwidth(w) - it.col])
            call add(todo, [row, col + it.col, it.data[r]])
          endif
        endfor
      endfor
    endif
  endfor
  if empty(todo) && !s:pix_shown
    return
  endif
  let sig = string([tabpagenr(), &lines, &columns, map(copy(todo), 'v:val[0 : 1] + [len(v:val[2])]'),
        \ map(copy(wins), '[v:val, winbufnr(v:val), win_screenpos(v:val), winwidth(v:val), winheight(v:val)]')])
  if !a:force && sig ==# s:pix_sig
    return
  endif
  let s:pix_sig = sig
  " (the screen brought up to date first: lines vim still had to draw cleared the picture)
  if s:pix_shown
    redraw!
  else
    redraw
  endif
  let s:pix_shown = !empty(todo)
  if s:pix_shown
    call echoraw("\e7" . join(map(todo, '"\e[" . v:val[0] . ";" . v:val[1] . "H" . v:val[2]'), '') . "\e8")
  endif
endfunction
function! s:PixAgain() abort
  redraw!
  let s:pix_shown = 0
  call s:PixDraw(1)
endfunction
function! s:PixCovered(r) abort
  if empty(a:r)
    return 0
  endif
  for id in popup_list()
    let p = popup_getpos(id)
    if get(p, 'visible', 0) && p.line <= a:r[0] + a:r[2] - 1 && p.line + p.height - 1 >= a:r[0]
          \ && p.col <= a:r[1] + a:r[3] - 1 && p.col + p.width - 1 >= a:r[1]
      return 1
    endif
  endfor
  return 0
endfunction
" a PDF: its pages as pictures where the terminal draws pixels and pdftoppm (poppler) is there, t
" for its text (to search and copy); else the text
function! s:PdfOpen(buf) abort
  if getbufvar(a:buf, 'vimzip_pdf_text', 0) || s:Pixels(a:buf) ==# '' || !executable('pdftoppm')
    call setbufvar(a:buf, 'vimzip_page', 0)
    call s:PdfRead(a:buf)
    return
  endif
  let info = executable('pdfinfo') ? systemlist('pdfinfo ' . shellescape(s:ViewFile(a:buf))) : []
  let n = str2nr(matchstr(join(info, "\n"), 'Pages:\s*\zs\d\+'))
  let size = matchlist(join(info, "\n"), 'Page size:\s*\([0-9.]\+\) x \([0-9.]\+\)')
  call setbufvar(a:buf, 'vimzip_pages', n)
  call setbufvar(a:buf, 'vimzip_pdf_size', empty(size) ? [612, 792] : [str2float(size[1]), str2float(size[2])])
  call setbufvar(a:buf, 'vimzip_page', max([1, getbufvar(a:buf, 'vimzip_page', 1)]))
  call setbufvar(a:buf, 'vimzip_size', [])
  call s:ImgRender(a:buf)
endfunction
function! s:PdfPage(step) abort
  let page = get(b:, 'vimzip_page', 0)
  if !page
    return
  endif
  let last = get(b:, 'vimzip_pages', 0)
  let to = max([1, last ? min([last, page + a:step]) : page + a:step])
  if to != page
    let b:vimzip_page = to
    call s:ImgRender(bufnr(''))
  endif
endfunction
function! s:PdfToggle() abort
  let b:vimzip_pdf_text = get(b:, 'vimzip_page', 0) > 0
  " (back to the page it was on)
  let b:vimzip_page = b:vimzip_pdf_text ? b:vimzip_page : get(b:, 'vimzip_pdf_last', 1)
  let b:vimzip_pdf_last = b:vimzip_page
  call s:PixForget(bufnr(''))
  let b:vimzip_size = []
  call s:PdfOpen(bufnr(''))
endfunction
function! s:PdfRead(buf) abort
  let file = s:ViewFile(a:buf)
  let cmd = executable('pdftotext') ? ['pdftotext', '-layout', '-enc', 'UTF-8', file, '-'] : [s:view, 'pdf', file]
  let [out, err] = [[], []]
  call job_start(cmd, {'out_cb': {_, l -> add(out, l)}, 'err_cb': {_, l -> add(err, l)},
        \ 'close_cb': {_ -> s:PdfShow(a:buf, out, err, fnamemodify(cmd[0], ':t'))}})
endfunction
" pages are separated by form feeds: a line for each new page instead
function! s:PdfShow(buf, out, err, tool) abort
  if !bufexists(a:buf)
    return
  endif
  let pages = [[]]
  for l in a:out
    let parts = split(l, "\f", 1)
    call add(pages[-1], parts[0])
    for p in parts[1 :]
      call add(pages, p ==# '' ? [] : [p])
    endfor
  endfor
  if len(pages) > 1 && empty(filter(copy(pages[-1]), 'v:val !~# "^\\s*$"'))
    call remove(pages, -1)  " pdftotext ends the last page with one too
  endif
  " (a PDF the tool could not read has no pages to count: it said 1 page)
  let unread = !empty(a:err) && empty(filter(copy(a:out), 'v:val =~# "\\S"'))
  let lines = [s:ViewHeader(a:buf, (unread ? 'cannot be read' : len(pages) . (len(pages) == 1 ? ' page' : ' pages')) . ', text by ' . a:tool
        \ . (s:Pixels(a:buf) !=# '' && executable('pdftoppm') ? '   t: pages' : ''))]
  if empty(filter(copy(a:out), 'v:val =~# "\\S"'))
    call extend(lines, ['', '  ' . (empty(a:err) ? 'No text in this PDF (scanned pages are pictures).' : a:err[0])])
  else
    for i in range(len(pages))
      call extend(lines, ['', '── page ' . (i + 1) . ' ' . repeat('─', 60), ''] + pages[i])
    endfor
  endif
  call s:ViewFill(a:buf, lines)
endfunction
function! s:ViewExternal() abort
  if s:OpenExternal(s:ViewFile(bufnr('')))
    call s:Say('Opened in the system viewer: ' . expand('%:t'))
  else
    call s:Say('No system viewer here (xdg-open), e.g. over ssh', 'WarningMsg')
  endif
endfunction
" a file or link in the system's own program (viewer, browser): 0 where there is none (over ssh)
function! s:OpenExternal(target) abort
  let t = a:target
  if executable('wslpath') && executable('explorer.exe') && !executable('wslview')
    " (a link as it is; a file by its Windows path)
    let cmd = ['explorer.exe', t =~# '^\a\+://' ? t : trim(system('wslpath -w ' . shellescape(t)))]
  else
    " (not open: on some Linux systems that is openvt, which starts a console)
    let cmd = map(filter(['xdg-open', 'wslview'], 'executable(v:val)')[: 0], '[v:val, t]')
    let cmd = empty(cmd) ? [] : cmd[0]
  endif
  if empty(cmd) || $DISPLAY ==# '' && $WAYLAND_DISPLAY ==# '' && cmd[0] ==# 'xdg-open'
    return 0
  endif
  call job_start(cmd, {'stoponexit': '', 'in_io': 'null', 'out_io': 'null', 'err_io': 'null'})
  return 1
endfunction
" no line numbers or cursor line over a picture; redrawn to fit after a resize
let s:view_opts = 'nonumber norelativenumber nocursorline nolist nowrap signcolumn=no colorcolumn= foldcolumn=0'
function! s:ViewWindow() abort
  if exists('b:vimzip_view')
    execute 'setlocal' s:view_opts
    call s:ImgRender(bufnr(''))
  endif
endfunction
let s:view_files = '*.{png,PNG,jpg,JPG,jpeg,JPEG,gif,GIF,webp,WEBP,bmp,BMP,tif,TIF,tiff,TIFF}'
augroup vimzip_view
  autocmd!
  execute 'autocmd BufReadCmd' s:view_files 'call s:ViewOpen(str2nr(expand("<abuf>")), "image")'
  autocmd BufReadCmd *.{pdf,PDF} call s:ViewOpen(str2nr(expand('<abuf>')), 'pdf')
  " never write the drawing or the text over the file
  execute 'autocmd BufWriteCmd' s:view_files . ',*.{pdf,PDF} echohl WarningMsg | echo "Read-only view" | echohl None'
  autocmd BufWinEnter * call s:ViewWindow()
  autocmd WinResized,VimResized * for s:w in gettabinfo(tabpagenr())[0].windows | call s:ImgRender(winbufnr(s:w)) | endfor
  autocmd ColorScheme * for [s:n, s:d] in items(s:img_hl) | execute 'highlight' s:n s:d | endfor
  autocmd SafeState,SafeStateAgain * call s:PixDraw(0)
  " (a long message or a prompt scrolled the screen, vim came back from the background: again)
  autocmd CmdlineLeave,VimResume,FocusGained * let s:pix_sig = ''
  autocmd BufWipeout,BufUnload * call s:PixForget(str2nr(expand('<abuf>'))) | call s:ImgStop(str2nr(expand('<abuf>')))
  " (the terminal's answer came after a picture was opened: in pixels now)
  autocmd TermResponseAll da1 for s:b in getbufinfo({'bufloaded': 1}) | if getbufvar(s:b.bufnr, 'vimzip_view') ==# 'image'
        \ | call setbufvar(s:b.bufnr, 'vimzip_size', []) | call s:ImgRender(s:b.bufnr) | endif | endfor
augroup END

" ─── keys ────────────────────────────────────────────────────────────────────────────────────────
" keys: vim's own keys where vim has one (gd, gr, K, ]c, ]e, Ctrl+w ...), VSCode's F-keys and
" Ctrl+ combinations, and Space + a letter per group (f find, g git, c code, t terminal, d debug)

" find: Space f
nnoremap <silent> <C-p> :<C-u>call <SID>Buf('Files')<CR>
nnoremap <silent> <C-S-f> :<C-u>call <SID>Buf('Find')<CR>
xnoremap <silent> <C-S-f> <Esc>:call <SID>FindText(<SID>Selection())<CR>
nnoremap <silent> <leader>ff :<C-u>call <SID>Buf('Files')<CR>
nnoremap <silent> <leader>fs :<C-u>call <SID>Buf('Find')<CR>
xnoremap <silent> <leader>fs <Esc>:call <SID>FindText(<SID>Selection())<CR>
nnoremap <silent> <leader>fw :<C-u>call <SID>FindText(<SID>Word())<CR>
xnoremap <silent> <leader>fw <Esc>:call <SID>FindText(<SID>Selection())<CR>
nnoremap <silent> <leader>fb :<C-u>call <SID>Buf('Buffers')<CR>
nnoremap <silent> <leader>fr :<C-u>call <SID>Buf('History')<CR>
nnoremap <silent> <leader>fp :<C-u>call <SID>PickProject()<CR>
function! s:Selection() abort
  return join(s:SelectedLines(), "\n")
endfunction
" (a block to the end of each line, Ctrl+v and $: getregion() stops at the column of its corner)
function! s:SelectedLines() abort
  let view = winsaveview()
  normal! gv
  let [from, to] = [getpos('v'), getpos('.')]
  if mode() ==# "\<C-v>" && winsaveview().curswant == v:maxcol
    let left = min([virtcol('v', 1)[0], virtcol('.', 1)[0]])
    let lines = getline(min([from[1], to[1]]), max([from[1], to[1]]))
    " (a tab the block starts within: its rest as spaces, as y copies it)
    call map(lines, {_, l -> [l, matchstr(l, '\%>' . (left - 1) . 'v.*')]})
    call map(lines, {_, l -> repeat(' ', strdisplaywidth(strpart(l[0], 0, strlen(l[0]) - strlen(l[1]))) - left + 1) . l[1]})
  else
    let lines = getregion(from, to, {'type': mode()})
  endif
  execute "normal! \<Esc>"
  call winrestview(view)
  return lines
endfunction

" tabs and files
nnoremap <silent> <Tab> :<C-u>call <SID>Buf('bnext')<CR>
nnoremap <silent> <S-Tab> :<C-u>call <SID>Buf('bprevious')<CR>
nnoremap <silent> <leader>q :<C-u>call <SID>CloseBuf()<CR>
nnoremap <silent> <C-s> :<C-u>call <SID>Save()<CR>
inoremap <silent> <C-s> <C-o>:call <SID>Save()<CR>
xnoremap <silent> <C-s> <Esc>:call <SID>Save()<CR>
xnoremap <C-c> y

" panels: Space e explorer, Space o outline, Space a AI agent (and VSCode's keys)
nnoremap <silent> <F2> :<C-u>call <SID>Explorer()<CR>
nnoremap <silent> <C-S-e> :<C-u>call <SID>Explorer()<CR>
" every action by name (the tree and panels too: it is done in the file)
nnoremap <silent> <leader>p :<C-u>call vimzip#menu#Palette(0)<CR>
xnoremap <silent> <leader>p :<C-u>call vimzip#menu#Palette(1)<CR>
nnoremap <silent> <C-S-p> :<C-u>call vimzip#menu#Palette(0)<CR>
xnoremap <silent> <C-S-p> :<C-u>call vimzip#menu#Palette(1)<CR>
" (a terminal without Ctrl+Shift codes sends Ctrl+p for it: that stays the files)
nnoremap <silent> <C-p> :<C-u>call <SID>Buf('Files')<CR>
xnoremap <C-p> <C-p>
tnoremap <silent> <C-S-e> <C-w>:if <SID>NotInPopup() <Bar> call <SID>Explorer() <Bar> endif<CR>
nnoremap <silent> <leader>e :<C-u>call <SID>Explorer()<CR>
nnoremap <silent> <F3> :<C-u>call <SID>Outline()<CR>
nnoremap <silent> <leader>o :<C-u>call <SID>Outline()<CR>
nnoremap <silent> <C-M-i> :<C-u>call <SID>ToggleAi()<CR>
tnoremap <silent> <C-M-i> <C-w>:if <SID>NotInPopup() <Bar> call <SID>ToggleAi() <Bar> endif<CR>
nnoremap <silent> <leader>a :<C-u>call <SID>ToggleAi()<CR>
" with a selection: that code to the agent; Space ci: this line and its error
xnoremap <silent> <leader>a :<C-u>call <SID>AiSend(1)<CR>
xnoremap <silent> <C-M-i> :<C-u>call <SID>AiSend(1)<CR>
nnoremap <silent> <leader>ci :<C-u>call <SID>AiSend(0)<CR>
xnoremap <silent> <leader>ci :<C-u>call <SID>AiSend(1)<CR>

" terminal: Space t; inside a terminal Ctrl+w s / v open another one below / beside (like windows)
nnoremap <silent> <F4> :<C-u>call <SID>ToggleTerm()<CR>
tnoremap <silent> <F4> <C-w>:if <SID>NotInPopup() <Bar> call <SID>ToggleTerm() <Bar> endif<CR>
nnoremap <silent> <leader>tt :<C-u>call <SID>ToggleTerm()<CR>
nnoremap <silent> <leader>ts :<C-u>call <SID>NewTerm(0)<CR>
nnoremap <silent> <leader>tv :<C-u>call <SID>NewTerm(1)<CR>
tnoremap <silent> <C-w>s <C-w>:if <SID>NotInPopup() <Bar> call <SID>NewTerm(0) <Bar> endif<CR>
tnoremap <silent> <C-w>v <C-w>:if <SID>NotInPopup() <Bar> call <SID>NewTerm(1) <Bar> endif<CR>

" windows: vim's Ctrl+w keys (s / v split, q close, = equal ...), plus Ctrl+h/j/k/l to move
" Ctrl+w s / v / n in a side panel split the editor instead (a split tree or terminal is no use)
for s:k in ['s', 'v', 'n', '<C-s>', '<C-v>', '<C-n>']
  execute 'nnoremap <silent> <C-w>' . s:k ':<C-u>call <SID>EditWin()<Bar>execute "wincmd ' . (s:k =~# 's' ? 's' : s:k =~# 'v' ? 'v' : 'n') . '"<CR>'
endfor
nnoremap <C-h> <C-w>h
nnoremap <C-j> <C-w>j
nnoremap <C-k> <C-w>k
nnoremap <C-l> <C-w>l

" links and file names: Ctrl+click (VSCode's), or gx at the cursor, in the files and the terminals.
" A link opens in the browser (over ssh, where there is none, it is copied); a file name, with
" its :line:col (file.c:12:5, file.c(12), Python's File "x.py", line 12, a/ b/ of a diff), in the
" editor at that place; a folder in the tree. Ctrl+click on anything else goes to its definition.
function! s:LinkAt(text, col, dir) abort
  let [t, c] = [a:text, a:col]
  " (the match of pattern that covers the column: [text, start] or [])
  let Covering = {pat -> s:Covering(t, c, pat)}
  " (anywhere on a Markdown link, its text too: where it goes)
  let md = Covering('\[[^\]]*\](\%(<[^>]\+>\|[^) ]\+\)\%(\s\+"[^"]*"\)\=)')
  let md = empty(md) ? [] : [matchstr(md[0], '\](\%(<\zs[^>]\+\ze>\|\zs[^) ]\+\)'), md[1]]
  " (a file in a Markdown link as the web writes it: docs/guide.md#install, my%20notes.md)
  if !empty(md) && md[0] !~# '^\a\+://'
    " (GitHub's src/main.c#L20: at that line)
    let anchor = str2nr(matchstr(md[0], '#L\zs\d\+'))
    let md[0] = s:Unescape(substitute(md[0], '#.*', '', ''))
  endif
  let m = !empty(md) ? md : Covering('\%(https\=\|ftp\|file\)://[^[:space:]<>"''`]\+')
  if !empty(m) && m[0] =~# '^\a\+://'
    let url = s:LinkTrim(m[0])
    if url !~# '^file://'
      return ['url', url]
    endif
    let m = [s:Unescape(substitute(url, '^file://\%(localhost\)\=\|[?#].*', '', 'g')), 0]
  endif
  " Python: File "x.py", line 12
  let py = matchlist(t, 'File "\([^"]\+\)", line \(\d\+\)')
  if !empty(py) && c > stridx(t, 'File "') && c <= matchend(t, 'File "[^"]\+", line \d\+')
    return s:LinkFile(py[1], str2nr(py[2]), 0, a:dir)
  endif
  if !empty(m)
    " (Node's stack traces: file:///a.mjs:3:5)
    let p = matchlist(m[0], '^\(.\{-}\):\(\d\+\)\%(:\(\d\+\)\)\=$')
    return empty(p) ? s:LinkFile(m[0], get(l:, 'anchor'), 0, a:dir) : s:LinkFile(p[1], str2nr(p[2]), str2nr(p[3]), a:dir)
  endif
  " a name with blanks, in quotes or at the start of the line up to its line number; one with [ ] or ( )
  " in it (web's app/(shop)/[id]/page.tsx); as vim takes a file name; without its commas (a.c,b.c)
  let at = '\%(:\d\+\%([:.]\d\+\)\=\|(\d\+\%(,\s*\d\+\)\=)\||\d\+\%( col \d\+\)\=\%(-\d\+\)\=|\)'
  for pat in ['\(["''`]\)[^"''`]* [^"''`]*\1' . at . '\=', '^\s*\zs\f[^:|]* [^:|]*' . at, '\%(\f\|[][()]\)\+' . at . '\=',
        \ '\f\+' . at . '\=', '\%(,\@!\f\)\+' . at . '\=']
    let m = Covering(pat)
    if !empty(m)
      let p = matchlist(m[0], '^\(["''`]\=\)\(.\{-}\)\1\%(:\(\d\+\)\%([:.]\(\d\+\)\)\=\|(\(\d\+\)\%(,\s*\(\d\+\)\)\=)\||\(\d\+\)\%( col \(\d\+\)\)\=\%(-\d\+\)\=|\)\=$')
      " (main(0) in the code is no line of a file called main)
      let [l, k] = p[3] . p[5] . p[7] !=# '' ? [p[3] . p[5] . p[7], p[4] . p[6] . p[8]] : s:LineAfter(strpart(t, m[1]), p[2])
      let link = p[3] ==# '' && p[2] !~# '[/.]' ? [] : s:LinkFile(p[2], str2nr(l), str2nr(k), a:dir)
      if empty(link) && p[2] =~# '#L\=\d\+$'
        let link = s:LinkFile(matchstr(p[2], '^.*\ze#'), str2nr(matchstr(p[2], '\d\+$')), 0, a:dir)
      endif
      if !empty(link)
        return link
      endif
    endif
  endfor
  return []
endfunction
" the line said after a name in other words: .NET's a.cs:line 3, PHP's a.php on line 3, a shell's a.sh: line 3,
" Sass' a.scss 3:5, a.ts (3,5), a.c[3], a.js#L3 (they opened the file at its top)
function! s:LineAfter(text, name) abort
  let rest = strpart(a:text, stridx(a:text, a:name) + len(substitute(a:name, '[.,;:(]\+$', '', '')))
  let m = matchlist(rest, '^["''`]\=\%(:\=,\=\s*\%(on \|at \)\=lines\= \(\d\+\)\%(,\= col\%(umn\|\.\)\= \(\d\+\)\)\=\|:\=\s\+\(\d\+\):\(\d\+\)\>'
        \ . '\|:\=\s*(\(\d\+\)\%([,:]\s*\(\d\+\)\)\=)\)')
  if !empty(m)
    return [m[1] . m[3] . m[5], m[2] . m[4] . m[6]]
  endif
  return matchlist(rest . ' ', '^\%(\[\|#L\=\)\(\d\+\)\%(,\s*\(\d\+\)\)\=\>')[1 : 2] ?? ['', '']
endfunction
" %20 and the like back to what they stand for (bytes: %ED%95%9C is one Hangul letter)
function! s:Unescape(s) abort
  return substitute(a:s, '%\(\x\x\)', '\=printf("%c", str2nr(submatch(1), 16))', 'g')
endfunction
function! s:Covering(text, col, pat) abort
  let start = 0
  while 1
    let [m, s, e] = matchstrpos(a:text, a:pat, start)
    if s < 0 || s >= a:col
      return []
    endif
    if a:col <= e
      return [m, s]
    endif
    let start = max([e, s + 1])
  endwhile
endfunction
" (a link's end without the sentence's punctuation, or a closing bracket it did not open)
function! s:LinkTrim(url) abort
  " (Korean right after it: a particle, https://x.com/a를, or what follows a closing ), not part of
  " it; a page's own Korean name, /wiki/한글, is)
  let u = substitute(a:url, '[[:alnum:]/_-]\zs\%(을\|를\|은\|는\|이\|가\|와\|과\|의\|도\|만\|에\|에서\|에는\|로\|으로\|까지\|부터\|이나\|나\|입니다\|이다\)[.,;:!?''"]*$', '', '')
  let u = substitute(u, '[.,;:!?''"]\+$', '', '')
  while u =~# ')[^\x00-\x7f]*$' && count(u, ')') > count(u, '(')
    let u = substitute(u, ')[^\x00-\x7f]*$', '', '')
  endwhile
  return u
endfunction
" ['file', path, line, col] for a name that is there (from this file's folder, then the project's),
" else []
function! s:LinkFile(name, lnum, col, dir) abort
  let n = substitute(a:name, '[.,;:]\+$', '', '')
  " (a name with a / or a . : a word in the code is a name to look up, not a file; but make's Makefile:3)
  let word = a:lnum > 0 ? '.' : '[/.]'
  if n !~# word || n =~# '^\.\+$'
    return []
  endif
  " (as it is, then without Korean right after or before it, src/main.c를, and a name=: what counts
  " as a file name takes them in)
  let bare = substitute(substitute(n, '[\x21-\x7e]\zs[^\x00-\x7f]\+$', '', ''), '^\%([^=]*=\)\=\%([^\x00-\x7f]\+\ze[\x21-\x7e]\)\=', '', '')
  let tries = []
  let names = filter(uniq([n, substitute(n, '[\x21-\x7e]\zs[^\x00-\x7f]\+$', '', ''), bare]), 'v:val =~# word && v:val !~# "^\\.\\+$"')
  " (webpack's own names: webpack:///./src/a.js)
  for n in map(names, 's:Home(substitute(v:val, "^///\\=\\ze\\./", "", ""))')
    let tries += n =~# '^/' ? [n] : [a:dir . '/' . n, getcwd() . '/' . n]
    " (git's a/ and b/ in a diff)
    if n =~# '^[ab]/'
      let tries += [a:dir . '/' . n[2 :], getcwd() . '/' . n[2 :]]
    endif
  endfor
  for f in tries
    if filereadable(f) || isdirectory(f) && a:name =~# '[/.]'
      return ['file', simplify(fnamemodify(f, ':p')), a:lnum, a:col]
    endif
  endfor
  return []
endfunction
" the folder a terminal's shell is in now (it may have cd'd), else vim's
function! s:TermCwd(buf) abort
  let job = term_getjob(a:buf)
  let pid = job_status(job) ==# 'run' ? job_info(job).process : 0
  let d = pid ? resolve('/proc/' . pid . '/cwd') : ''
  return isdirectory(d) ? d : getcwd()
endfunction
function! s:LinkOpen(link) abort
  if a:link[0] ==# 'url'
    if s:OpenExternal(a:link[1])
      call s:Say('Opened in the browser: ' . a:link[1])
    else
      call s:Copy(a:link[1])
      call s:Say('No browser here: the link is copied (' . a:link[1] . ')')
    endif
    return
  endif
  let [_, f, lnum, col] = a:link
  call s:EditWin()
  normal! m'
  execute 'edit' fnameescape(fnamemodify(f, ':~:.'))
  if lnum > 0
    call cursor(lnum, max([1, col]))
    normal! zvzz
  endif
endfunction
" the file an import names there
function! s:Import(b, lnum, col, dir) abort
  let line = get(getbufline(a:b, a:lnum), 0, '')
  if getbufvar(a:b, '&buftype') !=# '' || len(line) > 1000
    return ''
  endif
  let include = getbufvar(a:b, '&filetype') =~# '^\(c\|cpp\|objc\|objcpp\)$' ? matchstr(line, '^\s*#\s*\(include\|import\)\s*[<"]\zs[^>"]\+') : ''
  return include !=# '' && a:b == bufnr('') ? s:IncludeFile(include) : vimzip#import#File(line, a:col, a:dir, getbufvar(a:b, '&filetype'))
endfunction
" gf: vim's, but for an import it does not know or takes for a folder, "a b.txt" and doc.md#part
function! s:GoFile(keys) abort
  let [name, dir] = [expand('<cfile>'), expand('%:p:h')]
  let link = s:Import(bufnr(''), line('.'), col('.'), dir)
  if link ==# '' && &buftype ==# '' && name !=# '' && findfile(name) ==# '' && finddir(name) ==# ''
    let found = s:LinkIn(win_getid(), line('.'), col('.'))
    let link = get(found, 0, '') ==# 'file' ? found[1] : ''
  endif
  return v:count || link ==# '' || !filereadable(link) ? a:keys
        \ : ":\<C-u>" . (a:keys ==# 'gf' ? 'edit ' : 'split ') . fnameescape(fnamemodify(link, ':~:.')) . "\<CR>"
endfunction
nnoremap <silent> <expr> gf <SID>GoFile('gf')
nnoremap <silent> <expr> <C-w>f <SID>GoFile("\<lt>C-w>f")
" the link or file name in a window at a line and column
function! s:LinkIn(win, lnum, col) abort
  let b = winbufnr(a:win)
  let dir = getbufvar(b, '&buftype') ==# 'terminal' ? s:TermCwd(b) : fnamemodify(bufname(b), ':p:h')
  let import = s:Import(b, a:lnum, a:col, dir)
  if import !=# ''
    return ['file', import, 0, 0]
  endif
  return s:LinkAt(get(getbufline(b, a:lnum), 0, ''), a:col, isdirectory(dir) ? dir : getcwd())
endfunction
function! s:CtrlClick() abort
  let m = getmousepos()
  if !m.winid || m.line < 1
    return
  endif
  let link = s:LinkIn(m.winid, m.line, m.column)
  if !empty(link)
    call s:LinkOpen(link)
  elseif getbufvar(winbufnr(m.winid), '&buftype') ==# ''
    " (VSCode's Ctrl+click on a name: its definition)
    call win_gotoid(m.winid)
    call cursor(m.line, m.column)
    " (while typing too: back in insert mode the server's answer is not wanted any more, s:LspForget)
    stopinsert
    call s:GoDef()
  else
    call win_gotoid(m.winid)
  endif
endfunction
function! s:OpenAtCursor() abort
  let link = s:LinkIn(win_getid(), line('.'), col('.'))
  if empty(link)
    call s:Say('No link or file name under the cursor')
  else
    call s:LinkOpen(link)
  endif
endfunction
nnoremap <silent> <C-LeftMouse> :<C-u>call <SID>CtrlClick()<CR>
inoremap <silent> <C-LeftMouse> <C-o>:call <SID>CtrlClick()<CR>
" (with something selected too: vim looked the whole selection up as a tag, E426)
vnoremap <silent> <C-LeftMouse> <Esc>:call <SID>CtrlClick()<CR>
tnoremap <silent> <C-LeftMouse> <C-w>:if <SID>NotInPopup() <Bar> call <SID>CtrlClick() <Bar> endif<CR>
nnoremap <silent> gx :<C-u>call <SID>OpenAtCursor()<CR>
" (the selection where it is a link or a file as it is, else what is at the cursor; vim's own stopped
" at "No program to open this path found")
xnoremap <silent> gx <Esc>:call <SID>OpenSelected()<CR>
function! s:OpenSelected() abort
  let text = trim(s:Selection())
  let dir = expand('%:p:h')
  let link = text =~# '\n' ? [] : text =~# '^https\=://' ? ['url', text] : s:LinkFile(text, 0, 0, isdirectory(dir) ? dir : getcwd())
  if empty(link)
    call s:OpenAtCursor()
  else
    call s:LinkOpen(link)
  endif
endfunction
" vim src/main.c:12:5, or :e with it, as compilers and grep print it: that line of that file (VSCode's
" code -g; it was a new file of that name), unless there is a file called so
function! s:AtLine(name) abort
  let m = matchlist(a:name, '^\(.\{-1,}\):\(\d\+\)\%(:\(\d\+\)\)\=:\=$')
  if empty(m) || !filereadable(m[1])
    return
  endif
  let b = bufnr('')
  execute 'keepalt edit' fnameescape(fnamemodify(m[1], ':~:.'))
  " (the other windows of vim -O and -p start with the first file: closed with its buffer, the next
  " files had none)
  for w in win_findbuf(b)
    call win_execute(w, 'keepalt buffer ' . bufnr(''))
  endfor
  execute 'silent! bwipeout!' b
  call cursor(str2nr(m[2]), max([1, str2nr(m[3])]))
  silent! normal! zvzz
endfunction
autocmd BufNewFile *:[0-9]* ++nested call s:AtLine(expand('<afile>:p'))

" code: vim's gd / gr / K / ]e [e, VSCode's F12, Space c for the rest
nnoremap <silent> <F12> :<C-u>call <SID>GoDef()<CR>
nnoremap <silent> gd :<C-u>call <SID>GoDef()<CR>
" :Man page (K without a language server)
if executable('man')
  runtime ftplugin/man.vim
endif
" with a language server: its references and hover; otherwise the word searched in the project
" (vim's own gr would start overwriting text) and the man page in a split
function! s:Refs() abort
  if s:LspHere('references')
    let s:uses_of = s:Word()
    ALEFindReferences
  elseif s:Word() =~# '^\%(\w\|[^\x00-\x7f]\)*\%(\w\|[^\x00-\x7f⁰-₟]\)$'
    " the whole word only: calc should not list every calc_add and calc_eval
    let w = s:Word()
    call s:EditWin()
    call s:Find('\b' . w . '\b', 0, 0, 1)
  else
    call s:FindText(s:Word())
  endif
endfunction
" (the answer of the language server: autoload/ale/references.vim)
" (a:1: what they are, if not uses: the definitions, of an overloaded function)
function! VimzipUses(items, ...) abort
  let kind = a:0 ? a:1 : 'use'
  if empty(a:items)
    call s:Say('No uses found')
    return
  endif
  let texts = {}
  for i in a:items
    let i.bufnr = bufadd(remove(i, 'filename'))
    if !has_key(texts, i.bufnr)
      let f = fnamemodify(bufname(i.bufnr), ':p')
      let texts[i.bufnr] = bufloaded(i.bufnr) ? getbufline(i.bufnr, 1, '$') : s:FileLines(f)
    endif
    let i.text = trim(get(texts[i.bufnr], i.lnum - 1, ''))
  endfor
  let n = len(a:items)
  call setqflist([], ' ', {'items': a:items, 'context': 'vimzip_uses',
        \ 'title': toupper(kind) . 'S' . (kind !=# 'symbol' && get(s:, 'uses_of', '') !=# '' ? ' OF ' . s:uses_of : '') . '  ' . n})
  " (an answer that came once typing had started takes no window from it)
  if mode() !=# 'n'
    call s:Say(s:Count(n, kind) . ' found: :copen')
    return
  endif
  call s:EditWin()
  call s:Split('silent botright copen ' . max([6, min([12, n + 1])]))
endfunction
" (the server has none for it, see autoload/ale/hover.vim: K did nothing at all)
function! VimzipNoDocs() abort
  if exists('s:docs_at') && mode() ==# 'n' && s:docs_at[: 2] == [bufnr(''), line('.'), col('.')]
    call s:Say('No documentation' . (s:docs_at[3] ==# '' ? ' here' : ' for ' . s:docs_at[3]))
  endif
  unlet! s:docs_at
endfunction
function! s:Docs(...) abort
  if exists('g:vimzip_dap') && vimzip#dap#value(a:0)
    return
  endif
  if s:LspHere('hover')
    let s:docs_at = [bufnr(''), line('.'), col('.'), s:Word()]
    ALEHover
  elseif exists(':Man') == 2
    " (on a blank, :Man stopped at "E471: Argument required", on a { at "E219: Missing {")
    let w = expand('<cword>')
    if w !~# '^[[:alnum:]_][[:alnum:]_.:-]*$'
      return
    endif
    " (none: said in a line. A server's Ubuntu has a man that only says its pages were left out,
    " shown as if it were the page)
    if get(systemlist('man -w ' . shellescape(w) . ' 2>/dev/null'), 0, '') !~# '^/'
      call s:Say('No documentation for ' . w . ': no language server (:Lsp) or man page', 'WarningMsg')
    else
      call s:Split('Man ' . expand('<cword>'))
    endif
  else
    call s:Say('No documentation: a language server (:Lsp) or man is needed')
  endif
endfunction
nnoremap <silent> gr :<C-u>call <SID>Refs()<CR>
nnoremap <silent> K :<C-u>call <SID>Docs()<CR>
xnoremap <silent> K <Esc>:call <SID>Docs(1)<CR>
nmap ]e <Plug>(ale_next_wrap)zv
nmap [e <Plug>(ale_previous_wrap)zv
" (on a line without one: a word saying so, not nothing at all)
function! s:ErrorDetail() abort
  if exists('g:loaded_ale') && empty(ale#util#FindItemAtCursor(bufnr(''))[1])
    call s:Say('No error or warning on this line')
  else
    ALEDetail
  endif
endfunction
nnoremap <silent> <leader>ce :<C-u>call <SID>ErrorDetail()<CR>
nnoremap <silent> <leader>cl :<C-u>Lsp<CR>

" a message on one line, cut to the screen's width (a longer one stopped everything at "Press
" ENTER" on a narrow screen)
function! VimzipSay(...) abort
  call call('s:Say', a:000)
endfunction
function! s:Say(msg, ...) abort
  " (at least one cell: in a terminal 12 wide or less the cutting never ended)
  let room = max([1, &columns - 12])
  let msg = a:msg =~# 'Space \|Ctrl+\|\<F\d' ? vimzip#shortcuts#Told(a:msg) : a:msg
  if strwidth(msg) > room
    " (by screen cells: a Hangul letter takes two)
    let msg = strcharpart(msg, 0, room)
    while strwidth(msg) > room - 1
      let msg = strcharpart(msg, 0, strchars(msg) - 1)
    endwhile
    let msg .= '…'
  endif
  execute 'echohl' (a:0 ? a:1 : 'None')
  echo msg
  echohl None
  let g:vimzip_said = [bufnr('')] + getpos('.')[1 : 2] + [msg, reltime(), a:0 ? a:1 : 'None']  " (see autoload/ale/cursor.vim)
endfunction
" a terminal in a popup is open (a file or branch list)
function! s:TermPopup() abort
  return !empty(filter(popup_list(), 'getbufvar(winbufnr(v:val), "&buftype") ==# "terminal"'))
endfunction
" the panel keys in a terminal in a popup (the file and text search): vim keeps the focus there,
" and they stopped at E863 / E994
function! s:NotInPopup() abort
  if win_gettype() !=# 'popup'
    return 1
  endif
  call s:Say('Esc closes this first', 'WarningMsg')
  return 0
endfunction
" a panel's split: on a screen too small for it a line says so (vim's E36 stopped at Press ENTER)
function! s:Split(cmd) abort
  try
    execute a:cmd
    return 1
  catch /^Vim\%((\a\+)\)\=:E36:/
    call s:Say('No room for it: a bigger terminal, or a panel closed', 'WarningMsg')
    return 0
  endtry
endfunction
" a question with a likely answer in it, shown selected as in VSCode: a letter typed takes its place
" (it went after it: "price" over "price" asked for "priceprice"), Enter takes it, an arrow edits it
function! s:AskOver(prompt, text, cancel) abort
  if a:text ==# '' || strwidth(a:prompt . a:text) > &columns - 12
    return inputdialog(a:prompt, a:text, a:cancel)
  endif
  redraw
  echo a:prompt
  echohl Visual
  echon a:text
  echohl None
  let k = "\<Ignore>"
  try
    while index(["\<Ignore>", "\<CursorHold>", "\<FocusGained>", "\<FocusLost>"], k) >= 0
      let k = getcharstr(-1, {'cursor': 'msg'})
    endwhile
  catch /^Vim:Interrupt$/
    let k = "\<Esc>"
  endtry
  redraw
  if k ==# "\<Esc>" || k ==# "\<C-c>"
    echo ''
    return a:cancel
  elseif k ==# "\<CR>" || k ==# "\<NL>"
    return a:text
  elseif index(["\<BS>", "\<C-h>", "\<Del>", "\<C-u>", "\<C-w>"], k) >= 0
    return inputdialog(a:prompt, '', a:cancel)
  elseif k =~# '^[^[:cntrl:]]' && k[0] !=# "\x80"
    return inputdialog(a:prompt, k, a:cancel)
  endif
  " (a paste, Ctrl+r: over it too)
  call feedkeys(k, 'it')
  return inputdialog(a:prompt, k ==# "\<PasteStart>" || k ==# "\<C-r>" ? '' : a:text, a:cancel)
endfunction
" (and the language server's rename)
function! VimzipAleInput(message, value, ...) abort
  " (the whole name: ALE has "el" for $el)
  let old = a:message =~# '^New name' ? g:vimzip_renamed : a:value
  let s:answer = trim(a:0 ? input(a:message, old, a:1) : s:AskOver(a:message, old, ''))
  " (the old name again changes nothing: as Esc, not "Renamed in 3 places")
  if s:answer ==# old
    let s:answer = ''
  elseif a:message =~# '^New name' && s:answer =~# '\s\|^\d'
    " (TypeScript's and Python's servers put any text there, "1 a" too)
    let s:not_name = s:answer
    let s:answer = ''
  endif
  return s:answer
endfunction
" Space cr: rename the symbol at the cursor everywhere (VSCode's F2; vimzip's F2 is the tree): the
" language server's rename, or without one the word in this file
" the name at the cursor and what its letters are, 'iskeyword' alone: vim ends a word where Korean
" meets a digit, and 이름 to 성명 made 성명2 of 이름2, as x did of Julia's x₁. ($ is a letter in
" JavaScript; ok and ok? are two names in Ruby)
function! s:NameHere() abort
  let [l, c] = [getline('.'), col('.')]
  let k = &filetype =~# '^\(java\|type\)script' ? '\%(\k\|\$\)' : '\k'
  let [w, at, _] = matchstrpos(l, k . '*\%' . c . 'c' . k . '\+')
  if at < 0
    let [w, at, _] = matchstrpos(l, k . '\+', c - 1)
  endif
  return [w . (&filetype ==# 'ruby' && at >= 0 ? matchstr(l, '^[?!][=~]\@!', at + len(w)) : ''), k]
endfunction
" (expand('<cword>'), but whole: gd on 이름2 went to 이름, on $el to el)
function! s:Word() abort
  let w = s:NameHere()[0]
  return w !=# '' ? w : expand('<cword>')
endfunction
function! s:NamePat(w, k) abort
  return '\C' . a:k . '\@1<!\V' . escape(a:w, '\') . '\m' . (&filetype ==# 'ruby' && a:w !~# '[?!]$' ? '\%(\k\|[?!][=~]\@!\)' : a:k) . '\@!'
endfunction
function! s:Rename() abort
  let [w, k] = s:NameHere()
  if !&modifiable
    " (the tree, a help page: asked for the new name, then E21)
    call s:Say('Nothing to rename here: this cannot be changed')
    return
  endif
  " (a name in Korean is one too in Python, Rust and others, $x in JavaScript, --color in CSS)
  if w =~# '^\d' || w !~# '\a\|_\|\$\|[^\x00-\x7f]'
    call s:Say('No name under the cursor')
    return
  endif
  if s:LspHere('rename')
    let [s:answer, s:not_name] = ['x', '']
    let g:vimzip_renamed = w
    ALERename
    if s:answer ==# ''
      " (Esc: not "New name cannot be empty!")
      redraw
      echo ''
      if s:not_name !=# ''
        call s:Say('Not renamed: "' . s:not_name . '" is no name', 'WarningMsg')
      endif
    else
      call ale#code_action#Asked(s:answer)
    endif
    return
  endif
  let new = trim(s:AskOver('Rename ' . w . ' in this file (no language server: :Lsp) to: ', w, ''))
  if new ==# '' || new ==# w
    return
  endif
  let view = winsaveview()
  let pat = s:NamePat(w, k)
  let n = len(filter(getline(1, '$'), 'v:val =~# pat'))
  " ('gdefault' turns the g around: only the first of each line was renamed)
  execute 'keeppatterns %s/' . escape(pat, '/') . '/\=new/e' . (&gdefault ? '' : 'g')
  call winrestview(view)
  redraw
  call s:Say(printf('Renamed %s to %s on %d line%s', w, new, n, n == 1 ? '' : 's'))
endfunction

" Space cf: format the file (VSCode's Format Document) with the formatter of its language when one
" is installed, else vim's reindent (where vim knows the language's indent). Saving (Ctrl+s, :w;
" not the autosave while typing) formats too where the project asks for it with the formatter's
" settings file (.clang-format, .prettierrc, rustfmt.toml, [tool.ruff.format] or [tool.black] in
" pyproject.toml...), and Go and Zig files always (gofmt / zig fmt being their own style).
" g:vimzip_format_on_save = 0 never, 1 whenever installed.
let s:formatters = {'c': ['clang-format'], 'cpp': ['clang-format'], 'objc': ['clang-format'], 'objcpp': ['clang-format'],
      \ 'cuda': ['clang-format'], 'java': ['google-java-format'], 'python': ['ruff', 'black'],
      \ 'go': ['gofmt'], 'rust': ['rustfmt'], 'sh': ['shfmt'], 'bash': ['shfmt'], 'lua': ['stylua'],
      \ 'zig': ['zig'], 'cmake': ['cmake-format'], 'json': ['prettier', 'jq'], 'proto': ['clang-format'],
      \ 'terraform': ['terraform', 'tofu'], 'terraform-vars': ['terraform', 'tofu'], 'dart': ['dart'], 'toml': ['taplo']}
for s:ft in ['javascript', 'typescript', 'javascriptreact', 'typescriptreact', 'css', 'scss', 'less',
      \ 'html', 'vue', 'yaml', 'markdown', 'graphql', 'jsonc', 'json5', 'handlebars']
  let s:formatters[s:ft] = ['prettier']
endfor
" the choice of one in Space , (g:vimzip_formatter_ID: one of these, 'off', or a command of one's own
" that reads the text and prints it formatted, {file} being its path): [name, ID, file types, programs]
let s:format_groups = [['C / C++', 'c', ['c', 'cpp', 'objc', 'objcpp', 'cuda'], ['clang-format']], ['CMake', 'cmake', ['cmake'], ['cmake-format', 'gersemi']],
      \ ['CSS', 'css', ['css', 'scss', 'less'], ['prettier', 'biome']], ['Dart', 'dart', ['dart'], ['dart']],
      \ ['Go', 'go', ['go'], ['gofmt', 'goimports', 'gofumpt']], ['GraphQL', 'graphql', ['graphql'], ['prettier', 'biome']],
      \ ['HTML', 'html', ['html', 'handlebars'], ['prettier']], ['Java', 'java', ['java'], ['google-java-format', 'clang-format']],
      \ ['JavaScript / TypeScript', 'javascript', ['javascript', 'typescript', 'javascriptreact', 'typescriptreact'], ['prettier', 'biome', 'deno']],
      \ ['JSON', 'json', ['json', 'jsonc', 'json5'], ['prettier', 'jq', 'biome', 'deno']], ['Lua', 'lua', ['lua'], ['stylua']],
      \ ['Markdown', 'markdown', ['markdown'], ['prettier', 'deno']], ['Protocol Buffers', 'proto', ['proto'], ['clang-format']],
      \ ['Python', 'python', ['python'], ['ruff', 'black', 'yapf', 'autopep8']], ['Rust', 'rust', ['rust'], ['rustfmt']],
      \ ['Shell', 'sh', ['sh', 'bash'], ['shfmt']], ['Terraform', 'terraform', ['terraform', 'terraform-vars'], ['terraform', 'tofu']],
      \ ['TOML', 'toml', ['toml'], ['taplo']], ['Vue', 'vue', ['vue'], ['prettier']], ['YAML', 'yaml', ['yaml'], ['prettier', 'yamlfmt']],
      \ ['Zig', 'zig', ['zig'], ['zig']]]
function! s:FormatGroup(ft) abort
  let id = substitute(a:ft, '\W', '_', 'g')
  return get(filter(copy(s:format_groups), 'index(v:val[2], a:ft) >= 0'), 0, [a:ft, id, [a:ft], []])
endfunction
function! s:FormatExe(prog, dir) abort
  " (a project's own prettier first)
  let exe = a:prog ==# 'prettier' || a:prog ==# 'biome' ? findfile('node_modules/.bin/' . a:prog, vimzip#file#Up(a:dir)) : ''
  return exe !=# '' ? fnamemodify(exe, ':p') : exepath(a:prog)
endfunction
" the languages, with the current file's and those that have a choice already: [[name, ID, [[program, installed], ...]], ...]
function! VimzipFormatters() abort
  let groups = copy(s:format_groups)
  let others = map(getcompletion('g:vimzip_formatter_', 'var'), 'matchstr(v:val, "formatter_\\zs.*")')
  for ft in (&buftype ==# '' && !exists('b:vimzip_view') && &filetype =~# '^[[:alnum:]_.+-]\+$' ? [&filetype] : []) + others
    let g = s:FormatGroup(ft)
    if indexof(groups, {_, x -> x[1] ==# g[1]}) < 0
      call add(groups, g)
    endif
  endfor
  let dir = expand('%:p:h')
  return map(groups, {_, g -> [g[0], g[1], map(copy(g[3]), {_, p -> [p, s:FormatExe(p, dir) !=# '']})]})
endfunction
function! s:FormatChoice() abort
  let own = get(g:, 'vimzip_formatter_' . s:FormatGroup(&filetype)[1], 'auto')
  return type(own) == v:t_string && own !=# '' ? own : 'auto'
endfunction
" the file whose project's settings count: of a staged version (fugitive://) the file itself. Vim's
" findfile() says yes to every name in a path with ://, so each project seemed to ask for its
" formatter, and Space cf ran a prettier that is not there.
function! s:FormatName() abort
  let file = expand('%:p')
  if file =~# '^fugitive://' && exists('*FugitiveReal')
    let file = FugitiveReal(file)
  endif
  return file =~# '^\a\+://' ? getcwd() . '/' . fnamemodify(file, ':t') : file
endfunction
" [program, command for a file] of the first formatter installed for this buffer's language
function! s:Formatter() abort
  let file = s:FormatName()
  let dir = fnamemodify(file, ':h')
  " (the one the project has settings for before the others: with ruff and black both installed, a
  " project of black's was formatted by ruff, to other line lengths, and not at all when saved)
  let progs = get(s:formatters, &filetype, [])
  let choice = s:FormatChoice()
  if choice ==# 'off'
    return ['', []]
  elseif choice !=# 'auto' && index(s:FormatGroup(&filetype)[3], choice) < 0
    " (a command of one's own)
    let cmd = substitute(choice, '{file}', '\=shellescape(file)', 'g')
    return [matchstr(choice, '^\S\+'), ['/bin/sh', '-c', s:FormatCd(dir) . cmd], 1]
  elseif choice !=# 'auto'
    let progs = [choice]
  endif
  let own = len(progs) > 1 ? filter(copy(progs), 's:FormatAsked(v:val)') : []
  for prog in own + progs
    let exe = s:FormatExe(prog, dir)
    if exe ==# ''
      continue
    endif
    " (a workspace's member may leave it to the workspace, edition.workspace = true: 2024's code was an error)
    let edition = get(filter(map(prog ==# 'rustfmt' ? findfile('Cargo.toml', vimzip#file#Up(dir), -1) : [],
          \ {_, f -> matchstr(join(readfile(f), "\n"), '\%(^\|\n\)\s*edition\s*=\s*["'']\zs\d\+')}), 'v:val !=# ""'), 0, '')
    let cmd = {'clang-format': [exe, '--assume-filename=' . file],
          \ 'google-java-format': [exe, '-'],
          \ 'ruff': [exe, 'format', '--stdin-filename', file, '-'],
          \ 'black': [exe, '-q', '--stdin-filename', file, '-'],
          \ 'gofmt': [exe],
          \ 'rustfmt': [exe] + s:RustEdition(edition, dir) + s:FormatConf(prog, dir, '--config-path'),
          \ 'shfmt': [exe] + (s:ShfmtConf(dir) ? ['--filename', file] : &expandtab ? ['-i', string(shiftwidth())] : []),
          \ 'stylua': [exe] + s:FormatConf(prog, dir, '--config-path') + ['--stdin-filepath', file, '-'],
          \ 'zig': [exe, 'fmt', '--stdin'],
          \ 'cmake-format': [exe] + s:FormatConf(prog, dir, '-c') + ['--', '-'],
          \ 'terraform': [exe, 'fmt', '-'], 'tofu': [exe, 'fmt', '-'], 'dart': [exe, 'format'],
          \ 'taplo': [exe, 'fmt'] + s:FormatConf(prog, dir, '--config') + ['--stdin-filepath', file, '-'],
          \ 'prettier': [exe, '--stdin-filepath', file],
          \ 'biome': [exe, 'format', '--stdin-file-path=' . file],
          \ 'deno': [exe, 'fmt', '--ext', get({'javascript': 'js', 'typescript': 'ts', 'javascriptreact': 'jsx', 'typescriptreact': 'tsx',
          \   'markdown': 'md', 'json5': 'jsonc'}, &filetype, &filetype), '-'],
          \ 'yapf': [exe], 'autopep8': [exe, '-'], 'goimports': [exe], 'gofumpt': [exe], 'yamlfmt': [exe, '-in'], 'gersemi': [exe, '-'],
          \ 'jq': [exe, '--indent', string(min([7, max([1, shiftwidth()])])), '.']}[prog]
    " (these look for the project's settings from the folder they run in)
    if index(['biome', 'deno', 'yapf', 'autopep8', 'goimports', 'gofumpt', 'yamlfmt', 'gersemi'], prog) >= 0
      let cmd = ['/bin/sh', '-c', s:FormatCd(dir) . join(map(cmd, 'shellescape(v:val)'))]
    endif
    return [prog, cmd]
  endfor
  return ['', []]
endfunction
" (rustfmt.toml may say the edition itself, where there is no Cargo.toml)
function! s:RustEdition(edition, dir) abort
  let own = s:FormatConf('rustfmt', a:dir, '')
  return a:edition ==# '' && !empty(own) && match(readfile(own[1]), '^\s*edition\s*=') >= 0 ? [] : ['--edition', a:edition ?? '2021']
endfunction
function! s:FormatCd(dir) abort
  return isdirectory(a:dir) ? 'cd ' . shellescape(a:dir) . ' && ' : ''
endfunction
" the settings files of each
let s:format_files = {'biome': ['biome.json', 'biome.jsonc'], 'deno': ['deno.json', 'deno.jsonc'], 'yapf': ['.style.yapf'],
      \ 'yamlfmt': ['.yamlfmt', '.yamlfmt.yaml', '.yamlfmt.yml'], 'gersemi': ['.gersemirc'],
      \ 'clang-format': ['.clang-format', '_clang-format'],
      \ 'rustfmt': ['rustfmt.toml', '.rustfmt.toml'], 'stylua': ['stylua.toml', '.stylua.toml'], 'taplo': ['.taplo.toml', 'taplo.toml'],
      \ 'cmake-format': ['.cmake-format', '.cmake-format.py', '.cmake-format.yaml', '.cmake-format.json',
      \   'cmake-format.py', 'cmake-format.json', 'cmake-format.yaml'],
      \ 'prettier': ['.prettierrc'] + map(['json', 'json5', 'yaml', 'yml', 'toml', 'js', 'cjs', 'mjs', 'ts', 'cts', 'mts'], '".prettierrc." . v:val')
      \   + map(['js', 'cjs', 'mjs', 'ts', 'cts', 'mts'], '"prettier.config." . v:val')}
" (rustfmt, stylua and cmake-format look for their settings from the folder vim is in when they are given the
" text: a project elsewhere was formatted, on every save too, as if it had none)
function! s:FormatConf(prog, dir, flag) abort
  let here = map(copy(get(s:format_files, a:prog, [])), 'findfile(v:val, vimzip#file#Up(a:dir))')
  " (the nearest one)
  let found = sort(map(filter(here, 'v:val !=# ""'), 'fnamemodify(v:val, ":p")'), {a, b -> len(fnamemodify(b, ':h')) - len(fnamemodify(a, ':h'))})
  return empty(found) ? [] : [a:flag, found[0]]
endfunction
" (shfmt's own settings in the .editorconfig count only without an -i)
function! s:ShfmtConf(dir) abort
  let file = findfile('.editorconfig', vimzip#file#Up(a:dir))
  return file !=# '' && match(readfile(file), '^\s*\%(shell_variant\|binary_next_line\|switch_case_indent\|space_redirects\|keep_padding\|function_next_line\|simplify\)\s*=') >= 0
endfunction
" does the project ask for its formatter (a settings file for it above this file)?
function! s:FormatWanted(prog) abort
  let want = get(g:, 'vimzip_format_on_save', 'auto')
  if want isnot# 'auto' || a:prog ==# ''
    return a:prog !=# '' && want is# 1
  endif
  return index(['gofmt', 'goimports', 'gofumpt', 'zig'], a:prog) >= 0 || s:FormatAsked(a:prog)
endfunction
" (the project has that formatter's settings)
function! s:FormatAsked(prog) abort
  let dir = fnamemodify(s:FormatName(), ':h')
  for f in get(s:format_files, a:prog, [])
    if findfile(f, vimzip#file#Up(dir)) !=# ''
      return 1
    endif
  endfor
  " (or a section in the project's own file; ruff's settings are often for its checks only, so its
  " format section)
  let section = {'ruff': '^\[\(tool\.ruff\.\)\=format\]', 'black': '^\[tool\.black\]', 'yapf': '^\[tool\.yapf\]', 'autopep8': '^\[tool\.autopep8\]', 'prettier': '"prettier"\s*:\|^\s*prettier\s*:'}
  let in = {'prettier': ['package.json', 'package.yaml'], 'ruff': ['pyproject.toml', 'ruff.toml', '.ruff.toml'], 'black': ['pyproject.toml'],
        \ 'yapf': ['pyproject.toml'], 'autopep8': ['pyproject.toml']}
  for name in get(in, a:prog, [])
    let f = findfile(name, vimzip#file#Up(dir))
    if f !=# '' && match(readfile(f), section[a:prog]) >= 0
      return 1
    endif
  endfor
  return 0
endfunction
" a buffer's text made these lines, only those that differ written: with every line written again the
" cursor stayed at its line number, by then another line's, as did the marks. On a line that did
" change, it goes to the same letter, by how many come before it.
function! VimzipSetLines(buf, new) abort
  let old = getbufline(a:buf, 1, '$')
  let [at, c] = [a:buf == bufnr('') ? line('.') : 0, col('.')]
  let to = []
  for h in reverse(diff(old, a:new, {'output': 'indices'}))
    let [f, t] = [h.from_idx, h.to_idx]
    let n = min([h.from_count, h.to_count])
    if at > f && at <= f + h.from_count && h.to_count
      let left = strchars(substitute(join(f + 1 == at ? [] : old[f : at - 2], '') . strpart(old[at - 1], 0, c - 1), '\s\+', '', 'g'))
      let to = [h.to_count - 1, len(a:new[t + h.to_count - 1])]
      for i in range(h.to_count)
        let letters = split(a:new[t + i], '\S\zs')  " (each with the blanks before it)
        if left < len(letters) - (a:new[t + i] =~# '\s$')
          let to = [i, len(join(letters[: left], '')) - len(matchstr(letters[left], '\S$'))]
          break
        endif
        let left -= len(letters) - (a:new[t + i] =~# '\s$')
      endfor
      let to = [to[0] + f + 1, max([0, to[1]]) + 1]
    elseif !empty(to) && f < at
      let to[0] += h.to_count - h.from_count
    endif
    if n
      call setbufline(a:buf, f + 1, a:new[t : t + n - 1])
    endif
    if h.to_count > n
      call appendbufline(a:buf, f + n, a:new[t + n : t + h.to_count - 1])
    elseif h.from_count > n
      silent call deletebufline(a:buf, f + n + 1, f + h.from_count)
    endif
  endfor
  if !empty(to)
    call cursor(to)
  endif
endfunction
" a:1, a:2: only these lines (Space cf on a selection)
function! s:Format(saving, ...) abort
  " (a staged version, fugitive://, is saved as it was typed)
  if &buftype !=# '' || !&modifiable || exists('b:vimzip_view') || (a:saving && bufname() =~# '^\a\+://')
    return
  endif
  " (own: a command of the user's; "jq --tab ." is not to be treated as the jq known here)
  let [prog, cmd; own] = s:Formatter()
  if a:saving && (empty(own) ? !s:FormatWanted(prog) : get(g:, 'vimzip_format_on_save', 'auto') isnot 1)
    return
  endif
  if prog ==# '' && s:FormatChoice() ==# 'off'
    if !a:saving
      call s:Say('The formatter is off for ' . &filetype . ' (Space ,)')
    endif
    return
  endif
  if prog ==# '' && index(['auto', 'off'], s:FormatChoice()) < 0
    call s:Say('Not formatted: ' . s:FormatChoice() . ' is not installed (chosen in Space ,)', 'WarningMsg')
    return
  elseif prog ==# ''
    let get = get(s:formatters, &filetype, [])
    " (vim's reindent only where it knows the language's indent rules: without them it gave every
    " line the one above's, a text file's indents all gone)
    if &indentexpr ==# '' && !&cindent && !&lisp && &equalprg ==# ''
      if !a:saving
        call s:Say('No formatter for ' . (&filetype !=# '' ? &filetype : 'this file') . (empty(get) ? '' : ' (install ' . join(get, ' or ') . ')'))
      endif
      return
    endif
    let view = winsaveview()
    execute 'silent keepjumps normal!' (a:0 ? a:1 . 'GV' . a:2 . 'G=' : 'gg=G')
    call winrestview(view)
    call s:Say('Reindented' . (empty(get) ? '' : ' (to format: install ' . join(get, ' or ') . ')'))
    return
  endif
  " (jq 1.6, Ubuntu 22.04's, rounds big numbers: 12345678901234567890 became 12345678901234567000,
  " the data changed, not only its layout; 1.7 keeps them as written)
  if prog ==# 'jq' && empty(own) && !s:JqKeepsNumbers(cmd[0])
    call s:Say('Not formatted: this jq rounds big numbers (jq 1.7 or prettier do not)', 'WarningMsg')
    return
  endif
  let err = tempname()
  let lines = getline(1, '$')
  if a:0
    let before = strlen(join(lines[: a:1 - 1], "\n")) - strlen(lines[a:1 - 1])
    let upto = strlen(join(lines[: a:2 - 1], "\n"))
    let range = {'clang-format': ['--lines=' . a:1 . ':' . a:2],
          \ 'ruff': ['--range=' . a:1 . '-' . (a:2 + 1)], 'black': ['--line-ranges=' . a:1 . '-' . a:2],
          \ 'prettier': ['--range-start', strutf16len(strpart(join(lines, "\n"), 0, before)), '--range-end', strutf16len(strpart(join(lines, "\n"), 0, upto))]}
    if !empty(own) || !has_key(range, prog)
      call s:Say(prog . ' formats whole files only: Space cf without a selection', 'WarningMsg')
      return
    endif
    call extend(cmd, range[prog], prog ==# 'ruff' ? 2 : 1)
  endif
  let out = systemlist(join(map(copy(cmd), 'shellescape(v:val)')) . ' 2>' . shellescape(err), lines)
  if v:shell_error
    let msg = filter(readfile(err), 'v:val =~# "\\S"')
    call delete(err)
    call s:Say('Not formatted (' . prog . '): ' . get(msg, 0, 'exit ' . v:shell_error), 'WarningMsg')
    return
  endif
  call delete(err)
  " (lines ending in CR LF, a project's prettier or clang-format set to them: the line ends are the
  " buffer's to write, 'fileformat'; kept, each line ended in a CR, and was saved as CR CR LF)
  if len(filter(copy(out), 'v:val =~# "\r$"')) >= len(out) - 1 && !empty(out)
    call map(out, 'substitute(v:val, "\r$", "", "")')
  endif
  " (nothing back for a file with text in it: the formatter failed without saying so; the file
  " would have been emptied)
  if empty(out) && join(lines, '') =~# '\S'
    call s:Say('Not formatted (' . prog . '): it gave nothing back', 'WarningMsg')
    return
  endif
  if out ==# lines
    if !a:saving | call s:Say('Formatted (' . prog . '): no change') | endif
    return
  endif
  call VimzipSetLines(bufnr(''), out)
  if !a:saving | call s:Say('Formatted (' . prog . ')') | endif
endfunction
function! s:JqKeepsNumbers(exe) abort
  if !has_key(s:, 'jq_keeps')
    let v = matchlist(system(shellescape(a:exe) . ' --version'), 'jq-\(\d\+\)\.\(\d\+\)')
    let s:jq_keeps = !empty(v) && str2nr(v[1]) * 100 + str2nr(v[2]) >= 107
  endif
  return s:jq_keeps
endfunction
" a save that is not the user's (the autosave, :wall before a build): no formatting
function! s:QuietWrite(cmd) abort
  let s:autosaving = 1
  " (not a file changed on disk as well, see s:DiskChanged, or one a program waits for: left out as if
  " it had no changes)
  let keep = map(filter(getbufinfo({'bufmodified': 1}), 'get(v:val.variables, "vimzip_disk_changed", 0) || v:val.name !=# "" && s:Handed(v:val.bufnr)'), 'v:val.bufnr')
  try
    for b in keep
      call setbufvar(b, '&modified', 0)
    endfor
    execute 'silent!' a:cmd
  finally
    for b in keep
      call setbufvar(b, '&modified', 1)
    endfor
    let s:autosaving = 0
  endtry
endfunction
augroup vimzip_format
  autocmd!
  " (the file being written: :wall writes others too)
  autocmd BufWritePre * if !get(s:, 'autosaving') && str2nr(expand('<abuf>')) == bufnr('') | call s:Format(1) | endif
augroup END
" Ctrl+s also formats a file the autosave has already written
function! s:Save() abort
  " (in the tree, a list or the help: the file beside it, as VSCode's; "E382: Cannot write" it was)
  if &buftype !~# '^\%(acwrite\)\=$'
    let [here, File] = [win_getid(), {n -> n > 0 && getwinvar(n, '&buftype') ==# ''}]
    let n = File(winnr('#')) ? winnr('#') : get(filter(range(1, winnr('$')), {_, n -> File(n)}), 0, 0)
    if n > 0
      call win_gotoid(win_getid(n))
      try
        call s:Save()
      finally
        call win_gotoid(here)
      endtry
    endif
    return
  endif
  if &buftype ==# '' && bufname('') ==# ''
    " a new file: asked where (VSCode's Save As; :update stopped at a press-ENTER error)
    let name = trim(input('Save as: ', '', 'file'))
    redraw
    if name ==# ''
      return
    endif
    let name = fnamemodify(s:Home(name), ':p')
    let bang = ''
    if filereadable(name)
      if confirm(fnamemodify(name, ':~:.') . ' exists. Replace it?', "&Yes\n&No", 2) != 1
        return
      endif
      let bang = '!'
    endif
    silent! call mkdir(fnamemodify(name, ':h'), 'p')
    try
      " (quietly, then one short line: with the question still above it, vim's own message stopped at
      " Press ENTER, and from insert mode the next letters typed ran as commands)
      silent execute 'write' . bang fnameescape(fnamemodify(name, ':~:.'))
      if &filetype ==# ''
        silent filetype detect
      endif
      redraw
      call s:Say('Saved ' . fnamemodify(name, ':~:.'))
    catch
      call s:Say(substitute(v:exception, '^Vim(\a\+):', '', ''), 'ErrorMsg')
    endtry
    return
  endif
  if get(b:, 'vimzip_disk_changed', 0)
    let c = confirm(expand('%:t') . ' changed on disk since it was opened. Keep:', "&Yours (write it over that one)\n&That one (load it; u brings yours back)\n&Cancel", 3)
    redraw
    if c == 1
      " (:write! still asks "really write?": the file read again, these lines put back over it,
      " then written; u goes back to the file's version)
      let view = winsaveview()
      let [lines, opts] = [getline(1, '$'), [&fileformat, &fileencoding, &bomb, &endofline]]
      try
        silent edit!
        call setline(1, lines)
        if line('$') > len(lines)
          silent call deletebufline('', len(lines) + 1, '$')
        endif
        let [&l:fileformat, &l:fileencoding, &l:bomb, &l:endofline] = opts
        silent write
        call winrestview(view)
        call s:Say('Saved ' . expand('%:t') . ' (yours)')
      catch
        call s:Say(substitute(v:exception, '^Vim(\a\+):', '', ''), 'ErrorMsg')
      endtry
    elseif c == 2
      silent edit!
      call s:Say('Loaded ' . expand('%:t') . ' from disk (u: yours again)')
    endif
    return
  endif
  if !&modified
    let tick = b:changedtick
    call s:Format(1)
    if b:changedtick == tick
      return
    endif
  endif
  let bad = s:NotInEncoding(bufnr(''))
  if bad !=# ''
    let c = confirm(bad . '. Save the file as UTF-8?', "&Yes\n&No", 1)
    redraw
    if c != 1
      return
    endif
    setlocal fileencoding=utf-8
  endif
  try
    " (quietly: a new file in a folder that cannot be written: its name, the error, and Press ENTER)
    if filereadable(expand('%'))
      update
    else
      silent update
      " (one on another machine that failed said so)
      if !&modified
        call s:Say(printf('"%s" %dL written', expand('%:~:.'), line('$')))
      endif
    endif
  catch /E45:/
    call s:NotSaved(bufnr(''))
  catch
    redraw
    call s:Say(substitute(v:exception, '^Vim(\a\+):', '', ''), 'ErrorMsg')
  endtry
endfunction

" Space ca / Ctrl+.: the language server's quick fixes and refactorings for this place (VSCode's
" lightbulb), in a menu
function! s:CodeAction() abort
  if !s:LspHere('code_actions')
    call s:Say('No quick fixes: they come from a language server (:Lsp)')
    return
  endif
  let s:actions = {'items': [], 'buf': bufnr(''), 'timer': -1}
  " (asked at the problem on this line where there is one: ALE sends the server the problem, and so
  " gets its fix, only for a single place, not a word)
  let item = ale#util#FindItemAtCursor(bufnr(''))[1]
  if !empty(item)
    call setpos("'<", [0, item.lnum, max([1, get(item, 'col', 1)]), 0])
    call setpos("'>", [0, item.lnum, max([1, get(item, 'col', 1)]), 0])
  endif
  call ale#codefix#Execute(!empty(item), function('s:CodeActions'))
endfunction
function! s:CodeActions(data, items) abort
  " (several servers or requests answer apart: shown together once they are in)
  call extend(s:actions.items, map(copy(a:items), '[a:data, v:val[0], v:val[1]]'))
  call timer_stop(s:actions.timer)
  let s:actions.timer = timer_start(150, {-> s:CodeActionMenu()})
endfunction
function! s:CodeActionMenu() abort
  " (not once typing or a : command has begun: the menu took the keys typed, and Enter applied a fix)
  if bufnr('') != s:actions.buf || mode() !=# 'n'
    return
  endif
  let items = filter(s:actions.items, '!empty(v:val[0])')
  " (gopls' that show a web page of its own: nothing happened)
  call filter(items, 'get(v:val[2], "kind", "") !~# ''^\%(source\.\%(assembly\|doc\|freesymbols\|splitPackage\)\|gopls\.doc\.\)''')
  if empty(items)
    call s:Say('No quick fixes here')
    return
  endif
  " (name: TypeScript's refactorings, as "Convert to ..."; they were listed as "?")
  let titles = map(copy(items), {i, v -> printf('%d  %s', i + 1, substitute(trim(get(v[2], 'title', get(v[2], 'description', get(v[2], 'name', '?')))), '\_s\+', ' ', 'g'))})
  call popup_menu(titles, {'title': ' Quick fix  Enter: apply  Esc: close ', 'filter': function('s:PopupMenuKey'), 'callback': function('s:CodeActionPicked'),
        \ 'border': [], 'borderchars': ['─', '│', '─', '│', '╭', '╮', '╯', '╰'], 'padding': [0, 1, 0, 1],
        \ 'pos': 'topleft', 'line': 'cursor+1', 'col': 'cursor', 'maxwidth': &columns - 4})
endfunction
function! s:CodeActionPicked(id, result) abort
  if a:result < 1
    return
  endif
  let [data, kind, item] = s:actions.items[a:result - 1]
  if kind ==# 'tsserver'
    call ale#codefix#ApplyTSServerCodeAction(data, item)
  else
    call ale#codefix#ApplyLSPCodeAction(data, item)
  endif
endfunction

" Space cp, or a click on E / W in the status bar: the problems of the open files (ALE's) and of the
" last build or test in one list at the bottom (VSCode's Problems panel); it follows new checks while open
let s:build_problems = []
function! s:ProblemItems() abort
  let [items, once, said] = [[], {}, {}]
  if exists('g:loaded_ale')
    for b in getbufinfo({'buflisted': 1, 'bufloaded': 1})
      for i in ale#engine#GetLoclist(b.bufnr)
        " (one in a header that is not open: no buffer yet, and the list failed, E92: Buffer -1 not found)
        let n = i.bufnr > 0 ? i.bufnr : has_key(i, 'filename') ? bufadd(i.filename) : b.bufnr
        let key = n . ':' . i.lnum . ':' . get(i, 'col', 0) . ':' . i.text
        if !has_key(once, key)
          let once[key] = 1
          if n != b.bufnr
            let said['In ' . fnamemodify(bufname(n), ':t') . ' line ' . i.lnum . ': ' . i.text] = 1
          endif
          call add(items, {'bufnr': n, 'lnum': i.lnum, 'col': get(i, 'col', 0), 'type': get(i, 'type', 'E'),
                \ 'text': i.text . (has_key(i, 'code') ? ' [' . i.code . ']' : '')})
        endif
      endfor
    endfor
    " (once, in the header itself, not at each #include of it too)
    if !empty(said)
      call filter(items, '!has_key(said, v:val.text)')
    endif
  endif
  let seen = {}
  for i in items
    let key = i.bufnr . ':' . i.lnum
    let seen[key] = add(get(seen, key, []), [i.col, i.text, i.type])
  endfor
  " (the build's, where the checks did not already say so: at the same column, or in the same words; by
  " the line alone, a second error on it was left out; a warning says nothing of an error there, and no
  " check of a test that failed)
  for i in s:build_problems
    let [col, text, type, test] = [get(i, 'col', 0), trim(get(i, 'text', '')), get(i, 'type', 'E'), get(i, 'test', 0)]
    if empty(filter(copy(get(seen, get(i, 'bufnr', 0) . ':' . get(i, 'lnum', 0), [])),
          \ '!test && (!col || !v:val[0] || v:val[0] == col) && (type !=# "E" || v:val[2] ==# "E") || stridx(v:val[1], text) >= 0'))
      call add(items, i)
    endif
  endfor
  return sort(items, {a, b -> a.bufnr != b.bufnr ? (bufname(a.bufnr) <# bufname(b.bufnr) ? -1 : 1)
        \ : a.type !=# b.type ? (a.type ==# 'E' ? -1 : b.type ==# 'E' ? 1 : 0) : a.lnum - b.lnum})
endfunction
function! s:ProblemsShown() abort
  return get(getqflist({'context': 0}), 'context', '') is# 'vimzip_problems'
endfunction
" a:1: into the list (Space cp; again there: closed); a click on the bar leaves the cursor in the file
function! s:Problems(...) abort
  if a:0 && s:ProblemsShown() && win_getid() == getqflist({'winid': 0}).winid
    cclose
    return
  endif
  let items = s:ProblemItems()
  if empty(items) && !(s:ProblemsShown() && getqflist({'winid': 0}).winid)
    call s:Say('No problems in the open files')
    return
  endif
  if s:ProblemsShown()
    call setqflist([], 'r', {'items': items, 'title': 'Problems'})
  else
    call setqflist([], ' ', {'items': items, 'title': 'Problems', 'context': 'vimzip_problems'})
  endif
  call s:EditWin()
  let from = win_getid()
  call VimzipBottomAway('problems')
  " (quietly: vim says where a list opened again is, and with our line after it stopped at Press ENTER)
  if !s:Split('silent botright copen ' . max([6, min([12, len(items) + 1])]))
    return
  endif
  execute 'autocmd vimzip_bottom WinClosed' win_getid() "++once call timer_start(0, {-> VimzipBottomBack('problems')})"
  if !a:0 || empty(items)
    call win_gotoid(from)
  endif
  call s:Say(empty(items) ? 'No problems in the open files' : '')
endfunction
function! s:ProblemsUpdate() abort
  call s:BarRefresh()
  if s:ProblemsShown() && getqflist({'winid': 0}).winid
    let view = getqflist({'idx': 0}).idx
    call setqflist([], 'r', {'items': s:ProblemItems(), 'title': 'Problems'})
    call setqflist([], 'r', {'idx': max([1, min([view, getqflist({'size': 0}).size])])})
  endif
endfunction
function! s:BarClickable() abort
  if getcmdwintype() !=# ''
    call s:Say('Close the command-line window first (Ctrl+c, or :q)', 'WarningMsg')
    return 0
  endif
  return !s:TermPopup()
endfunction
function! VimzipProblemsClick(info) abort
  " (not from under a file or branch list: its popup cannot hold the panel, E994)
  if a:info.button ==# 'l' && s:BarClickable()
    call s:Problems()
  endif
  return 0
endfunction
" (what a completion is, beside the list: its lines broken between words)
function! s:InfoWrap(...) abort
  let id = popup_findinfo()
  if id
    call win_execute(id, 'setlocal linebreak')
  endif
endfunction
autocmd CompleteChanged * call timer_start(0, function('s:InfoWrap'))
augroup vimzip_problems
  autocmd!
  autocmd User ALELintPost call s:ProblemsUpdate()
augroup END
" ALE marks each problem with a match, and vim goes through all the matches to draw a line: with
" thousands (a generated file, a wrong include path: 20000 warnings) every key took a second. Over
" 300 in a file, the problems from 100 lines above the view to 100 below it are marked, again as
" it scrolls; the problems list, the signs and the status bar have them all.
function! s:AleHeavy(b) abort
  return len(get(get(get(g:, 'ale_buffer_info', {}), a:b, {}), 'loclist', [])) >= 2000
endfunction
function! s:AleMany() abort
  for w in gettabinfo(tabpagenr())[0].windows
    let b = winbufnr(w)
    let items = getbufvar(b, 'ale_highlight_items', [])
    " (a file with thousands of problems is checked again on Ctrl+s, not on each autosave: see
    " s:AutoSave. Said once.)
    if !s:AleHeavy(b)
      call setbufvar(b, 'vimzip_ale_heavy', 0)
    elseif !getbufvar(b, 'vimzip_ale_heavy', 0)
      call setbufvar(b, 'vimzip_ale_heavy', 1)
      let msg = printf('%s: %d problems or more, checked again on Ctrl+s (not on each autosave: it takes a second)',
            \ fnamemodify(bufname(b), ':t'), len(g:ale_buffer_info[b].loclist))
      call timer_start(0, {-> s:Say(msg, 'WarningMsg')})
    endif
    " (a new list from ALE, not the part of one cut here)
    if items isnot getbufvar(b, 'vimzip_ale_cut', 0)
      call setbufvar(b, 'vimzip_ale_all', len(items) > 300 ? items : [])
      call s:AleNear(w, 1)
    endif
  endfor
endfunction
function! VimzipAleMany() abort
  call s:AleMany()
endfunction
function! s:AleNear(w, force) abort
  let b = winbufnr(a:w)
  let all = getbufvar(b, 'vimzip_ale_all', [])
  if empty(all) || !exists('*ale#highlight#UpdateHighlights')
    return
  endif
  let [top, bot] = [line('w0', a:w), line('w$', a:w)]
  let near = getwinvar(a:w, 'vimzip_ale_near', [0, 0, 0])
  if !a:force && near[2] is all && (near[0] <= 1 || top - near[0] >= 30) && (near[1] >= line('$', a:w) || near[1] - bot >= 30)
    return
  endif
  let [lo, hi] = [max([1, top - 100]), bot + 100]
  let cut = filter(copy(all), 'get(v:val, "end_lnum", v:val.lnum) >= lo && v:val.lnum <= hi')
  call setbufvar(b, 'ale_highlight_items', cut)
  call setbufvar(b, 'vimzip_ale_cut', cut)
  call setwinvar(a:w, 'vimzip_ale_near', [lo, hi, all])
  call win_execute(a:w, 'call ale#highlight#UpdateHighlights()')
endfunction
augroup vimzip_ale_many
  autocmd!
  autocmd User ALELintPost call s:AleMany()
  autocmd WinEnter,BufWinEnter * call s:AleNear(win_getid(), 1)
augroup END

" Ctrl+Shift+b / Space cb: build the project in a panel at the bottom (VSCode's build task): CMake
" (into the project's build folder: its compile_commands.json is then the project's own), make,
" cargo, go, zig or npm's build script; g:vimzip_build sets the command. Its errors join the
" problems (Space cp, ]q).
function! s:BuildCommand() abort
  let s:build_top = getcwd()
  if get(g:, 'vimzip_build', '') !=# ''
    return g:vimzip_build
  endif
  let cmake = vimzip#cmake#command('.', s:jobs)
  if cmake !=# ''
    return cmake
  endif
  let own = s:BuildIn(getcwd())
  if own !=# ''
    return own
  endif
  " (vim started in a folder of the project, src/, or elsewhere, with a file of it: the project's, its
  " topmost CMakeLists.txt or the nearest of the others)
  let e = s:EditorWin()
  let file = e && getbufvar(winbufnr(e), '&buftype') ==# '' ? fnamemodify(bufname(winbufnr(e)), ':p') : ''
  let root = file ==# '' ? '' : s:CMakeRoot(file)
  if root !=# '' && root !=# '/'
    let s:build_top = root
    return vimzip#cmake#command(root, s:jobs)
  endif
  for from in [getcwd()] + (file ==# '' ? [] : [fnamemodify(file, ':h')])
    let top = s:GitTop(from)
    let dir = from
    while top !=# '' && isdirectory(dir)
      let cmd = s:BuildIn(dir)
      if cmd !=# ''
        let s:build_top = dir
        return cmd
      elseif dir ==# top || dir ==# '/'
        break
      endif
      let dir = fnamemodify(dir, ':h')
    endwhile
  endfor
  return ''
endfunction
function! s:GitTop(dir) abort
  let git = finddir('.git', vimzip#file#Up(a:dir)) ?? findfile('.git', vimzip#file#Up(a:dir))
  return git ==# '' ? '' : fnamemodify(git, ':p:s?/$??:h')
endfunction
" the build of what is in a folder: [files, command, the programs it needs (none: any)]
let s:builds = [
      \ [['Makefile', 'makefile', 'GNUmakefile'], 'make -j' . s:jobs, []],
      \ [['Cargo.toml'], 'cargo build --message-format short', []], [['go.mod'], 'go build ./...', []], [['build.zig'], 'zig build', []],
      \ [['mvnw'], 'sh ./mvnw -q -B compile', []], [['pom.xml'], 'mvn -q -B compile', []],
      \ [['gradlew'], 'sh ./gradlew classes --console=plain', []], [['build.gradle', 'build.gradle.kts'], 'gradle classes --console=plain', []],
      \ [['Package.swift'], 'swift build', []], [['build.sbt'], 'sbt -no-colors compile', []], [['mix.exs'], 'mix compile', []],
      \ [['dune-project'], 'dune build', []], [['stack.yaml'], 'stack build', []], [['cabal.project', '*.cabal'], 'cabal build', []],
      \ [['*.sln', '*.slnx', '*.csproj', '*.fsproj', '*.vbproj'], 'dotnet build --nologo', []],
      \ [['build.ninja'], 'ninja', []], [['build/build.ninja'], 'ninja -C build', []], [['justfile', 'Justfile', '.justfile'], 'just', ['just']]]
function! s:BuildIn(dir) abort
  let d = a:dir . '/'
  for [files, cmd, needs] in s:builds
    if !empty(filter(copy(files), {_, f -> f =~# '^\*' ? !empty(globpath(escape(a:dir, ',\ *?[{`$'), f, 1, 1)) : filereadable(d . f)}))
          \ && (empty(needs) || executable(needs[0]))
      return cmd
    endif
  endfor
  if filereadable(d . 'package.json') && match(readfile(d . 'package.json'), '"build"\s*:') >= 0
    " (by the one the project is kept with)
    for [lock, npm] in [['pnpm-lock.yaml', 'pnpm'], ['yarn.lock', 'yarn'], ['bun.lock', 'bun'], ['bun.lockb', 'bun']]
      if filereadable(d . lock) && executable(npm)
        return npm . ' run build'
      endif
    endfor
    return 'npm run build'
  elseif filereadable(d . 'tsconfig.json') && (executable(d . 'node_modules/.bin/tsc') || executable('tsc'))
    " (no build of its own: the types checked, nothing written)
    return (executable(d . 'node_modules/.bin/tsc') ? 'node_modules/.bin/tsc' : 'tsc') . ' --noEmit --pretty false -p .'
  endif
  return ''
endfunction
function! s:Build() abort
  let cmd = s:BuildCommand()
  if cmd ==# ''
    call s:Say('No build file here (Makefile, CMake, cargo, go, npm, Maven, Gradle, .NET ...): or set g:vimzip_build')
    return
  endif
  call s:RunPanel(cmd, 'Build: ' . cmd, get(s:, 'build_top', getcwd()), function('s:BuildDone'))
endfunction
" (a build or a test, in the same panel; done is told the exit status and the job)
function! s:RunPanel(cmd, name, top, done) abort
  call s:QuietWrite('wall')
  call s:EditWin()
  let from = win_getid()
  let old = get(s:, 'build', -1)
  if bufwinnr(old) > 0
    execute bufwinnr(old) . 'wincmd w'
    enew
  elseif !s:Split(s:Bottom(get(s:, 'term', -1), 'rightbelow vertical new', 'botright ' . s:PanelSize('term') . 'new'))
    return
  endif
  if bufexists(old)
    execute 'silent! bwipeout!' old
  endif
  let blank = bufnr('')
  " (the CMake setting for every build: a Makefile or script that runs CMake gets it too)
  let s:build = term_start([&shell, &shellcmdflag, a:cmd], {'curwin': 1, 'term_name': a:name, 'cwd': a:top,
        \ 'env': s:CMakeEnv(), 'term_kill': 'hup', 'exit_cb': {job, status -> timer_start(100, {-> a:done(status, job)})}})
  if bufexists(blank) && blank != s:build
    execute 'silent! bwipeout' blank
  endif
  setlocal winfixheight nonumber nocursorline signcolumn=no nolist
  " (q closes it once the build is over, as it closes the other panels)
  nnoremap <buffer> <silent> q :<C-u>close<CR>
  call setbufvar(s:build, '&buflisted', 0)
  let s:set[win_getid()] = winheight(0)
  call win_gotoid(from)
  call s:Layout()
endfunction
function! s:Count(n, what) abort
  return a:n . ' ' . a:what . (a:n == 1 ? '' : 's')
endfunction
function! s:BuildDone(status, job) abort
  if !s:PanelEnd(a:job)
    return
  endif
  call s:BuildProblems(getbufline(s:build, 1, '$'), get(s:, 'build_top', getcwd()))
  let errors = len(filter(copy(s:build_problems), 'v:val.type ==# "E"'))
  call s:ProblemsUpdate()
  if a:status == 0
    call s:Say('Build succeeded' . (empty(s:build_problems) ? '' : printf(' (%s: Space cp)', s:Count(len(s:build_problems), 'warning'))))
  else
    call s:Say('Build failed' . (empty(s:build_problems) ? '' : printf(': %s, %s (Space cp lists them)', s:Count(errors, 'error'), s:Count(len(s:build_problems) - errors, 'warning'))), 'WarningMsg')
  endif
endfunction
" the panel's program ended: its end shown; 0 for one that is no longer the panel's
function! s:PanelEnd(job) abort
  " (the one another Space cb stopped said "Build failed" while the new one ran)
  if !bufexists(get(s:, 'build', -1)) || term_getjob(s:build) isnot a:job
    return 0
  endif
  " (its last lines, which say how it went: vim counts none for the long ones folded over, and they were
  " below the panel)
  for w in win_findbuf(s:build)
    if w != win_getid()
      call win_execute(w, 'normal! Gzb')
    endif
  endfor
  return 1
endfunction
function! s:BuildProblems(out, top) abort
  let lines = vimzip#build#Lines(a:out)
  " (the kind of each message apart from its text, notes left out, Rust's error[E0425], Maven's
  " [ERROR] file:[line,col], .NET's and TypeScript's file(line,col), Kotlin's e: file://, sbt's
  " [error] and OCaml's File "a.ml", line 1)
  let efm = '%f:%l:%c: %trror: %m,%f:%l:%c: fatal %trror: %m,%f:%l:%c: %tarning: %m,'
        \ . '%f:%l:%c: %trror[%*[^]]]: %m,%f:%l:%c: %tarning[%*[^]]]: %m,'
        \ . '[%tRROR] %f:[%l\,%c] %m,[%tARNING] %f:[%l\,%c] %m,%\s%#%f(%l\,%c): %trror %m,%\s%#%f(%l\,%c): %tarning %m,'
        \ . '%t: file://%f:%l:%c %m,[%trror] %f:%l:%c: %m,[%tarn] %f:%l:%c: %m,%EFile "%f"\, line %l\, characters %c-%*\d:,%ZError: %m,'
        \ . '%-G%f:%l:%c: note: %m,%-G%f:%l: note: %m,%f(%l\,%c): %t%*[^ ] TS%n: %m,%f:%l: %trror: %m,%f:%l: %tarning: %m,' . &errorformat . (&errorformat ==# &g:errorformat ? '' : ',' . &g:errorformat)
  " (Zig's "referenced by:", places in its library and no messages: "4 errors" of one)
  call filter(lines, 'v:val !~# ''^\s\+\S[^:]*: \f\+:\d\+:\d\+\s*$''')
  let top = a:top
  " (built from a folder above this one: its names are from there)
  let from = top ==# getcwd() ? [] : ["make: Entering directory '" . top . "'"]
  if !empty(from)
    " (the file's language may have formats of its own, Rust's, that do not know this line)
    let efm = "%Dmake: Entering directory '%f'," . efm
  endif
  let qf = getqflist({'lines': from + vimzip#cmake#errors(lines, top) + lines, 'efm': efm}).items
  " (a name that is no file's was text: Enter on it opened an empty one)
  let s:build_problems = map(filter(qf, 'v:val.valid && v:val.bufnr && filereadable(bufname(v:val.bufnr))'), 'extend(v:val, {"type": v:val.type ==# "" ? "E" : toupper(v:val.type)})')
  call vimzip#cols#build(s:build_problems, lines)
endfunction

" Space ct: the test the cursor is in, or the file's tests where it is in none; in a file without tests the
" last one again, so that it can be run from the code it tests. Space cT: the whole file. :Test all: the
" project's (autoload/vimzip/test.vim; g:vimzip_test sets the command). The failures join the problems.
function! s:Test(how) abort
  if index(['near', 'file', 'all', 'last'], a:how) < 0
    call s:Say(':Test  :Test file  :Test all  :Test last', 'WarningMsg')
    return
  endif
  call s:EditWin()
  let file = &buftype ==# '' && bufname('') !=# '' ? expand('%:p') : getcwd() . '/x'
  let run = a:how ==# 'last' ? {} : vimzip#test#Find(a:how, s:CMakeRoot(file), s:jobs)
  if empty(run) && a:how !=# 'all'
    let run = get(s:, 'test_last', {})
  endif
  if empty(run)
    call s:Say(a:how ==# 'all' ? 'No tests found here; g:vimzip_test sets the command that runs them'
          \ : 'No test in this file; :Test all runs the project''s, g:vimzip_test sets the command')
    return
  endif
  let run.file = get(run, 'file', file)
  let s:test_last = run
  call s:RunPanel(run.cmd, 'Test: ' . run.what, run.top, function('s:TestDone', [run]))
  call s:Say('Testing ' . run.what . ' ...')
endfunction
function! s:TestDone(run, status, job) abort
  if !s:PanelEnd(a:job)
    return
  endif
  let out = getbufline(s:build, 1, '$')
  let said = vimzip#test#Said(a:run, out)
  let s:build_problems = []
  if a:status != 0 && empty(said.items)
    " (it did not come to the tests: the compiler's errors)
    call s:BuildProblems(out, a:run.top)
  elseif a:status != 0
    let s:build_problems = map(said.items, 'extend(v:val, {"test": 1})')
    call vimzip#cols#build(s:build_problems, out)
  endif
  call s:ProblemsUpdate()
  if said.none
    call s:Say('No test ran: ' . a:run.what, 'WarningMsg')
  elseif a:status == 0
    call s:Say(said.passed ? s:Count(said.passed, 'test') . ' passed' : 'Tests passed: ' . a:run.what)
  else
    let n = len(s:build_problems)
    if n && get(g:, 'vimzip_test_problems', 0) && !(s:ProblemsShown() && getqflist({'winid': 0}).winid) && !s:TermPopup() && getcmdwintype() ==# ''
      let from = win_getid()
      call s:Problems()
      call win_gotoid(from)
    endif
    call s:Say((said.failed ? s:Count(said.failed, 'test') . ' failed' . (said.passed ? ', ' . said.passed . ' passed' : '') : 'Tests failed')
          \ . (n ? ' (Space cp lists ' . (n == 1 ? 'it' : 'them') . ')' : ''), 'WarningMsg')
  endif
endfunction
command! -nargs=? -complete=custom,s:TestArgs Test call s:Test(<q-args> ==# '' ? 'near' : <q-args>)
function! s:TestArgs(...) abort
  return "file\nall\nlast"
endfunction

" merge conflicts (<<<<<<< ... ======= ... >>>>>>>): colored as VSCode does, with the choices above
" each one; Space mc keeps the current change, Space mi the incoming one, Space mb both, ]x / [x go
" to the next / previous conflict
call sign_define('VimzipConflictMark', {'linehl': 'VimzipConflictMark'})
call sign_define('VimzipConflictCurrent', {'linehl': 'VimzipConflictCurrent'})
call sign_define('VimzipConflictIncoming', {'linehl': 'VimzipConflictIncoming'})
silent! call prop_type_add('vimzip_conflict', {'highlight': 'VimzipConflictHint'})
" [start, base (or 0), middle, end] of each conflict (marks that end in CR: git writes CR LF ones
" in a conflict between CR LF lines, also in a file vim reads with LF ends)
function! s:Conflicts() abort
  let found = []
  let [start, base, mid] = [0, 0, 0]
  let lnum = 0
  for l in getline(1, '$')
    let lnum += 1
    if l =~# '^<<<<<<<\( \|\r\=$\)'
      let [start, base, mid] = [lnum, 0, 0]
    elseif start && l =~# '^|||||||\( \|\r\=$\)'
      let base = lnum
    elseif start && l =~# '^=======\r\=$'
      let mid = lnum
    elseif start && mid && l =~# '^>>>>>>>\( \|\r\=$\)'
      call add(found, [start, base, mid, lnum])
      let start = 0
    endif
  endfor
  return found
endfunction
function! s:ConflictMarks() abort
  " (not looked for in a file of more than 100000 lines, a log: half a second after each change)
  if &buftype !=# '' || (!get(b:, 'vimzip_conflicts') && (line('$') > 100000 || search('^<<<<<<<\( \|\r\=$\)', 'nw') == 0))
    return
  endif
  call sign_unplace('vimzip_conflict', {'buffer': bufnr('')})
  call prop_remove({'type': 'vimzip_conflict', 'all': 1})
  let found = s:Conflicts()
  let b:vimzip_conflicts = !empty(found)
  for [start, base, mid, end] in found
    for l in range(start, end)
      let kind = index([start, base, mid, end], l) >= 0 ? 'Mark' : l < (base ? base : mid) ? 'Current' : l > mid ? 'Incoming' : 'Mark'
      " (as high as ALE's marks, which then show too; over git's, which would hide the colors of a
      " file git tracks, every line of a conflict being a change)
      call sign_place(0, 'vimzip_conflict', 'VimzipConflict' . kind, bufnr(''), {'lnum': l, 'priority': get(g:, 'ale_sign_priority', 30)})
    endfor
    call prop_add(start, 0, {'type': 'vimzip_conflict', 'text_align': 'above',
          \ 'text': vimzip#shortcuts#Told('Accept Current (Space mc) │ Accept Incoming (Space mi) │ Accept Both (Space mb)')})
  endfor
endfunction
function! s:Resolve(which) abort
  let at = filter(s:Conflicts(), 'v:val[0] <= line(".") && line(".") <= v:val[3]')
  if empty(at)
    call s:Say('No merge conflict at the cursor (]x goes to the next one)')
    return
  endif
  let [start, base, mid, end] = at[0]
  let current = getline(start + 1, (base ? base : mid) - 1)
  let incoming = getline(mid + 1, end - 1)
  let keep = a:which ==# 'current' ? current : a:which ==# 'incoming' ? incoming : current + incoming
  " (added below it first: a file that was only the conflict would keep an empty line)
  call append(end, keep)
  " (not :delete, which takes the whole of a closed fold one of these lines is in: code around it was gone)
  silent call deletebufline('', start, end)
  call cursor(start, 1)
  call s:ConflictMarks()
endfunction
function! s:NextConflict(back) abort
  if !search('^<<<<<<<\( \|\r\=$\)', a:back ? 'bsw' : 'sw')
    call s:Say('No merge conflicts in this file')
  else
    normal! zv
  endif
endfunction
augroup vimzip_conflicts
  autocmd!
  autocmd BufWinEnter,BufWritePost,TextChanged,InsertLeave * call s:ConflictMarks()
augroup END

" several places at once (VSCode's Ctrl+d; vim's Ctrl+d stays half a page down): Ctrl+n on a word
" (or with a selection) picks it, each Ctrl+n more the next one (Ctrl+p one fewer, Ctrl+a all in
" the file); then c retypes them all at once, i / a type before / after each, d deletes them, and
" Esc stops
let s:multi = {}
let s:multi_keys = ['<C-p>', '<C-a>', 'c', 's', 'i', 'a', 'd', 'x', '<Esc>']
function! s:MultiOn() abort
  return !empty(s:multi) && s:multi.buf == bufnr('')
endfunction
function! s:MultiStart(text, word) abort
  call s:MultiStop()
  if a:text ==# '' || a:text =~# '\n'
    call s:Say('Ctrl+n: on a word, or with a selection on one line')
    return
  endif
  let s:multi = {'buf': bufnr(''), 'text': a:text, 'win': win_getid(), 'match': -1, 'pos': [],
        \ 'pat': a:word !=# '' ? s:NamePat(a:text, a:word) : '\V\C' . escape(a:text, '\')}
  for k in s:multi_keys
    execute 'nnoremap <buffer> <nowait> <silent>' k ':<C-u>call <SID>MultiKey("' . substitute(k, '<', '<lt>', 'g') . '")<CR>'
  endfor
  augroup vimzip_multi
    autocmd!
    autocmd BufLeave,WinLeave * call s:MultiStop()
  augroup END
endfunction
function! s:MultiStop() abort
  if empty(s:multi)
    return
  endif
  silent! call matchdelete(s:multi.match, s:multi.win)
  for k in s:multi_keys
    if bufnr('') == s:multi.buf
      execute 'silent! nunmap <buffer>' k
    elseif bufwinid(s:multi.buf) > 0
      silent! call win_execute(bufwinid(s:multi.buf), 'nunmap <buffer> ' . k)
    endif
  endfor
  silent! autocmd! vimzip_multi
  let s:multi = {}
endfunction
function! s:MultiShow() abort
  silent! normal! zv
  silent! call matchdelete(s:multi.match, s:multi.win)
  let s:multi.match = matchaddpos('VimzipMulti', map(copy(s:multi.pos), '[v:val[0], v:val[1], len(s:multi.text)]'), 20)
  let n = len(s:multi.pos)
  " (one line: with "All 1 are picked" a line of its own, a word there once stopped at Press ENTER)
  let all = get(s:multi, 'all', 0)
  let s:multi.all = 0
  call s:Say((all ? 'All ' . n . ' selected   Ctrl+p back   ' : n . ' selected   Ctrl+n next  Ctrl+p back  Ctrl+a all   ')
        \ . 'c change  i/a type before/after  d delete  Esc stop')
endfunction
" not picked yet, nor overlapping one picked (aa twice in aaa: one change would undo the other)
function! s:MultiFree(p) abort
  let n = len(s:multi.text)
  return empty(filter(copy(s:multi.pos), 'v:val[0] == a:p[0] && abs(v:val[1] - a:p[1]) < n'))
endfunction
" the next place after the last one picked (from the top again at the end)
function! s:MultiNext() abort
  let last = s:multi.pos[-1]
  call cursor(last[0], last[1])
  let n = len(s:multi.pos)
  " (round the file once at most: back at the last one picked)
  for _ in range(n * len(s:multi.text) * 2 + 1)
    let p = searchpos(s:multi.pat, 'w')
    if p == [0, 0] || p == last
      break
    endif
    if s:MultiFree(p)
      call add(s:multi.pos, p)
      return
    endif
  endfor
  call cursor(last[0], last[1])
  let s:multi.all = 1
endfunction
function! s:MultiAdd(visual) abort
  if &buftype !=# '' || !&modifiable
    return
  endif
  if !s:MultiOn()
    if a:visual
      let text = s:Selection()
      let start = getpos("'<")[1 : 2]
      call s:MultiStart(text, '')
    else
      let [text, k] = s:NameHere()
      call s:MultiStart(text !=# '' ? text : expand('<cword>'), text !=# '' ? k : '')
      if empty(s:multi)
        return
      endif
      " (the word under the cursor, from its start)
      call search(s:multi.pat, 'bcW', line('.'))
      let start = getpos('.')[1 : 2]
      if strpart(getline(start[0]), start[1] - 1, len(text)) !=# text
        let start = searchpos(s:multi.pat, 'cW')
      endif
    endif
    if empty(s:multi)
      return
    endif
    call add(s:multi.pos, start)
    call cursor(start[0], start[1])
  else
    call s:MultiNext()
  endif
  call s:MultiShow()
endfunction
function! s:MultiKey(key) abort
  if !s:MultiOn()
    return
  endif
  let k = a:key
  if k ==# '<Esc>'
    call s:MultiStop()
    echo ''
  elseif k ==# '<C-p>'
    if len(s:multi.pos) > 1
      call remove(s:multi.pos, -1)
      call cursor(s:multi.pos[-1][0], s:multi.pos[-1][1])
      call s:MultiShow()
    else
      call s:MultiStop()
      echo ''
    endif
  elseif k ==# '<C-a>'
    let view = winsaveview()
    call cursor(1, 1)
    let p = searchpos(s:multi.pat, 'cW')
    while p != [0, 0] && len(s:multi.pos) < 10000
      if s:MultiFree(p)
        call add(s:multi.pos, p)
      endif
      let p = searchpos(s:multi.pat, 'W')
    endwhile
    call winrestview(view)
    call s:MultiShow()
  else
    call s:MultiEdit(k ==# 's' ? 'c' : k ==# 'x' ? 'd' : k)
  endif
endfunction
function! s:MultiEdit(op) abort
  let [text, len] = [s:multi.text, len(s:multi.text)]
  " (still there: the file may have changed since they were picked)
  let pos = filter(copy(s:multi.pos), 'strpart(getline(v:val[0]), v:val[1] - 1, len) ==# text')
  call sort(pos, {a, b -> a[0] != b[0] ? a[0] - b[0] : a[1] - b[1]})
  if empty(pos)
    call s:MultiStop()
    return
  endif
  if a:op ==# 'd'
    for [l, c] in reverse(copy(pos))
      let t = getline(l)
      call setline(l, strpart(t, 0, c - 1) . strpart(t, c - 1 + len))
    endfor
    call cursor(pos[0][0], pos[0][1])
    call s:MultiStop()
    call s:Say('Deleted ' . len(pos))
    return
  endif
  let [l, c] = pos[0]
  let t = getline(l)
  let col = a:op ==# 'a' ? c + len : c
  " (the line once the first is retyped: vim's own c deletes it, in the same undo step as the typing)
  let line = a:op ==# 'c' ? strpart(t, 0, c - 1) . strpart(t, c - 1 + len) : t
  let edit = {'op': a:op, 'pos': pos, 'lnum': l, 'col': col, 'line': line, 'len': len, 'lines': line('$')}
  call s:MultiStop()
  let s:multi_edit = edit
  augroup vimzip_multi_edit
    autocmd!
    autocmd InsertLeave * ++once call s:MultiApply()
  augroup END
  call cursor(l, col)
  if a:op ==# 'c'
    " (ahead of what is already typed: a fast typist's letters came first, in normal mode)
    call feedkeys('"_c' . strchars(text, 1) . 'l', 'ni')
  elseif col > len(t)
    startinsert!
  else
    startinsert
  endif
endfunction
" after typing in the first place: the same text in the others
function! s:MultiApply() abort
  let e = s:multi_edit
  unlet s:multi_edit
  " (what was typed: between what stood before and after it, over as many lines as there are more now)
  let more = line('$') - e.lines
  let now = more < 0 ? [] : getline(e.lnum, e.lnum + more)
  let [before, after] = [strpart(e.line, 0, e.col - 1), strpart(e.line, e.col - 1)]
  " (Enter takes the blanks after it with it: " = 1" came as "= 1", and only the first place changed)
  let trim = more > 0 && !empty(now) && strpart(now[-1], len(now[-1]) - len(after)) !=# after ? len(matchstr(after, '^\s\+')) : 0
  let after = strpart(after, trim)
  if empty(now) || line('.') < e.lnum || line('.') > e.lnum + more
        \ || strpart(now[0], 0, len(before)) !=# before || strpart(now[-1], len(now[-1]) - len(after)) !=# after
        \ || (more == 0 && len(now[0]) < len(e.line))
    call s:Say('Changed only the first place (the others take what is typed there in one go)')
    return
  endif
  let end = len(now[-1]) - len(after)
  let now[-1] = strpart(now[-1], 0, end)
  let now[0] = strpart(now[0], len(before))
  let indent = matchstr(before, '^\s*')
  let first = e.pos[0]
  " bottom to top, right to left: the places not done yet keep their columns
  for [l, c] in reverse(e.pos[1 :])
    if l == first[0]
      let c += end + 1 - e.col - trim - (e.op ==# 'c' ? e.len : 0)
    endif
    let l += more
    let t = getline(l)
    let at = e.op ==# 'a' ? c - 1 + e.len : c - 1
    let new = copy(now)
    " (the lines after the first as far in as this place is)
    let own = l == first[0] + more ? indent : matchstr(t, '^\s*')
    call map(new, 'v:key && stridx(v:val, indent) == 0 ? own . strpart(v:val, len(indent)) : v:val')
    let new[0] = strpart(t, 0, at) . new[0]
    let rest = strpart(t, e.op ==# 'c' ? at + e.len : at)
    let new[-1] .= trim ? substitute(rest, '^\s\+', '', '') : rest
    undojoin | call setline(l, new[0])
    if more
      undojoin | call append(l, new[1 :])
    endif
  endfor
  call s:Say('Changed ' . s:Count(len(e.pos), 'place'))
endfunction

" find and replace in the project (VSCode's Ctrl+Shift+h): the text (the selection or the word under
" the cursor to start with) and its replacement, then every change listed in a window to check:
" dd leaves one out, Enter makes them all, q cancels. The text is found as typed (not a pattern)
" and in the files the search shows; :cdo s/a/b/ is there for patterns.
silent! call prop_type_add('vimzip_replace_old', {'highlight': 'VimzipReplaceOld'})
silent! call prop_type_add('vimzip_replace_new', {'highlight': 'VimzipReplaceNew'})
function! s:Replace(text) abort
  " (inputdialog(): Esc gives its third argument, telling a cancel from an empty answer)
  " (a selection of several lines: its first, as Space fs does; all of them found nothing, the line
  " ends shown as spaces in the question)
  let find = s:AskOver('Replace in the project: ', get(split(a:text, "\n"), 0, ''), "\x01")
  if find ==# "\x01" || find ==# ''
    return
  endif
  let with = s:AskOver('Replace "' . find . '" with: ', find, "\x01")
  if with ==# "\x01"
    return
  endif
  redraw
  call s:ReplaceList(find, with)
endfunction
function! s:ReplaceList(find, with) abort
  let [find, with] = [a:find, a:with]
  call s:QuietWrite('wall')
  " (the files the search looks in: hidden ones too, not .git, in order of their paths; long lines
  " shown in part; -0: the path ends in a NUL, a line end here, not at the first :12: in a file's name)
  let out = systemlist('rg --no-config -n -H -0 --no-heading --color=never --fixed-strings --case-sensitive --hidden --glob "!.git" --sort path -- '
        \ . shellescape(find) . ' .')
  let matches = []
  for l in out
    let m = matchlist(l, '^\([^\n]*\)\n\(\d\+\):\(.*\)$')
    let t = empty(m) ? '' : s:Decoded(m[3], s:EncOf([m[3]]))
    if !empty(m) && stridx(t, find) >= 0
      call add(matches, [substitute(m[1], '^\./', '', ''), str2nr(m[2]), t])
    endif
  endfor
  if empty(matches)
    call s:Say('Not found: ' . find)
    return
  endif
  call s:EditWin()
  let from = win_getid()
  execute 'botright' max([8, min([&lines / 2, len(matches) + 2])]) 'new'
  setlocal buftype=nofile bufhidden=wipe noswapfile nobuflisted nowrap nonumber nocursorline signcolumn=no nolist
  setlocal filetype=vimzipreplace
  silent file [Replace]
  let files = len(uniq(sort(map(copy(matches), 'v:val[0]'))))
  let head = printf('Replace "%s" with "%s": %s in %s.  Enter: replace  dd: leave one out  q: cancel',
        \ find, with, s:Count(len(matches), 'line'), s:Count(files, 'file'))
  let b:vimzip_replace = {'find': find, 'with': with, 'head': head, 'at': {}, 'from': from}
  call setline(1, head)
  let n = 1
  for [f, l, t] in matches
    let n += 1
    let head = f . ':' . l . ': '
    let b:vimzip_replace.at[head] = [f, l]
    if len(t) > 300
      " (cut at characters, not bytes: half a Hangul letter showed as junk)
      let pre = strpart(t, 0, stridx(t, find))
      let t = (strchars(pre) > 60 ? '…' . strcharpart(pre, strchars(pre) - 60) : pre) . strpart(t, len(pre))
      let t = strcharpart(t, 0, 300) . '…'
    endif
    " the line as it will be: each match shown crossed out, followed by its replacement
    let parts = split(t, '\V' . escape(find, '\'), 1)
    let shown = head . parts[0]
    let props = []
    for p in parts[1 :]
      call add(props, [len(shown) + 1, len(find), 'vimzip_replace_old'])
      let shown .= find
      call add(props, [len(shown) + 1, len(with), 'vimzip_replace_new'])
      let shown .= with . p
    endfor
    call setline(n, shown)
    for [col, length, type] in props
      if length
        call prop_add(n, col, {'length': length, 'type': type})
      endif
    endfor
  endfor
  call matchadd('VimzipReplaceHead', '\%1l.*')
  call matchadd('Directory', '^\%>1l[^:]\+:\d\+:')
  setlocal nomodified
  call cursor(2, 1)
  nnoremap <buffer> <silent> <CR> :<C-u>call <SID>ReplaceApply()<CR>
  nnoremap <buffer> <silent> q :<C-u>call <SID>ReplaceClose()<CR>
  nnoremap <buffer> <silent> <Esc> :<C-u>call <SID>ReplaceClose()<CR>
endfunction
" (back to the file it was asked in: with the tree open the cursor went there)
function! s:ReplaceClose() abort
  let from = b:vimzip_replace.from
  close
  call win_gotoid(from)
endfunction
" the encoding of a file's lines as readfile() gives them, '' for UTF-8: 한글 written into a CP949 file as
" UTF-8 left it with both, and c is also the second byte of 똠
function! s:EncOf(lines) abort
  if get(a:lines, 0, '') =~# '^\%(\%xff\%xfe\|\%xfe\%xff\)' || strpart(get(a:lines, 0, ''), 0, 2) =~# "^\xff\xfe\\|^\xfe\xff"
    return 'utf-16'
  endif
  let text = join(filter(copy(a:lines), {_, l -> l =~# '[^\x00-\x7f]'}), "\n")
  if text ==# '' || list2str(str2list(text)) ==# text
    return ''
  endif
  return iconv(iconv(text, 'cp949', 'utf-8'), 'utf-8', 'cp949') ==# text ? 'cp949' : 'latin1'
endfunction
function! s:Decoded(text, enc) abort
  return a:enc =~# '^$\|^utf-16$' ? a:text : iconv(a:text, a:enc, 'utf-8')
endfunction
function! s:ReplaceApply() abort
  let [find, with, at] = [b:vimzip_replace.find, b:vimzip_replace.with, b:vimzip_replace.at]
  let todo = {}
  " (every line but the header: dd on the header too made the first change the one left out)
  for l in filter(getline(1, '$'), 'v:val !=# b:vimzip_replace.head')
    let end = matchend(l, ':\d\+: ')
    while end > 0 && !has_key(at, strpart(l, 0, end))
      let end = matchend(l, ':\d\+: ', end)
    endwhile
    if end > 0
      let [f, lnum] = at[strpart(l, 0, end)]
      let todo[f] = add(get(todo, f, []), lnum)
    endif
  endfor
  call s:ReplaceClose()
  let pat = '\V\C' . escape(find, '\')
  let rep = escape(with, '\&~')
  let [done, files, failed, kept] = [0, 0, [], {}]
  for [f, lnums] in items(todo)
    let path = fnamemodify(f, ':p')
    let was = {}
    let b = s:BufOf(path)
    let before = done
    if b > 0 && bufloaded(b) && (getbufvar(b, '&modified') || bufwinid(b) > 0)
      " an open file: changed in vim (undo works), and saved
      for l in lnums
        let t = get(getbufline(b, l), 0, '')
        let done += len(split(t, pat, 1)) - 1
        let was[l - 1] = t
        call setbufline(b, l, substitute(t, pat, rep, 'g'))
      endfor
      if bufwinid(b) > 0
        call win_execute(bufwinid(b), 'call s:QuietWrite("update")')
      endif
      let kept[path] = {'raw': 0, 'was': was, 'now': getbufline(b, 1, '$')}
    else
      " the others on disk (as they are: line endings and encoding kept), then read again if loaded
      " (one gone since, or not ours to write, is left out: its error stopped the rest half way)
      try
        let lines = readfile(path, 'b')
        let enc = s:EncOf(lines)
        if enc ==# 'utf-16' || enc !=# '' && iconv(iconv(with, 'utf-8', enc), enc, 'utf-8') !=# with
          throw 'encoding'
        endif
        for l in lnums
          if l <= len(lines)
            let t = s:Decoded(lines[l - 1], enc)
            let done += len(split(t, pat, 1)) - 1
            let was[l - 1] = lines[l - 1]
            let t = substitute(t, pat, rep, 'g')
            let lines[l - 1] = enc ==# '' ? t : iconv(t, 'utf-8', enc)
          endif
        endfor
        call writefile(lines, path, 'b')
        let kept[path] = {'raw': 1, 'was': was, 'now': lines}
      catch
        let done = before
        call add(failed, f . (v:exception ==# 'encoding' ? ' (' . (enc ==# 'utf-16' ? 'UTF-16: open it first' : 'not in its encoding, ' . toupper(enc)) . ')' : ''))
        continue
      endtry
      if b > 0 && bufloaded(b)
        " (its "file" 2L, 28B and the line below made two: Press ENTER)
        execute 'silent checktime' b
      endif
    endif
    let files += done > before
  endfor
  call vimzip#replaced#Keep(kept, function('s:Say'), function('s:QuietWrite'))
  call s:Say(printf('Replaced %d in %s', done, s:Count(files, 'file')) . (files > 1 ? ' (:UndoReplace takes it back)' : '')
        \ . (empty(failed) ? '' : ', could not write ' . join(failed, ', ')), empty(failed) ? 'None' : 'WarningMsg')
endfunction

nnoremap <silent> <leader>cr :<C-u>call <SID>Rename()<CR>
nnoremap <silent> <leader>cf :<C-u>call <SID>Format(0)<CR>
xnoremap <silent> <leader>cf :<C-u>call <SID>Format(0, line("'<"), line("'>"))<CR>
nnoremap <silent> <leader>ca :<C-u>call <SID>CodeAction()<CR>
nnoremap <silent> <C-.> :<C-u>call <SID>CodeAction()<CR>
nnoremap <silent> <leader>cp :<C-u>call <SID>Problems(1)<CR>
nnoremap <silent> <leader>cb :<C-u>call <SID>Build()<CR>
nnoremap <silent> <C-S-b> :<C-u>call <SID>Build()<CR>
nnoremap <silent> <leader>ct :<C-u>call <SID>Test('near')<CR>
nnoremap <silent> <leader>cT :<C-u>call <SID>Test('file')<CR>
" Ctrl+/ comments the line or the selection, Alt+Up / Down moves it (vim has nothing on these keys;
" most terminals send Ctrl+_ for Ctrl+/)
for s:k in ['<C-/>', '<C-_>']
  execute 'nmap <silent>' s:k 'gcc'
  execute 'xmap <silent>' s:k 'gc'
  execute 'imap <silent>' s:k '<C-o>gcc'
endfor
" (closed folds whole, moved or moved over: one did not move down, and a line went into the next one's middle)
function! s:MoveLines(first, last, by) abort
  let first = foldclosed(a:first) > 0 ? foldclosed(a:first) : a:first
  let last = max([a:last, foldclosedend(a:last)])
  let next = a:by < 0 ? first - 1 : last + 1
  if !&modifiable || next < 1 || next > line('$')
    return
  endif
  let to = a:by < 0 ? (foldclosed(next) > 0 ? foldclosed(next) : next) - 1 : max([next, foldclosedend(next)])
  let [l, c] = [line('.') + (a:by < 0 ? to + 1 - first : to - last), col('.')]
  execute first . ',' . last . 'move' to
  call cursor(l, c)
endfunction
nnoremap <silent> <M-Up> :<C-u>call <SID>MoveLines(line('.'), line('.'), -1)<CR>
nnoremap <silent> <M-Down> :<C-u>call <SID>MoveLines(line('.'), line('.'), 1)<CR>
inoremap <silent> <M-Up> <Cmd>call <SID>MoveLines(line('.'), line('.'), -1)<CR>
inoremap <silent> <M-Down> <Cmd>call <SID>MoveLines(line('.'), line('.'), 1)<CR>
xnoremap <silent> <M-Up> :<C-u>call <SID>MoveLines(line("'<"), line("'>"), -1)<CR>gv
xnoremap <silent> <M-Down> :<C-u>call <SID>MoveLines(line("'<"), line("'>"), 1)<CR>gv
nnoremap <silent> <leader>fc :<C-u>call <SID>Replace(<SID>Word())<CR>
xnoremap <silent> <leader>fc <Esc>:call <SID>Replace(<SID>Selection())<CR>
nnoremap <silent> <C-S-h> :<C-u>call <SID>Replace(<SID>Word())<CR>
xnoremap <silent> <C-S-h> <Esc>:call <SID>Replace(<SID>Selection())<CR>
nnoremap <silent> <C-n> :<C-u>call <SID>MultiAdd(0)<CR>
xnoremap <silent> <C-n> <Esc>:call <SID>MultiAdd(1)<CR>
nnoremap <silent> <leader>mc :<C-u>call <SID>Resolve('current')<CR>
nnoremap <silent> <leader>mi :<C-u>call <SID>Resolve('incoming')<CR>
nnoremap <silent> <leader>mb :<C-u>call <SID>Resolve('both')<CR>
nnoremap <silent> ]x :<C-u>call <SID>NextConflict(0)<CR>
nnoremap <silent> [x :<C-u>call <SID>NextConflict(1)<CR>

" ─── typing and reading aids ─────────────────────────────────────────────────────────────────────
" brackets and quotes close themselves (VSCode's auto closing pairs): ( gives (), typing ) before a
" ) steps over it, Backspace in () deletes both, Enter in {} opens a line between. Only before a
" blank, the line's end or a closing bracket, and a quote not right after a letter (don't);
" g:vimzip_autopairs = 0 turns it off
let s:pairs = {'(': ')', '[': ']', '{': '}', '"': '"', "'": "'", '`': '`'}
" (languages where a quote is not a pair: Rust's lifetimes 'a, Lisp's 'x and `x, TeX's ``x'', prose's apostrophes;
" vim script's comments start with ")
let s:no_pair = {"'": '^\(rust\|lisp\|scheme\|clojure\|racket\|text\|markdown\|gitcommit\|tex\|ocaml\|fennel\|verilog\|systemverilog\|ada\|fsharp\|sml\)$',
      \ '"': '^vim$', '`': '^\(c\|cpp\|python\|java\|rust\|lua\|vim\|text\|gitcommit\|tex\|lisp\|scheme\|clojure\|racket\|fennel\|ocaml\|verilog\|systemverilog\)$'}
function! s:PairsOn() abort
  " (not in Replace mode, R: each letter there takes the place of one, Backspace gives it back)
  return get(g:, 'vimzip_autopairs', 1) && &buftype ==# '' && !&paste && mode() ==# 'i'
endfunction
let s:in_regex = '\%(^\|[(\[{=,:!&|?;]\|\<return\)\s*/\*\@!\%(\\.\|\[\%(\\.\|[^]\\]\)*\]\|[^/\\[]\)*'
      \ . '\%(\[\%(\\.\|[^]\\]\)*\)\?$'
function! s:PairOpen(ch) abort
  let line = getline('.')
  let next = line[col('.') - 1]
  " (the whole character before: a byte of a Hangul letter is no letter)
  let prev = matchstr(strpart(line, 0, col('.') - 1), '.$')
  if !s:PairsOn() || (has_key(s:no_pair, a:ch) && &filetype =~# s:no_pair[a:ch]) || next !~# '^\%(\s\|[)\]}>,;:.=]\|\)$'
    return a:ch
  endif
  " (a quote right after a letter or another quote is an apostrophe or a closing one; not after a
  " string's prefix: Python's f'', r'', b'', C's L"", u8"")
  let word = matchstr(strpart(line, 0, col('.') - 1), '\<\k\+$')
  let prefix = &filetype ==# 'python' ? word =~? '^\%([fburt]\|[rb][fbr]\|[fb]r\)$'
        \ : &filetype =~# '^\%(c\|cpp\)$' && word =~# '^\%(L\|u\|U\|u8\)$'
  " (nor after a bracket where it turns a matrix round, (a + b)' and a.': a second ' was left in the line)
  if a:ch ==# "'" && prev =~# '[])}.]' && &filetype =~# '^\%(matlab\|octave\|julia\|scilab\)$'
    return a:ch
  endif
  if a:ch =~# '[''"`]' && prev =~# '\k\|[''"`\\]' && (!prefix || count(strpart(line, 0, col('.') - 1), a:ch) % 2)
    return a:ch
  endif
  " (in JavaScript's /["'(]/ they have no partner: "] was left after it, and went to the next line)
  if &filetype =~# '^\%(java\|type\)script' && strpart(line, 0, col('.') - 1) =~# s:in_regex
    return a:ch
  endif
  call add(s:closers, s:PairPlace(s:pairs[a:ch], line('.'), len(line) - col('.') + 1))
  return a:ch . s:pairs[a:ch] . "\<C-g>U\<Left>"
endfunction
" the closing ones put in since Insert mode began, by how much text is after them: this stays the same
" while one types before them
let s:closers = []
function! s:PairPlace(ch, lnum, after) abort
  return a:ch . ' ' . (line('$') - a:lnum) . ' ' . a:after
endfunction
" whether the cursor is before the ch that ends what is being typed: one put in by itself, or else one
" that has its partner in the line. (Any other was stepped over as well: "a", typed before "b" went into
" the "b", and a missing ) could not be typed before another)
function! s:PairAt(ch) abort
  let line = getline('.')
  let c = col('.')
  if line[c - 1] !=# a:ch
    return 0
  elseif index(s:closers, s:PairPlace(a:ch, line('.'), len(line) - c)) >= 0
    return 1
  elseif has_key(s:pairs, a:ch)
    return count(strpart(line, 0, c - 1), a:ch) % 2 && count(line, a:ch) % 2 == 0
  endif
  return count(line, a:ch) == count(line, a:ch ==# ')' ? '(' : a:ch ==# ']' ? '[' : '{')
endfunction
function! s:PairClose(ch) abort
  if s:PairsOn() && s:PairAt(a:ch)
    " (on a line s:PairBreak made, nothing before it: it closes the lines above)
    if getline('.') =~# '^\s*' . escape(a:ch, ']') && s:broke == [bufnr(''), line('.')] && strpart(getline('.'), 0, col('.') - 1) =~# '^\s*$'
      return "\<C-g>U\<Right>\<Cmd>call " . expand('<SID>') . "PairOwnLine()\<CR>"
    endif
    return "\<C-g>U\<Right>"
  endif
  " (the end of a block typed as without pairs, {, lines, }: the } put in on the next line is this one)
  " (or after a comment's leader, " * ")
  let [line, next] = [getline('.'), getline(line('.') + 1)]
  let at = stridx(next, a:ch)
  if s:PairsOn() && at >= 0 && (line =~# '^\s*$' || line ==# strpart(next, 0, at))
        \ && index(s:closers, s:PairPlace(a:ch, line('.') + 1, len(next) - at - 1)) >= 0
    return "\<Cmd>call " . expand('<SID>') . 'PairJoin(' . at . ")\<CR>" . a:ch
  endif
  return a:ch
endfunction
" "<% if (a) { %>": the } put in behind belongs to another "<% } %>" further down
function! s:PairPercent() abort
  let line = getline('.')
  let rest = strpart(line, col('.') - 1)
  if s:PairsOn() && line[col('.') - 2] ==# '%' && rest =~# '^[)}]\+$' && strpart(line, 0, col('.') - 1) =~# '<%[^%]*{[^{}%]*[-_]\=%$'
        \ && index(s:closers, s:PairPlace(rest[0], line('.'), len(rest) - 1)) >= 0
    return repeat("\<Del>", len(rest)) . '>'
  endif
  return '>'
endfunction
function! s:PairJoin(at) abort
  let next = getline(line('.') + 1)
  let s:blocks = s:blocks[: -2]
  call deletebufline('', line('.') + 1)
  call setline('.', strpart(next, 0, a:at) . strpart(next, a:at + 1))
  call cursor(line('.'), a:at + 1)
endfunction
function! s:PairQuote(ch) abort
  " (a shell's "$(dirname "$0")": the quote after $( opens another string, it does not end the first;
  " so do Ruby's "#{a["b"]}", Kotlin's "${a["b"]}", Swift's "\(a["b"])", PHP's "{$a["b"]}")
  if a:ch ==# '"' && s:PairsOn() && getline('.')[col('.') - 1] ==# '"'
    let inner = matchlist(strpart(getline('.'), 0, col('.') - 1), &filetype =~# '^\%(sh\|bash\|zsh\)$' ? '\$(\([^()]*\)$'
          \ : &filetype =~# '^\%(ruby\|elixir\|kotlin\|dart\|groovy\|crystal\)$' ? '[#$]{\([^{}]*\)$'
          \ : &filetype ==# 'swift' ? '\\(\([^()]*\)$' : &filetype ==# 'php' ? '{\$\([^{}]*\)$' : '^\%$x')
    if !empty(inner) && count(inner[1], '"') % 2 == 0
      call add(s:closers, s:PairPlace('"', line('.'), len(getline('.')) - col('.') + 1))
      return "\"\"\<C-g>U\<Left>"
    endif
  endif
  return s:PairsOn() && s:PairAt(a:ch) ? "\<C-g>U\<Right>" : s:PairOpen(a:ch)
endfunction
function! s:PairBS() abort
  if pumvisible()
    call vimzip#complete#Typed()
  endif
  let line = getline('.')
  let c = col('.')
  return s:PairsOn() && c > 1 && get(s:pairs, line[c - 2], '-') ==# line[c - 1] && s:PairAt(line[c - 1])
        \ ? "\<BS>\<Del>" : "\<BS>"
endfunction
function! s:PairCR() abort
  if pumvisible()
    let key = vimzip#complete#Enter()
    return key ==# '' ? "\<CR>" : key
  endif
  let line = getline('.')
  let c = col('.')
  if &filetype =~# s:star_comments && s:InStars(strpart(line, 0, c - 1))
    return s:StarCR()
  elseif &filetype =~# s:star_comments && line =~# '^\s*\*/\s*$' && c > len(line) && indent('.') % shiftwidth() == 1
    return "\<CR>\<Cmd>call " . expand('<SID>') . "StarAfter()\<CR>"
  endif
  " (not <CR><C-o>O, which starts another change: "." and a count repeated only what came after it)
  " (a block's arguments, { x -> and { |x|, as well)
  return s:PairsOn() && c > 1 && (line[c - 2 : c - 1] =~# '^\%({}\|\[\]\|()\)$'
        \ || line[c - 1] ==# '}' && strpart(line, 0, c - 1) =~# get(s:block_args, &filetype, '\%$x'))
        \ ? "\<Del>\<CR>\<Cmd>call " . expand('<SID>') . "PairBlock('" . line[c - 1] . "')\<CR>"
        \ : s:PairsOn() && line[c - 1] =~# '[])}]' && strpart(line, 0, c - 1) =~# '\S'
        \ && (s:OpenBefore(line, c) || index(s:closers, s:PairPlace(line[c - 1], line('.'), len(line) - c)) >= 0)
        \ ? "\<Cmd>let b:vimzip_break = 1\<CR>\<CR>\<Cmd>call " . expand('<SID>') . "PairBreak()\<CR>" : "\<CR>"
endfunction
" Enter in a /** comment: the next line begins with " * " as in VSCode, also where vim's settings for the
" language do not do so, or its indent puts the star elsewhere (JavaScript, C, Java, Rust ... do it already)
let s:star_comments = '^\%(go\|swift\|css\|scss\|less\|sass\|dart\|groovy\|solidity\|haxe\|v\|vala\|wgsl\|glsl\|hlsl\|thrift\|d\|odin\|bicep\|vue\|svelte'
      \ . '\|astro\|verilog\|systemverilog\|json5\|jsonc\|hcl\|terraform\|razor\|metal\|slang\|opencl\|ispc\|move\|cairo\|actionscript\|reason\)$'
function! s:InStars(before) abort
  let [l, text] = [line('.'), a:before]
  while l > 1 && text =~# '^\s*\*\%(\s\|$\)' && text !~# '\*/'
    let l -= 1
    let text = getline(l)
  endwhile
  return text =~# '^\s*/\*' && (l < line('.') || text =~# '^\s*/\*\*') && stridx(text, '*/') < 0
endfunction
function! s:StarCR() abort
  let s:star_was = [&l:formatoptions, &l:comments, &l:indentexpr, &l:cindent, &l:smartindent, &l:autoindent]
  setlocal formatoptions+=r comments=s1:/*,mb:*,ex:*/ indentexpr= nocindent nosmartindent autoindent
  return "\<CR>\<Cmd>call " . expand('<SID>') . "StarEnd()\<CR>"
endfunction
function! s:StarEnd() abort
  let [&l:formatoptions, &l:comments, &l:indentexpr, &l:cindent, &l:smartindent, &l:autoindent] = s:star_was
endfunction
" (after " */": in line with the /**, not with the star)
function! s:StarAfter() abort
  let own = getline('.')
  if own =~# '^\s* $' && indent('.') == indent(line('.') - 1)
    call s:TypeIndent(line('.'), own, own[: -2], '')
  endif
endfunction
" */ typed after the " * " Enter put there ends the comment: " */", not " * */"
function! s:StarSlash() abort
  let before = strpart(getline('.'), 0, col('.') - 1)
  if before =~# '^\s*\* $' && &filetype =~# s:star_comments && &comments !~# '/\*' && s:InStars(before)
    return "\<BS>/"
  endif
  return before =~# '^\s*\* \*$' && (&comments =~# '/\*' || &filetype =~# s:star_comments) && s:InStars(matchstr(before, '^\s*\*')) ? "\<BS>\<BS>/" : '/'
endfunction
let s:block_args = extend({'ruby': '{\s*|[^|]*|\s*$', 'crystal': '{\s*|[^|]*|\s*$', 'swift': '{[^{}]*\<in\s*$'},
      \ {'kotlin': '{[^{}]*->\s*$', 'groovy': '{[^{}]*->\s*$', 'scala': '{[^{}]*=>\s*$'})
" whether the bracket that ends at the cursor was opened in this line (else one put in by itself)
function! s:OpenBefore(line, c) abort
  let depth = 0
  for ch in reverse(split(substitute(strpart(a:line, 0, a:c - 1), '\("\|''\)\%(\\.\|\1\@!.\)*\1', '', 'g'), '\zs'))
    let depth += ch =~# '[])}]' ? 1 : ch =~# '[[({]' ? -1 : 0
    if depth < 0
      return 1
    endif
  endfor
endfunction
" after Enter in foo(a, |): the line goes on with what is to be typed, it is not the end the ) before
" the cursor makes it look like (which put it at foo's own column)
let s:broke = [0, 0]
function! s:PairBreak() abort
  unlet! b:vimzip_break
  let l = line('.')
  let [own, rest] = [strpart(getline(l), 0, col('.') - 1), strpart(getline(l), col('.') - 1)]
  call setline(l, '')
  call s:Indent(l, '', 1)
  call s:TypeIndent(l, own, getline(l), rest)
  let s:broke = [bufnr(''), l]
endfunction
" the indent of the line, where Enter put another: typed, so that "." repeats it (0 Ctrl+d takes away
" what Enter put there; not always, as vim does not indent again at a } or case typed after it)
function! s:TypeIndent(l, own, lead, rest) abort
  " (not the cursor's line: Ruby's indentexpr moves it)
  call setline(a:l, (a:own ==# a:lead ? a:lead : '') . a:rest)
  call cursor(a:l, a:own ==# a:lead ? len(a:lead) + 1 : 1)
  if a:own !=# a:lead
    call feedkeys("0\<C-d>" . substitute(a:lead, '\t', "\<C-v>\t", 'g'), 'ni')
  endif
endfunction
function! s:PairOwnLine() abort
  let l = line('.')
  let text = matchstr(getline(l), '\S.*')
  let after = len(getline(l)) - col('.') + 1
  call s:Indent(l, text, 0)
  call cursor(l, len(getline(l)) - after + 1)
endfunction
" after Enter in {}: the } to a line of its own below, both lines indented as vim does it
function! s:PairBlock(ch) abort
  let [l, c] = [line('.'), col('.')]
  let line = getline(l)
  let before = strpart(line, 0, c - 1)
  let blank = before =~# '^\s*$'
  call setline(l, before . a:ch . strpart(line, c - 1))
  if blank
    call s:Indent(l, a:ch . strpart(line, c - 1), 0)
  endif
  call append(l - 1, before)
  " (Enter took the blanks after the cursor away)
  call add(s:closers, s:PairPlace(a:ch, l + 1, len(line) - c + 1))
  if empty(s:blocks)
    let s:block_top = l - 1
  endif
  call add(s:blocks, a:ch)
  if blank
    call s:Indent(l, '', 1)
    call s:TypeIndent(l, before, getline(l), '')
    return
  endif
  call cursor(l, len(getline(l)) + 1)
endfunction
" "." after a block typed that way, {, Enter, its lines: it typed the same again, but the } put in below
" is no typed text, and each { it made stayed open. They are put there as the "." ends
let [s:blocks, s:block_top, s:dot] = [[], 0, {}]
function! s:PairLeave() abort
  let blocks = s:blocks
  let s:blocks = []
  if empty(blocks) && empty(s:dot)
    return
  endif
  let typed = getreg('.')
  let [l, c] = getpos("'^")[1:2]
  let [own, rest] = [strpart(getline(l), 0, c - 1), strpart(getline(l), c - 1)]
  if !empty(blocks)
    let s:dot = {}
    let close = reverse(blocks)
    let below = map(getline(l + 1, l + len(close)), 'trim(v:val)')
    if s:block_top > 0 && s:block_top < l && len(below) == len(close)
          \ && join(below[: -2]) ==# join(close[: -2]) && below[-1][0] ==# close[-1]
      " (after: the ) of a last line left in foo(a|))
      let s:dot = {'typed': typed, 'open': getline(s:block_top)[-1 :], 'close': close, 'after': rest,
            \ 'lines': map(getline(s:block_top + 1, l - 1), 'trim(v:val)') + [trim(own)]}
    endif
    return
  endif
  let top = l - len(s:dot.lines)
  if typed !=# s:dot.typed || top < 1 || getline(top)[-1 :] !=# s:dot.open
        \ || strpart(rest, 0, len(s:dot.after)) !=# s:dot.after
        \ || map(getline(top + 1, l - 1), 'trim(v:val)') + [trim(own)] !=# s:dot.lines
    let s:dot = {}
    return
  endif
  let at = getcurpos()
  call setline(l, own . s:dot.after)
  let below = s:dot.close[: -2] + [s:dot.close[-1] . strpart(rest, len(s:dot.after))]
  call append(l, below)
  for i in range(len(below))
    call s:Indent(l + 1 + i, below[i], 0)
  endfor
  call setpos('.', at)
endfunction
" (a function of the script that set it, as Odin's, GDScript's and VB's are: known by its script's number)
function! s:IndentOf() abort
  let [n, name, all] = [-1, matchstr(&indentexpr, '^\h\w*\ze('), &indentexpr]
  if name !=# '' && !exists('*' . name)
    " (or that of another type it uses: BASIC's is Visual Basic's)
    let from = filter(getscriptinfo({'name': '/indent/'}), {_, v -> exists('*<SNR>' . v.sid . '_' . name)})
    let all = empty(from) ? all : '<SNR>' . from[-1].sid . '_' . all
  endif
  silent! let n = eval(all)
  return n
endfunction
let s:own_brackets = '^\%(lisp\|scheme\|racket\|clojure\|fennel\|janet\|erlang\|elm\|text\|mail\|gitcommit\)$'
let s:late_brackets = '^\%(julia\|fortran\|gdscript\|matlab\|vb\|nginx\|nu\|hare\|verilog\|systemverilog\|awk\|zimbu\)$'
function! s:Indent(l, text, inner) abort
  let n = indent(prevnonblank(a:l - 1))
  if &indentexpr !=# ''
    call cursor(a:l, 1)
    let v:lnum = a:l
    let own = s:IndentOf()
    let n = own < 0 ? n : own
  elseif &lisp
    let n = lispindent(a:l)
  elseif &cindent
    " (with the cursor on a ) in insert mode vim takes the line to end there)
    call cursor(a:l, col([a:l, '$']))
    let n = cindent(a:l)
  endif
  " (what is in a bracket is a step in and its end in line with where it began, as in VSCode, also in the
  " languages vim knows no indent for or a wrong one: Astro, Haxe, WGSL, F#, TOML ...)
  let p = a:l - 1
  if a:inner && getline(p) =~# '[[({]\s*$' && (n <= indent(p) || &filetype =~# '^\%(julia\|fortran\)$') && &filetype !~# s:own_brackets
    let n = indent(p) + shiftwidth()
  elseif !a:inner && a:text =~# '^[])}]' && getline(p) =~# '[[({]\s*$'
        \ && (&indentexpr =~# '^$\|#Keep()' && !&cindent && !&lisp || &filetype =~# s:late_brackets)
    let n = indent(p)
  endif
  call setline(a:l, (&expandtab ? repeat(' ', n) : repeat("\t", n / &tabstop) . repeat(' ', n % &tabstop)) . a:text)
endfunction
" snippets: for, Tab gives the loop and Tab goes on to the next blank (autoload/vimzip/snippets.vim);
" g:vimzip_snippets = 0 turns them off. Tab itself is s:TypeTab(), with the completion's below
for s:k in ['Tab', 'S-Tab', 'BS', 'Del']
  execute 'snoremap <expr> <silent> <' . s:k . '> vimzip#snippets#Selected("\<lt>' . s:k . '>")'
endfor
snoremap <expr> <silent> <C-h> vimzip#snippets#Selected("\<lt>BS>")
" (their names in Ctrl+n's list as well, Tab puts the code in)
function! VimzipSnippets(findstart, base) abort
  return a:findstart ? VimzipWords(1, '') : vimzip#snippets#Items(a:base)
endfunction
set complete+=FVimzipSnippets
augroup vimzip_snippet_done
  autocmd!
  autocmd CompleteDone * if get(v:completed_item, 'user_data', '') is# 'vimzip_snippet' | call vimzip#snippets#Done(v:completed_item) | endif
augroup END
command! -bar -nargs=? -complete=customlist,VimzipSnippetArgs Snippets if <q-args> ==# 'edit' | call vimzip#snippets#Edit() | else | call vimzip#snippets#Pick() | endif
function! VimzipSnippetArgs(...) abort
  return ['edit']
endfunction
nnoremap <silent> <leader>cs :<C-u>Snippets<CR>

for [s:o, s:c] in [['(', ')'], ['[', ']'], ['{', '}']]
  execute 'inoremap <expr> <silent>' s:o '<SID>PairOpen("' . s:o . '")'
  execute 'inoremap <expr> <silent>' s:c '<SID>PairClose("' . s:c . '")'
endfor
" (letters that come at once, over a slow SSH line, are put in one by one with this: vim gathered
" them, and asked for the next key's mapping before they were in the line; b"" became b""")
augroup vimzip_pairs
  autocmd!
  autocmd InsertLeave * call s:PairLeave()
  autocmd InsertCharPre * :
  autocmd InsertEnter * let s:closers = []
augroup END
inoremap <expr> <silent> " <SID>PairQuote('"')
inoremap <expr> <silent> ' <SID>PairQuote("'")
inoremap <expr> <silent> ` <SID>PairQuote('`')
inoremap <expr> <silent> <BS> <SID>PairBS()
autocmd vimzip_indent FileType ejs,eruby inoremap <buffer> <expr> <silent> > <SID>PairPercent()
inoremap <expr> <silent> <C-h> <SID>PairBS()
inoremap <expr> <silent> <CR> <SID>PairCR()
inoremap <expr> <silent> / <SID>StarSlash()

" completion while typing, as VSCode's: the list opens by itself, Tab or Enter takes the one chosen, the
" arrows (Ctrl+n, Ctrl+p) go through it, Ctrl+Space opens it anywhere; in a call's brackets its
" parameters are shown above. g:vimzip_complete = 0 and g:vimzip_signature = 0 turn them off
autocmd InsertEnter * ++once call vimzip#complete#Start()
function! s:TypeTab(dir) abort
  let key = vimzip#complete#Tab(a:dir)
  let key = key ==# '' ? vimzip#snippets#Tab(a:dir) : key
  return key !=# '' ? key : a:dir > 0 ? "\<Tab>" : "\<S-Tab>"
endfunction
inoremap <expr> <silent> <Tab> <SID>TypeTab(1)
inoremap <expr> <silent> <S-Tab> <SID>TypeTab(-1)
inoremap <silent> <C-Space> <Cmd>call vimzip#complete#Now()<CR>
inoremap <silent> <C-@> <Cmd>call vimzip#complete#Now()<CR>

" the word under the cursor marked where else it is in view (VSCode's occurrence highlight), once
" the cursor rests on it; g:vimzip_word_highlight = 0 turns it off
function! s:WordMark() abort
  let [word, k] = &buftype ==# '' && mode() ==# 'n' && get(g:, 'vimzip_word_highlight', 1) ? s:NameHere() : ['', '']
  " (a name, under the cursor: not the next word on the line, not a number or punctuation)
  if word ==# '' || word =~# '^[0-9_]\+$' || matchstr(getline('.'), '\%' . col('.') . 'c.') !~# '\k'
    let word = ''
  endif
  " (nor a keyword: every int or return lit up)
  if word !=# '' && synIDattr(synIDtrans(synID(line('.'), col('.'), 1)), 'name')
        \ =~# '^\(Statement\|Keyword\|Type\|Conditional\|Repeat\|StorageClass\|Structure\|Typedef\|PreProc\|Include\|Define\|Macro\|PreCondit\|Boolean\|Operator\|Label\|Exception\|Comment\|String\)$'
    let word = ''
  endif
  " (nor with a very long line in view, minified code: the marks were looked for along all of it at
  " each redraw, seconds after each change)
  if word !=# '' && s:LongLineInView()
    let word = ''
  endif
  if word ==# get(w:, 'vimzip_word', '')
    return
  endif
  call s:WordUnmark()
  if word !=# ''
    let w:vimzip_word = word
    let w:vimzip_word_match = matchadd('VimzipWord', s:NamePat(word, k), -1)
  endif
endfunction
function! s:LongLineInView() abort
  for l in range(line('w0'), line('w$'))
    if col([l, '$']) > 10000
      return 1
    endif
  endfor
  return 0
endfunction
function! s:WordUnmark() abort
  if exists('w:vimzip_word_match')
    silent! call matchdelete(w:vimzip_word_match)
    unlet w:vimzip_word_match
  endif
  let w:vimzip_word = ''
endfunction
augroup vimzip_word
  autocmd!
  autocmd CursorHold * call s:WordMark()
  autocmd CursorMoved * if get(w:, 'vimzip_word', '') !=# '' && s:NameHere()[0] !=# w:vimzip_word | call s:WordUnmark() | endif
  autocmd InsertEnter,WinLeave * if get(w:, 'vimzip_word', '') !=# '' | call s:WordUnmark() | endif
  " (scrolled to a very long line: in the window scrolled, the mouse's wheel's too)
  autocmd WinScrolled * for s:id in filter(keys(v:event), 'v:val =~# "^\\d\\+$"')
        \ | call win_execute(str2nr(s:id), 'if get(w:, "vimzip_word", "") !=# "" && s:LongLineInView() | call s:WordUnmark() | endif')
        \ | endfor
augroup END

" indent guides: a thin line at each indent level, of the file's own width (VSCode's), drawn by vim
" for the leading spaces and tabs; g:vimzip_indent_guides = 0 turns them off
function! s:Guides() abort
  " (the tree has its own)
  if &filetype ==# 'nerdtree'
    return
  endif
  let guides = get(g:, 'vimzip_indent_guides', 1)
  let blanks = get(g:, 'vimzip_whitespace', 0)
  if !guides && !blanks || &buftype !=# '' || exists('b:vimzip_view')
    setlocal nolist
    return
  elseif !guides
    setlocal list listchars=tab:→\ ,space:·,nbsp:␣
    return
  endif
  let w = max([1, shiftwidth()])
  " (the tabs inside a line, aligning names, stay blank: only the leading ones are indent)
  try
    let &l:listchars = 'tab:  ,leadtab:│ ,nbsp:␣,leadmultispace:│' . repeat(' ', w - 1)
  catch /E474/
    let &l:listchars = 'tab:│ ,nbsp:␣,leadmultispace:│' . repeat(' ', w - 1)
  endtry
  if blanks
    let &l:listchars = 'tab:→ ,leadtab:│→,space:·,nbsp:␣,leadmultispace:│' . repeat('·', w - 1)
  endif
  setlocal list
endfunction
augroup vimzip_guides
  autocmd!
  autocmd BufWinEnter,FileType * call s:Guides()
  autocmd OptionSet shiftwidth,tabstop,expandtab if &buftype ==# '' | call s:Guides() | endif
augroup END

" brackets colored by depth (VSCode's bracket pair colorization), in the lines in view
function! s:Brackets(...) abort
  let w = a:0 ? a:1 : win_getid()
  let b = winbufnr(w)
  if !get(g:, 'vimzip_bracket_colors', 1) || getbufvar(b, '&buftype') !=# '' || !empty(getbufvar(b, 'vimzip_view'))
        \ || getbufvar(b, '&filetype') =~# '^\(text\|markdown\|gitcommit\|help\|\)$'
    call s:BracketsClear(w)
    call setwinvar(w, 'vimzip_brackets_key', [])
    return
  endif
  call win_execute(w, 'call s:BracketsHere()')
endfunction
function! s:BracketsClear(w) abort
  for [_, ids] in values(getwinvar(a:w, 'vimzip_brackets', {}))
    for id in ids
      silent! call matchdelete(id, a:w)
    endfor
  endfor
  call setwinvar(a:w, 'vimzip_brackets', {})
endfunction
" each line's brackets out of strings and comments ([column, bracket]), and the depth where lines
" start, kept until the text or its syntax changes: scrolling looks only at the lines coming into view
" (asking the syntax of every bracket in view, and the search above for the depth at the top, were
" most of each scroll step: 3 ms in a long function)
function! s:BracketsKnown() abort
  let key = [b:changedtick, &syntax]
  let old = get(b:, 'vimzip_brackets_known_key', [])
  if old !=# key
    " (above the first line that changed all stays: 4 ms for each letter typed)
    let from = vimzip#view#ChangedFrom(bufnr(''))
    if from > 1 && !empty(old) && old[1] ==# key[1]
      call vimzip#view#BracketsKeep(b:vimzip_brackets_known, b:vimzip_brackets_depth, from)
    else
      let b:vimzip_brackets_known = {}
      let b:vimzip_brackets_depth = {}
    endif
    let b:vimzip_brackets_known_key = key
  endif
  return b:vimzip_brackets_known
endfunction
augroup vimzip_brackets_read
  autocmd!
  autocmd BufReadPost,BufUnload * if !empty(getbufvar(str2nr(expand('<abuf>')), 'vimzip_brackets_known_key'))
        \ | call setbufvar(str2nr(expand('<abuf>')), 'vimzip_brackets_known_key', [])
        \ | call vimzip#view#ChangedAll(str2nr(expand('<abuf>'))) | endif
augroup END
" the depth at line "l" from one known a few lines below (scrolled up): back over the lines between,
" -1 when a bracket closed below nothing there
function! s:BracketsHere() abort
  let [top, bot] = [line('w0'), line('w$')]
  " (nothing changed in view: as it is)
  let key = [bufnr(''), top, bot, b:changedtick]
  if get(w:, 'vimzip_brackets_key', []) ==# key && !empty(get(w:, 'vimzip_brackets', []))
    return
  endif
  let w:vimzip_brackets_key = key
  let known = s:BracketsKnown()
  let depths = b:vimzip_brackets_depth
  " the depth at the top of the view: known from before, or from a few lines below
  let depth = get(depths, top, -1)
  if depth < 0
    let depth = vimzip#view#BracketsDepthBack(top, known, depths)
  endif
  if depth < 0
    let depth = vimzip#view#DepthAt(top)
  endif
  call vimzip#view#BracketsPaint(top, bot, depth, known, depths)
endfunction

let [s:sticky, s:sticky_shown] = [{}, {}]
function! s:StickyHeads(w) abort
  let b = winbufnr(a:w)
  let top = line('w0', a:w)
  if top <= 1
    return []
  endif
  let heads = []
  if getbufvar(b, '&filetype') =~# '^\(text\|markdown\|gitcommit\|help\|\)$'
    return []
  elseif getbufvar(b, '&filetype') ==# 'python'
    " (by indent: the def / class lines above with less of it; a blank line at the top has none,
    " the sticky lines went away on each one in a function, so the next line's)
    let ind = indent(nextnonblank(top) ? nextnonblank(top) : top)
    let view = winsaveview()
    call cursor(top, 1)
    " (searched for, up to a line that is not indented: each line above looked at, to the file's
    " first, was 0.1 s a scroll step 20000 lines down)
    while ind > 0 && len(heads) < 3
      let l = search('^\s*\%<' . (ind + 1) . 'v\S', 'bW', 0, 20)
      if l == 0
        break
      endif
      let ind = indent(l)
      if getline(l) =~# '^\s*\%(async\s\+\)\=\%(def\|class\)\>'
        call insert(heads, l)
      endif
    endwhile
    call winrestview(view)
    return heads
  endif
  " (no brace between this top and the one before: the same blocks, not searched for again, 4 ms
  " a scroll step in a long function)
  let known = s:BracketsKnown()
  let memo = get(w:, 'vimzip_sticky_memo', [])
  if len(memo) == 4 && memo[0] == b && memo[1] == b:changedtick && abs(memo[2] - top) <= 50
        \ && empty(filter(range(min([top, memo[2]]), max([top, memo[2]]) - 1),
        \   {_, l -> !empty(filter(copy(vimzip#view#BracketsOf(l, known)), 'v:val[1] =~# "[{}]"'))}))
    let heads = copy(memo[3])
  else
    let heads = vimzip#view#BraceHeads(top, known)
  endif
  if get(w:, 'vimzip_heads_more', 0)
    call timer_start(0, {-> s:ViewLater([a:w])})
  else
    let w:vimzip_sticky_memo = [b, b:changedtick, top, copy(heads)]
  endif
  " (only what is out of view: each head line covers one at the top)
  return filter(heads, 'v:val < top + v:key')
endfunction
function! s:Untab(text, ts) abort
  let parts = split(a:text, '\t', 1)
  let out = ''
  for part in parts[: -2]
    let out .= part
    let out .= repeat(' ', a:ts - strwidth(out) % a:ts)
  endfor
  return out . parts[-1]
endfunction
function! s:Sticky(...) abort
  let w = a:0 ? a:1 : win_getid()
  let b = winbufnr(w)
  let ok = get(g:, 'vimzip_sticky', 1) && getbufvar(b, '&buftype') ==# '' && empty(getbufvar(b, 'vimzip_view'))
        \ && win_gettype(w) ==# '' && !getwinvar(w, '&diff') && winheight(w) > 10
  let heads = []
  if ok
    call win_execute(w, 'let s:sticky_heads = s:StickyHeads(' . w . ')')
    " (never over the cursor: with a small 'scrolloff' it can be on the window's first rows)
    let room = line('.', w) - line('w0', w)
    let heads = room > 0 ? s:sticky_heads[: room - 1] : []
  endif
  let id = get(s:sticky, w, 0)
  if empty(heads)
    if id
      call popup_close(id)
      call remove(s:sticky, w)
    endif
    return
  endif
  let nw = getwinvar(w, '&number') ? max([getwinvar(w, '&numberwidth'), len(line('$', w)) + 1]) : 0
  let sign = getwinvar(w, '&signcolumn') ==# 'no' ? 0 : 2
  " (tabs laid out from the text's start, as in the window: after the line number they shifted)
  let ts = getbufvar(b, '&tabstop')
  let lines = map(copy(heads), {_, l -> repeat(' ', sign) . (nw ? printf('%*d ', nw - 1, l) : '') . s:Untab(getbufline(b, l)[0], ts)})
  let [row, col] = win_screenpos(w)
  let opts = {'line': row, 'col': col, 'minwidth': winwidth(w) - 1, 'maxwidth': winwidth(w) - 1,
        \ 'highlight': 'VimzipSticky', 'zindex': 40, 'wrap': 0}
  let s:sticky_at = get(s:, 'sticky_at', {})
  " (the same lines at the same place: nothing to draw)
  let shown = [id, lines, opts, getbufvar(b, '&syntax'), ts]
  if id && !empty(popup_getpos(id)) && get(s:sticky_shown, w, []) ==# shown
    let s:sticky_at[id] = [w, heads]
    return
  endif
  if id && !empty(popup_getpos(id))
    call popup_settext(id, lines)
    call popup_setoptions(id, opts)
  else
    let id = popup_create(lines, opts)
    let s:sticky[w] = id
  endif
  let s:sticky_shown[w] = [id] + shown[1 :]
  let s:sticky_at = filter(s:sticky_at, 'index(values(s:sticky), str2nr(v:key)) >= 0')
  let s:sticky_at[id] = [w, heads]
  " (colored as the file is; set from inside the popup: setbufvar() on its buffer put vim's hidden
  " window for it above all the others a moment, which scrolled the tree beside to its cursor line)
  if getbufvar(winbufnr(id), '&syntax') !=# getbufvar(b, '&syntax')
    call win_execute(id, 'setlocal syntax=' . getbufvar(b, '&syntax'))
  endif
  call setwinvar(id, '&tabstop', getbufvar(b, '&tabstop'))
  call setwinvar(id, 'vimzip_sticky', 1)
endfunction
" the brackets' colors and the sticky lines follow scrolling and editing, a moment later (the
" mouse wheel scrolls in many small steps)
let s:view_pending = {}
function! s:ViewLater(wins) abort
  for w in a:wins
    let s:view_pending[w] = 1
  endfor
  if get(s:, 'view_timer', -1) < 0
    let s:view_timer = timer_start(40, {-> s:ViewNow()})
  endif
endfunction
function! s:ViewNow() abort
  let s:view_timer = -1
  let wins = map(keys(s:view_pending), 'str2nr(v:val)')
  let s:view_pending = {}
  let here = gettabinfo(tabpagenr())[0].windows
  for w in wins
    if index(here, w) >= 0
      call s:Brackets(w)
      call s:Sticky(w)
      call s:AleNear(w, 0)
    endif
  endfor
  " (a window that is gone: its lines too; one on another tab page keeps them for coming back, a
  " popup there cannot be closed from here, and a new one each time piled up)
  for w in keys(s:sticky)
    if win_id2tabwin(str2nr(w)) == [0, 0]
      call popup_close(remove(s:sticky, w))
    endif
  endfor
endfunction
" (vimzip_scroll: vimzip_view is the picture viewer's, which this group's autocmd! emptied)
augroup vimzip_scroll
  autocmd!
  autocmd WinScrolled * call s:ViewLater(map(filter(keys(v:event), 'v:val =~# "^\\d\\+$" && !has_key(s:wheel, v:val)'), 'str2nr(v:val)'))
  autocmd BufWinEnter,TextChanged,TextChangedI,InsertLeave,Syntax * call s:ViewLater([win_getid()])
  autocmd WinResized,VimResized,TabEnter,WinClosed * call s:ViewLater(gettabinfo(tabpagenr())[0].windows)
  " (the cursor near the top: the sticky lines make room for it, or take it back)
  autocmd CursorMoved * if line('.') - line('w0') <= 3 && &buftype ==# '' | call s:ViewLater([win_getid()]) | endif
augroup END

" the mouse resting on code: the problem there or the language server's hover in a popup
let g:ale_set_balloons = 1
if has('balloon_eval_term')
  set balloonevalterm balloondelay=500
endif

" ─── code: peek, symbols ─────────────────────────────────────────────────────────────────────────
" a request to this buffer's language server (through ALE's connection), the answer to Callback
let s:lsp_waiting = {}
function! s:LspAsk(capability, Message, Callback) abort
  for linter in exists('g:loaded_ale') ? ale#lsp_linter#GetEnabled(bufnr('')) : []
    call ale#lsp_linter#StartLSP(bufnr(''), linter, function('s:LspReady', [a:capability, a:Message, a:Callback]))
    return 1
  endfor
  return 0
endfunction
function! s:LspReady(capability, Message, Callback, linter, details) abort
  let id = a:details.connection_id
  if !ale#lsp#HasCapability(id, a:capability)
    call a:Callback(v:null)
    return
  endif
  call ale#lsp#NotifyForChanges(id, a:details.buffer)
  call ale#lsp#RegisterCallback(id, function('s:LspAnswer'))
  let s:lsp_waiting[ale#lsp#Send(id, a:Message(a:details.buffer, a:linter.lsp ==# 'tsserver'))] = a:Callback
endfunction
function! s:LspAnswer(conn_id, response) abort
  if has_key(a:response, 'id') && !has_key(a:response, 'method') && has_key(s:lsp_waiting, a:response.id)
    call call(remove(s:lsp_waiting, a:response.id), [get(a:response, 'result', v:null)])
  elseif get(a:response, 'type', '') ==# 'response' && has_key(s:lsp_waiting, get(a:response, 'request_seq', 0))
    " (TypeScript's, in its own form: Alt+F12 and Space fS had only the tags there, none outside git)
    let body = get(a:response, 'body', [])
    call call(remove(s:lsp_waiting, a:response.request_seq), [map(type(body) == v:t_list ? copy(body) : [], 's:TsPlace(v:val)')])
  endif
endfunction
function! s:TsPlace(item) abort
  let place = {'uri': ale#util#ToURI(a:item.file), 'range': {'start': {'line': a:item.start.line - 1, 'character': a:item.start.offset - 1}}}
  return extend({'location': place, 'name': get(a:item, 'name', ''), 'kind': get(a:item, 'kind', ''),
        \ 'containerName': get(a:item, 'containerName', '')}, place)
endfunction

" Alt+F12 / Space cd: the definition in a popup at the cursor, without leaving (VSCode's Peek):
" j / k scroll, Enter goes there, Esc closes
function! s:Peek() abort
  let w = s:Word()
  if w ==# ''
    return
  endif
  let [l, c] = [line('.'), min([col('.'), len(getline('.'))])]
  if s:LspHere('definition') && s:LspAsk('definition', {b, ts -> ts ? ale#lsp#tsserver_message#Definition(b, l, c) : ale#lsp#message#Definition(b, l, c)},
        \ function('s:PeekLsp', [w, [bufnr(''), l, col('.')]]))
    return
  endif
  " (no server: the tags, the system headers' too)
  let tags = s:TagsOf(w)
  if empty(tags) && &filetype =~# '^\(c\|cpp\)$' && s:SysTags()
    let tags = taglist('^\V' . escape(w, '\') . '\$')
  endif
  if empty(tags)
    call s:Say('No definition found: ' . w, 'WarningMsg')
    return
  endif
  let t = tags[get(s:OwnTags(tags), 0, 0)]
  let file = fnamemodify(t.filename, ':p')
  let lines = s:PeekLines(file)
  let lnum = t.cmd =~# '^\d\+$' ? str2nr(t.cmd) : 0
  if !lnum
    " (a /^text$/ search: found as text)
    let text = substitute(substitute(t.cmd, '^/\^\=\|\$\=/;\="\=$', '', 'g'), '\\\([/\\]\)', '\1', 'g')
    let lnum = index(lines, text) + 1
    let lnum = lnum ? lnum : match(lines, '\V\<' . escape(w, '\') . '\>') + 1
  endif
  call s:PeekShow(file, max([1, lnum]), lines)
endfunction
function! s:PeekLines(file) abort
  let b = s:BufOf(a:file)
  return b > 0 && bufloaded(b) ? getbufline(b, 1, '$') : s:FileLines(a:file)
endfunction
" a file's lines as vim would show them: its Korean in EUC-KR (cp949) was garbage in the popup
function! s:FileLines(file) abort
  let blob = filereadable(a:file) ? readblob(a:file) : 0z
  if empty(blob)
    return []
  endif
  for enc in ['utf-8', 'cp949']
    try
      let lines = blob2str(blob, {'encoding': enc})
      if len(lines) > 1 && lines[-1] ==# ''
        call remove(lines, -1)
      endif
      let lines[0] = substitute(lines[0], '^\%ufeff', '', '')
      return map(lines, 'v:val[-1 :] ==# "\r" ? v:val[: -2] : v:val')
    catch /^Vim\%((\a\+)\)\=:E1515:/
    endtry
  endfor
  return readfile(a:file)
endfunction
function! s:PeekLsp(word, at, result) abort
  " (an answer that came late, once the cursor had moved on or a : command or typing had started:
  " its popup took the keys typed, j / k / Enter, from them)
  if mode() !=# 'n' || [bufnr(''), line('.'), col('.')] != a:at
    return
  endif
  let items = type(a:result) == v:t_dict ? [a:result] : type(a:result) == v:t_list ? a:result : []
  if empty(items)
    call s:Say('No definition found: ' . a:word, 'WarningMsg')
    return
  endif
  let i = items[0]
  let uri = get(i, 'targetUri', get(i, 'uri', ''))
  let range = get(i, 'targetSelectionRange', get(i, 'range', get(i, 'targetRange', {})))
  let file = ale#util#ToResource(uri)
  call s:PeekShow(file, get(get(range, 'start', {}), 'line', 0) + 1, s:PeekLines(file))
endfunction
function! s:PeekShow(file, lnum, lines) abort
  if empty(a:lines)
    return
  endif
  " (from a line or two above, for the comment before it)
  let first = max([1, a:lnum - 2])
  let shown = a:lines[first - 1 : first + 199]
  let height = min([15, len(shown), &lines - 6])
  let s:peek = {'file': a:file, 'lnum': a:lnum}
  let title = ' ' . fnamemodify(a:file, ':~:.') . ':' . a:lnum . '  Enter: go there (Ctrl+v beside, Ctrl+x below)  Esc: close '
  " (as wide as its title, further left for it where the cursor is far to the right: it was cut there)
  let width = min([max([80, strwidth(title)]), &columns - 10])
  let at = screenpos(win_getid(), line('.'), col('.')).col
  let id = popup_atcursor(shown, {'title': title, 'col': max([1, min([at, &columns - width - 4])]),
        \ 'border': [], 'borderchars': ['─', '│', '─', '│', '╭', '╮', '╯', '╰'], 'padding': [0, 1, 0, 1],
        \ 'maxheight': height, 'minheight': height, 'minwidth': width, 'maxwidth': &columns - 10,
        \ 'scrollbar': 1, 'moved': 'any', 'filter': function('s:PeekKey'), 'filtermode': 'n', 'firstline': 1})
  let ft = getbufvar(s:BufOf(a:file), '&filetype')
  let ft = ft !=# '' ? ft : &filetype
  call win_execute(id, 'setlocal syntax=' . ft)  " (not setbufvar(): see s:Sticky)
  call setwinvar(id, '&tabstop', &tabstop)
  " (the definition's line marked)
  call matchaddpos('VimzipPeekLine', [a:lnum - first + 1], 10, -1, {'window': id})
endfunction
" (only in Normal mode: a : command typed with it open lost its j, k and Enter to it)
function! s:PeekKey(id, key) abort
  let top = popup_getoptions(a:id).firstline
  let n = line('$', a:id)
  let steps = {'j': 1, "\<Down>": 1, 'k': -1, "\<Up>": -1, "\<C-d>": 7, "\<C-u>": -7, "\<C-f>": 14, "\<C-b>": -14,
        \ "\<ScrollWheelDown>": 3, "\<ScrollWheelUp>": -3}
  if has_key(steps, a:key)
    call popup_setoptions(a:id, {'firstline': max([1, min([n, top + steps[a:key]])])})
    return 1
  elseif a:key ==# "\<CR>" || a:key ==# "\<C-v>" || a:key ==# "\<C-x>"
    call popup_close(a:id)
    " (from a panel, the terminal's or a list's: in the editor, not over the panel)
    if &buftype !=# ''
      call s:EditWin()
    endif
    normal! m'
    execute (a:key ==# "\<C-v>" ? 'vsplit' : a:key ==# "\<C-x>" ? 'split' : 'edit') fnameescape(fnamemodify(s:peek.file, ':~:.'))
    call cursor(s:peek.lnum, 1)
    normal! zvzz
    return 1
  elseif a:key ==# "\<Esc>" || a:key ==# 'q'
    call popup_close(a:id)
    return 1
  endif
  return 0
endfunction

" Space fS: the project's symbols as the language server knows them (VSCode's Ctrl+T; vim's Ctrl+t
" stays the way back from a tag), asked for a name, then picked from a list; Space ft lists the tags
let s:symbol_kinds = {1: 'file', 2: 'module', 3: 'namespace', 4: 'package', 5: 'class', 6: 'method',
      \ 7: 'property', 8: 'field', 9: 'constructor', 10: 'enum', 11: 'interface', 12: 'function',
      \ 13: 'variable', 14: 'constant', 22: 'enum member', 23: 'struct', 24: 'event', 25: 'operator',
      \ 26: 'type parameter'}
function! s:Symbols() abort
  if !s:LspHere('symbol_search')
    call s:Buf('Tags')
    return
  endif
  let q = inputdialog('Symbol in the project (language server): ', '', "\x01")
  if q ==# "\x01" || q ==# ''
    return
  endif
  if !s:LspAsk('symbol_search', {b, ts -> ts ? [0, 'ts@navto', {'searchValue': q, 'maxResultCount': 1000, 'file': fnamemodify(bufname(b), ':p')}]
        \ : ale#lsp#message#Symbol(q)}, function('s:SymbolsGot', [q]))
    call s:Buf('Tags')
  endif
endfunction
function! s:SymbolsGot(query, result) abort
  " (not over a : command or typing begun while the server took its time)
  if mode() !=# 'n'
    return
  endif
  let items = type(a:result) == v:t_list ? a:result : []
  " (TypeScript's come with those of every library, the browser's hundreds before one's own)
  let own = filter(copy(items), 'get(get(v:val, "location", {}), "uri", "") !~# "/node_modules/"')
  let items = empty(own) ? items : own
  if empty(items)
    call s:Say('No symbols found: ' . a:query . ' (the server may still be reading the project)', 'WarningMsg')
    return
  endif
  let rows = []
  for i in items
    let loc = get(i, 'location', {})
    let file = fnamemodify(ale#util#ToResource(get(loc, 'uri', '')), ':~:.')
    let line = get(get(get(loc, 'range', {}), 'start', {}), 'line', 0) + 1
    call add(rows, printf("%s\t%s\t%s\t%s:%d", i.name, get(s:symbol_kinds, get(i, 'kind', 0), type(get(i, 'kind')) == v:t_string ? i.kind : ''),
          \ get(i, 'containerName', ''), file, line))
  endfor
  call s:EditWin()
  call fzf#run(fzf#wrap({'source': rows, 'sink*': function('s:SymbolPicked'),
        \ 'options': ['--prompt', 'Symbol> ', '--delimiter', "\t", '--tabstop', '4', '--query', a:query,
        \   '--expect', 'ctrl-v,ctrl-x', '--header', 'Enter open   Ctrl+v beside   Ctrl+x below   (symbol, kind, in, where)']}))
endfunction
function! s:SymbolPicked(lines) abort
  let [key, row] = [get(a:lines, 0, ''), get(a:lines, 1, '')]
  let m = matchlist(row, '\t\([^\t]*\):\(\d\+\)$')
  if !empty(m)
    normal! m'
    execute get({'ctrl-v': 'vsplit', 'ctrl-x': 'split'}, key, 'edit') fnameescape(s:Home(m[1]))
    call cursor(str2nr(m[2]), 1)
    normal! zvzz
  endif
endfunction

" ─── git: branches, push, pull ───────────────────────────────────────────────────────────────────
" Space go, or a click on the branch in the status bar: switch branch (a new name typed: a new
" branch from here); Space gP pushes, Space gF pulls, in a panel that closes itself when it went
" well (and stays to show why, or to ask for a password)
function! s:Branches() abort
  if !s:InGit()
    return
  endif
  let git = 'git -C ' . shellescape(getcwd())
  let current = trim(system(git . ' branch --show-current'))
  " (each remote's HEAD left out, by its full name: short, it was the remote's name alone, and only
  " origin's was left out, so another remote's showed as a branch called github that was not there)
  let rows = systemlist(git . ' for-each-ref --sort=-committerdate --format=' . shellescape('%(refname)%09%(committerdate:relative)%09%(subject)') . ' refs/heads refs/remotes')
  call filter(rows, 'v:val !~# "^refs/remotes/[^\t]*/HEAD\t"')
  call map(rows, 'substitute(v:val, "^refs/\\%(heads\\|remotes\\)/", "", "")')
  call map(rows, '(split(v:val, "\t")[0] ==# current ? "* " : "  ") . v:val')
  call fzf#run(fzf#wrap({'source': rows, 'sink*': function('s:BranchPicked', [rows]),
        \ 'options': ['--prompt', 'Branch> ', '--delimiter', "\t", '--tabstop', '2', '--print-query',
        \   '--bind', 'enter:wait+accept-or-print-query',
        \   '--header', 'Enter switch (a new name typed: a new branch)   on ' . current]}))
endfunction
function! s:BranchPicked(rows, lines) abort
  let [query, picked] = [trim(get(a:lines, 0, '')), get(a:lines, 1, '')]
  " (a name and its Enter arriving at once, over a slow ssh: fzf gave the branch at the cursor from
  " before the name was looked for, and switched to it)
  if query =~# '^[^ ''^!$|]\+$' && picked !~? '\V' . join(split(query, '\zs'), '\.\{-}')
    let picked = get(matchfuzzy(copy(a:rows), query, {'text_cb': {r -> split(r[2 :], "\t")[0]}}), 0, '')
  endif
  let git = 'git -C ' . shellescape(getcwd())
  " (changes typed just now saved first: the files are read again from the new branch)
  call s:QuietWrite('wall')
  let before = s:GitBefore()
  if picked !=# ''
    let name = trim(split(picked[2 :], "\t")[0])
    " (a remote's branch: a local one following it, as VSCode does)
    let local = substitute(name, '^[^/]\+/', '', '')
    if name !=# local && system(git . ' rev-parse --verify --quiet refs/remotes/' . shellescape(name)) !=# ''
      let has_local = system(git . ' rev-parse --verify --quiet refs/heads/' . shellescape(local)) !=# ''
      let out = system(git . ' switch ' . (has_local ? shellescape(local) : '--track ' . shellescape(name)))
    else
      let out = system(git . ' switch ' . shellescape(name))
    endif
  elseif query !=# ''
    let out = system(git . ' switch -c ' . shellescape(query))
  else
    return
  endif
  if v:shell_error
    call s:Say('Not switched: ' . get(filter(split(out, "\n"), 'v:val =~# "error\\|fatal\\|\\S"'), 0, out), 'WarningMsg')
    return
  endif
  let gone = s:GitAfter(before)
  call s:Say('On ' . trim(system(git . ' branch --show-current'))
        \ . (gone ? printf(' (closed %s: not on this branch)', s:Count(gone, 'tab')) : ''))
endfunction
" files, signs and the tree as the new branch has them
" (the open files that are there now: after a switch or a pull, those gone are closed)
function! s:GitBefore() abort
  return map(filter(getbufinfo({'buflisted': 1}), 'getbufvar(v:val.bufnr, "&buftype") ==# "" && filereadable(v:val.name)'), 'v:val.bufnr')
endfunction
" returns how many tabs were closed
function! s:GitAfter(before) abort
  let s:heads = {}
  silent! checktime
  " a file the branch does not have: its tab closed (it showed the old text, and a change typed in
  " it would have brought the file back); one with changes not saved stays
  let gone = 0
  for b in a:before
    if bufexists(b) && !filereadable(bufname(b)) && !getbufvar(b, '&modified')
      call s:BufClose(b, '')
      let gone += 1
    endif
  endfor
  " (a moment later: from a list's or a job's callback vim reads the files again only once it is
  " over, and the checks then saw the old text)
  call timer_start(100, {-> s:GitRecheck()})
  " (the status window too: it still said "Unpushed (1)" after a push)
  if exists('*fugitive#DidChange')
    silent! call fugitive#DidChange()
  endif
  call s:TreeSync()
  call s:BarRefresh()
  return gone
endfunction
" for the stashes' window (autoload/vimzip/stash.vim): what is typed saved before git changes the
" files, and all of it read again after
function! VimzipGitBefore() abort
  call s:QuietWrite('wall')
  return s:GitBefore()
endfunction
function! VimzipGitAfter(before) abort
  return s:GitAfter(a:before)
endfunction
function! VimzipAgo(time) abort
  return s:Ago(a:time)
endfunction
function! s:Stashes() abort
  if s:NotInPopup() && s:InGit()
    call vimzip#stash#show()
  endif
endfunction
command! Stash call s:Stashes()
function! s:GitRecheck() abort
  call s:CwdBack()
  silent! checktime
  " (the folder deleted, by a branch without it: nothing to look at till it is back, see s:CwdBack)
  if getcwd() ==# ''
    return
  endif
  " the checks and the language server told of the files as they are now (they kept the old
  " text's problems: a branch's errors showed on another, or none where it had some)
  if exists('g:loaded_ale')
    for b in getbufinfo({'buflisted': 1, 'bufloaded': 1})
      if getbufvar(b.bufnr, '&buftype') ==# ''
        call ale#Queue(0, 'lint_file', b.bufnr)
      endif
    endfor
  endif
  if exists('g:loaded_gitgutter') && g:gitgutter_enabled
    call gitgutter#all(1)
  endif
  " the whole tree read again and its git colors asked for: going by the folders' times missed
  " those changed in the second they were last looked at, and a folder shut at the time
  if exists('g:NERDTree') && g:NERDTree.IsOpen() && isdirectory(getbufvar(winbufnr(g:NERDTree.GetWinNum()), 'NERDTree').root.path.str())
    call win_execute(win_getid(g:NERDTree.GetWinNum()), 'call b:NERDTree.root.refresh() | call b:NERDTree.render()')
    silent! doautocmd <nomodeline> User FugitiveChanged
  endif
endfunction
function! s:GitPanel(what) abort
  if !s:InGit()
    return
  endif
  " (one panel: the last one's, failed or still asking, closed first)
  if bufexists(get(s:, 'git_panel', -1))
    if term_getstatus(s:git_panel) =~# 'running'
      call s:Say('git is still running in the panel below')
      return
    endif
    execute 'silent! bwipeout!' s:git_panel
  endif
  let git = 'git -C ' . shellescape(getcwd())
  if a:what ==# 'push'
    " (a branch the remote does not have yet: pushed and followed, as VSCode's Publish Branch; to
    " remote.pushDefault, origin, or the one remote there is by another name, asked when there are
    " several: always origin failed where the only remote was called github)
    call system(git . ' rev-parse --abbrev-ref --symbolic-full-name @{u}')
    if v:shell_error
      let remotes = systemlist(git . ' remote')
      if v:shell_error || empty(remotes)
        call s:Say('No remote to push to: git remote add origin <url>, then Space gP', 'WarningMsg')
        return
      endif
      let remote = trim(system(git . ' config remote.pushDefault'))
      if index(remotes, remote) < 0
        let remote = index(remotes, 'origin') >= 0 ? 'origin' : remotes[0]
        if len(remotes) > 1 && remote !=# 'origin'
          let c = confirm('Publish this branch to:', join(remotes, "\n"))
          redraw
          if c < 1
            return
          endif
          let remote = remotes[c - 1]
        endif
      endif
      let cmd = 'git push -u ' . shellescape(remote) . ' HEAD'
    else
      let cmd = 'git push'
    endif
  else
    let cmd = 'git pull'
  endif
  call s:QuietWrite('wall')
  let before = s:GitBefore()
  call s:EditWin()
  let from = win_getid()
  if !s:Split('botright ' . max([6, min([10, s:PanelSize('term')])]) . 'new')
    return
  endif
  let blank = bufnr('')
  let buf = term_start([&shell, &shellcmdflag, cmd], {'curwin': 1, 'term_name': 'Git: ' . cmd, 'term_kill': 'hup',
        \ 'exit_cb': {_, status -> timer_start(200, {-> s:GitPanelDone(buf, cmd, status, before)})}})
  if bufexists(blank) && blank != buf
    execute 'silent! bwipeout' blank
  endif
  setlocal winfixheight nonumber nocursorline signcolumn=no nolist
  nnoremap <buffer> <silent> q :<C-u>close<CR>
  call setbufvar(buf, '&buflisted', 0)
  let s:git_panel = buf
  " (focus stays with the files, unless git has a question: a user name, password or passphrase,
  " typed into the panel)
  call win_gotoid(from)
  call s:Layout()
  call timer_start(300, function('s:GitPanelAsks', [buf]), {'repeat': -1})
endfunction
function! s:GitPanelAsks(buf, timer) abort
  if !bufexists(a:buf) || term_getstatus(a:buf) !~# 'running'
    call timer_stop(a:timer)
    return
  endif
  let last = get(filter(getbufline(a:buf, 1, '$'), 'v:val =~# "\\S"'), -1, '')
  if last =~? '\(username\|password\|passphrase\|token\|yes/no\|(y/n)\|PIN\).*[:?]\s*$' && bufwinid(a:buf) > 0
    " (not in the middle of typing, a : command or another terminal: what was typed next went to
    " git, and its Enter sent it as the user name or password; asked again once that is over)
    if mode() !=# 'n'
      return
    endif
    call timer_stop(a:timer)
    call win_gotoid(bufwinid(a:buf))
    call s:Say('git asks: type the answer in the panel')
  endif
endfunction
function! s:GitPanelDone(buf, cmd, status, before) abort
  if a:status == 0 && bufexists(a:buf)
    execute 'silent! bwipeout!' a:buf
    call s:Layout()
  endif
  call s:GitAfter(a:before)
  if a:status == 0
    call s:Say(a:cmd =~# 'pull' ? 'Pulled' : 'Pushed')
  else
    " (what to do next for the two usual ones, else said only among git's lines of hints)
    let out = bufexists(a:buf) ? join(getbufline(a:buf, 1, '$'), "\n") : ''
    call s:Say(out =~# 'reconcile divergent branches' ? 'Both sides have new commits: :Git pull --no-rebase merges them, :Git pull --rebase puts yours on top'
          \ : a:cmd =~# 'push' && out =~# '\[rejected\]' ? 'git push failed: the remote has commits you do not have (Space gF pulls them)'
          \ : a:cmd . ' failed: see the panel below', 'WarningMsg')
  endif
endfunction
function! VimzipBranchClick(info) abort
  " (a second click while the list opens: no second list, which vim refused, E861)
  if a:info.button ==# 'l' && s:BarClickable()
    call s:Branches()
  endif
  return 0
endfunction

" ─── Markdown preview ────────────────────────────────────────────────────────────────────────────
" Ctrl+Shift+v / Space cv in a Markdown file: the text as it reads, beside it (VSCode's preview):
" headings, lists, quotes, tables fitted to the width, code in its language's colors, pictures (also
" <img> and ones on the web, kept in ~/.cache/vimzip/md), links laid out, marks hidden; it follows the
" typing and the cursor. g:vimzip_md_web_images = 0: pictures on the web not fetched
for s:t in ['bold', 'italic', 'strike', 'code', 'link', 'h1', 'h2', 'h3', 'h4', 'dim', 'block', 'quote',
      \ 'note', 'tip', 'important', 'warning', 'caution']
  silent! call prop_type_add('vimzip_md_' . s:t, {'highlight': 'VimzipMd' . toupper(s:t[0]) . s:t[1 :]})
endfor
unlet s:t
" the HTML a README has most: what it means in plain text
" the pictures of a line that has nothing else ([src, width in pixels or 0] each), else []:
" ![a](b.png), [![a](b.png)](link), <img src="b.png" width="200">, in <p align="center"> or <a>
function! s:MdImgLine(t) abort
  let t = substitute(a:t, '\[\(!\[[^\]]*\]([^)]*)\)\]([^)]*)', '\1', 'g')
  let t = substitute(t, '\c</\=\%(p\|a\|div\|center\|picture\|source\|span\)\%(\s[^>]*\)\=>\|<br\s*/\=>', ' ', 'g')
  let out = []
  while t =~# '\S'
    " (a name with blanks between < >: ![a](<my picture.png>))
    let m = matchlist(t, '^\s*!\[[^\]]*\](\s*\%(<\([^>]\+\)>\|\([^)> ]\+\)\)\%(\s\+\%("[^"]*"\|''[^'']*''\)\)\=\s*)')
    if !empty(m)
      call add(out, [m[1] . m[2], 0])
    else
      let m = matchlist(t, '\c^\s*\(<img\s[^>]*>\)')
      let src = empty(m) ? '' : matchstr(m[1], '\c\<src\s*=\s*\%("\zs[^"]*\ze"\|''\zs[^'']*\ze''\|\zs[^ >]\+\)')
      if src ==# ''
        return []
      endif
      call add(out, [src, str2nr(matchstr(m[1], '\c\<width\s*=\s*["'']\=\zs\d\+'))])
    endif
    let t = t[len(m[0]) :]
  endwhile
  return out
endfunction
" a line of pictures alone, drawn after that many lines of the preview: [its lines, their marks]
function! s:MdPictures(t, base) abort
  let imgs = s:MdImgLine(a:t)
  let got = empty(imgs) ? [] : filter(map(imgs, 's:MdImage(v:val[0], v:val[1])'), 'has_key(v:val, "cols")')
  if empty(got)
    return []
  endif
  let [lines, props, pix, ids] = s:MdImageRows(got, s:md_ctx.width)
  for it in pix
    call add(s:md_ctx.pix, extend(it, {'lnum': a:base + it.lnum}))
  endfor
  call extend(s:md_ctx.ids, ids)
  return [lines, map(props, '[a:base + v:val[0]] + v:val[1 :]')]
endfunction
function! s:MdPreview() abort
  if &filetype !=# 'markdown'
    call s:Say('Markdown preview: in a Markdown file')
    return
  endif
  let src = bufnr('')
  let old = getbufvar(src, 'vimzip_md_preview', -1)
  if bufwinnr(old) > 0
    execute bufwinnr(old) . 'close'
    return
  endif
  " (one in another tab: closed, as the file has one preview, the one it updates; the other stayed
  " as it was, and its name taken, E95)
  if bufexists(old) && getbufvar(old, '&filetype') ==# 'vimzipmdpreview'
    execute 'silent! bwipeout' old
  endif
  let from = win_getid()
  if !s:Split('rightbelow vertical ' . max([40, winwidth(0) / 2]) . 'new')
    return
  endif
  setlocal buftype=nofile bufhidden=wipe noswapfile nobuflisted wrap linebreak breakindent nonumber
  setlocal norelativenumber nocursorline signcolumn=no nolist nomodeline foldcolumn=0 filetype=vimzipmdpreview
  nnoremap <buffer> <silent> q :<C-u>close<CR>
  " (README.md of a folder and of a subfolder: the second one numbered)
  let name = 'Preview ' . fnamemodify(bufname(src), ':t')
  let n = 1
  while bufexists(name . (n > 1 ? ' (' . n . ')' : ''))
    let n += 1
  endwhile
  execute 'silent file' fnameescape(name . (n > 1 ? ' (' . n . ')' : ''))
  let b:vimzip_md_source = src
  call setbufvar(src, 'vimzip_md_preview', bufnr(''))
  " (the last preview's pictures were let go with it)
  call setbufvar(src, 'vimzip_md_imgs', {})
  call win_gotoid(from)
  call s:MdUpdate(src)
  augroup vimzip_md
    autocmd! * <buffer>
    autocmd TextChanged,TextChangedI <buffer> call s:MdLater(bufnr(''))
    autocmd InsertLeave <buffer> if get(b:, 'vimzip_md_stale', 0) | call s:MdLater(bufnr('')) | endif
    autocmd CursorMoved,CursorMovedI <buffer> call s:MdFollow(bufnr(''))
    " (and closes with its file)
    autocmd BufUnload,BufDelete <buffer> call s:MdClose(str2nr(expand('<abuf>')))
  augroup END
endfunction
" (wrapped to its width: again when it changes)
augroup vimzip_md_size
  autocmd!
  autocmd WinResized,VimResized * for s:w in gettabinfo(tabpagenr())[0].windows
        \ | if getbufvar(winbufnr(s:w), '&filetype') ==# 'vimzipmdpreview' && getwinvar(s:w, 'vimzip_md_width') != winwidth(s:w)
        \ | call setwinvar(s:w, 'vimzip_md_width', winwidth(s:w)) | call s:MdLater(getbufvar(winbufnr(s:w), 'vimzip_md_source')) | endif | endfor
augroup END
function! s:MdClose(src) abort
  let pv = getbufvar(a:src, 'vimzip_md_preview', -1)
  if bufexists(pv)
    call timer_start(0, {-> bufexists(pv) ? execute('silent! bwipeout ' . pv) : 0})
  endif
endfunction
" (a file whose preview takes long to draw, a second for 2000 lines full of marks: not drawn again
" while typing, which it stopped each time the typing paused, but on leaving insert mode, and a
" while after a change)
function! s:MdLater(src) abort
  call timer_stop(getbufvar(a:src, 'vimzip_md_timer', -1))
  let cost = getbufvar(a:src, 'vimzip_md_cost', 0.0)
  if cost > 0.1 && mode() =~# '^[iR]'
    call setbufvar(a:src, 'vimzip_md_stale', 1)
    return
  endif
  let wait = cost > 0.1 ? 300 + min([3000, float2nr(cost * 1500)]) : 300
  call setbufvar(a:src, 'vimzip_md_timer', timer_start(wait, {-> s:MdUpdate(a:src)}))
endfunction
function! s:MdUpdate(src) abort
  let pv = getbufvar(a:src, 'vimzip_md_preview', -1)
  if !bufexists(pv)
    return
  endif
  " (its window, in another tab page too: the file changed there was made the preview of a window
  " -1, 20 columns wide)
  let pw = get(win_findbuf(pv), 0, -1)
  if pw < 0
    return
  endif
  let width = max([20, winwidth(pw) - 1])
  " (pictures drawn in it, as the image viewer draws them; each once, kept)
  let s:md_ctx = {'src': a:src, 'dir': fnamemodify(bufname(a:src), ':p:h'), 'width': width,
        \ 'height': winheight(pw), 'kind': s:Pixels(pv),
        \ 'cache': getbufvar(a:src, 'vimzip_md_imgs', {}), 'pix': [], 'ids': []}
  call setbufvar(a:src, 'vimzip_md_imgs', s:md_ctx.cache)
  let start = reltime()
  call setbufvar(a:src, 'vimzip_md_stale', 0)
  let [src, first] = s:MdPart(a:src)
  try
    " (a long file's part: what the [name]s in it stand for may be at the file's end)
    let refs = len(src) < getbufinfo(a:src)[0].linecount
          \ ? map(matchbufline(a:src, '^\s*\[[^]]\+\]:.*', 1, '$'), 'v:val.text') : []
    let [lines, props, map, s:md_code] = vimzip#md#Render(src, width, function('s:MdPictures'), refs)
  finally
    let ctx = s:md_ctx
    unlet s:md_ctx
  endtry
  let total = getbufinfo(a:src)[0].linecount
  call setbufvar(a:src, 'vimzip_md_part', [first, first + len(src)])
  if len(src) < total
    call extend(lines, ['', printf('— lines %d to %d of %d: a long file, shown in part around the cursor —', first + 1, first + len(src), total)])
    call add(props, [len(lines), 1, len(lines[-1]), 'vimzip_md_dim'])
  endif
  call setbufvar(pv, 'vimzip_pix', ctx.kind ==# 'sixel' ? {'kind': 'sixel', 'items': ctx.pix}
        \ : ctx.kind ==# 'kitty' ? {'kind': 'kitty', 'ids': ctx.ids} : {})
  call setbufvar(pv, '&modifiable', 1)
  silent call deletebufline(pv, 1, '$')
  call setbufline(pv, 1, lines)
  for [l, c, len, type] in props
    if len > 0
      silent! call prop_add(l, c, {'length': len, 'type': type, 'bufnr': pv})
    endif
  endfor
  call setbufvar(pv, '&modifiable', 0)
  call win_execute(pw, 'call s:MdColors(s:md_code)')
  call setbufvar(a:src, 'vimzip_md_cost', reltimefloat(reltime(start)))
  call setbufvar(a:src, 'vimzip_md_map', map)
  call s:MdFollow(a:src)
  if !empty(ctx.pix) || s:pix_shown
    call s:PixDraw(1)
  endif
endfunction
" fenced code in its language's colors: the language's syntax (vim's own, once a preview) in a region
" of those lines
let s:md_langs = {'py': 'python', 'python3': 'python', 'js': 'javascript', 'jsx': 'javascript', 'mjs': 'javascript',
      \ 'ts': 'typescript', 'tsx': 'typescriptreact', 'sh': 'sh', 'bash': 'sh', 'shell': 'sh', 'console': 'sh',
      \ 'shellsession': 'sh', 'zsh': 'zsh', 'yml': 'yaml', 'rs': 'rust', 'c++': 'cpp', 'cc': 'cpp', 'cxx': 'cpp',
      \ 'hpp': 'cpp', 'h': 'c', 'golang': 'go', 'md': 'markdown', 'rb': 'ruby', 'kt': 'kotlin', 'csharp': 'cs',
      \ 'c#': 'cs', 'ps1': 'ps1', 'powershell': 'ps1', 'docker': 'dockerfile', 'makefile': 'make', 'jsonc': 'json',
      \ 'json5': 'json', 'ini': 'dosini', 'latex': 'tex', 'viml': 'vim', 'vimscript': 'vim', 'patch': 'diff',
      \ 'objective-c': 'objc', 'htm': 'html', 'xhtml': 'html', 'svg': 'xml', 'plaintext': '', 'text': '', 'txt': ''}
function! s:MdColors(blocks) abort
  for g in get(b:, 'vimzip_md_regions', [])
    execute 'silent! syntax clear' g
  endfor
  let b:vimzip_md_regions = []
  let have = get(b:, 'vimzip_md_syntax', {})
  let b:vimzip_md_syntax = have
  let at = {}
  for [lang, first, last] in a:blocks
    let ft = get(s:md_langs, lang, lang)
    if ft !~# '^\w\+$' || last < first
      continue
    endif
    if !has_key(have, ft)
      let have[ft] = !empty(globpath(&runtimepath, 'syntax/' . ft . '.vim'))
      if have[ft]
        unlet! b:current_syntax
        try
          execute 'silent syntax include @VimzipMd_' . ft 'syntax/' . ft . '.vim'
        catch
          let have[ft] = 0
        endtry
        unlet! b:current_syntax
      endif
    endif
    if have[ft]
      call add(extend(at, {ft: []}, 'keep')[ft], [first, last + 1])
    endif
  endfor
  " (a language's blocks together, looked for at a line's start alone, up to the shaded line after
  " each: with a region for each, a file with 250 took 2 s to go to its end, each tried at each line)
  for [ft, lines] in items(at)
    for k in range(0, len(lines) - 1, 200)
      let g = 'VimzipMdCode' . len(b:vimzip_md_regions)
      let [from, to] = map([0, 1], {_, n -> '/\%#=1^\%(' . join(map(lines[k : k + 199], '"\\%" . v:val[n] . "l"'), '\|') . '\)/'})
      execute printf('syntax region %s start=%s end=%s keepend contains=@VimzipMd_%s', g, from, to, ft)
      call add(b:vimzip_md_regions, g)
    endfor
  endfor
endfunction
" pictures side by side in rows that fit the width, each row centered: [lines, props, sixels, kitty ids]
function! s:MdImageRows(items, width) abort
  let [lines, props, pix, ids] = [[], [], [], []]
  let rows = [[]]
  let used = 0
  for e in a:items
    if !empty(rows[-1]) && used + 1 + e.cols > a:width
      call add(rows, [])
      let used = 0
    endif
    let used += (empty(rows[-1]) ? 0 : 1) + e.cols
    call add(rows[-1], e)
  endfor
  for row in rows
    let total = eval(join(map(copy(row), 'v:val.cols'), '+')) + len(row) - 1
    let x = max([0, (a:width - total) / 2])
    let base = len(lines)
    let texts = repeat([repeat(' ', x)], max(map(copy(row), 'v:val.rows')))
    for e in row
      for r in range(len(texts))
        let at = len(texts[r])
        let texts[r] .= get(e.lines, r, repeat(' ', e.cols)) . ' '
        for p in e.props
          if p[0] == r + 1
            call add(props, [base + r + 1, at + p[1], p[2], p[3]])
          endif
        endfor
      endfor
      if has_key(e, 'data')
        call add(pix, {'lnum': base + 1, 'data': e.data, 'col': x})
      elseif has_key(e, 'id')
        call add(ids, e.id)
      endif
      let x += e.cols + 1
    endfor
    call extend(lines, texts)
  endfor
  return [lines, props, pix, ids]
endfunction
" a picture in the preview, as {cols, rows, lines, props} and its sixel or kitty image once drawn,
" else {} and made in the background (the preview is made again when it is in): a file beside the
" Markdown or on the web, SVG made a PNG first (rsvg-convert or ImageMagick)
function! s:MdImage(path, wpx) abort
  let c = s:md_ctx
  if a:path =~? '^https\=://'
    let file = get(g:, 'vimzip_md_web_images', 1) ? s:MdFetch(a:path) : ''
  elseif a:path =~# '^\a\+:'
    return {}
  else
    let p = substitute(substitute(a:path, '[?#].*$', '', ''), '%\(\x\x\)', '\=nr2char(str2nr(submatch(1), 16))', 'g')
    let file = simplify(p =~# '^/' ? p : c.dir . '/' . p)
    if !filereadable(file) || file !~? '\.\(png\|jpe\=g\|gif\|webp\|bmp\|tiff\=\|svg\)$'
      return {}
    endif
  endif
  if file !=# '' && (file =~? '\.svg$' || file !~? '\.\a\+$' && string(readblob(file, 0, 1024)) =~? '3c737667')
    let file = s:MdSvg(file)
  endif
  if file ==# ''
    return {}
  endif
  let cell = s:CellPixels()
  let cols = max([4, c.width - 2])
  if a:wpx > 0
    let cols = min([cols, (a:wpx + cell[0] - 1) / cell[0]])
  endif
  let size = [cols, max([4, c.height - 2])]
  let key = join([file, getftime(file), c.kind] + size, '|')
  let got = get(c.cache, key, {})
  if empty(got) && executable(s:view)
    let c.cache[key] = {'busy': 1}
    let out = []
    if c.kind !=# ''
      let cmd = [s:view, c.kind, file] + size + cell
    else
      " (no larger than the picture is: a badge stays small)
      let cmd = [s:view, s:Octants() ? 'cells' : 'image', file] + size + (&termguicolors ? [] : ['256'])
            \ + [cell[0] . 'x' . cell[1]]
    endif
    let src = c.src
    call job_start(cmd, {'out_cb': {_, l -> add(out, l)}, 'err_cb': {_, l -> add(out, 'error: ' . l)},
          \ 'close_cb': {_ -> s:MdImageDone(src, key, c.kind, out)}})
  endif
  return got
endfunction
function! s:MdImageDone(src, key, kind, out) abort
  let cache = getbufvar(a:src, 'vimzip_md_imgs', {})
  if empty(a:out) || a:out[0] =~# '^error: ' || len(a:out) < 2
    let cache[a:key] = {'failed': 1}
    return
  endif
  if a:kind ==# ''
    let [rows, props] = s:BlockRows(a:out[1 :], 0)
    " (without the blank BlockRows puts before)
    let e = {'lines': map(rows, 'v:val[1 :]'), 'props': map(props, '[v:val[0], v:val[1] - 1, v:val[2], v:val[3]]')}
    let e.cols = max(map(copy(e.lines), 'strchars(v:val)'))
    let e.rows = len(e.lines)
  else
    let [cols, nrows] = map(split(a:out[0])[2 : 3], 'str2nr(v:val)')
    let e = {'cols': cols, 'rows': nrows}
    if a:kind ==# 'kitty'
      let s:kitty_next = get(s:, 'kitty_next', 0xB000) + 1
      let e.id = s:kitty_next
      call s:KittySend(e.id, a:out[1], cols, nrows)
      let name = 'VimzipKitty' . e.id
      call s:ImgGroup(name, printf('guifg=#%06x', e.id))
      let e.lines = a:out[2 :]
      let e.props = map(range(len(e.lines)), '[v:val + 1, 1, len(e.lines[v:val]), name]')
    else
      let e.lines = repeat([repeat(' ', cols)], nrows)
      let e.props = []
      let e.data = a:out[1 :]
    endif
  endif
  let cache[a:key] = e
  call s:MdLater(a:src)
endfunction
" a picture on the web, kept in ~/.cache/vimzip/md: its file, or '' while it is fetched (curl) and
" when it could not be
let s:md_jobs = {}
function! s:MdFetch(url) abort
  let dir = s:cache . '/md'
  let ext = tolower(matchstr(substitute(a:url, '[?#].*$', '', ''), '\c\.\zs\(png\|jpe\=g\|gif\|webp\|bmp\|svg\)$'))
  let file = dir . '/' . sha256(a:url) . (ext !=# '' ? '.' . ext : '')
  if filereadable(file)
    return file
  endif
  if !has_key(s:md_jobs, a:url) && executable('curl')
    call mkdir(dir, 'p')
    let s:md_jobs[a:url] = 1
    call s:MdJob(['curl', '-fsSL', '--max-time', '20', '-o', file . '.part', a:url], file, s:md_ctx.src)
  endif
  return ''
endfunction
" an SVG made a PNG beside it in the cache: its file, or '' while it is made and when it cannot be
function! s:MdSvg(file) abort
  let png = s:cache . '/md' . '/' . sha256(a:file . getftime(a:file)) . '.png'
  if filereadable(png)
    return png
  endif
  if !has_key(s:md_jobs, png)
    let s:md_jobs[png] = 1
    let cmd = executable('rsvg-convert') ? ['rsvg-convert', '-o', png . '.part', a:file]
          \ : executable('magick') ? ['magick', '-background', 'none', a:file, 'png:' . png . '.part']
          \ : executable('convert') ? ['convert', '-background', 'none', a:file, 'png:' . png . '.part'] : []
    if !empty(cmd)
      call mkdir(fnamemodify(png, ':h'), 'p')
      call s:MdJob(cmd, png, s:md_ctx.src)
    endif
  endif
  return ''
endfunction
" (the program writes file.part; file once it is done, and the preview made again)
function! s:MdJob(cmd, file, src) abort
  call job_start(a:cmd, {'in_io': 'null', 'out_io': 'null', 'err_io': 'null',
        \ 'exit_cb': {_, status -> status == 0 && rename(a:file . '.part', a:file) == 0
        \   ? s:MdLater(a:src) : delete(a:file . '.part')}})
endfunction
" the preview scrolled to where the cursor is in the source
function! s:MdFollow(src) abort
  let pv = getbufvar(a:src, 'vimzip_md_preview', -1)
  let w = get(win_findbuf(pv), 0, -1)
  let map = getbufvar(a:src, 'vimzip_md_map', [])
  " (where the cursor is in the file's window beside it: not in whatever window is current when
  " the preview is made again, another file's or another tab page's)
  let tab = win_id2tabwin(w)[0]
  let at = filter([win_getid()] + win_findbuf(a:src), 'winbufnr(v:val) == a:src && win_id2tabwin(v:val)[0] == tab')
  if w < 0 || empty(map) || empty(at)
    return
  endif
  let [first, last] = getbufvar(a:src, 'vimzip_md_part', [0, len(map)])
  let i = line('.', at[0]) - 1 - first
  let l = i < 0 ? map[0] : get(map, i, map[-1])
  call win_execute(w, 'call cursor(' . l . ', 1) | normal! zz')
  " (a long file's part: drawn again around the cursor once it nears the part's ends)
  let total = getbufinfo(a:src)[0].linecount
  if first > 0 && i < s:md_most / 8 || last < total && i > (last - first) - s:md_most / 8
    call s:MdLater(a:src)
  endif
endfunction
" A long file's preview: its lines around the cursor ([lines, index of the first]). Drawing all of
" 30000 lines took 13 s, vim frozen; a part starts at a blank line, not inside fenced code.
let s:md_most = 4000
function! s:MdPart(src) abort
  let total = getbufinfo(a:src)[0].linecount
  if total <= s:md_most
    return [getbufline(a:src, 1, '$'), 0]
  endif
  let at = filter([win_getid()] + win_findbuf(a:src), 'winbufnr(v:val) == a:src')
  let center = empty(at) ? 1 : line('.', at[0])
  let first = max([0, min([total - s:md_most, center - s:md_most / 2])])
  let blank = first > 0 ? match(reverse(getbufline(a:src, max([1, first - 200]), first)), '^\s*$') : -1
  let first -= blank > 0 ? blank : 0
  if first > 0 && len(filter(getbufline(a:src, 1, first), 'v:val =~# "^\\s*\\(```\\|\\~\\~\\~\\)"')) % 2
    " (inside fenced code: from its opening line)
    while first > 0 && getbufline(a:src, first)[0] !~# '^\s*\(```\|\~\~\~\)'
      let first -= 1
    endwhile
    let first = max([0, first - 1])
  endif
  return [getbufline(a:src, first + 1, first + s:md_most), first]
endfunction

nnoremap <silent> <M-F12> :<C-u>call <SID>Peek()<CR>
nnoremap <silent> <leader>cd :<C-u>call <SID>Peek()<CR>
nnoremap <silent> <leader>ft :<C-u>call <SID>Buf('Tags')<CR>
nnoremap <silent> <leader>fS :<C-u>call <SID>Symbols()<CR>
nnoremap <silent> <leader>go :<C-u>call <SID>Branches()<CR>
nnoremap <silent> <leader>gz :<C-u>call <SID>Stashes()<CR>
nnoremap <silent> <leader>gP :<C-u>call <SID>GitPanel('push')<CR>
nnoremap <silent> <leader>gF :<C-u>call <SID>GitPanel('pull')<CR>
nnoremap <silent> <leader>cv :<C-u>call <SID>MdPreview()<CR>
nnoremap <silent> <C-S-v> :<C-u>call <SID>MdPreview()<CR>

" git: Space g; ]c / [c move between changes (vim's keys for that in a diff)
" outside a git repository: one line saying so (Space gd stopped at a press-ENTER error)
function! s:InGit() abort
  if !executable('git')
    call s:Say('git is not installed', 'WarningMsg')
    return 0
  endif
  if empty(FugitiveGitDir())
    call s:Say('Not in a git repository', 'WarningMsg')
    return 0
  endif
  return 1
endfunction
" (a command run from here: :Git in a mapping's if ... endif took the endif as its own)
" a:1: about the current file's history, which a new file git does not know has none (the
" comparison was empty, the commit popup silent, blame a "fatal:" line)
function! s:GitRun(cmd, ...) abort
  if !s:InGit()
    return
  endif
  " a:1 = 2: about the file itself (compare, blame); not a panel's or a folder's buffer, which
  " fugitive took for a file of that name
  if get(a:, 1, 0) == 2 && (&buftype =~# '^\%(nofile\|terminal\|quickfix\|help\|prompt\)$'
        \ || expand('%') ==# '' || isdirectory(expand('%')))
    call s:Say('Open a file first', 'WarningMsg')
    return
  endif
  " (also a new file not saved yet: compared with an empty staged copy git does not have)
  if get(a:, 1, 0) && &buftype ==# '' && expand('%') !~# '^\a\+://'
    call system('git --literal-pathspecs -C ' . shellescape(expand('%:p:h')) . ' ls-files --error-unmatch -- ' . shellescape(expand('%:t')))
    if v:shell_error
      call s:Say(expand('%:t') . ' is not in git yet', 'WarningMsg')
      return
    endif
  endif
  " (blame in a repository without a commit: git's "fatal: no such ref: HEAD")
  if a:cmd =~# '^Git blame'
    call system('git --git-dir=' . shellescape(FugitiveGitDir()) . ' rev-parse --verify -q HEAD')
    if v:shell_error
      call s:Say('No commits yet: blame shows who changed each line from the first one (Space gs, then cc)')
      return
    endif
    " (fugitive leaves one more buffer behind with each blame closed)
    for b in filter(getbufinfo({'bufloaded': 0}), '!v:val.loaded && v:val.name =~# "\\.fugitiveblame$"')
      execute 'silent! bwipeout' b.bufnr
    endfor
  endif
  call s:Split(a:cmd)
endfunction
" the status window, on its first file (it started on "Head:", where s and = do nothing)
function! s:GitStatus() abort
  call s:EditWin()
  call s:GitRun('Git')
  if &filetype ==# 'fugitive' && line('.') < 3
    if !search('^[A-Z?] ', 'W')
      call s:Say('No changes since the last commit')
    endif
  endif
endfunction
nnoremap <silent> <leader>gs :<C-u>call <SID>GitStatus()<CR>
" cc, ca, ce, cw there: what git stopped at with a page of text is asked first, and what was
" committed is said in one line (git's two stopped at Press ENTER each time)
function! s:GitCommit(args) abort
  " (conflicts left: which files, in a line; git's own five lines stopped at Press ENTER)
  let r = FugitiveExecute(['diff', '--name-only', '--diff-filter=U', '-z'])
  let left = uniq(sort(split(tr(join(r.stdout, "\1"), "\1\n", "\n\1"), "\1")))
  let top = FugitiveWorkTree()
  let open = filter(copy(left), 'filereadable(top . "/" . v:val) && match(readfile(top . "/" . v:val), "^<<<<<<< ") >= 0')
  if !empty(open)
    call s:Say('Not committed: conflicts are left in ' . join(open, ', '), 'WarningMsg')
    return
  elseif !empty(left)
    let c = confirm('The conflicts are resolved in ' . join(left, ', ') . '. Stage and commit?', "&Yes\n&No", 1)
    redraw
    if c != 1 | return | endif
    call FugitiveExecute(['--literal-pathspecs', 'add', '--'] + map(left, 'top . "/" . v:val'))
  endif
  let staged = FugitiveExecute(['diff', '--cached', '--quiet']).exit_status
  if a:args ==# '' && staged == 0 && !filereadable(FugitiveGitDir() . '/MERGE_HEAD')
    let changes = len(filter(copy(FugitiveExecute(['status', '--porcelain']).stdout), 'v:val !=# ""'))
    if !changes
      call s:Say('Nothing to commit')
      return
    endif
    let c = confirm('Nothing is staged (s' . (&filetype ==# 'fugitive' ? '' : ' in Space gs') . ' stages a file). Stage ' . (changes > 1 ? 'all ' . changes . ' changes' : 'the change')
          \ . ' and commit?', "&Yes\n&No", 1)
    redraw
    if c != 1 | return | endif
    let r = FugitiveExecute(['add', '-A'])
    if r.exit_status
      call s:Say(get(r.stderr, 0, 'git add failed'), 'ErrorMsg')
      return
    endif
  endif
  if FugitiveExecute(['var', 'GIT_AUTHOR_IDENT']).exit_status
    for [key, ask] in [['user.name', 'Your name, for your commits: '], ['user.email', 'Your e-mail, for your commits: ']]
      if FugitiveExecute(['config', key]).exit_status
        let answer = trim(input(ask))
        redraw
        if answer ==# ''
          call s:Say('Not committed: git needs a name and an e-mail', 'WarningMsg')
          return
        endif
        call FugitiveExecute(['config', '--global', key, answer])
      endif
    endfor
  endif
  execute 'Git commit -q' . a:args
endfunction
" (Commit in the list of every action, Space p)
function! VimzipCommit() abort
  call s:EditWin()
  if s:InGit()
    call s:QuietWrite('wall')
    call s:GitCommit('')
  endif
endfunction
function! s:GitCommitted() abort
  let r = FugitiveResult()
  let args = get(r, 'args', [])
  if get(args, 0, '') !=# 'commit' || index(args, '-q') < 0 || !has_key(r, 'exit_status') || get(r, 'file', '') ==# get(s:, 'committed', '')
    return
  endif
  let s:committed = r.file
  if r.exit_status
    " (stopped by a hook: only what the hook printed was shown, "lint ok" even, nothing saying that
    " there is no commit; git itself says so for an empty message)
    let out = filter(filereadable(r.file) ? readfile(r.file) : [], 'v:val =~# "\\S"')
    if match(out, '^Aborting commit') < 0
      call timer_start(0, {-> s:Say('Not committed' . (empty(out) ? '' : ': ' . trim(out[-1])), 'WarningMsg')})
    endif
    return
  endif
  call timer_start(0, {-> s:Say('Committed ' . get(FugitiveExecute(['log', '-1', '--format=%h %s']).stdout, 0, ''))})
endfunction
augroup vimzip_commit
  autocmd!
  autocmd FileType fugitive for [s:k, s:a] in [['cc', ''], ['ca', ' --amend'], ['ce', ' --amend --no-edit'], ['cw', ' --amend --only']]
        \ | execute 'nnoremap <buffer> <silent> <nowait>' s:k ':<C-u>call <SID>GitCommit(' . string(s:a) . ')<CR>' | endfor
  autocmd User FugitiveChanged call s:GitCommitted()
augroup END
nnoremap <silent> <leader>gc :<C-u>call <SID>EditWin()<Bar>call <SID>GitRun('call <SID>CommitPopup()', 1)<CR>
nnoremap <silent> <leader>gb :<C-u>call <SID>EditWin()<Bar>let g:vimzip_blame = !g:vimzip_blame <Bar> call <SID>Blame()<CR>
nnoremap <silent> <leader>gB :<C-u>call <SID>EditWin()<Bar>call <SID>GitRun('Git blame', 2)<CR>
" the history (GV): in a repository without a commit yet a line says so (a tab held git's "fatal:")
" the first commit of a project, from the log, blame or timeline: its files as in any other commit
" (fugitive leaves them out, and it looked as if it had changed nothing); of a big import, the start
function! s:RootCommit() abort
  let sha = matchstr(expand('%'), '//\zs\x\{40,}$')
  if sha ==# '' || search('^parent \x\|^diff --', 'nw')
    return
  endif
  let Git = {args -> FugitiveShellCommand(args) . ' 2>/dev/null'}
  let lines = systemlist(Git(['-c', 'core.quotepath=false', 'diff-tree', '--root', '--no-commit-id', '-r', '-p', '--no-color', sha]) . ' | head -c 400000 | head -n 5001')
  if v:shell_error || empty(lines)
    return
  endif
  if len(lines) > 5000 || len(join(lines, "\n")) >= 399999
    let n = len(systemlist(Git(['diff-tree', '--root', '--no-commit-id', '-r', '--name-only', sha])))
    let lines = lines[:4999] + ['', printf('... (%s in all: only the start is shown)', s:Count(n, 'file'))]
  endif
  setlocal modifiable noreadonly
  call append('$', (getline('$') ==# '' ? [] : ['']) + lines)
  setlocal nomodified nomodifiable readonly
endfunction
autocmd User FugitiveCommit call s:RootCommit()
" gb in :GV's log: the commit on the web, as its remote's site shows it (GV's own gb, fugitive's
" :GBrowse, has nothing here to make the link: a page of errors, with a remote or without)
function! s:GvBrowse() abort
  let sha = gv#sha()
  if empty(sha)
    return
  endif
  let remotes = systemlist(FugitiveShellCommand(['remote']))
  if v:shell_error || empty(remotes)
    call s:Say('No remote to open the commit on (git remote add origin URL)', 'WarningMsg')
    return
  endif
  let url = trim(system(FugitiveShellCommand(['remote', 'get-url', index(remotes, 'origin') >= 0 ? 'origin' : remotes[0]])))
  " (git@host:owner/repo.git, ssh://git@host:22/owner/repo, https://user@host/owner/repo.git)
  let m = matchlist(url, '^\%(\a\+://\)\=\%([^@/]*@\)\=\([^/:]\+\)\%(:\d\+/\|[:/]\)\(.\{-}\)\%(\.git\)\=/\=$')
  if v:shell_error || empty(m) || url =~# '^/\|^\.\|^file:\|^\a:[\\/]'
    call s:Say('The remote is not a website: ' . url, 'WarningMsg')
    return
  endif
  call s:LinkOpen(['url', 'https://' . m[1] . '/' . m[2] . (m[1] =~# 'bitbucket' ? '/commits/' : '/commit/') . sha])
endfunction
function! s:GitLog(cmd) abort
  if !s:InGit()
    return
  endif
  call system('git --git-dir=' . shellescape(FugitiveGitDir()) . ' rev-parse --verify -q HEAD')
  if v:shell_error
    call s:Say('No commits yet: the history starts with the first one (Space gs, then cc)')
    return
  endif
  " (in the log itself, a git screen or an unnamed file: "vimzip --graph is untracked")
  if a:cmd !=# 'GV' && (&buftype !=# '' || expand('%') ==# '')
    call s:Say('No file here to show the history of')
    return
  endif
  " (from a folder of the project gv.vim goes to its top with a :cd that a # % | or " in the name breaks:
  " there before it, and back in every window it opened or left)
  let [cwd, from] = [getcwd(), win_getid()]
  let root = FugitiveFind(':/')
  if root !=# cwd && root =~# '[#%|"!<$`*?[{\\]' && isdirectory(root)
    call chdir(root)
    try
      execute a:cmd
    finally
      for w in uniq([from, win_getid()])
        call win_execute(w, 'call chdir(' . string(cwd) . ')')
      endfor
    endtry
    return
  endif
  execute a:cmd
endfunction
" gv.vim reads git's log with :read !, where a # or ! in the name of the file or the project's folder
" stands for another file or command ("cannot change to ...", E194), and opens a commit with :e, which
" a | or " in it ends: both its functions, without that
function! s:GvNames() abort
  let sid = get(getscriptinfo({'name': 'gv\.vim/plugin/gv\.vim$'}), 0, {'sid': 0}).sid
  " (it is read twice: at the start only to say it is there, see s:later)
  if !sid || !exists('*<SNR>' . sid . '_fill') || !exists('*<SNR>' . sid . '_type')
    return
  endif
  let s:gv_type = funcref('<SNR>' . sid . '_type')
  execute join(['function! <SNR>' . sid . '_fill(cmd) abort', 'setlocal modifiable', 'silent %delete _',
        \ 'call setline(1, systemlist(a:cmd))', 'keepjumps normal! gg0', 'setlocal nomodifiable', 'endfunction'], "\n")
  execute join(['function! <SNR>' . sid . '_type(visual) abort', 'return ' . expand('<SID>') . 'GvType(a:visual)', 'endfunction'], "\n")
endfunction
function! s:GvType(visual) abort
  let [type, target] = s:gv_type(a:visual)
  return [type, type ==# 'commit' ? escape(target, "\t\n*?[{`$\\%#'\"|!<") : target]
endfunction
autocmd SourcePost */gv.vim/plugin/gv.vim call s:GvNames()
nnoremap <silent> <leader>gh :<C-u>call <SID>EditWin()<Bar>call <SID>GitLog('GV!')<CR>
xnoremap <silent> <leader>gh :<C-u>call <SID>GitLog("'<,'>GV")<CR>
nnoremap <silent> <leader>gl :<C-u>call <SID>EditWin()<Bar>call <SID>GitLog('GV')<CR>
nnoremap <silent> <leader>gt :<C-u>call <SID>ToggleTimeline()<CR>
" side by side, or one above the other when the window is too narrow for two
function! s:DiffSplit(mods, rev) abort
  " (the cursor stays in the file, as VSCode's: fugitive put it in the other version, for Space gd
  " git's staged copy, where what was typed next went, staged by the autosave and not in the file)
  let here = win_getid()
  let before = map(range(1, winnr('$')), 'win_getid(v:val)')
  try
    if exists('b:vimzip_view')
      " a picture or PDF: the other version beside it (a line diff of the drawing means nothing)
      execute (a:mods ==# '' ? 'leftabove' : a:mods) 'Gvsplit' (a:rev ==# '' ? ':%' : a:rev . ':%')
    else
      execute a:mods . ' ' . (winwidth(0) >= 54 ? 'Gvdiffsplit' : 'Gdiffsplit') . ' ' . a:rev
    endif
  catch /E36:/
    call s:Say('No room to compare: close a panel or split', 'WarningMsg')
  finally
    call win_gotoid(here)
  endtry
  " compared from a version the timeline shows (the commit that added the file, with nothing before
  " it): the comparison is the timeline's, closed with it (Space gd again left the file twice)
  if getwinvar(here, 'vimzip_tl', 0)
    for w in filter(range(1, winnr('$')), 'index(before, win_getid(v:val)) < 0')
      call setwinvar(w, 'vimzip_tl', 1)
    endfor
  endif
endfunction
" Space gd again closes the comparison (each press had added another copy beside the file)
function! s:DiffToggle() abort
  let real = FugitiveReal(@%)
  let open = filter(range(winnr('$'), 1, -1), {_, w -> bufname(winbufnr(w)) =~# '^fugitive://'
        \ && FugitiveReal(bufname(winbufnr(w))) ==# real && (getwinvar(w, '&diff') || has_key(getbufvar(winbufnr(w), ''), 'vimzip_view'))})
  if empty(open)
    call s:GitRun('call <SID>DiffSplit("", "")', 2)
  elseif get(s:tl, 'viewing', 0) && !empty(filter(copy(open), 'getwinvar(v:val, "vimzip_tl", 0)'))
    call s:TimelineCloseDiff()
  else
    for w in open
      execute w . 'close'
    endfor
    let wins = win_findbuf(s:BufOf(real))
    for w in wins
      call win_execute(w, 'diffoff')
    endfor
    if !empty(wins) && index(wins, win_getid()) < 0
      call win_gotoid(wins[0])
    endif
  endif
endfunction
nnoremap <silent> <leader>gd :<C-u>call <SID>EditWin()<Bar>call <SID>DiffToggle()<CR>
" (in a preview window, a file :pedit or gd's list showed: gitgutter took it for its own preview's
" window and went back to the one it came from, b:source_window, which it had not set: errors)
nnoremap <silent> <leader>gp :<C-u>call <SID>HunkPreview()<CR>
" (its lines in a diff's colors: a popup's 'filetype', set from outside it, loaded no syntax)
function! s:HunkColors() abort
  for id in popup_list()
    if get(popup_getoptions(id), 'title', '') ==# ' Change '
      call win_execute(id, 'setlocal syntax=diff')
    endif
  endfor
endfunction
function! s:HunkPreview() abort
  call s:EditWin()
  if &previewwindow
    let b:source_window = winnr()
  endif
  call s:GitRun('GitGutterPreviewHunk', 1)
  call s:HunkColors()
endfunction
" (a commit's version of a file has its changes marked too, but cannot be changed: E684 and E21)
function! s:Hunk(command) abort
  call s:EditWin()
  if &modifiable
    call s:GitRun(a:command, 1)
  else
    call s:Say('This version is as it was committed: Space ga and Space gu work in the file itself')
  endif
endfunction
nnoremap <silent> <leader>ga :<C-u>call <SID>Hunk('GitGutterStageHunk')<CR>
nnoremap <silent> <leader>gu :<C-u>call <SID>Hunk('GitGutterUndoHunk')<CR>
nmap <silent> <expr> ]c &diff ? ']c' : '<Plug>(GitGutterNextHunk)'
nmap <silent> <expr> [c &diff ? '[c' : '<Plug>(GitGutterPrevHunk)'

" Space , (VSCode's Ctrl+,): every setting in one window (autoload/vimzip/settings.vim)
command! -nargs=? Settings call vimzip#settings#show(<f-args>)
nnoremap <silent> <leader>, :<C-u>call vimzip#settings#show()<CR>
nnoremap <silent> <C-,> :<C-u>call vimzip#settings#show()<CR>
" Space ?: every key on one page (autoload/vimzip/keys.vim)
nnoremap <silent> <leader>? :<C-u>call vimzip#keys#show()<CR>
" F1 (vim's opens its own manual): the keys too
nnoremap <silent> <F1> :<C-u>call vimzip#keys#show()<CR>
inoremap <silent> <F1> <C-o>:call vimzip#keys#show()<CR>
" Space held (nothing typed after it for a moment): a menu of what can follow, as VSCode users
" look for one; quicker than vim's second to wait
set timeoutlen=800
nnoremap <silent> <leader> :<C-u>call vimzip#keys#menu()<CR>
" the keys under Space with a selection too: Space cp there was vim's Space (right), c (retype the
" selection) and a typed p, the selected lines gone, and saved so. (Made when something is selected first)
function! s:VisualKeys() abort
  let sid = str2nr(matchstr(expand('<SID>'), '\d\+'))
  for m in filter(maplist(), 'v:val.sid == sid && v:val.mode =~# "n" && v:val.lhs =~# "^<Space>." && !v:val.buffer')
    if empty(maparg(m.lhs, 'x'))
      execute 'xmap <silent>' m.lhs '<Esc>' . m.lhs
    endif
  endfor
endfunction
execute "autocmd ModeChanged *:[vV\x16]* ++once call s:VisualKeys()"
" shortcuts of one's own (g:vimzip_key_..., Space , "Shortcuts"): autoload/vimzip/shortcuts.vim
function! s:Shortcuts() abort
  call vimzip#shortcuts#Apply(str2nr(matchstr(expand('<SID>'), '\d\+')))
  execute "autocmd ModeChanged *:[vV\x16]* ++once call s:VisualKeys()"
endfunction
" a key as shown in a hint
function! s:KeyHint(id, default) abort
  return !empty(getcompletion('g:vimzip_key_', 'var')) ? get(map(vimzip#shortcuts#Of(a:id), 'vimzip#shortcuts#Show(v:val)'), 0, '(no key)') : a:default
endfunction

" the first start: what to try first and where the keys are, once (the first key typed closes it
" and does its job)
function! s:Welcomes() abort
  " (nor over a commit message or a file another program opened: the next start shows it)
  return !(filereadable(s:cache . '/welcomed') || &diff || get(g:, 'vimzip_welcome', 1) == 0 || &filetype =~# '^git'
        \ || argc() > 0 && !isdirectory(argv(0)))
endfunction
function! s:Welcome() abort
  if !s:Welcomes()
    return
  endif
  let mark = s:cache . '/welcomed'
  silent! call mkdir(s:cache, 'p')
  silent! call writefile([], mark)
  let rows = [['Ctrl+p', 'open a file by name'], ['Ctrl+Shift+f', 'find text in the project (Space fs)'],
        \ ['Space e', 'the file tree'], ['F4', 'a terminal'], ['Ctrl+s', 'save (files save themselves too)'],
        \ [':q', 'close the tab (the last one: quit)'], ['', ''],
        \ ['Space p', 'find any action by name and do it'], ['Space ?  F1', 'every key and command'], ['Space, wait', 'a menu of the keys that follow it']]
  let lines = ['Welcome to vimzip, a ready-to-use vim', ''] + map(copy(rows), 'v:val[0] ==# "" ? "" : printf("  %-13s %s", v:val[0], v:val[1])')
  let id = popup_create(lines + ['', 'any key to start'], {'border': [], 'padding': [1, 3, 1, 3], 'zindex': 250,
        \ 'borderchars': ['─', '│', '─', '│', '╭', '╮', '╯', '╰'], 'highlight': 'Normal', 'mapping': 0,
        \ 'filter': {id, key -> [popup_close(id), 0][1]}, 'callback': {-> timer_start(0, {-> s:EmptyHints()})}})
  let s:welcome = id
  call matchaddpos('Title', [1], 10, -1, {'window': id})
  call matchaddpos('Comment', [len(lines) + 2], 10, -1, {'window': id})
  for i in range(len(rows))
    if rows[i][0] !=# ''
      call matchaddpos('VimzipBar', [[i + 3, 3, strlen(rows[i][0])]], 10, -1, {'window': id})
    endif
  endfor
endfunction
autocmd VimEnter * call timer_start(300, {-> s:Welcome()})

" an empty editor (vim started on a folder, every tab closed): a few keys in it, faintly, until
" something is typed
silent! call prop_type_add('vimzip_hint', {'highlight': 'Comment'})
function! s:EmptyHints() abort
  let empty = &buftype ==# '' && bufname('') ==# '' && line('$') == 1 && getline(1) ==# '' && !exists('b:vimzip_view')
  " (the first start's window says the same)
  if empty && (s:Welcomes() || !empty(popup_getpos(get(s:, 'welcome', 0))))
    return
  endif
  if empty && !get(b:, 'vimzip_hints', 0)
    let b:vimzip_hints = 1
    for t in [s:KeyHint('files', 'Ctrl+p') . '  open a file     ' . s:KeyHint('find', 'Ctrl+Shift+f') . '  find text     '
          \ . s:KeyHint('tree', 'Space e') . '  file tree', s:KeyHint('terminal', 'F4') . '  terminal     '
          \ . s:KeyHint('keys', 'Space ?') . '  every key     Space, then wait: a menu']
      call prop_add(1, 0, {'type': 'vimzip_hint', 'text': t, 'text_align': 'below', 'text_padding_left': 2})
    endfor
  elseif !empty && get(b:, 'vimzip_hints', 0)
    let b:vimzip_hints = 0
    silent! call prop_remove({'type': 'vimzip_hint', 'all': 1})
  endif
endfunction
augroup vimzip_hints
  autocmd!
  autocmd VimEnter,BufWinEnter,TextChanged,TextChangedI,BufFilePost * call s:EmptyHints()
augroup END

" the same keys while typing or selecting (unmapped, vim would type "<F4>" into the file)
for s:k in ['<F2>', '<F3>', '<F4>', '<F5>', '<F10>', '<F11>', '<F12>', '<C-S-f>', '<C-S-e>', '<C-M-i>', '<C-S-b>', '<C-.>']
  execute 'imap <silent>' s:k '<Esc>' . s:k
  if s:k !=# '<C-S-f>'
    execute 'xmap <silent>' s:k '<Esc>' . s:k
  endif
endfor
tnoremap <silent> <C-S-f> <C-w>:if <SID>NotInPopup() <Bar> call <SID>Buf('Find') <Bar> endif<CR>
" Terminals that send nothing special for Ctrl+Shift+letter send plain Ctrl+letter, and vim then
" matches the Ctrl+Shift mappings on it: Ctrl+f (page down, or forward a character in a shell) would
" open the search and Ctrl+e (scroll, end of line) the tree. These come after, so plain Ctrl+f / e
" keep their own meaning; a real Ctrl+Shift code still reaches the mappings above.
for s:m in ['n', 'x', 'i', 't']
  execute s:m . 'noremap <C-f> <C-f>'
  execute s:m . 'noremap <C-e> <C-e>'
  execute s:m . 'noremap <C-b> <C-b>'
  if s:m !=# 'i'
    execute s:m . 'noremap <C-h> ' . (s:m ==# 'n' ? '<C-w>h' : '<C-h>')
  endif
endfor
nnoremap <C-v> <C-v>
" folding: vim's keys (zc, za, zM...) had nothing to fold in code, "E490: No fold found". The folds are
" made from the indent when such a key is first pressed, the line above an indented block with it (as
" VSCode), and again after changes; none are kept up while typing. Folds of one's own (zf) and those
" of a file with its own way (git's views, a modeline) are left alone.
" (compiled, all lines at once: 0.3 s for 20,000 lines as an expression for each)
def s:FoldLevels(): list<string>
  var levels: list<string> = []
  var sw = shiftwidth()
  var next = 0
  for l in range(line('$'), 1, -1)
    if getline(l) !~ '\S'
      add(levels, '-1')
      continue
    endif
    var i = (indent(l) + sw - 1) / sw
    add(levels, next > i ? '>' .. (i + 1) : string(i))
    next = i
  endfor
  return reverse(levels)
enddef
function! VimzipFoldText() abort
  if &diff
    return foldtext()
  endif
  return substitute(getline(v:foldstart), '\t', repeat(' ', &tabstop), 'g') . ' ⋯ ' . s:Count(v:foldend - v:foldstart, 'line') . ' '
endfunction
set foldtext=VimzipFoldText()
function! s:Fold(key) abort
  let n = v:count ? v:count : ''
  if &foldmethod ==# 'manual' && &buftype ==# '' && !&diff && get(w:, 'vimzip_folds', []) !=# [bufnr(''), b:changedtick]
        \ && (get(w:, 'vimzip_folds', [0])[0] == bufnr('') || empty(filter(range(1, line('$')), 'foldlevel(v:val)')))
    let view = winsaveview()
    let [closed, l] = [[], 1]
    while l <= line('$')
      if foldclosed(l) > 0
        call add(closed, l)
        let l = foldclosedend(l)
      endif
      let l += 1
    endwhile
    let g:vimzip_fold_levels = s:FoldLevels()
    setlocal foldlevel=99 foldexpr=g:vimzip_fold_levels[v:lnum-1] foldmethod=expr
    " (worked out here, then theirs to keep)
    call foldlevel(1)
    setlocal foldmethod=manual foldexpr=0
    unlet g:vimzip_fold_levels
    for l in reverse(closed)
      execute 'silent!' l . 'foldclose'
    endfor
    let w:vimzip_folds = [bufnr(''), b:changedtick]
    call winrestview(view)
  endif
  if a:key ==# 'zm' && &foldlevel > 20
    let &l:foldlevel = max(map(range(1, line('$')), 'foldlevel(v:val)'))
  endif
  try
    execute 'normal!' n . a:key
  catch /E490/
    call s:Say('Nothing to fold here')
  endtry
endfunction
for s:k in ['zc', 'zC', 'za', 'zA', 'zM', 'zm']
  execute 'nnoremap <silent>' s:k ':<C-u>call <SID>Fold("' . s:k . '")<CR>'
endfor
" ─── debugger ────────────────────────────────────────────────────────────────────────────────────
" debugger: F5 start/continue, F9 breakpoint, F10 over, F11 step. Python and Go have one of their own
" (autoload/vimzip/dap.vim), the rest gdb by termdebug
let s:debug_lang = {}  " folder: the language debugged there last ('': gdb)
" (a file of no program's, a README or a .json: what was debugged here last)
function! s:DebugLang() abort
  let e = s:EditorWin()
  let ft = e ? getbufvar(winbufnr(e), '&filetype') : ''
  if index(['python', 'go'], ft) >= 0
    let s:debug_lang[getcwd()] = ft
    return ft
  endif
  return ft =~# '^\%(\|text\|markdown\|json\|jsonc\|yaml\|toml\|gomod\|gosum\|gowork\|sql\|html\|css\|dosini\|conf\|requirements\)$' ? get(s:debug_lang, getcwd(), '') : ''
endfunction
function! VimzipEditWin() abort
  call s:EditWin()
endfunction
" the debugger ended, and the program with it
function! s:DebugQuit() abort
  if exists('g:vimzip_dap')
    call vimzip#dap#quit()
  elseif exists(':Gdb') == 2
    for b in filter(term_list(), 'bufname(v:val) ==# "gdb"')
      call job_stop(term_getjob(b), 'kill')
    endfor
  elseif !exists('*vimzip#dap#close') || !vimzip#dap#close()
    call s:Say('Nothing is being debugged: F5 starts it')
  endif
endfunction
function! s:Debug() abort
  if (exists(':RunOrContinue') == 2 || exists('g:vimzip_dap')) && vimzip#dap#answer()
    return
  endif
  let lang = exists(':RunOrContinue') == 2 ? '' : s:DebugLang()
  if exists(':RunOrContinue') == 2
    " (termdebug takes one that ended with an exit code for a running one: "The program is not being run.")
    let gdb = get(filter(term_list(), 'bufname(v:val) ==# "gdb"'), 0, 0)
    let pid = gdb ? job_info(term_getjob(gdb)).process : 0
    let kids = printf('/proc/%d/task/%d/children', pid, pid)
    if filereadable(kids) && join(readfile(kids)) !~# '\d' && join(getbufline(gdb, 1, '$'), '') =~# 'exited with code\|Program terminated with'
      Run
    else
      RunOrContinue
    endif
  elseif lang !=# ''
    call s:QuietWrite('wall')
    call s:EditWin()
    call vimzip#dap#start(lang)
  else
    call s:EditWin()  " (termdebug splits the current window: not the tree's)
    if winheight(0) < 3 || winwidth(0) < 48 && (winwidth(0) < 30 || winheight(0) < 13)
      call s:Say('No room for the debugger: a bigger terminal, or a panel closed', 'WarningMsg')
      return
    endif
    if !executable('gdb')
      call s:Say('The debugger needs gdb (install it with your system''s package manager)', 'WarningMsg')
      return
    endif
    " (the last one debugged here, else the newest program built: it was a bare :TermdebugCommand,
    " and Enter there was "E471: Argument required")
    let was = get(s:, 'debugged', {})
    let program = get(was, getcwd(), s:Built())
    let run = program
    if program ==# '' || get(g:, 'vimzip_debug_ask', 1)
      let run = trim(input('Debug (program and its arguments): ', program, 'file'))
      redraw
    endif
    if run ==# ''
      if program ==# ''
        call s:Say('No program to debug: build one first (Space cb), with debug info (-g)', 'WarningMsg')
      endif
      return
    endif
    " (gdb started without a program, and said so in its own window only)
    let name = substitute(matchstr(run, '^\%(\\.\|\S\)\+'), '\\\(.\)', '\1', 'g')
    if !executable(name) && !executable(fnamemodify(name, ':p'))
      call s:Say((filereadable(name) ? 'Not a program: ' : 'No such program: ') . name, 'WarningMsg')
      return
    endif
    let was[getcwd()] = run
    let s:debugged = was
    let s:debug_lang[getcwd()] = ''
    " (Rust's own gdb, which comes with rustup, for a Rust program: K on a Vec or a String showed the
    " pointers it is made of, not what is in it)
    let rust = &filetype ==# 'rust' || name =~# '\<target/\%([^/]\+/\)\=\%(debug\|release\)/'
    if get(g:termdebug_config, 'command', 'rust-gdb') ==# 'rust-gdb'
      if rust && s:Installed('rust-gdb') && s:Installed('rustc')
        let g:termdebug_config.command = 'rust-gdb'
      else
        silent! call remove(g:termdebug_config, 'command')
      endif
    endif
    call VimzipBottomAway('debug')
    execute 'TermdebugCommand' run
  endif
endfunction
" the newest program in the places builds put them ('' if none)
function! s:Built() abort
  let [new, at] = ['', -1]
  " (the open file's own, "ask" beside ask.c, before a newer one of another file)
  let own = expand('%:.:r')
  if &filetype =~# '^\%(c\|cpp\|rust\|zig\|d\)$' && own !=# '' && executable(fnamemodify(own, ':p')) && !isdirectory(own)
        \ && getftime(own) >= getftime(expand('%')) && index([0z7F454C46, 0zCFFAEDFE], readblob(own, 0, 4)) >= 0
    return fnameescape(own =~# '/' ? own : './' . own)
  endif
  let below = vimzip#cmake#programs('.')
  let dirs = ['build', 'build/bin', 'bin', 'out', 'target/debug', 'zig-out/bin', 'cmake-build-debug']
  " (vim started in a folder of the project, src/: also what Space cb built, which is above)
  let top = s:GitTop(getcwd())
  if (top ==# '' || top ==# getcwd()) && isdirectory(get(s:, 'build_top', ''))
    let top = s:build_top
  endif
  if top !=# '' && top !=# getcwd()
    let up = stridx(getcwd(), top . '/') == 0 ? repeat('../', len(split(getcwd()[len(top) :], '/'))) : top . '/'
    let dirs += ['..', up[:-2]] + map(copy(dirs), 'up . v:val')
    let below += map(vimzip#cmake#programs(top), {_, f -> substitute(f, '^\V' . escape(top . '/', '\'), up, '')})
  endif
  for dir in uniq(sort(['.', expand('%:.:h')] + dirs))
    for f in isdirectory(dir) ? readdir(dir, {n -> n !~# '^\.\|\.\%(so\|o\|dylib\)\%(\.\|$\)' && executable(fnamemodify(dir, ':p') . n)}) : []
      call add(below, dir ==# '.' ? './' . f : dir . '/' . f)
    endfor
  endfor
  for f in below
    " (a script is executable too, gdb wants a binary: ELF or Mach-O)
    if getftime(f) > at && !isdirectory(f) && index([0z7F454C46, 0zCFFAEDFE], readblob(f, 0, 4)) >= 0
      let [new, at] = [f, getftime(f)]
    endif
  endfor
  return fnameescape(new)
endfunction
" gdb and the program beside the source when it is wide enough, else under it: in a window split
" into narrow halves gdb's first answers wrapped, termdebug stopped at "Cannot check if your gdb
" works" and did not start, and on a screen of 80 columns the source was left a strip of 20
function! s:DebugLayout() abort
  let g:termdebug_config.wide = winwidth(0) >= 90 || winwidth(0) >= 48 && winheight(0) < 16
endfunction
" breakpoints set before the debugger runs are kept as signs and handed to gdb when it starts;
" then the program runs right away (stopping at them) and the cursor goes back to the source
highlight default VimzipBreak ctermfg=167 guifg=#d75f5f
call sign_define('vimzip_break', {'text': '●', 'texthl': 'VimzipBreak'})
call sign_define('vimzip_break_off', {'text': '○', 'texthl': 'VimzipBreak'})
function! s:ToggleBreak() abort
  let placed = sign_getplaced(bufnr(''), {'group': 'vimzip_break', 'lnum': line('.')})[0].signs
  if exists(':ToggleBreak') == 2 && empty(placed)
    ToggleBreak
    return
  endif
  if empty(placed)
    call sign_place(0, 'vimzip_break', 'vimzip_break', bufnr(''), {'lnum': line('.'), 'priority': 120})
  else
    call sign_unplace('vimzip_break', {'buffer': bufnr(''), 'id': placed[0].id})
  endif
  if exists('g:vimzip_dap')
    call vimzip#dap#breaks(bufnr(''))
  endif
endfunction
" the breakpoints gdb took are its own now; those it did not (a program built without -g, a file not
" in it) stay as ○ for the next run, as VSCode's: they were gone for good
function! s:BreaksTaken(tries, ...) abort
  let [left, took] = [[], 0]
  for b in getbufinfo({'buflisted': 1})
    let theirs = map(filter(sign_getplaced(b.bufnr, {'group': 'TermDebug'})[0].signs, 'v:val.name =~# "^debugBreakpoint"'), 'v:val.lnum')
    for sign in sign_getplaced(b.bufnr, {'group': 'vimzip_break'})[0].signs
      " (on a line without code gdb takes the next one that has some)
      if !empty(theirs) && max(theirs) >= sign.lnum
        call sign_unplace('vimzip_break', {'buffer': b.bufnr, 'id': sign.id})
        let took = 1
      else
        call add(left, [b.bufnr, sign.id, sign.lnum])
      endif
    endfor
    let took = took || !empty(theirs)
  endfor
  if empty(left) || exists(':Run') != 2
    return
  elseif a:tries > 0
    let s:breaks_timer = timer_start(300, function('s:BreaksTaken', [a:tries - 1]))
    return
  endif
  for [b, id, lnum] in left
    call sign_place(id, 'vimzip_break', 'vimzip_break_off', b, {'lnum': lnum, 'priority': 120})
  endfor
  if !took && a:0  " (not again when gdb ends)
    call s:Say('gdb knows none of the lines with a breakpoint: build with debug info (-g)', 'WarningMsg')
  endif
endfunction
" (kept for the next run, as VSCode's: they went away with gdb)
function! s:DebugStop() abort
  call timer_stop(get(s:, 'breaks_timer', -1))
  call s:BreaksTaken(0)
  let s:breaks = []
  for b in getbufinfo({'buflisted': 1})
    for sign in sign_getplaced(b.bufnr, {'group': 'TermDebug'})[0].signs
      if sign.name =~# '^debugBreakpoint'
        call add(s:breaks, [b.bufnr, sign.lnum])
      endif
    endfor
  endfor
endfunction
function! s:BreaksBack() abort
  for b in getbufinfo({'buflisted': 1})
    for sign in sign_getplaced(b.bufnr, {'group': 'vimzip_break'})[0].signs
      call sign_place(sign.id, 'vimzip_break', 'vimzip_break', b.bufnr, {'lnum': sign.lnum, 'priority': 120})
    endfor
  endfor
  for [b, lnum] in uniq(sort(get(s:, 'breaks', [])))
    call sign_place(0, 'vimzip_break', 'vimzip_break', b, {'lnum': lnum, 'priority': 120})
  endfor
  let s:breaks = []
endfunction
function! s:DebugStarted() abort
  " (gdb did not start: termdebug says so and still sends this; the breakpoints stay for the next try)
  if exists(':Run') != 2
    return
  endif
  for b in getbufinfo({'buflisted': 1})
    for sign in sign_getplaced(b.bufnr, {'group': 'vimzip_break'})[0].signs
      " (quoted for gdb: a name with a space, escaped for vim, was two words to it, "Garbage
      " following <location>", and the breakpoint was not set)
      " (and one with a comma or a quote is not read as name:line)
      let name = fnamemodify(b.name, ':p')
      execute 'Break' name =~# '[,''":]' ? '--source "' . escape(name, '\"') . '" --line ' . sign.lnum : '"' . escape(name . ':' . sign.lnum, '\"') . '"'
    endfor
  endfor
  let s:breaks_timer = timer_start(100, function('s:BreaksTaken', [10]))
  " termdebug splits the editor in half for gdb and the program, which next to the tree leaves the
  " source a narrow strip of wrapped lines: the source gets the larger part
  let tree = filter(range(1, winnr('$')), 'getbufvar(winbufnr(v:val), "&filetype") ==# "nerdtree"')
  let room = &columns - (empty(tree) ? 0 : winwidth(tree[0]) + 1)
  let wins = filter(map(['gdb', 'debugged-program'], 'bufwinid(bufnr("^" . v:val . "$"))'), 'v:val > 0')
  if g:termdebug_config.wide
    for w in wins
      call win_execute(w, 'vertical resize ' . max([40, min([90, room * 2 / 5])]))
    endfor
  elseif len(wins) == 2
    " (under the source: side by side, a third of the height)
    let h = max([5, &lines / 3])
    call win_splitmove(win_id2win(wins[0]), win_id2win(wins[1]), {'vertical': 1, 'rightbelow': 1})
    call win_execute(wins[0], 'vertical resize ' . (room * 3 / 5))
    call win_execute(wins[1], 'resize ' . h)
  endif
  Run
  Source
  if bufnr('^debugged-program$') > 0
    call vimzip#dap#asks(bufnr('^debugged-program$'))
  endif
endfunction
augroup vimzip_debug
  autocmd!
  autocmd User TermdebugStartPre call s:DebugLayout()
  autocmd User TermdebugStartPost call s:DebugStarted()
  autocmd User TermdebugStopPre call s:DebugStop()
  autocmd User TermdebugStopPost call s:BreaksBack() | call timer_start(0, {-> VimzipBottomBack('debug')})
augroup END
" a step without a debugger: it did nothing, and said nothing
function! s:DebugDo(command) abort
  if exists(':' . a:command) == 2 && (exists('g:vimzip_dap') || exists(':RunOrContinue') == 2)
    execute 'silent!' a:command
  else
    call s:Say('Nothing is being debugged: F5 starts it')
  endif
endfunction
nnoremap <silent> <F5> :<C-u>call <SID>Debug()<CR>
nnoremap <silent> <F9> :<C-u>call <SID>ToggleBreak()<CR>
inoremap <silent> <F9> <C-o>:call <SID>ToggleBreak()<CR>
nnoremap <silent> <F10> :<C-u>call <SID>DebugDo('Over')<CR>
nnoremap <silent> <F11> :<C-u>call <SID>DebugDo('Step')<CR>
nnoremap <silent> <S-F11> :<C-u>call <SID>DebugDo('Finish')<CR>
nnoremap <silent> <S-F5> :<C-u>call <SID>DebugQuit()<CR>
" the same on Space d, for terminals that keep the F-keys for themselves
nnoremap <silent> <leader>dd :<C-u>call <SID>Debug()<CR>
nnoremap <silent> <leader>db :<C-u>call <SID>ToggleBreak()<CR>
nnoremap <silent> <leader>dn :<C-u>call <SID>DebugDo('Over')<CR>
nnoremap <silent> <leader>di :<C-u>call <SID>DebugDo('Step')<CR>
nnoremap <silent> <leader>do :<C-u>call <SID>DebugDo('Finish')<CR>
nnoremap <silent> <leader>dp :<C-u>call <SID>DebugDo('Stop')<CR>
nnoremap <silent> <leader>dq :<C-u>call <SID>DebugQuit()<CR>

" ─── personal overrides ──────────────────────────────────────────────────────────────────────────
" personal overrides
let s:blame_default = g:vimzip_blame
" (:set spell: Korean, Chinese and Japanese are not checked: every word of a Korean text was marked as wrong)
set spelllang=en,cjk
" words added to the dictionary (zg): vim keeps them in the first folder of 'runtimepath' it may write to,
" vimzip's own, and an update took them away; in a shared install there was none (E764)
let s:spell_dir = g:vimzip_home . '/.config/vimzip/spell'
function! s:SpellDir(key) abort
  if &spellfile ==# ''
    silent! call mkdir(s:spell_dir, 'p')
    if filewritable(s:spell_dir) == 2
      let &spellfile = s:spell_dir . '/words.utf-8.add'
    endif
  endif
  return a:key
endfunction
" (the words kept there until now, a while after the start)
function! s:SpellMove(...) abort
  let file = s:spell_dir . '/words.utf-8.add'
  for d in filter([$VIMZIP . '/spell', $VIMZIP . '.old/spell'], 'filewritable(v:val) == 2')
    for f in glob(d . '/*.utf-8.add', 1, 1)
      try
        call mkdir(s:spell_dir, 'p')
        call writefile(readfile(f), file, 'a')
        call rename(f, f . '.moved')
        call delete(f . '.spl')
        execute 'silent mkspell!' fnameescape(file)
        let &spellfile = file
      catch
      endtry
    endfor
  endfor
endfunction
autocmd VimEnter * ++once call timer_start(4000, function('s:SpellMove'))
for s:k in ['zg', 'zw']
  execute 'nnoremap <silent> <expr>' s:k '<SID>SpellDir("' . s:k . '")'
  execute 'xnoremap <silent> <expr>' s:k '<SID>SpellDir("' . s:k . '")'
endfor
if filereadable(s:spell_dir . '/words.utf-8.add')
  let &spellfile = s:spell_dir . '/words.utf-8.add'
endif
if filereadable(g:vimzip_home . '/.config/vimzip/vimrc')
  execute 'source' fnameescape(g:vimzip_home . '/.config/vimzip/vimrc')
endif
" what :Settings keeps, after the vimrc: chosen last, it wins. What each was before is remembered, to
" go back to (when this file is read again in a running vim too)
let g:vimzip_before = get(g:, 'vimzip_before', {})
let s:colors_before = get(s:, 'colors_before', get(g:, 'colors_name', 'vimzip'))
function! s:Settings(file) abort
  for line in filereadable(a:file) ? readfile(a:file) : []
    let [_, var, value; _] = matchlist(line, '^\s*let\s\+\(g:\h\w*\|&\l\+\)\s*=\s*\(.*\)$') + ['', '', '']
    if var ==# '' || var[0] ==# '&' && !exists(var)
      continue
    endif
    if !has_key(g:vimzip_before, var)
      let g:vimzip_before[var] = exists(var) ? eval(var) : v:null
    endif
    try
      execute 'let' var '=' value
    catch
      let s:bad_setting = var
    endtry
  endfor
  if has_key(g:vimzip_before, 'g:vimzip_colors') && get(g:, 'vimzip_colors', '') !=# get(g:, 'colors_name', '')
    execute 'silent! colorscheme' get(g:, 'vimzip_colors', s:colors_before)
  endif
endfunction
" options with no row of their own, as after :set (g:vimzip_set): those of before put back, then these
let s:set_before = {}
function! VimzipSetMore(text) abort
  " (typed as the command it is: ":set noruler")
  let words = split(substitute(a:text, '^\s*:\=\s*se\%[tglobal]\s\+', '', ''), '\\\@<!\s\+')
  let before = {}
  for word in words
    let name = matchstr(word, '^\l\+')
    let name = exists('&' . name) ? name : substitute(name, '^\%(no\|inv\)', '', '')
    if name ==# '' || !exists('&' . name) || word !~# '^\l\+\%([-+^]\=[=:].*\|[!&]\)\=$'
      throw 'Not an option of vim: ' . word
    endif
    let before[name] = has_key(s:set_before, name) ? s:set_before[name] : eval('&g:' . name)
  endfor
  let wins = filter(map(getwininfo(), 'v:val.winid'), 'getbufvar(winbufnr(v:val), "&buftype") ==# ""')
  for [name, value] in items(s:set_before)
    for w in [0] + wins
      call win_execute(w ? w : win_getid(), 'let &' . name . ' = value')
    endfor
  endfor
  let s:set_before = before
  let set = 'set ' . join(map(words, {_, w -> substitute(w, '\\\@<!|', '\\|', 'g')}))
  if !empty(words)
    try
      execute set
    catch
      " (a value vim refuses: as it was)
      let [bad, old] = [substitute(v:exception, '^Vim\%((\a\+)\)\=:', '', ''), get(s:, 'set_text', '')]
      if old !=# a:text
        call VimzipSetMore(old)
      endif
      throw bad
    endtry
    for w in filter(wins, 'v:val != win_getid()')
      call win_execute(w, set)
    endfor
  endif
  let s:set_text = a:text
endfunction
function! s:SearchSize() abort
  let [w, h] = [get(g:, 'vimzip_search_width', 90), get(g:, 'vimzip_search_height', 80)]
  let g:fzf_layout = {'window': {'width': w / 100.0, 'height': h / 100.0}}
endfunction
call s:Settings(g:vimzip_home . '/.config/vimzip/settings.vim')
if get(g:, 'vimzip_set', '') !=# ''
  try
    call VimzipSetMore(g:vimzip_set)
  catch
    let s:bad_setting = 'g:vimzip_set'
  endtry
endif
if exists('g:vimzip_search_width') || exists('g:vimzip_search_height')
  call s:SearchSize()
endif
if !empty(getcompletion('g:vimzip_key_', 'var'))
  call s:Shortcuts()
endif
if exists('s:bad_setting')
  autocmd VimEnter * ++once call timer_start(300, {-> s:Say('Not understood in ~/.config/vimzip/settings.vim: ' . s:bad_setting, 'WarningMsg')})
endif
" a setting changed in the window: what is on the screen follows
function! VimzipSettingChanged(var) abort
  let wins = filter(map(getwininfo(), 'v:val.winid'), 'getbufvar(winbufnr(v:val), "&buftype") ==# ""')
  if a:var =~# '^g:vimzip_key_'
    call s:Shortcuts()
  elseif index(values(s:size_vars), a:var[2 :]) >= 0
    " (the size set counts, not the one dragged to before)
    call filter(s:pref, {kind, _ -> s:size_vars[kind] !=# a:var[2 :]})
    call s:Layout()
  elseif a:var =~# '^g:vimzip_search_'
    call s:SearchSize()
  elseif a:var ==# 'g:vimzip_theme'
    call s:Highlights()
    redrawstatus!
  elseif a:var ==# 'g:vimzip_colors'
    execute 'colorscheme' get(g:, 'vimzip_colors', s:colors_before)
  elseif a:var ==# 'g:vimzip_blame'
    call s:Blame()
  elseif a:var =~# '^g:vimzip_\%(complete\|signature\)$'
    call vimzip#complete#Close()
  elseif a:var =~# '^g:vimzip_\%(indent_guides\|whitespace\)$'
    for w in wins
      call win_execute(w, 'call s:Guides()')
    endfor
  elseif a:var =~# '^\%(g:vimzip_bracket_colors\|g:vimzip_sticky\|&number\|&relativenumber\|&wrap\)$'
    call s:ViewLater(wins)
  elseif a:var ==# 'g:vimzip_word_highlight'
    for w in wins
      call win_execute(w, 'call s:WordUnmark()')
    endfor
    call s:WordMark()
  elseif a:var =~# '^&\%(shiftwidth\|expandtab\)$'
    for w in wins
      call win_execute(w, 'call s:IndentAgain() | call s:Guides()')
    endfor
  elseif a:var ==# 'g:vimzip_snippets'
    call vimzip#snippets#Stop()
  elseif a:var ==# 'g:vimzip_autosave' && get(g:, 'vimzip_autosave', 1)
    call s:SaveSoon()
  elseif a:var ==# 'g:vimzip_git_marks' && exists('g:loaded_gitgutter')
    if get(g:, 'vimzip_git_marks', 1)
      call s:GitGutterOn()
    else
      call gitgutter#disable()
    endif
    call s:RulerLater()
  elseif a:var ==# 'g:NERDTreeShowHidden'
    for w in filter(map(getwininfo(), 'v:val.winid'), 'has_key(getbufvar(winbufnr(v:val), ""), "NERDTree")')
      call win_execute(w, 'call b:NERDTree.ui.setShowHidden(g:NERDTreeShowHidden) | call b:NERDTree.render()')
    endfor
  elseif a:var ==# 'g:ale_enabled' && exists('g:loaded_ale')
    let g:ale_enabled = !g:ale_enabled
    call ale#toggle#Toggle()
  elseif a:var ==# 'g:ale_virtualtext_cursor' && exists('g:loaded_ale')
    call ale#events#Init()
    for b in uniq(sort(map(wins, 'winbufnr(v:val)'), 'n'))
      call ale#virtualtext#Clear(b)
      call ale#Queue(0, 'lint_file', b)
    endfor
  endif
endfunction
if &showtabline != 2 && !s:tabline_due
  let g:lightline#bufferline#min_buffer_count = 0  " (it set the tab line back to 2)
endif
" termdebug's commands until it is loaded (see "termdebug" above), unless the vimrc loaded it
if exists(':Termdebug') != 2
  command! -nargs=* -complete=file -bang Termdebug call s:TermdebugLoad('Termdebug<bang> ' . <q-args>)
  command! -nargs=+ -complete=file -bang TermdebugCommand call s:TermdebugLoad('TermdebugCommand<bang> ' . <q-args>)
endif

" ─── light mode ─────────────────────────────────────────────────────────────────────────────────
" On a small machine (s:res, under 2 CPUs or 1 GB free) do less in the background: line blame
" starts off (Space gb), files are checked when saved rather than also when opened, the change
" marks refresh less often, the completion word list is built when
" first used, the completion list and the parameter hints do not open by themselves (Ctrl+Space
" opens the list), clangd runs without its background index, and under 1 GB free language servers
" start off (:Lsp turns one on).
" :VimzipInfo shows what was found and chosen.
function! s:Light() abort
  let auto = s:res.cpus < 2 || s:res.mem < 1024
  let s:lite = exists('g:vimzip_lite') ? g:vimzip_lite : $VIMZIP_LITE !=# '' ? str2nr($VIMZIP_LITE) : auto
  let g:vimzip_light = !empty(s:lite)
  if !s:lite
    return
  endif
  set updatetime=1000
  if g:vimzip_blame == s:blame_default && !has_key(g:vimzip_before, 'g:vimzip_blame')
    let g:vimzip_blame = 0
  endif
  let g:ale_lint_on_enter = 0
  let g:ale_c_clangd_options = '--background-index=false -j=1'
  let g:ale_cpp_clangd_options = g:ale_c_clangd_options
endfunction
call s:Light()
" while vim starts, ALE's check of the files opening and the look at their CMake project wait for
" the first screen (12 ms and 5 ms before anything showed)
" (not when this file is read again in a running vim: nothing would turn it back on)
if !v:vim_did_enter
  let s:lint_on_enter = get(g:, 'ale_lint_on_enter', 1)
  let g:ale_lint_on_enter = 0
endif
function! s:Started() abort
  let g:ale_lint_on_enter = s:lint_on_enter
  for b in s:cmake_later
    if bufexists(b)
      call s:CMake(b)
    endif
  endfor
  let s:cmake_later = []
  if s:lint_on_enter && exists('g:loaded_ale')
    " (ALE made its autocmds when it loaded, with this off: without them again the files opened
    " from then on were checked only once saved)
    call ale#events#Init()
    for b in uniq(sort(tabpagebuflist()))
      if getbufvar(b, '&buftype') ==# ''
        call ale#Queue(0, 'lint_file', b)
      endif
    endfor
  endif
endfunction
function! VimzipVersion() abort
  return filereadable($VIMZIP . '/VERSION') ? get(readfile($VIMZIP . '/VERSION'), 0, 'dev') : 'dev'
endfunction
function! VimzipOpen(target) abort
  return s:OpenExternal(a:target)
endfunction
function! s:Info() abort
  let mode = s:UpdateMode()
  echo 'made by PfClaKr, https://github.com/PfClaKr/vimzip'
  echo printf('vimzip %s, updates: %s', VimzipVersion(),
        \ mode ==# '' ? 'off' : mode . ' (:VimzipUpdate)')
  echo printf('CPUs %.1f, free memory %d MB: %s mode', s:res.cpus, s:res.mem, s:lite ? 'light' : 'full')
  echo printf('rg threads %d, line blame %s, lint %s', s:jobs,
        \ g:vimzip_blame ? 'on' : 'off', get(g:, 'ale_lint_on_enter', 1) ? 'on open and save' : 'on save')
  let on = map(filter(copy(s:servers), 's:LspState(v:val)[0] ==# "on"'), 'v:val[1] . " (" . s:LspState(v:val)[1] . ")"')
  echo 'language servers: ' . (empty(on) ? 'none on' : join(on, ', ')) . ' (:Lsp to change)'
  echo printf('cache %d MB in %s (old entries are removed daily)', s:CacheSize(), fnamemodify(s:cache, ':~'))
  if &filetype =~# '^\(c\|cpp\|objc\|objcpp\|cuda\)$'
    " where this file's include paths come from
    let own = exists('g:loaded_ale') ? ale#c#FindCompileCommands(bufnr(''))[1] : ''
    let ours = get(get(b:, 'ale_c_build_dir_names', []), 0, '')
    let root = s:CMakeRoot(expand('%:p'))
    let job = get(get(s:cmake, root, {}), 'job', test_null_job())
    if job_status(job) ==# 'run'
      echo 'include paths: CMake is configuring ' . fnamemodify(root, ':~') . '...'
    elseif own !=# '' && (ours ==# '' || stridx(own, ours) != 0)
      echo 'include paths: the project''s ' . fnamemodify(own, ':~')
    elseif ours !=# ''
      let log = ours . '/vimzip-cmake.log'
      let ok = filereadable(log) && match(readfile(log), 'Build files have been written') >= 0
      echo 'include paths: ' . (root ==# '' ? 'guessed (folders with headers, no CMake)'
            \ : ok ? 'from CMake'
            \ : filereadable(ours . '/vimzip-made') ? 'from CMake (its last run failed, see ' . fnamemodify(log, ':~') . ', :CMake retries)'
            \ : 'guessed (CMake failed, see ' . fnamemodify(log, ':~') . ', :CMake retries)')
    else
      echo 'include paths: none found yet (' . (root ==# '' ? 'no CMakeLists.txt' : 'CMake not run') . ')'
    endif
  endif
  if s:lite
    echo 'Space , (Light mode) turns it off'
  endif
endfunction
command! -bar UndoRename call ale#code_action#UndoRename(function('s:QuietWrite'))
command! -bar UndoReplace call vimzip#replaced#Undo(function('s:Say'), function('s:QuietWrite'))
command! -bar VimzipInfo call s:Info()
call s:Highlights()
if !v:vim_did_enter && has('ttyin') && has('ttyout') && match(v:argv[1 :], '^\%(+\D\|-[cSsqteEvy]\)') < 0
  let s:later = filter([['loaded_ale_dont_use_this_in_other_plugins_please', 'plugin/ale.vim'], ['loaded_fzf', 'plugin/fzf.vim'],
        \ ['loaded_fzf_vim', 'plugin/fzf.vim'], ['loaded_gv', 'plugin/gv.vim'], ['loaded_nerd_tree', 'plugin/NERD_tree.vim'],
        \ ['loaded_tagbar', 'plugin/tagbar.vim'], ['loaded_gitgutter', 'plugin/gitgutter.vim']],
        \ '!exists("g:" . v:val[0]) && !(v:val[0] ==# "loaded_nerd_tree" && match(map(argv(), "isdirectory(v:val)"), 1) >= 0)')
  for s:p in s:later
    let g:[s:p[0]] = 1
  endfor
endif
