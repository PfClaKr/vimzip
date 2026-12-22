vim9script
# Vim's own indents of YAML, Ruby and JavaScript with their slow parts done faster, the result the
# same: gg=G in 1500 lines took 4 to 7 s, vim standing still. A function of vim's script is put in
# place of its own there (a vim whose script has no such function keeps what it has).
var done: dict<bool> = {}
export def Faster(file: string)
  if has_key(done, file)
    return
  endif
  done[file] = true
  for info in getscriptinfo({name: 'runtime/indent/' .. file .. '\.vim$'})
    var has = getscriptinfo({sid: info.sid})[0].functions
    for [name, args, with] in get(swaps, file, [])
      var own = '<SNR>' .. info.sid .. '_' .. name
      if index(has, own) >= 0
        Put('function! ' .. own .. '(' .. args .. ")\n  return " .. with .. "\nendfunction")
      endif
    endfor
  endfor
enddef
# (legacy: vim9 takes no function!)
function Put(text) abort
  execute a:text
endfunction
const swaps: dict<list<list<string>>> = {
  yaml: [
    ['FindPrevLessIndentedLine', 'lnum, ...', 'vimzip#indent#Less(a:lnum, a:0 ? a:1 : indent(a:lnum))'],
    ['FindPrevLEIndentedLineMatchingRegex', 'lnum, regex', 'vimzip#indent#LessMatching(a:lnum, a:regex)'],
  ],
  ruby: [['IsInRubyGroup', 'groups, lnum, col', 'vimzip#indent#InGroup("ruby", a:groups, a:lnum, a:col)']],
}

export def Less(lnum: number, width: number): number
  var l = prevnonblank(lnum - 1)
  while l > 0 && indent(l) >= width && getline(l) !~ '^\s*#'
    l = prevnonblank(l - 1)
  endwhile
  return l
enddef
export def LessMatching(lnum: number, regex: string): number
  var l = Less(lnum, indent(lnum) + 1)
  while l > 0 && getline(l) !~# regex
    l = Less(l, indent(l))
  endwhile
  return l
enddef

# (26 names looked up among all the highlight groups each time)
var ids: dict<list<number>> = {}
export def InGroup(prefix: string, groups: list<string>, lnum: number, col: number): bool
  var key = join(groups)
  if !has_key(ids, key)
    var found = groups->mapnew((_, g) => hlID(prefix .. g))
    if index(found, 0) >= 0
      return index(found, synID(lnum, col, 1)) >= 0
    endif
    ids[key] = found
  endif
  return index(ids[key], synID(lnum, col, 1)) >= 0
enddef

# For each line vim's looks for one longer than 'synmaxcol' in the 2000 above, with a slow pattern;
# not with the option at 0, which without such a line changes nothing
export def Javascript(): number
  var limit = &synmaxcol
  if limit > 0
    for l in range(v:lnum, max([1, v:lnum - 2001]), -1)
      if len(getline(l)) >= limit
        return g:GetJavascriptIndent()
      endif
    endfor
    &l:synmaxcol = 0
  endif
  try
    return g:GetJavascriptIndent()
  finally
    &l:synmaxcol = limit
  endtry
enddef
