" gutentags' ctags module, with one change: a file whose name its shell script cannot take ($id.tsx,
" quo'te.py: see VimzipTagsFor in the vimrc) is not added on each save; the next full index has it
runtime pack/vimzip/start/vim-gutentags/autoload/gutentags/ctags.vim
let s:Generate = funcref('gutentags#ctags#generate')
function! gutentags#ctags#generate(proj_dir, tags_file, gen_opts) abort
  if a:gen_opts.write_mode != 0 || !filereadable(a:tags_file) || VimzipTagsName(expand('%:p'))
    call s:Generate(a:proj_dir, a:tags_file, a:gen_opts)
  endif
endfunction
