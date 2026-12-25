" gitgutter's own file of this name, with the signs placed under ids of ours: left to choose them,
" vim looks through all the signs for each one (over 4 s for 45000 lines changed, at each save)
runtime pack/vimzip/start/vim-gitgutter/autoload/gitgutter/sign.vim

let s:names = {
      \ 'added': 'GitGutterLineAdded',
      \ 'removed': 'GitGutterLineRemoved',
      \ 'removed_first_line': 'GitGutterLineRemovedFirstLine',
      \ 'modified': 'GitGutterLineModified',
      \ 'modified_removed': 'GitGutterLineModifiedRemoved',
      \ 'removed_above_and_below': 'GitGutterLineRemovedAboveAndBelow'}

def! gitgutter#sign#update_signs(bufnr: number, modified_lines: list<list<any>>)
  sign_unplace('gitgutter', {buffer: bufnr})
  var lines = modified_lines
  if lines[0 : 1] == [[1, 'removed_first_line'], [1, 'removed']]
    lines = [[1, 'removed_above_and_below']] + lines[2 :]
  endif
  var priority = g:gitgutter_sign_priority
  sign_placelist(mapnew(lines, (i, l) => ({id: i + 1, buffer: bufnr, group: 'gitgutter',
    name: s:names[l[1]], lnum: l[0], priority: priority})))
enddef
