" ALE's checkers of Rust, for a machine without rust-analyzer. cargo without --frozen: in a project
" not built yet, with no Cargo.lock, it stopped there and no problem showed. And rustc for a file
" outside any project; in one it does not know the other crates.
call ale#linter#GetAll(['rust'])

let s:Cargo = funcref('ale_linters#rust#cargo#GetCommand')
function! ale_linters#rust#cargo#GetCommand(buffer, version) abort
  return substitute(s:Cargo(a:buffer, a:version), ' --frozen ', ' --offline ', '')
endfunction

if g:ale_rust_rustc_options ==# '--emit=mir -o /dev/null'
  let g:ale_rust_rustc_options = '--edition 2021 ' . g:ale_rust_rustc_options
endif
for s:linter in filter(ale#linter#GetAll(['rust']), 'v:val.name ==# "rustc"')
  let s:linter.executable = {b -> ale#path#FindNearestFile(b, 'Cargo.toml') ==# '' ? 'rustc' : ''}
  " (from the file's own folder, or "mod util;" next to it was "file not found for module"; and as the
  " Rust of today: rustc alone takes 2015's, where async fn is an error)
  let s:linter.cwd = '%s:h'
endfor
