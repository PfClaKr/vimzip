" ALE's checkers of Rust, for a machine without rust-analyzer. cargo without --frozen: in a project
" not built yet, with no Cargo.lock, it stopped there and no problem showed. And rustc for a file
" outside any project; in one it does not know the other crates.
call ale#linter#GetAll(['rust'])

let s:Cargo = funcref('ale_linters#rust#cargo#GetCommand')
function! ale_linters#rust#cargo#GetCommand(buffer, version) abort
  return substitute(s:Cargo(a:buffer, a:version), ' --frozen ', ' --offline ', '')
endfunction

for s:linter in filter(ale#linter#GetAll(['rust']), 'v:val.name ==# "rustc"')
  let s:linter.executable = {b -> ale#path#FindNearestFile(b, 'Cargo.toml') ==# '' ? 'rustc' : ''}
endfor
