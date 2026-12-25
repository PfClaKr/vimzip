" the tree's git marks' own file of this name, git's list of changed files read by a compiled function
runtime pack/vimzip/start/nerdtree-git-plugin/autoload/gitstatus/util.vim

function! gitstatus#util#ParseGitStatusLines(root, statusLines, opts) abort
  return VimzipGitStatusLines(a:root, a:statusLines, a:opts)
endfunction
