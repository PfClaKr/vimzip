" ALE's own file of this name, with a file's problems put after their lines by a compiled function:
" for each one ALE put its message together with nine substitutes and looked up the same settings
" again, 0.2 s for 800 problems
runtime pack/vimzip/start/ale/autoload/ale/virtualtext.vim

def! ale#virtualtext#SetTexts(buffer: any, loclist: list<any>)
  var buf = type(buffer) == v:t_number ? buffer : str2nr(buffer)
  ale#virtualtext#Clear(buf)
  if !bufexists(buf)
    return
  endif
  var items: list<any> = []
  if ale#Var(buf, 'virtualtext_single')
    # one a line: the worst, then the leftmost, then the first
    var best: dict<any> = {}
    var rank: dict<number> = {}
    for item in loclist
      if item.bufnr != buf
        continue
      endif
      var l = item.lnum
      var p = ale#util#GetItemPriority(item)
      if !has_key(best, l)
        add(items, l)
      elseif p < rank[l] || p == rank[l] && item.col >= best[l].col
        continue
      endif
      best[l] = item
      rank[l] = p
    endfor
    map(items, (_, l) => best[l])
  else
    items = filter(copy(loclist), (_, v) => v.bufnr == buf)
  endif
  var padded = str2nr(string(ale#Var(buf, 'virtualtext_column'))->trim("'")) > 0
    || str2nr(string(ale#Var(buf, 'virtualtext_maxcolumn'))->trim("'")) > 0
  var template = ale#Var(buf, 'virtualtext_prefix')
  var comment = ale#virtualtext#GetComment(buf)
  # (what its message starts with: the same for all of a kind, unless it has the text in it)
  var prefixes: dict<string> = {}
  var kept = template !~ '%s\>'
  var shown: dict<bool> = {}
  for item in items
    var group = ale#virtualtext#GetGroup(item)
    # (the first of a kind by ALE's own function, which keeps note of what to clear)
    if padded || !kept || !has_key(shown, group)
      shown[group] = true
      ale#virtualtext#ShowMessage(buf, item)
      continue
    endif
    var key = get(item, 'type', 'E') .. "\n" .. get(item, 'code', '') .. "\n" .. get(item, 'linter_name', '')
    if !has_key(prefixes, key)
      prefixes[key] = substitute(ale#GetLocItemMessage(item, template), '\V%comment%', (_) => comment, 'g')
    endif
    silent! prop_add(max([1, item.lnum]), 0, {type: group, bufnr: buf, text_padding_left: 0,
      text: ' ' .. prefixes[key] .. tr(item.text, "\n", ' ')})
  endfor
  if !empty(items)
    call('g:VimzipBlameLast', [buf])
  endif
enddef
