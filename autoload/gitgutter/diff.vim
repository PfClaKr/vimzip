" gitgutter's own file of this name, with a diff read and its lines' signs listed by compiled
" functions: a file all formatted anew (5000 changes in a JSON file) took over half a second
runtime pack/vimzip/start/vim-gitgutter/autoload/gitgutter/diff.vim

def! gitgutter#diff#parse_diff(diff: string): list<list<number>>
  var hunks: list<list<number>> = []
  for line in split(diff, '\n')
    if strpart(line, 0, 4) ==# '@@ -'
      var hunk = gitgutter#diff#parse_hunk(line)
      if len(hunk) == 4
        add(hunks, hunk)
      endif
    endif
  endfor
  return hunks
enddef

def! gitgutter#diff#process_hunks(bufnr: number, hunks: list<list<number>>): list<list<any>>
  var lines: list<list<any>> = []
  var [added, modified, removed] = [0, 0, 0]
  for [_, from, line, to] in hunks
    if to == 0
      if from > 0
        add(lines, line == 0 ? [1, 'removed_first_line'] : [line, 'removed'])
        removed += from
      endif
      continue
    endif
    var both = min([from, to])
    for l in range(line, line + both - 1)
      add(lines, [l, 'modified'])
    endfor
    for l in range(line + both, line + to - 1)
      add(lines, [l, 'added'])
    endfor
    if from > to
      lines[-1] = [line + to - 1, 'modified_removed']
    endif
    modified += both
    added += to - both
    removed += from - both
  endfor
  # (the counts go on from those there, as they did)
  var summary = copy(gitgutter#hunk#summary(bufnr))
  gitgutter#utility#setbufvar(bufnr, 'summary', [summary[0] + added, summary[1] + modified, summary[2] + removed])
  return lines
enddef

" a file all new to git, with something in it: it may be one renamed (see gitgutter#utility#base_path)
let s:Handler = funcref('gitgutter#diff#handler')
function! gitgutter#diff#handler(bufnr, diff) abort
  call s:Handler(a:bufnr, a:diff)
  if !bufexists(a:bufnr) || gitgutter#utility#getbufvar(a:bufnr, 'renamed_asked', 1)
    return
  endif
  call gitgutter#utility#setbufvar(a:bufnr, 'renamed_asked', 1)
  let hunks = gitgutter#hunk#hunks(a:bufnr)
  if len(hunks) == 1 && hunks[0][0] == 0 && hunks[0][1] == 0 && hunks[0][2] == 1
    let out = []
    call job_start(['sh', '-c', gitgutter#git(a:bufnr) . ' -c core.quotePath=false diff --diff-filter=R --name-status'],
          \ {'out_cb': {_, l -> add(out, l)}, 'err_io': 'null', 'in_io': 'null', 'close_cb': {_ -> s:Renamed(a:bufnr, out)}})
  endif
endfunction
function! s:Renamed(bufnr, lines) abort
  if !bufexists(a:bufnr) || !gitgutter#utility#has_repo_path(a:bufnr)
    return
  endif
  let path = gitgutter#utility#repo_path(a:bufnr, 0)
  for l in a:lines
    let [_, from, to; _] = split(l, "\t") + ['', '', '']
    if to ==# path
      call gitgutter#utility#setbufvar(a:bufnr, 'basepath', ':' . from)
      call gitgutter#process_buffer(a:bufnr, 1)
    endif
  endfor
endfunction
