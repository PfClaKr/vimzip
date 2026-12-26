" gutentags' ctags module, with one change: a saved file's symbols are replaced here. The plugin's
" shell script finds the old ones with the file's name as a pattern, inside quotes: those of [id].tsx
" and a+b.c stayed for good, a save of p.q.py took pxq.py's out, one of a|b.py half the project's, and
" a ' in the name (or the project's) broke it, a $ named another file
runtime pack/vimzip/start/vim-gutentags/autoload/gutentags/ctags.vim
let s:Generate = funcref('gutentags#ctags#generate')
" $1 the tags, $2 the file, then ctags and its arguments
let s:replace = join(['t=$1 f=$2; shift 2; echo $$ > "$t.lock"',
      \ 'trap ''e=$?; rm -f "$t.lock" "$t.temp"; exit $e'' INT QUIT TERM EXIT',
      \ 'f=$f LC_ALL=C awk ''BEGIN { f = ENVIRON["f"]; n = length(f) } { i = index($0, "\t"); if (substr($0, i + 1, n + 1) != f "\t") print }'' "$t" > "$t.temp" || exit 1',
      \ 'if [ -f "$f" ]; then "$@" -f "$t.temp" --append "$f" || exit 1; fi', 'mv -f "$t.temp" "$t"'], "\n")
function! gutentags#ctags#generate(proj_dir, tags_file, gen_opts) abort
  if a:gen_opts.write_mode != 0 || !filereadable(a:tags_file) || g:gutentags_cache_dir ==# '' || g:gutentags_ctags_post_process_cmd !=# ''
        \ || filereadable(a:proj_dir . '/' . g:gutentags_ctags_options_file)
    return s:Generate(a:proj_dir, a:tags_file, a:gen_opts)
  endif
  let job = gutentags#start_job(['sh', '-c', s:replace, 'sh', a:tags_file, expand('%:p'), g:gutentags_ctags_executable] + g:gutentags_ctags_extra_args,
        \ gutentags#build_default_job_options('ctags'))
  call gutentags#add_job('ctags', a:tags_file, job)
endfunction

" (in 'tags' a comma ends a name and a ; asks for a search upwards: a project's folder with one in its
" name had no symbols)
let s:Init = funcref('gutentags#ctags#init')
function! gutentags#ctags#init(project_root) abort
  let was = &l:tags
  call s:Init(a:project_root)
  let file = b:gutentags_files['ctags']
  if file =~# '[,;]'
    let b:gutentags_files['ctags'] = fnamemodify(file, ':h') . '/' . tr(fnamemodify(file, ':t'), ',;', '+=')
    let &l:tags = was
    execute 'setlocal tags^=' . substitute(fnameescape(b:gutentags_files['ctags']), '\ ', '\\\\ ', 'g')
  endif
endfunction
