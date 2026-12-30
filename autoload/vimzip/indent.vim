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

# JavaScript and TypeScript, JSX too. Vim's indents know no tags: what is in one stood at the tag's own
# column. And after a "? :" or a type on several lines, vim's put the next statement too far right,
# and with gg=G all after it. The code from the last statement at column 1 on is read for what the
# line is in; where that does not say, vim's own decides.
# What is open: [kind, line, last on its line]; kind: a bracket (< with a type's list), T (a tag not ended), E (an element),
# `, * (a comment), ! (HTML's) or " (an attribute's value on several lines)
type Open = list<any>
const Start = '\C^\%(import\|export\|const\|let\|var\|function\|class\|async\|interface\|type\|enum\|abstract\|declare\|namespace\)\>'
      .. '\|^[[:alnum:]_$.]\+\%((\| = \)'
# (in the other languages any line that begins with a word)
const Other = '^\%(kotlin\|swift\|dart\|scala\|java\|cs\|groovy\|solidity\|zig\|proto\|rust\|objc\|objcpp\)$'
# (nothing but a comment behind it)
const Rest = '^\s*\%(//.*\|/\*[^*]*\*/\s*\)\?$'
# C#'s and Objective-C's lines for the compiler
const Directive = '\C^\s*#\s*\%(if\|ifdef\|ifndef\|import\|include\|elif\|else\|endif\|region\|endregion\|pragma\|nullable\|define\|undef\|error\|warning\|line\)\>'
const Cond = '^\%(}\s*else\s\+\)\?\%(if\|guard\|while\) '
const Generic = '^\s*\%(\%(public\|protected\|private\|static\|final\|abstract\|default\|synchronized\) \)*<.*>$'
const Query = '^\%(from\|let\|where\|select\|orderby\|join\|group\)\s\%([^=;]*;\)\@!'
const Super = '^\s*[])}]\+ \+: '
# an operator at a line's end: it goes on in the next
const Going = '\%(&&\|||\|??\|?:\|[^+]+\|[^-]-\|\s[*/%|&<>]\)$'
# where the next character that says something is
const Next = {'E': '[<{]', 'T': '["''{/<>]', '`': '[`$\\]', '<': '[]["''`/(){}<>]', '': '[]["''`/(){}<]'}
# as read last: the lines from the first on, and what was open after each
var first = 0
var read: list<string> = []
var after: list<list<Open>> = []
# whether the code has tags, and Vue's: <br> with no end, <!-- -->
var tags = true
var vue = false
# whether it has strings on several lines, """ or '''
var long = false
const Void = '\c^<\%(area\|base\|br\|col\|embed\|hr\|img\|input\|link\|meta\|source\|track\|wbr\)\>'
var asked = [0, 0]
var tick = 0

def Read(line: string, lnum: number, before: list<Open>): list<Open>
  # (packed code: read for its brackets it took seconds, and says nothing of the lines after it)
  if len(line) > 5000
    return copy(before)
  endif
  # (a line of Zig's text; C#'s #if, #region)
  if &filetype ==# 'zig' && line =~ '^\\\\' || &filetype =~# '^\%(cs\|objc\|objcpp\)$' && line =~# Directive
    return copy(before)
  endif
  # (text[i] counts characters, match() bytes)
  var text = line =~ '[^\x01-\x7f]' ? substitute(line, '[^\x01-\x7f]', 'x', 'g') : line
  var open = copy(before)
  var i = 0
  if !empty(open) && open[-1][0] ==# '<' && text =~ '^>'
    remove(open, -1)
    i = 1
  endif
  var end = len(text)
  while i < end
    var top = empty(open) ? '' : open[-1][0]
    if top ==# '"' && &filetype ==# 'rust'
      i = matchend(text, '\%(\\.\|[^\\"]\)*"', i)
      if i < 0
        break
      endif
      remove(open, -1)
      continue
    elseif top ==# '!' || top =~ '^["'']'
      i = stridx(text, top ==# '!' ? '-->' : top, i)
      if i < 0
        break
      endif
      remove(open, -1)
      i += top ==# '!' ? 3 : len(top)
      continue
    elseif top !=# '*'
      i = match(text, get(Next, top, Next['']), i)
      if i < 0
        break
      endif
    endif
    var c = text[i]
    if top ==# '*'
      i = matchend(text, '\*/', i)
      if i < 0
        break
      endif
      remove(open, -1)
      continue
    elseif c ==# '\' && top !=# 'E'
      i += 2
      continue
    elseif top ==# '`'
      if c ==# '`'
        remove(open, -1)
      elseif c ==# '$' && text[i + 1] ==# '{'
        add(open, ['{', lnum, i + 2 >= end])
        i += 1
      endif
    elseif top ==# '<' && c ==# '>'
      # (type parameters over several lines, ended behind the last)
      if i == 0 || text[i - 1] !~ '[-=]'
        remove(open, -1)
      endif
    elseif top ==# '<' && c ==# '<'
      add(open, ['<', lnum, i + 1 >= end])
    elseif c ==# '{'
      # (Swift's { a in, Kotlin's { a ->: what follows is inside)
      add(open, ['{', lnum, strpart(text, i + 1) =~ Rest || !tags && strpart(text, i + 1) =~# '^[^{}]*\%(->\|\<in\|=>\)$'])
    elseif top ==# 'E'
      if c ==# '<'
        if text[i + 1] ==# '/'
          remove(open, -1)
          i = matchend(text, '>', i)
          if i < 0
            break
          endif
          continue
        endif
        if vue && strpart(text, i, 4) ==# '<!--'
          add(open, ['!', lnum, false])
          i += 3
        else
          add(open, [text[i + 1] ==# '>' ? 'E' : 'T', lnum, vue && strpart(text, i) =~ Void])
          i += 1
        endif
      endif
    elseif long && (strpart(text, i, 3) ==# '"""' || strpart(text, i, 3) ==# "'''")
      add(open, [strpart(text, i, 3), lnum, false])
      i += 3
      continue
    elseif c ==# "'" && long && &filetype ==# 'rust' && strpart(text, i) !~ '^''\%(\\[^'']\+\|\\''\|[^\\]\)'''
      # (a lifetime: &'a)
      i += 1
      continue
    elseif c ==# '"' && long && &filetype ==# 'rust'
      # (a string may go on for lines, r#"..."# with quotes in it)
      var hashes = matchstr(strpart(text, 0, i), '\<b\=r\zs#\+$')
      if hashes !=# '' && stridx(text, '"' .. hashes, i + 1) >= 0
        i = stridx(text, '"' .. hashes, i + 1) + 1 + len(hashes)
      else
        add(open, ['"' .. hashes, lnum, false])
        i += 1
      endif
      continue
    elseif c ==# '"' || c ==# "'"
      var close = matchend(text, c .. '\%(\\.\|[^\\' .. c .. ']\)*' .. c, i)
      if top ==# 'T' && close < 0
        add(open, [c, lnum, false])
      endif
      if close < 0
        break
      endif
      i = close
      continue
    elseif c ==# '/' && text[i + 1] ==# '*'
      add(open, ['*', lnum, false])
      i += 1
    elseif top ==# 'T'
      if c ==# '/' && text[i + 1] ==# '>'
        remove(open, -1)
        i += 1
      elseif c ==# '>' && open[-1][2]
        remove(open, -1)
      elseif c ==# '>'
        open[-1] = ['E', open[-1][1], false]
      elseif c ==# '<'
        # (its type: <List<string> ...)
        i = max([i, matchend(text, '^<[^<>]*>', i) - 1])
      endif
    elseif c ==# '/' && text[i + 1] ==# '/'
      break
    elseif c ==# '`'
      add(open, ['`', lnum, false])
    elseif c ==# '(' || c ==# '['
      add(open, [c, lnum, strpart(text, i + 1) =~ Rest])
    elseif c ==# ')' || c ==# ']' || c ==# '}'
      if !empty(open)
        remove(open, -1)
      endif
    elseif c ==# '/' || c ==# '<'
      # a regular expression or a tag, where a value can start; else a division, less than, a type
      if strpart(text, 0, i) =~# '\%(^\|[(\[{}>=?:&|,;!]\|\<\%(return\|default\|yield\|case\|else\)\)\s*$'
        if c ==# '/'
          i = max([i, matchend(text, '/\%(\\.\|\[\%(\\.\|[^]\\]\)*\]\|[^/\\[]\)\+/', i) - 1])
        elseif !tags
          # (a cast; no JSX there)
        elseif text[i + 1] ==# '>'
          add(open, ['E', lnum, false])
          i += 1
        elseif text[i + 1] =~ '[[:alpha:]_$]' && strpart(text, i) !~# '^<\w\+\%(\s\+extends\>\|\s*,\)'
          add(open, ['T', lnum, false])
        endif
      elseif c ==# '<' && i + 1 >= end && text[i - 1] !~ '\s'
        # (f<  with its types below; "a <" goes on as "a &&" does)
        add(open, ['<', lnum, true])
      endif
    endif
    i += 1
  endwhile
  return open
enddef

# (gg=G asks for each line in turn: read on from the last)
def ReadTo(start: number, lnum: number)
  var lines = getline(start, lnum - 1)
  var same = first == start && asked[0] == bufnr() ? min([len(read), len(lines)]) : 0
  if same > 0 && read[: same - 2] != lines[: same - 2]
    var most = same
    same = 0
    while same < most && trim(read[same]) ==# trim(lines[same])
      same += 1
    endwhile
  elseif same > 0 && trim(read[same - 1]) !=# trim(lines[same - 1])
    same -= 1
  endif
  if len(after) > same
    remove(after, same, -1)
  endif
  for n in range(same, len(lines) - 1)
    add(after, Read(trim(lines[n]), start + n, n > 0 ? after[n - 1] : []))
  endfor
  first = start
  read = lines
enddef

# the indent of the line before it of the same kind: the "?" of a ":", the "." of a "."
def Sibling(sign: string, start: number, at: number, p: number, depth: number): number
  var skip = 0
  for l in range(p, at + 1, -1)
    if len(after[l - start - 1]) == depth
      var c = matchstr(read[l - start], '^\s*?\=\zs\.\a\@=\|^\s*\zs[?:|&]')
      if sign ==# ':' && c ==# ':'
        skip += 1
      elseif c ==# (sign ==# ':' ? '?' : sign) && sign !=# '?'
        if skip == 0
          return indent(l)
        endif
        skip -= 1
      endif
    endif
  endfor
  return -1
enddef

# that of a ".a()" within brackets that begin in a line with more in it
def Dotted(start: number, at: number, p: number, depth: number, on: number): number
  var n = Sibling('.', start, at, p, depth)
  return n >= 0 ? n : indent(p) + (trim(read[p - start]) =~ '^[])}]' ? 0 : on)
enddef

# the indent of the "if" of an "else"
def If(start: number, at: number, p: number, depth: number, base: number): number
  var skip = 0
  for l in range(p, max([at, start]), -1)
    var text = read[l - start]
    if l > start && len(after[l - start - 1]) != depth && l != at
      continue
    elseif text =~# '\<if\>' && text !~# '\<if\>.*\<else\>'
      if skip == 0
        return indent(l)
      endif
      skip -= 1
    endif
    if text =~# '^\s*else\>'
      skip += 1
    endif
  endfor
  return base
enddef

# the byte after the last bracket a line leaves open
def OpenAt(line: string): number
  var text = line
  while text =~ '([^()]*)\|\[[^][]*\]'
    text = substitute(text, '([^()]*)\|\[[^][]*\]', (m) => repeat('x', strlen(m[0])), 'g')
  endwhile
  return max([strridx(text, '('), strridx(text, '[')]) + 1
enddef

# Objective-C: what is at the left, and "with: b" with its ":" under the one above (-1: neither)
def Message(line: string, start: number, at: number, p: number, kind: string, depth: number, before: string): number
  const Left = '^\%(@\%(interface\|end\|implementation\|protocol\|property\|synthesize\|dynamic\|optional\|required\|class\|import\)\>\|[-+]\s*(\)'
  var method = kind ==# '' && getline(Head(start, at, p, depth)) =~ '^[-+]\s*('
  if kind ==# '' && (line =~# Left || line !~ '^[:{]' && before =~# Left && before =~ '[;>[:alnum:]_)]$' && before !~ '^[-+]')
    return 0
  elseif kind ==# '' && !method && !(p > start && getline(p) =~ '^\s\+\w*:\S')
    return -1
  endif
  if kind ==# '' && before =~ '^[-+]\s*(.*\w:$' && line =~ '^('
    return 4
  elseif kind ==# '' && line =~ '^{' && p > start && before =~ '^(.*)' && read[p - start - 1] =~ '^[-+]\s*(.*\w:\s*$'
    return 0
  endif
  var label = matchstr(line, '^\w*\ze:')
  var above = getline(p)
  var colon = -1
  if line =~ '^\w*:' && line !~ '^\w*::'
    if p == at || kind ==# '' && above =~ '^[-+]'
      # (the first one after the bracket, not in one inside it)
      var from = kind ==# '[' ? OpenAt(above) : 0
      var text = strpart(above, 0, from) .. Blank(strpart(above, from))
      colon = match(text, '\w:', from)
      colon = colon < 0 ? -1 : colon + 1
    else
      colon = match(getline(p), '^\s*\w*\zs:')
      var l = p
      while colon < 0 && l > max([at, start])
        l -= 1
        colon = len(after[l - start - 1]) == depth ? match(getline(l), '^\s*\w*\zs:') : -1
      endwhile
      if colon < 0 && l == at
        return Message(line, start, at, at, kind, depth, before)
      endif
    endif
    if method
      colon = match(getline(Head(start, at, p, depth)), ':')
    endif
    if colon >= 0
      return max([colon - len(label), kind ==# '' ? 0 : indent(at) + shiftwidth()])
    endif
  elseif kind ==# '[' && before =~ ',$' && p == at && !(OpensLast(at, start, depth))
    var from = OpenAt(above)
    var last = matchend(Blank(strpart(above, from)), '.*\w:')
    return last < 0 ? -1 : from + last
  elseif kind ==# '[' && before =~ ',$' && p > at && len(after[p - start - 1]) == depth
    return indent(p)
  endif
  return -1
enddef
def OpensLast(at: number, start: number, depth: number): bool
  return after[at - start][depth - 1][2]
enddef
# what is in brackets and texts blanked
def Blank(line: string): string
  var text = substitute(line, '"\%(\\.\|[^"\\]\)*"', (m) => repeat('x', len(m[0])), 'g')
  while text =~ '([^()]*)\|\[[^][]*\]\|{[^{}]*}'
    text = substitute(text, '([^()]*)\|\[[^][]*\]\|{[^{}]*}', (m) => repeat('x', len(m[0])), 'g')
  endwhile
  return text
enddef

# the first line of the statement that ends in line p: "if (a &&", "class A" above ": B,"
def Head(start: number, at: number, p: number, depth: number): number
  var l = p
  while l > start && (depth == 0 || l > at + 1)
    if depth == 0 && &filetype =~# '^objc' && read[l - start] =~ '^\w*:[^:]\|^\s\+\w*:'
      l -= 1
      continue
    endif
    if len(after[l - start - 1]) > depth
      l = after[l - start - 1][depth][1]
    elseif trim(read[l - start]) =~# '^\%([:?&|.]\|->\|\%(where\|when\|throws\|extends\|implements\|permits\|returns\|is\|for\s\+[&[:upper:]].*\)\>\)' || read[l - start - 1] =~ '\%(,\|[^<>]=\|&&\|||\|\<where\)\s*$'
      l -= 1
    else
      break
    endif
  endwhile
  return l
enddef

# whether it is an "if (...)" or "else" alone, its statement on the next line
def Header(before: string): bool
  if before =~# '^\%(}\s*\)\?else$'
    return true
  endif
  var from = matchend(before, '\C^\%(}\s*\)\?\%(else\s\+\)\?\%(if\|for\|for\s\+await\|while\)\s*(')
  if from < 0 || before !~ ')$'
    return false
  endif
  var text = substitute(strpart(before, from), '\(["''`]\)\%(\\.\|\1\@!.\)*\1', '', 'g')
  var depth = 1
  for c in split(text, '\zs')
    if depth == 0
      return false
    endif
    depth += c ==# '(' ? 1 : c ==# ')' ? -1 : 0
  endfor
  return depth == 0
enddef

# what a line begins in: E in a tag's content (JSX), see Open (for comment.vim here)
export def Around(lnum: number): string
  if lnum < 2
    return ''
  endif
  Inside(lnum)
  return asked != [bufnr(), lnum] || empty(after) || empty(after[-1]) ? '' : after[-1][-1][0]
enddef

# the indent of a line by what it is in, -1 when that does not say
# (from: the first line of the code, in a <script>)
# a line without the comment at its end (// don't: a quote in it as well)
def Uncommented(text: string): string
  if stridx(text, '//') > 0
    var code = matchstr(text, '^\%("\%(\\.\|[^"\\]\)*"\|''\%(\\.\|[^''\\]\)*''\|`\%(\\.\|[^`\\]\)*`\|[^"''`/]\|/[/*]\@!\)\+')
    if strpart(text, len(code), 2) ==# '//' && code !~ '\%(^\|[(\[{=,:]\)\s*$' || strpart(text, len(code), 2) ==# '//' && code =~ '[(\[{=,:]\s\+$'
      return trim(code)
    endif
  endif
  return substitute(text, '\s*\%(//[^''"`]*\|/\*[^*]*\*/\)$', '', '')
enddef
# whether the lines of a comment have a * in front, by the first below its /*
def Starred(at: number, lnum: number): bool
  return at + 1 >= lnum || getline(at) =~ '^\s*/\*\*\=\s*\S' && getline(at) !~ '/\*!' && getline(at + 1) =~ '^\s*\*' || getline(at + 1) =~ '^\s\+\*'
enddef
# whether the line starts in a comment or a string: its text says nothing of where a block begins
def InText(lnum: number, col = 1): bool
  return indexof(synstack(lnum, col), (_, id) => synIDattr(id, 'name') =~? 'comment\|string') >= 0
enddef
export def Inside(lnum: number, from = 0): number
  if lnum < 2
    return -1
  endif
  # (the line after the last one asked for, as in gg=G, with nothing changed but that one's indent:
  # only that one is read. All of a function of 7000 lines each time took 20 s)
  vue = from > 0 && getline(from) =~ '^<template'
  tags = from > 0 ? vue : &filetype !=# 'typescript' && &filetype !~# Other
  long = from == 0 && &filetype =~# Other
  var Begin = &filetype =~# Other ? '\C^\%(\%(case\|default\|else\|catch\)\>\|\w\+:(\)\@!\%([[:alpha:]_@]\|[-+]\s*(\)' : Start
  var start = first
  var above = getline(lnum - 1)
  if asked == [bufnr(), lnum - 1] && b:changedtick - tick <= 1 && (from > 0 ? from == first : above !~# Begin || InText(lnum - 1))
        && !empty(read) && first + len(read) == lnum - 1 && (lnum == first + 1 || getline(lnum - 2) ==# read[-1])
    add(after, Read(trim(above), lnum - 1, after[-1]))
    add(read, above)
  else
    var view = getcurpos()
    cursor(lnum, 1)
    start = from > 0 ? from : search(Begin, 'bnW', max([1, lnum - 3000]), 0, () => InText(line('.')))
    setpos('.', view)
    if start == 0
      if lnum > 3000
        return -1
      endif
      start = 1
    endif
    ReadTo(start, lnum)
  endif
  asked = [bufnr(), lnum]
  tick = b:changedtick

  var line = trim(getline(lnum))
  var step = shiftwidth()
  # (Dart and Java go on two steps in)
  var on = &filetype ==# 'dart' || &filetype =~# '^\%(java\|kotlin\|objc\|objcpp\)$' && wide ? 2 * step : step
  var other = &filetype =~# Other
  # (a comment within a chain of .calls(): in line with the next of them)
  if line =~ '^//' && line !~ '^//[/!]'
    var next = nextnonblank(lnum + 1)
    while next > 0 && next < lnum + 30 && getline(next) =~ '^\s*//'
      next = nextnonblank(next + 1)
    endwhile
    if next > 0 && getline(next) =~# '^\s*\%(case\>.*\|default\s*\):' && !vimzip#blocks#Typing() && indent(next) == indent(lnum)
      line = trim(getline(next))
    elseif other && next > 0 && getline(next) =~ '^\s*\%(?\=\.\a\|&&\|||\|+ \|\%(private \|internal \|protected \)\?[gs]et\>\)'
      line = trim(getline(next))
    endif
  endif
  # the last line of code before it
  var p = lnum - 1
  while p > start && (trim(read[p - start]) =~ '^\%($\|//\|/\*\%(.*\*/\s*\S\)\@!\|\*\)' || &filetype =~# '^\%(cs\|objc\|objcpp\)$' && read[p - start] =~# Directive
      || other && !empty(after[p - start - 1]) && after[p - start - 1][-1][0] ==# '*' && read[p - start] !~ '\*/\s*\S')
    p -= 1
  endwhile
  var before = Uncommented(trim(read[p - start]))
  var open = after[-1]
  var [kind, at, last] = empty(open) ? ['', start, true] : open[-1]
  # (the end of a string of many lines: from the line it starts in)
  while other && p > start && !empty(after[p - start - 1]) && after[p - start - 1][-1][0] =~ '^["'']' && after[p - start - 1][-1][1] > at
    p = after[p - start - 1][-1][1]
  endwhile
  if p == start && kind ==# '' && &filetype =~# Other && trim(read[0]) =~ '^\%(/[/*]\|\*/\)'
    # (nothing but a comment above it)
    return indent(start)
  endif
  var opener = getline(at)
  if &filetype =~# '^objc' && (kind ==# '' || kind ==# '[' || kind ==# '(')
    var n = Message(line, start, at, p, kind, len(open), before)
    if n >= 0
      return n
    endif
  endif
  if kind ==# 'E'
    return indent(at) + (line =~ '^</' ? 0 : step)
  elseif kind ==# 'T'
    return indent(at) + (line =~ '^/\?>' ? 0 : step)
  elseif kind ==# '`'
    # (its text is not code: = leaves it)
    return vimzip#blocks#Typing() ? indent(prevnonblank(lnum - 1)) : vimzip#blocks#Same(lnum)
  elseif kind ==# '*'
    return &filetype !~# Other ? -1 : line =~ '^\*' && Starry(lnum, lnum - 1) ? indent(lnum) : line =~ '^\*' && Starred(at, lnum) ? indent(at) + 1
      : line =~ '^\*/' ? (!vimzip#blocks#Typing() && (indent(lnum) == indent(at) || indent(lnum) == indent(at) + 1) ? indent(lnum)
        : indent(at) + (indent(prevnonblank(lnum - 1)) == indent(at) + 1 ? 1 : 0)) : vimzip#blocks#Typing() ? indent(prevnonblank(lnum - 1)) : vimzip#blocks#Same(lnum)
  elseif len(kind) == 3 || kind =~ '^"' && &filetype ==# 'rust'
    # (a string's text: = leaves it)
    return vimzip#blocks#Typing() ? indent(prevnonblank(lnum - 1)) : vimzip#blocks#Same(lnum)
  elseif kind =~ '["''!]'
    # (what is in it by its brackets)
    return max([0, indent(p) + (trim(read[p - start]) =~ '[[({]$' ? step : 0) - (line =~ '^[])}]' ? step : 0)])
  elseif !last && &filetype ==# 'swift' && before =~ ',$' && line !~ '^[])}]'
    # (under the first argument)
    return p == at ? vimzip#field#Cells(strpart(opener, 0, OpenAt(opener))) : indent(p)
  elseif !last && &filetype ==# 'cs' && line =~ '^{' && before =~ '\%(=>\|)\|\w\)$'
    # (a function given to another, its { below)
    return indent(p)
  elseif !last && &filetype ==# 'dart' && before =~ ',$' && line !~ '^[])}]'
    return p == at && opener !~ '^\s*[[{]' ? indent(at) + on : indent(p)
  elseif !last
    return line =~ '^<\a' ? indent(at) + step : line =~ '^:' ? Sibling(':', start, at, p, len(open))
      : line =~ '^[])}]' ? indent(at) : before =~ '=>$' ? indent(p) + step
      : other && before !~ ',$' ? (p == at ? indent(at) + on : line =~ '^?\=\.\a' && before !~ '^?\=\.' ? Dotted(start, at, p, len(open), on) : indent(p))
      : before !~ ',$' ? -1 : p == at ? indent(at) + on : len(after[p - start - 1]) == len(open) ? indent(p) : -1
  endif
  # (after "? " and ": " prettier counts from the bracket, not from them)
  # (after a condition on several lines: from its first)
  var origin = at
  if at > start && opener !~ '^\s*[])}]' && len(after[at - start - 1]) >= len(open)
    origin = after[at - start - 1][len(open) - 1][1]
  endif
  # (class A(...) : B,  C {: from its first line)
  while other && kind ==# '{' && opener !~ '^\s*{' && origin > start && trim(read[origin - start - 1]) =~ ',$'
      && len(after[origin - start - 1]) == len(open) - 1 && (origin == start + 1 || len(after[origin - start - 2]) >= len(open) - 1)
    origin -= 1
  endwhile
  # (Java's "throws A {" and the like: from the first line of what they belong to)
  while &filetype =~# '^\%(java\|dart\|scala\)$' && kind ==# '{' && origin > start && (read[origin - start] =~# '^\s*\%(throws\|extends\|implements\|with\|on\)\>'
      || read[origin - start] =~ '^\s*\u.*(' && read[origin - start - 1] =~# Generic)
    origin -= 1
    if origin > start && len(after[origin - start - 1]) >= len(open)
      origin = after[origin - start - 1][len(open) - 1][1]
    endif
  endwhile
  # (class A(...) :  B() {: from the class)
  if &filetype ==# 'kotlin' && kind ==# '{' && origin > start && read[origin - start - 1] =~ '\%(\w\|)\|>\) \=:\s*$'
    origin = Head(start, at, origin - 1, len(open) - 1)
  endif
  if &filetype =~# '^objc' && kind ==# '{' && len(open) == 1
    # (a method over several lines: from its "-")
    origin = Head(start, start, opener =~ '^\s*{' && at > start ? prevnonblank(at - 1) : at, 0)
  elseif &filetype =~# '^objc' && kind ==# '{' && open[-2][0] ==# '[' && open[-2][1] < at
    # (a block given to a message: from the line of the message, or from its own where the file has it so)
    var body = nextnonblank(at + 1)
    if !(opener =~ '^\s*\w\+:' && indent(body) == indent(at) + step && (body < lnum || body == lnum && !vimzip#blocks#Typing()))
      origin = open[-2][1]
    endif
  endif
  var own = indent(origin) + (kind !=# '' && &filetype !=# 'rust' && origin == at && opener =~ '^\s*[?:|] ' ? (&expandtab ? 2 : step) : 0)
  # (a <- b match {: scalafmt counts from the b)
  if &filetype ==# 'scala' && opener =~ '^\s*\S.\{-}\s<-\s' && len(open) > 1 && open[-2][0] ==# '{' && read[open[-2][1] - start] =~# '\<for\s*{$'
    own = vimzip#field#Cells(matchstr(opener, '^\s*\S.\{-}\s<-\s\+'))
  endif
  # (its named arguments, f(a, {: in line with the first ones)
  if &filetype ==# 'dart' && opener =~ '^[^(]*, [[{]$'
    own -= step
  endif
  # (a constructor's "}) : a(": in line with what is after the ":")
  if &filetype ==# 'dart' && kind ==# '(' && opener =~ Super
    own += 3 * step
  elseif &filetype ==# 'dart' && kind ==# '{' && len(open) > 1 && open[-2][0] ==# '(' && open[-2][1] < at && indent(at) == indent(open[-2][1]) + 2 * step
    # (a function as the last argument, two steps in itself: its body one step from the call)
    own = indent(open[-2][1])
  elseif &filetype ==# 'dart' && kind ==# '(' && !vimzip#blocks#Typing() && p == at && indent(lnum) == own + 2 * step && line !~ '^)'
    return own + 2 * step
  endif
  if &filetype =~# '^\%(cs\|objc\|objcpp\)$' && line =~# '^#\s*\%(\%(end\)\?region\>\)\@!' && line =~# Directive && search('\C^\s\+#\s*if\>', 'nw') == 0
    return 0
  endif
  if line =~ '^[])}]' || kind ==# '<' && line =~ '^>'
    return kind ==# '' ? -1 : own
  endif
  if &filetype ==# 'java' && kind ==# '<' && opener =~# '^\s*\%(\l\+ \)*<$\|\<\%(class\|interface\|record\)\s.*<$'
    # (type parameters, below what they are of: 4 steps in)
    return p == at ? own + 2 * on : indent(p)
  endif
  var base = kind ==# '' ? indent(start) : own + (&filetype =~# '^\%(java\|kotlin\|objc\|objcpp\)$' && kind ==# '(' || &filetype =~# '^objc' && (kind ==# '<' || opener =~ '=\s*{$') ? on : step)
  # (Scala's parameters are two steps in)
  if &filetype ==# 'scala' && kind ==# '(' && wide && opener =~# '\<\%(class\|trait\|def\)\>.*($'
    base += step
  endif
  # (what is in an #if, where the file has it so)
  if &filetype ==# 'swift' && kind ==# '{' && hash
    for l in range(at + 1, p)
      base += read[l - start] =~# '^\s*#if\>' ? step : read[l - start] =~# '^\s*#endif\>' ? -step : 0
    endfor
    if line =~# '^#\%(else\|elseif\|endif\)\>'
      return base - step
    endif
  endif
  # (Swift's case is in line with its switch)
  if &filetype ==# 'swift' && kind ==# '{' && opener =~# '\<switch\>' && line =~# '^\%(case\|\%(@unknown \)\?default\)\>'
    return own
  endif
  if &filetype ==# 'scala' && kind ==# '{'
    # (what is in a case: a step in from it)
    for l in range(p, at + 1, -1)
      if read[l - start] =~# '^\s*case\s.*\%(=>\|\<if\>.*\)' && read[l - start] !~# '^\s*case\s\+\%(class\|object\)\>' && len(after[l - start - 1]) == len(open)
        if line =~# '^case\>'
          return indent(l)
        endif
        base = indent(l) + step
        break
      endif
    endfor
  endif
  # (its { below it)
  var owner = other && kind ==# '{' && opener =~ '^\s*{' && at > start ? read[Head(start, at, prevnonblank(at - 1), len(open) - 1) - start] : opener
  if kind ==# '{' && owner =~# (&filetype ==# 'swift' ? '\<switch\>' : '\<switch\s*(')
    const Case = '^\s*\%(case\>.*\|\%(@unknown \)\?default\s*\):'
    for l in range(p, at + 1, -1)
      if read[l - start] =~# Case && len(after[l - start - 1]) == len(open)
        if line =~# Case
          return indent(l)
        endif
        base = indent(l) + step
        if l == p && before =~ ':$'
          return base
        endif
        break
      endif
    endfor
  endif
  if p == at && kind !=# '' || line =~ '^<\a'
    return base
  elseif &filetype =~# '^\%(solidity\|java\|cs\|dart\)$' && before =~# '^return$'
    return indent(p) + on
  elseif !other && kind ==# '{' && before =~ '^\%([[:alnum:]_$]\+\|\([''"`]\).*\1\|\[.*\]\):$' && before !=# 'default:' && line !~# '^\%(for\|while\|do\|switch\|case\|default\)\>'
    # (a: with its value below)
    return indent(p) + step
  elseif &filetype ==# 'proto' && (before =~ '^"' && line =~ '^["\]]' || before =~ '\%(=\|\w\|"\)$' && line =~ '^["[[:digit:]]')
    # (a field that goes on: two steps in)
    return indent(p) + (before =~ '^"' ? 0 : 2 * step)
  elseif &filetype ==# 'rust' && line =~# '^where\>'
    return indent(Head(start, at, p, len(open)))
  elseif &filetype ==# 'rust' && before =~# '^where$'
    return indent(p) + step
  elseif &filetype ==# 'rust' && line =~ '^{' && p > start && read[p - start - 1] =~ '\w:$'
    # (trait A:  B + C  {)
    return indent(p - 1)
  elseif &filetype ==# 'rust' && kind !=# '' && (before =~ '^\..*,$' || line =~ '^&&\@!' && before =~ '[;}]$'
      || line =~ '^||\@!' && kind ==# '{' && opener =~# '\<match\>' && before !~ '=>$')
    # (a .chain() ended; &a as the value; A  | B of a match)
    return base
  elseif &filetype ==# 'rust' && line =~ '^\.' && before =~ '^[])}]'
    # (rustfmt: "}" and ".b()" in line)
    return indent(p)
  elseif &filetype ==# 'rust' && (line =~# '^for\>' && before =~# '^\%(unsafe \)\?impl\>[^{]*$' || before =~ '\w:$')
    return indent(p) + step
  elseif &filetype =~# '^\%(swift\|rust\)$' && line =~ '^->' && kind !=# '('
    # (what a function returns, on a line of its own)
    return indent(Head(start, at, p, len(open))) + step
  elseif &filetype ==# 'cs' && line =~# Query && before =~# Query
    return indent(p)
  elseif !other && before =~# '\sas$'
    # (x as  T)
    return indent(p) + step
  elseif &filetype ==# 'cs' && line =~# '^where\s'
    return indent(Head(start, at, p, len(open))) + step
  elseif &filetype ==# 'kotlin' && before =~ '\S \=:$' && before =~# '\<\%(class\|object\|constructor\|interface\)\>\|^)'
    # (class A(...) :  B())
    return indent(Head(start, at, p, len(open))) + on
  elseif &filetype ==# 'kotlin' && line =~ '^{' && before =~ '[^=!<>]=$'
    return indent(p) + step
  elseif other && line =~ '^{' && (before !~ '\%([;{}:,]\|->\)$' || &filetype ==# 'rust' && before =~ '\w: .*,$')
    # (a { on a line of its own: in line with what it belongs to)
    return indent(Head(start, at, p, len(open)))
  elseif other && &filetype !=# 'zig' && before =~# '^@[[:alnum:]_:.]\+\%(([^()]*)\)\?$'
    return indent(p)
  elseif &filetype ==# 'dart' && line =~# '^\%(extends\|with\|implements\|on\)\s' && kind ==# ''
    return indent(p) + (before =~# '^\%(extends\|with\|implements\|on\)\s' ? 0 : 2 * step)
  elseif &filetype ==# 'dart' && line =~ '^: ' && kind ==# '{' && before =~ ')$'
    # (a constructor's  : super(...))
    return indent(Head(start, at, p, len(open))) + 2 * step
  elseif &filetype ==# 'dart' && before =~ Super .. '.*,$'
    return indent(p) + matchend(before, Super)
  elseif &filetype ==# 'swift' && before =~# Cond .. '.*,$'
    # (2: one step in, else under the first condition)
    return indent(p) + (step == 2 ? 2 : len(matchstr(before, '^\%(}\s*else\s\+\)\?\w\+ ')))
  elseif other && line =~# '^else\>' && before !~ '}$'
    return If(start, at, p, len(open), base)
  elseif other && before =~# '^[^}]\+[^}[:space:]]\s*\<else$' && before !~# '\<if\>'
    # (Kotlin's  if (a)  b else  c)
    return indent(p)
  elseif &filetype ==# 'dart' && line =~ '^["'']' && before =~ '["'']$'
    # (a text in several parts)
    return indent(p) + (kind ==# '(' || before =~ '^["'']' ? 0 : on)
  elseif &filetype ==# 'scala' && line =~# '^\%(catch\|finally\)\>' && before =~# '^\%(try\|catch\)\s'
    return indent(p)
  elseif &filetype ==# 'scala' && line =~ '^: ' && before =~# '\<def\s'
    return indent(p) + step
  elseif &filetype ==# 'scala' && before =~ '^: .*\s=$'
    return indent(p)
  elseif &filetype ==# 'scala' && before =~# '\s\%([-+*/<>&|:!~^@%]\+\|orElse\|andThen\)$' && before !~ '\s<-$'
    # (an operator ends the line: the rest one step in, once)
    var q = prevnonblank(p - 1)
    return indent(p) + (q > at && read[q - start] =~# '\s\%([-+*/<>&|:!~^@%]\+\|orElse\|andThen\)$' ? 0 : step)
  elseif &filetype ==# 'scala' && line =~# '^\%(extends\|with\)\s'
    return before =~# '^\%(extends\|with\)\s' ? indent(p) : indent(Head(start, at, p, len(open))) + 2 * step
  elseif other && (before =~# '\<else$' || Header(matchstr(before, '\C\%(\<else\s\+\)\?\<\%(if\|for\|while\)\s*(.*$')))
    return indent(p) + step
  elseif other && before =~ ',$' && kind ==# '(' && !(&filetype ==# 'dart' && before =~ '^:')
    # (as the first line of the argument that ends here)
    var f = p
    while f > at + 1 && !(len(after[f - start - 1]) == len(open) && Uncommented(trim(read[f - start - 1])) =~ ',$')
      f -= 1
    endwhile
    return indent(f)
  elseif other && before =~ ',$'
    return kind ==# '' && (p == start || trim(read[p - start - 1]) !~ ',$' || len(after[p - start - 1]) != len(open)) ? indent(p) + step : indent(p) + (before =~ '^: ' ? 2 : 0)
  elseif &filetype ==# 'kotlin' && line =~# '^\%(private \|internal \|protected \)\?[gs]et\>' && before =~# '^\%(private \|internal \|protected \)\?[gs]et\>\|^}$'
    return indent(p)
  elseif &filetype ==# 'kotlin' && line =~# '^\%(private \|internal \|protected \)\?[gs]et\>' && before =~# '\<va[lr]\>'
    return indent(p) + step
  elseif &filetype ==# 'java' && line =~# '^\%(implements\|permits\|throws\)\>' && before =~# '^\%(extends\|implements\)\>'
    return indent(p)
  elseif &filetype ==# 'java' && before =~# Generic && line =~ '^\u'
    # (static <A, B>  Type name()
    return indent(p) + on
  elseif &filetype ==# 'java' && line =~# '^throws\>' && p > start && len(after[p - start - 1]) > len(open)
    # (after parameters on several lines)
    return indent(Head(start, at, p, len(open))) + on
  elseif &filetype ==# 'java' && (line =~# '^\%(throws\|extends\|implements\)\>' || before =~ '\%(\.\|->\)$')
    return indent(p) + on
  elseif &filetype ==# 'java' && line =~ '^[-+*/%<>=!&|]=\?\%(\s\|$\)'
    return indent(p) + (before =~ '^[-+*/%<>=!&|]=\?\s' ? 0 : on)
  elseif &filetype ==# 'java' && before =~ '^\w\+:$'
    return indent(p)
  elseif &filetype ==# 'scala' && before =~ '^\w\+\%(: [^=]*\)\? =>$' && p == at + 1 && kind ==# '{'
    return base
  elseif &filetype ==# 'dart' && line =~ '^\.\.'
    var f = p > start && len(after[p - start - 1]) > len(open) ? after[p - start - 1][len(open)][1] : p
    return read[f - start] =~ '^\s*\.\.' ? indent(f) : indent(p) + (kind ==# '{' ? step : on)
  elseif line =~ '^\%(?\|:\|?\=\.\%(\a\|$\)\||\|&\)'
    # (a "." alone: as it is typed)
    var n = Sibling(line =~ '^?\=\.\%(\a\|$\)' ? '.' : line[0], start, at, p, len(open))
    if n >= 0
      return n
    endif
    # (x =,  a,  .b(): a step in from the a)
    if other && &filetype !=# 'swift' && line =~ '^?\=\.' && prevnonblank(p - 1) >= start && read[max([0, prevnonblank(p - 1) - start])] =~ '[^=!<>]=$'
      return indent(p) + on
    endif
    return line =~ '^?\.\@!' && before !~ '^[])}.]' ? indent(p) + on : kind ==# '<' ? base : base + (line[0] ==# ':' ? step : on)
  elseif before =~ '\%(=>\|[^=!<>]=\)$'
    return indent(p) + on
  elseif before =~ '[;}]$' || kind !=# '' && before =~ ',$'
        && !(kind ==# '{' && opener =~# '\%()\|=>\|\<\%(else\|try\|do\|finally\)\)\s*{$')
    return base
  elseif &filetype ==# 'kotlin' && before =~ Going
    # (one step from the first, also behind "=" and "(")
    var q = prevnonblank(p - 1)
    return indent(p) + (q > at && read[q - start] =~ Going && len(after[p - start - 1]) == len(open) ? 0 : on)
  elseif before =~ Going
    if kind ==# '(' && opener =~# '\%(^\|[^[:alnum:]_$)\]>]\|\<\%(if\|while\|return\|switch\)\s*\)($'
      return base
    endif
    var q = prevnonblank(p - 1)
    return indent(p) + (q >= at && q > start && read[q - start] =~ '=>$' && q == p - 1 || q > at && (read[q - start] =~ Going && !(before =~ '\s[<>]$' && read[q - start] =~ '\%(&&\|||\)$') || read[q - start] =~# '\%(=>\|[=:]\|^\s*return\)$') ? 0 : on)
  elseif kind ==# '' || kind ==# '{'
    # a statement without its ";"
    if Header(before)
      return indent(p) + step
    elseif before =~ '\%([[:alnum:]_$''"`\])>]\|++\|--\)$' && line !~# '^\%(/[/*]\|!=\@!\)\@!\%([^[:alnum:]_$''"`@#]\|in\>\|instanceof\>\)'
          && !(before =~ '^[^])}].*)$' && p > start && len(after[p - start - 1]) > len(open)
            && getline(after[p - start - 1][len(open)][1]) =~# '^\s*\%(}\s*\)\?\%(else\s\+\)\?\%(if\|for\|while\)\>')
      return base
    endif
  endif
  # (nothing else can follow in these: a new statement)
  return !other || kind ==# '' ? -1 : before =~ '->$' ? indent(p) + step : base
enddef

export def Script(): number
  vimzip#blocks#Anew()
  var n = Inside(v:lnum)
  return n >= 0 ? n : &filetype =~# '^typescript' ? g:GetTypescriptIndent() : Javascript()
enddef

# CMake: vim's looks at the line before only, so after an if(...) on several lines, with brackets in
# it, all the rest of the file was one step off. Read command by command from the last one at column 1.
# What is open: [line, last on its line, the last line that began in it]
var c_open: list<list<any>> = []
# in a string, or a [[ ]] (what ends it)
var c_in = ''
# the last command read
var c_command = 0
var c_asked = [0, 0]
var c_tick = 0

def ReadCmake(lnum: number)
  var text = getline(lnum)
  if c_in ==# '' && text =~ '^\s*[^#[:space:]]'
    if empty(c_open)
      c_command = lnum
    elseif text !~ '^\s*)'
      c_open[-1][2] = lnum
    endif
  endif
  var i = 0
  while true
    if c_in ==# '"'
      i = match(text, '["\\]', i)
    elseif c_in !=# ''
      i = stridx(text, c_in, i)
    else
      i = match(text, '["()#[\\]', i)
    endif
    if i < 0
      return
    endif
    var c = strpart(text, i, 1)
    if c ==# '\'
      i += 1
    elseif c_in !=# ''
      i += len(c_in) - 1
      c_in = ''
    elseif c ==# '"'
      c_in = '"'
    elseif c ==# '[' || c ==# '#'
      if strpart(text, i) =~ '^#\?\[=*\['
        c_in = ']' .. matchstr(strpart(text, i), '^#\?\[\zs=*') .. ']'
        i += len(c_in) + (c ==# '#' ? 1 : 0) - 1
      elseif c ==# '#'
        return
      endif
    elseif c ==# '('
      add(c_open, [lnum, strpart(text, i + 1) =~ '^\s*\%(#.*\)\?$', 0])
    elseif !empty(c_open)
      remove(c_open, -1)
    endif
    i += 1
  endwhile
enddef

export def Cmake(): number
  vimzip#blocks#Anew()
  var lnum = v:lnum
  # (as in gg=G: read on)
  if c_asked != [bufnr(), lnum - 1] || b:changedtick - c_tick > 1
    var view = getcurpos()
    cursor(lnum, 1)
    var from = max([1, search('^\h\w*\s*(', 'bnW')])
    setpos('.', view)
    [c_open, c_in, c_command] = [[], '', 0]
    for l in range(from, max([from - 1, lnum - 2]))
      ReadCmake(l)
    endfor
  endif
  if lnum > 1
    ReadCmake(lnum - 1)
  endif
  [c_asked, c_tick] = [[bufnr(), lnum], b:changedtick]
  var line = getline(lnum)
  if c_in !=# ''
    return vimzip#blocks#Typing() ? indent(prevnonblank(lnum - 1)) : vimzip#blocks#Same(lnum)
  elseif !empty(c_open)
    var [at, last, begun] = c_open[-1]
    return line =~ '^\s*)' ? indent(at) : begun > 0 ? indent(begun) : indent(at) + shiftwidth()
  elseif c_command == 0
    return lnum == 1 ? 0 : indent(prevnonblank(lnum - 1))
  endif
  return max([0, indent(c_command)
    + (getline(c_command) =~? '^\s*\%(block\|if\|macro\|foreach\|else\|elseif\|while\|function\)\s*(' ? shiftwidth() : 0)
    - (line =~? '^\s*\%(end\%(block\|if\|foreach\|macro\|while\|function\)\|else\|elseif\)\>' ? shiftwidth() : 0)])
enddef

# C and C++: vim indents what is in a namespace, and public: and case by a step; most code does not,
# and each new line in it was off. As the file does it, or else as its .clang-format says, for a file
# with no 'cinoptions' set. (When the first line is indented, and again when the step is another.)
# (functions of their own, here and below, not lambdas with lines in { }: vim takes those, read as a key
# is typed, for a message to be read, and waited a second at the first o in a C file)
def Vote(votes: dict<dict<number>>, what: string, n: number)
  votes[what][n] = get(votes[what], n, 0) + 1
enddef
def Most(of: dict<number>): string
  var best = ''
  for [n, count] in items(of)
    if best ==# '' || count > of[best]
      best = n
    endif
  endfor
  return best
enddef
export def Cstyle()
  var was = get(b:, 'vimzip_cstyle', [0, ''])
  if was[0] == shiftwidth() || &l:cinoptions !=# was[1]
    return
  endif
  &l:cinoptions = ''
  var lines = getline(1, 3000)
  var step = shiftwidth()
  var Width = (l: string): number => vimzip#field#Cells(matchstr(l, '^\s*'))
  # votes: what the file does, and how often
  var votes: dict<dict<number>> = {N: {}, g: {}, ':': {}, '(': {}, W: {}, '+': {}, i: {}, b: {}}
  var scope = -1  # the column of the last class
  var end = len(lines)
  for i in range(end)
    var l = lines[i]
    if l !~ '\S' || l =~ '^\s*\%(//\|/\*\|\*\|#\)'
      continue
    endif
    var next = i + 1
    while next < end && next < i + 20 && lines[next] =~ '^\s*\%($\|//\|/\*\|\*\|#\)'
      next += 1
    endwhile
    if next >= end
      break
    endif
    if l =~# '^\s*\%(inline\s\+\)\?namespace\>[^;=()]*{\?\s*\%(//.*\)\?$'
      if l !~ '{' && lines[next] =~ '^\s*{\s*$'
        next += 1
        while next < end && lines[next] =~ '^\s*\%($\|//\|/\*\|\*\|#\)'
          next += 1
        endwhile
      endif
      if next < end && lines[next] !~ '^\s*}'
        Vote(votes, 'N', Width(lines[next]) > Width(l) ? 1 : 0)
      endif
    elseif l =~# '^\s*\%(template\s*<.*>\s*\)\?\%(class\|struct\)\>[^;]*$'
      scope = Width(l)
    elseif scope >= 0 && l =~# '^\s*\%(public\|protected\|private\)\s*:\%([^:]\|$\)' && Width(l) >= scope && Width(l) - scope <= 8
      Vote(votes, 'g', Width(l) - scope)
    elseif l =~# '^\s*switch\s*(.*{\s*$' && lines[next] =~# '^\s*\%(case\>\|default\>\)'
      Vote(votes, ':', Width(lines[next]) - Width(l))
    elseif l =~ '[^=!<>]=$' && lines[next] !~ '^\s*{'
      Vote(votes, '+', Width(lines[next]) - Width(l))
    elseif l =~ '^\s*\S.*)$' && lines[next] =~ '^\s*:\s*\w' && next == i + 1 && l !~ '?'
      Vote(votes, 'i', Width(lines[next]) - Width(l))
    elseif Braced(l) && l !~ '["'']' && lines[next] !~ '^\s*}'
      Vote(votes, 'b', Width(lines[next]) - Width(l))
    elseif l =~ '[(,]\s*$' && l =~ '(' && l !~ '["'']'
      if l =~ '($'
        if lines[next] !~ '^\s*)'
          Vote(votes, 'W', Width(lines[next]) - Width(l))
        endif
      else
        # the bracket it stops in
        var text = l
        while text =~ '([^()]*)'
          text = substitute(text, '([^()]*)', (m) => repeat('x', strlen(m[0])), 'g')
        endwhile
        if text =~ '('
          Vote(votes, '(', Width(lines[next]) == vimzip#field#Cells(strpart(text, 0, strridx(text, '(') + 1)) ? 1 : 0)
        endif
      endif
    endif
  endfor
  var style = ClangFormat()
  var does = {}
  for what in keys(votes)
    does[what] = Most(votes[what]) ?? get(style, what, '')
  endfor
  var options = []
  b:vimzip_braced = str2nr(does.b)
  b:vimzip_wrap = str2nr(does.W)
  b:vimzip_init = does.i ==# '' ? -1 : str2nr(does.i)
  if does.N ==# '0'
    add(options, 'N-s')
  endif
  if does.g !=# '' && str2nr(does.g) != step
    extend(options, ['g' .. does.g, 'h' .. max([0, step - str2nr(does.g)])])
  endif
  if does[':'] ==# '0'
    extend(options, [':0', 'l1'])
  endif
  if does['('] ==# '1'
    extend(options, ['(0', 'u0', 'W' .. (does.W !=# '' && str2nr(does.W) > 0 ? does.W : 2 * step), 'j1'])
  elseif str2nr(does.W) == step
    extend(options, ['(' .. does.W, 'u' .. does.W, 'U1', 'j1'])
  else
    # (a lambda's body from its line, not from the bracket it is in)
    extend(options, str2nr(does.W) == 2 * step ? ['u' .. does.W, 'j1'] : ['j1'])
  endif
  for [what, usual] in [['+', step], ['i', step]]
    if does[what] !=# '' && str2nr(does[what]) >= 0 && str2nr(does[what]) <= 8 && str2nr(does[what]) != usual
      add(options, what .. does[what])
    endif
  endfor
  &l:cinoptions = join(options, ',')
  b:vimzip_cstyle = [step, &l:cinoptions]
enddef

# a new file's step, in a project with a .clang-format (and no .editorconfig, which says it too)
export def ClangWidth()
  var style = ClangFormat()
  if !empty(style) && findfile('.editorconfig', vimzip#file#Up(expand('%:p:h'))) ==# ''
    &l:shiftwidth = str2nr(style.step)
    &l:softtabstop = &l:shiftwidth
    &l:expandtab = style.tabs ==# ''
  endif
enddef

# the same of the project's .clang-format
def ClangFormat(): dict<string>
  var file = findfile('.clang-format', vimzip#file#Up(expand('%:p:h')))
  if file ==# ''
    file = findfile('_clang-format', vimzip#file#Up(expand('%:p:h')))
  endif
  if file ==# '' || !filereadable(file)
    return {}
  endif
  var has: dict<string> = {}
  for l in readfile(file, '', 500)
    var m = matchlist(l, '^\s*\(BasedOnStyle\|NamespaceIndentation\|AccessModifierOffset\|IndentCaseLabels\|AlignAfterOpenBracket\|ContinuationIndentWidth\|ConstructorInitializerIndentWidth\|IndentWidth\|UseTab\)\s*:\s*[''"]\?\([-[:alnum:]]\+\)')
    if !empty(m) && !has_key(has, m[1])
      has[m[1]] = tolower(m[2])
    endif
  endfor
  var base = get(has, 'BasedOnStyle', 'llvm')
  var google = base ==# 'google' || base ==# 'chromium'
  var step = str2nr(get(has, 'IndentWidth', base ==# 'webkit' || base ==# 'microsoft' ? '4' : '2'))
  var offset = str2nr(get(has, 'AccessModifierOffset', google ? '-1' : base ==# 'webkit' ? '-4' : '-2'))
  return {
    step: string(step),
    tabs: get(has, 'UseTab', 'never') =~# '^\%(never\|false\)$' ? '' : '1',
    N: get(has, 'NamespaceIndentation', 'none') ==# 'none' ? '0' : '1',
    g: string(max([0, step + offset])),
    ':': get(has, 'IndentCaseLabels', google || base ==# 'mozilla' ? 'true' : 'false') ==# 'true' ? string(step) : '0',
    '(': get(has, 'AlignAfterOpenBracket', base ==# 'webkit' ? 'dontalign' : 'align') =~# '^\%(align\|true\)$' ? '1' : '0',
    W: get(has, 'ContinuationIndentWidth', '4'),
    '+': get(has, 'ContinuationIndentWidth', '4'),
    i: get(has, 'ConstructorInitializerIndentWidth', '4'),
  }
enddef

# a line of a macro alone (Q_OBJECT, X_NAMESPACE_BEGIN) or of a template<...> ends there: vim took the next line for the rest
# of it, one step in, and with gg=G all after
# (return {, T a{, f(T{, a = {: a value, not a block)
def Braced(text: string): bool
  if text !~ '{$' || text =~# '\C^\s*\%(}\s*\)\=\%(else\|do\|try\|namespace\|class\|struct\|union\|enum\|extern\|public\|private\)\>'
    return false
  endif
  var head = strpart(text, 0, len(text) - 1)
  return head =~# '\%(\<return\|[^=!<>]=\)\s*[[:alnum:]_:<>, ]*$' || head =~ '[[:alnum:]_>(,]$'
enddef
# whether the * a comment's line begins with may be where it is: in line with the /* or a column on
def Starry(lnum: number, p: number): bool
  if vimzip#blocks#Typing()
    return false
  endif
  return getline(p) =~ '^\s*\*' ? indent(p) == indent(lnum) : getline(p) =~ '^\s*/\*' && (indent(lnum) == indent(p) || indent(lnum) == indent(p) + 1)
enddef
def Macro(p: number): bool
  var l = p
  while l > 1 && getline(l - 1) =~ '\\$'
    l -= 1
  endwhile
  return getline(l) =~# '^\s*#\s*define\>'
enddef
# the line of the { its first } closes
def At(lnum: number): number
  var view = getcurpos()
  cursor(lnum, stridx(getline(lnum), '}') + 1)
  var at = searchpair('{', '', '}', 'bnW', () => InText(line('.'), col('.')), max([1, lnum - 500]), 50)
  setpos('.', view)
  return at
enddef
# the line of the ( its first ) closes, when that ends with it
def Opener(lnum: number): number
  var view = getcurpos()
  cursor(lnum, stridx(getline(lnum), ')') + 1)
  var at = searchpair('(', '', ')', 'bnW', () => InText(line('.'), col('.')), max([1, lnum - 500]), 50)
  setpos('.', view)
  return at > 0 && getline(at) =~ '(\s*$' ? at : 0
enddef
def Raw(lnum: number): bool
  return indexof(synstack(lnum, 1), (_, id) => synIDattr(id, 'name') =~# 'RawString$') >= 0
enddef
export def C(): number
  vimzip#blocks#Anew()
  Cstyle()
  var p = prevnonblank(v:lnum - 1)
  if p > 0 && &filetype !=# 'c' && getline(v:lnum) !~ '^\S' && Raw(v:lnum) || p > 0 && Raw(v:lnum)
    # (the text of an R"(...)")
    return vimzip#blocks#Typing() ? -1 : vimzip#blocks#Same(v:lnum)
  elseif p > 0 && getline(v:lnum) =~ '^\s*\*' && InText(v:lnum) && Starry(v:lnum, p)
    return indent(v:lnum)
  elseif p > 0 && p == v:lnum - 1 && getline(p) =~ '\\$' && !vimzip#blocks#Typing() && Macro(p)
    # (a #define on several lines: as it is)
    return vimzip#blocks#Same(v:lnum)
  elseif p > 0 && getline(p) =~ '[^[:blank:](]\s*($' && vimzip#blocks#Typing() && get(b:, 'vimzip_wrap', 0) == 0
    return indent(p) + (getline(v:lnum) =~ '^\s*)' ? 0 : shiftwidth())
  elseif p > 0 && getline(v:lnum) =~ '^\s*)' && Opener(v:lnum) > 0
    return indent(Opener(v:lnum))
  elseif p > 0 && getline(p) =~# '^\s*case\s.*::.*:\s*{$' && getline(v:lnum) !~ '^\s*}'
    return indent(p) + shiftwidth()
  elseif p > 0 && getline(p) =~# '^\s*\%(\%(static\|inline\|extern\|constexpr\)\s*\)\+$' && getline(v:lnum) =~ '^\s*\%(\h\|$\)'
    return indent(p)
  elseif p > 0 && !vimzip#blocks#Typing() && getline(v:lnum) =~ '^\s*\%(\.\|->\)\h' && indent(v:lnum) == matchend(getline(p), '\C^\s*\%([^=]*[^=!<>]=\|return\)\s\+') + 4
    # (clang-format's: from what the ".a()" is called on)
    return indent(v:lnum)
  elseif p > 0 && !vimzip#blocks#Typing() && getline(v:lnum) =~ '^\s*\%(\.\|->\)\h' && getline(p) =~ '^\s*\%(\.\|->\)\h.*)$' && getline(p) !~ '{$'
    return indent(p)
  elseif p > 0 && getline(p) =~ ');$' && Raw(p)
    # (after such a text: from the line it begins in)
    var view = getcurpos()
    cursor(p, len(getline(p)) - 1)
    var at = searchpair('(', '', ')', 'bnW', () => InText(line('.'), col('.')), max([1, p - 500]), 50)
    setpos('.', view)
    return at > 0 ? indent(at) : cindent(v:lnum)
  elseif p > 0 && getline(v:lnum) =~ '^\s*}' && At(v:lnum) > 0 && getline(At(v:lnum)) =~# '^\s*case\s.*::.*{$'
    return indent(At(v:lnum))
  elseif p > 0 && getline(p) =~ '^\s*: \h.*{}$' && get(b:, 'vimzip_init', -1) >= 0
    return max([0, indent(p) - b:vimzip_init])
  elseif p > 0 && getline(v:lnum) =~# '^\s*\%(case\>.*::\|default\s*:\)' && getline(p) =~ '^\s*}$'
    var view = getcurpos()
    cursor(p, 1)
    var at = searchpair('{', '', '}', 'bnW', () => InText(line('.'), col('.')), max([1, p - 500]), 50)
    setpos('.', view)
    if at > 0 && getline(at) =~# '^\s*case\>'
      return indent(at)
    endif
  elseif p > 0 && (get(b:, 'vimzip_braced', 0) > 0 || get(b:, 'vimzip_wrap', 0) > 0) && getline(v:lnum) !~ '^\s*[]})]' && getline(p) =~ '[{(,]$'
    if get(b:, 'vimzip_braced', 0) > 0 && Braced(getline(p))
      return indent(p) + b:vimzip_braced
    elseif get(b:, 'vimzip_wrap', 0) > 0 && getline(p) =~ '($'
      return indent(p) + b:vimzip_wrap
    elseif getline(p) =~ ',$'
      var view = getcurpos()
      cursor(v:lnum, 1)
      var [at, col] = searchpairpos('[[({]', '', '[])}]', 'bnW', () => InText(line('.'), col('.')), max([1, p - 300]), 50)
      setpos('.', view)
      if at > 0 && at < p && col == len(getline(at)) && (getline(at) =~ '($' || Braced(getline(at)))
        return indent(nextnonblank(at + 1))
      elseif at > 0 && getline(at)[col - 1] ==# '{' && strpart(getline(at), col) =~ '^\.\h' && get(b:, 'vimzip_braced', 0) > 0
        # ({.a = 1,  .b = 2)
        return vimzip#field#Cells(strpart(getline(at), 0, col))
      endif
    endif
  elseif p > 0 && getline(v:lnum) =~ '^\s*:\s*\h[[:alnum:]_:<>, ]*[({]' && getline(p) =~# ')\s*\%(noexcept\)\=$' && getline(p) !~ '?' && get(b:, 'vimzip_init', -1) >= 0
    # (a constructor's first member: from where its name is. In a namespace vim took N- twice)
    var view = getcurpos()
    cursor(p, len(matchstr(getline(p), '.*)')))
    var at = searchpair('(', '', ')', 'bnW', () => InText(line('.'), col('.')), max([1, p - 300]), 50)
    setpos('.', view)
    return indent(at > 0 ? at : p) + b:vimzip_init
  elseif p > 0 && getline(p) =~ '^\s*: \h.*[)}],$' && getline(v:lnum) =~ '^\s*\h' && get(b:, 'vimzip_init', -1) >= 0
    return indent(p) + 2
  elseif p > 0 && getline(p) =~# '^\s*using\s\+\h\w*\s*=\%(\s*[[:alnum:]_:]\+<\)\=$'
    return indent(p) + 2 * shiftwidth()
  elseif p > 0 && getline(v:lnum) =~ '^\s*\h[[:alnum:]_:~]*(.*[^;]$' && p == v:lnum - 1 && getline(p) =~# '^\s*\%(\h[[:alnum:]_:<>, ]*[[:alnum:]_>]\)[ *&]*$'
      && getline(p) !~# '\<\%(return\|else\|do\|try\|throw\)\>' && getline(prevnonblank(p - 1)) =~ '[;{}/]\s*$\|^\s*\%($\|#\|//\)'
    # (the type a function returns on a line of its own)
    return indent(p)
  endif
  if p > 0 && getline(p) =~# '^\s*template\s*<.*>\s*$' && getline(v:lnum) =~# '^\s*\%(\a\|$\)'
    return indent(p)
  elseif p > 0 && getline(p) =~# '^\s*[A-Z][A-Z0-9]*_[A-Z0-9_]*\%(([^()]*)\)\?\s*\%(//.*\)\?$'
        && getline(v:lnum) !~# '^\s*\%([]{}).,:?&|#<>=*/+-]\|\%(public\|protected\|private\|case\|default\)\>\)'
    var q = prevnonblank(p - 1)
    if q == 0 || getline(q) =~ '\%([;{}>"/]\|[^:]:\)\s*$' || q < p - 1 || getline(q) =~ '^\s*\%(#\|//\)'
      return indent(p)
    endif
  endif
  return cindent(v:lnum)
enddef

# Python: what is in a string stays as it is
export def Python(): number
  vimzip#blocks#Anew()
  var n = python#GetIndent(v:lnum)
  return n < 0 && !vimzip#blocks#Typing() ? vimzip#blocks#Same(v:lnum) : n
enddef

# HTML: vim's put the line after </script> or </style> at column 1 and the style's rules too, and
# did not indent TypeScript. In Vue's files script and style are at the tag's own column.
export def Html(): number
  vimzip#blocks#Anew()
  var n = HtmlLine()
  # (in a <pre>)
  return n < 0 && !vimzip#blocks#Typing() ? vimzip#blocks#Same(v:lnum) : n
enddef
def HtmlLine(): number
  var lnum = v:lnum
  var line = trim(getline(lnum))
  var p = prevnonblank(lnum - 1)
  var view = getcurpos()
  cursor(lnum, 1)
  var at = search('\c<\%(script\|style\)\>[^>]*>\s*$\|</\%(script\|style\)>', 'bnW')
  setpos('.', view)
  if at == 0
    return &filetype ==# 'vue' ? Template(lnum) : g:HtmlIndent()
  endif
  var tag = getline(at)
  if tag =~ '\c</\%(script\|style\)>'
    # (in Vue's <template>, its components as well: vim knows HTML's tags only)
    if &filetype ==# 'vue'
      return Template(lnum)
    endif
    # (in line with it, but for the end of what it is in)
    return at != p || tag !~ '\c^\s*</' ? g:HtmlIndent() : max([0, indent(p) - (line =~ '^</' ? shiftwidth() : 0)])
  elseif line =~ '\c^</\%(script\|style\)>'
    return indent(at)
  elseif p == at
    return indent(at) + (&filetype ==# 'vue' ? 0 : shiftwidth())
  elseif tag =~ '\c<script'
    var n = Inside(lnum, nextnonblank(at + 1))
    return n >= 0 ? n : indent(p)
  endif
  return Rules(p, at, line)
enddef

# what is in a <style> that begins in line at, by the line p above it
export def Rules(p: number, at: number, line: string): number
  var before = trim(substitute(getline(p), '/\*.\{-}\*/', '', 'g'))
  if before =~ '^[^/].*\*/$\|^\*/$'
    # (after a comment: in line with its /*)
    var from = p
    while from > at && getline(from) !~ '/\*'
      from -= 1
    endwhile
    return from > at && getline(from) =~ '^\s*/\*' ? indent(from) : indent(p)
  elseif before =~ '^\*' && before !~ '[{,]$'
    return indent(p)
  elseif before =~ '^/\*' && before !~ '\*/'
    return indent(p) + (line =~ '^\*' ? 1 : 0)
  elseif before =~ '^[[:alnum:]-]\+:$'
    # (its value on the lines below)
    return indent(p) + shiftwidth()
  endif
  # (after such a value: from its first line)
  var l = p
  while before =~ ';$' && l - 1 > at && getline(l - 1) =~ '[:,]\s*$' && indent(l - 1) <= indent(l)
    l -= 1
  endwhile
  return max([0, indent(l) + (before =~ '{$' ? shiftwidth() : 0) - (line =~ '^}' ? shiftwidth() : 0)])
enddef

def Template(lnum: number): number
  var view = getcurpos()
  cursor(lnum, 1)
  var at = search('^</\?template\>', 'bnW')
  setpos('.', view)
  var n = at == 0 || getline(at) =~ '^</' || getline(lnum) =~ '^\s*</template>' && getline(lnum) =~ '^<' ? -1 : Inside(lnum, at)
  return n >= 0 ? n : g:HtmlIndent()
enddef

# <head> and <body> in line with <html> where the file has them so
export def HtmlTags()
  if match(getline(1, 50), '\c^<html\>') >= 0 && match(getline(1, 200), '\c^<\%(head\|body\)\>') >= 0
    b:html_indent_autotags = 'html'
    call('g:HtmlIndent_CheckUserSettings', [])
  endif
enddef

# Kotlin, Swift, Dart, Scala, Java: vim's count the last line's brackets at most
var hash = false
var plain = false
var wide = true
export def Braces(): number
  vimzip#blocks#Anew()
  # (Scala 3 without braces; Swift with what is in an #if one step in)
  if asked != [bufnr(), v:lnum - 1]
    if &filetype ==# 'scala'
      # (parameters 4 in where the step is 2, unless the file's first are not)
      var def = search('\C\<\%(class\|def\)\>.*($', 'nw')
      wide = shiftwidth() == 2 && (def == 0 || nextnonblank(def + 1) == v:lnum || indent(nextnonblank(def + 1)) - indent(def) != 2)
    endif
    plain = &filetype ==# 'scala' && search('\C^\s*\%(extension\|given\|end\)\s\|\%(^\s*\%(class\|trait\|object\|enum\)\>.*:\|\<then\)$', 'nw') > 0
    hash = &filetype ==# 'swift' && search('\C^\(\s*\)#if\>.*\n\1\s', 'nw') > 0
  endif
  if &filetype ==# 'scala' && vimzip#blocks#Typing() && v:lnum > 1 && (getline(v:lnum) !~ '\S' || getline(v:lnum) =~# '^\s*case$' && getline(v:lnum - 1) =~# '\<match$')
      && getline(v:lnum - 1) =~# '^\s*\%(case \|sealed \|abstract \)*\%(class\|trait\|object\|enum\|given\|extension\)\>.*:$\|\<\%(then\|do\|match\|else\|try\|finally\|yield\)$'
    return indent(v:lnum - 1) + shiftwidth()
  endif
  if asked != [bufnr(), v:lnum - 1] && &filetype =~# '^\%(kotlin\|objc\|objcpp\)$'
    # (as the file's first "f(" or "a =" with the rest below it)
    var open = search('\C^\s*[^/*[:space:]].*\%(($\|[^=!<>]=$\)', 'nw')
    wide = open > 0 && nextnonblank(open + 1) != v:lnum && indent(nextnonblank(open + 1)) - indent(open) == 2 * shiftwidth()
  endif
  if asked != [bufnr(), v:lnum - 1] && &filetype ==# 'java'
    # (one step in, where the file's first ".a()" is, or its first "extends")
    var dot = search('^\s*\.\a', 'nw')
    if dot < 2
      dot = search('\C^\s\+\%(extends\|implements\|throws\)\>', 'nw')
    endif
    wide = dot < 2 || indent(dot) - indent(prevnonblank(dot - 1)) != shiftwidth()
  endif
  var n = plain ? -1 : Inside(v:lnum)
  return n >= 0 ? n : v:lnum < 2 ? 0 : b:vimzip_own_indent !=# '' ? eval(b:vimzip_own_indent)
    : getline(v:lnum) =~ '^\s*\*' ? cindent(v:lnum) : indent(prevnonblank(v:lnum - 1))
enddef

# Elixir: vim has none
const Tokens = '\C\<\%(do\|end\)\>:\@!\|\<fn\>\|[][(){}]'
# a text on several lines
const Quotes = '\%("""\|' .. "'''" .. '\)'
# as read last: the lines, after each the lines of what is open and that of an open """ (0: none)
var e_read: list<string> = []
var e_open: list<list<number>> = []
var e_doc: list<number> = []
var e_buf = 0

def Bare(line: string): string
  var text = substitute(line, '\\.\|\w\@<!?[][(){}"#]', '', 'g')
  text = substitute(text, '"[^"]*"', '""', 'g')
  return trim(substitute(text, '#{\@!.*$', '', ''))
enddef

def ReadElixir(lnum: number)
  var lines = getline(1, lnum)
  var same = e_buf == bufnr() ? min([len(e_read), lnum]) : 0
  if same > 0 && e_read[: same - 1] != lines[: same - 1]
    var most = same
    same = 0
    while same < most && (e_read[same] ==# lines[same] || trim(e_read[same]) ==# trim(lines[same]))
      same += 1
    endwhile
  endif
  if len(e_open) > same
    remove(e_open, same, -1)
    remove(e_doc, same, -1)
  endif
  for n in range(same, lnum - 1)
    var open = n > 0 ? copy(e_open[n - 1]) : []
    var doc = n > 0 ? e_doc[n - 1] : 0
    var text = lines[n]
    if doc > 0
      doc = text =~ '^\s*' .. Quotes ? 0 : doc
      text = doc > 0 ? '' : substitute(text, '^\s*' .. Quotes, '', '')
    elseif text =~ '^[^#]*' .. Quotes .. '$'
      doc = n + 1
      text = strpart(text, 0, len(text) - 3)
    endif
    var found: list<string> = []
    substitute(Bare(text), Tokens, (m) => add(found, m[0])[-1], 'g')
    for t in found
      if t !~# '^\%(end\|[])}]\)$'
        add(open, n + 1)
      elseif !empty(open)
        remove(open, -1)
      endif
    endfor
    add(e_open, open)
    add(e_doc, doc)
  endfor
  e_read = lines
  e_buf = bufnr()
enddef

# the first line of what ends at a line
def ElixirFirst(lnum: number, inside = -1): number
  var depth = inside < 0 ? len(e_open[lnum - 1]) : inside
  var q = lnum
  while q > 1
    if e_doc[q - 2] > 0
      q = e_doc[q - 2]
    elseif len(e_open[q - 2]) > depth
      q = e_open[q - 2][depth]
    else
      break
    endif
  endwhile
  return q
enddef

const Goes = '\C\%(\%([^|]|\@!\|^\)=\|<-\|&&\|||\|<>\|++\|::\|\<and\|\<or\|\<\w\+:\|,\)$'
const Alone = '\C^\%(else\|rescue\|catch\|after\)$'

# the line that line l goes on from
def From(l: number, at: number, block: bool): number
  var above = prevnonblank(l - 1)
  return above > at && getline(l) =~# '^\s*\%(when\>\||\s\)' ? above : above > at && Bare(getline(above)) =~ Goes && (block || Bare(getline(above)) !~ ',$') ? above : 0
enddef

export def Elixir(): number
  var step = shiftwidth()
  var p = prevnonblank(v:lnum - 1)
  if p == 0
    return 0
  endif
  ReadElixir(v:lnum - 1)
  var line = trim(getline(v:lnum))
  # (the bracket that had closed itself)
  if exists('b:vimzip_break') && line =~ '^[])}]'
    line = ''
  endif
  if e_doc[-1] > 0
    # (a """ text: as it is, its end in line with its first)
    return line =~ '^' .. Quotes ? indent(e_doc[-1]) : vimzip#blocks#Typing() ? indent(p) : indent(v:lnum)
  endif
  var open = e_open[-1]
  var at = empty(open) ? 0 : open[-1]
  while p > at && p > 1 && getline(p) =~ '^\s*#'
    p = prevnonblank(p - 1)
  endwhile
  # the line that what is open began in: with a <- b,  c <- d do
  var begin = at
  while begin > 1
    begin = ElixirFirst(begin, len(open) - 1)
    var above = prevnonblank(begin - 1)
    if above == 0 || Bare(getline(at)) !~# '\<do$' || Bare(getline(above)) !~# '\%(,\|&&\|||\|\<and\|\<or\)$' && getline(begin) !~# '^\s*when\>' || len(e_open[above - 1]) != len(open) - 1
      break
    endif
    begin = above
  endwhile
  var opener = at == 0 ? '' : Bare(getline(at))
  # (@doc a: [, @type t :: %{ and def f(: under the a, t and f)
  var under = opener =~# '^\%(@\w\+\|def\w*\) \%(\w\+: [[({]\|.*:: .*[[({]\|\w\+[?!]\?(\)$' ? len(matchstr(opener, '^@\?\w\+ ')) : 0
  if line =~# '^\%(\%(end\|else\|rescue\|catch\|after\)\>:\@!\|[])}]\)'
    return at == 0 ? 0 : indent(begin) + under
  endif
  var block = at == 0 || opener =~# '\%(\<do\|->\|\<fn\)$'
  var before = Bare(getline(p))
  if at == p || block && at > 0 && Bare(line) =~ '\%(^\|\s\)->' && line !~# '\<fn\>'
    return indent(begin) + step + under
  elseif before =~ '->$' || before =~ Alone
    return indent(p) + step
  endif
  var q = ElixirFirst(p)
  if line =~ '^|>' || before =~ '^|>'
    return indent(q)
  endif
  if line =~# '^when\>'
    return indent(q) + (before =~ '^@' ? len(matchstr(before, '^@\w\+ ')) : 2 * step)
  endif
  if line =~ '^|\%(\s\|$\)'
    return indent(q) + (before =~ '^|\s' || From(q, at, block) > 0 ? 0 : len(matchstr(before, '^@\w\+ ')) + step)
  endif
  if before =~ Goes && (block || before !~ ',$')
    # (@spec f(a) ::)
    # (a || raise B, c: two steps)
    var from = From(q, at, block)
    return indent(q) + (from > 0 && (before !~ ',$' || Bare(getline(from)) =~ ',$') && before !~ ':$' ? 0 : before =~ '^@\w\+ .*::$' ? len(matchstr(before, '^@\w\+ ')) + step
      : Bare(getline(q)) =~# '^\%(with\|for\|defstruct\) ' ? len(matchstr(getline(q), '\w\+ ')) : step)
  endif
  while From(q, at, block) > 0
    q = ElixirFirst(From(q, at, block))
  endwhile
  return indent(q)
enddef

# Ruby: vim's put what follows a text or a regular expression on several lines under that, and the
# lines of a comment by what they say; methods one step below their "private" (as Rails has them) lost it
export def Ruby(own: string): number
  vimzip#blocks#Anew()
  var lnum = v:lnum
  var p = prevnonblank(lnum - 1)
  if p == 0
    return 0
  endif
  var line = trim(getline(lnum))
  if line =~ '^#' && getline(p) =~ '^\s*#' && !Within(lnum)
    return indent(p)
  elseif Within(lnum) && Kind(lnum) =~# 'ruby\%(Regexp\|Heredoc\|String\)\>' && line !~ '^[/"''`)}\]]\|^\u\+$'
    return vimzip#blocks#Typing() ? -1 : vimzip#blocks#Same(lnum)
  elseif line =~ '^#' && !vimzip#blocks#Typing()
    # (above a "when" or "else": in line with it or with what is above)
    var next = nextnonblank(lnum + 1)
    while next > 0 && getline(next) =~ '^\s*#'
      next = nextnonblank(next + 1)
    endwhile
    if getline(next) =~# '^\s*\%(when\|in\|else\|elsif\|rescue\|ensure\)\>' && indent(next) == indent(lnum) && indent(lnum) <= indent(p)
      return indent(lnum)
    endif
  endif
  # (the last line of code)
  var code = p
  while code > 1 && getline(code) =~ '^\s*\%(#\|$\)' && !Within(code)
    code -= 1
  endwhile
  var above = getline(code)
  if Within(code) && line !~# '^\%(end\|else\|elsif\|when\|in\|rescue\|ensure\)\>\|^[])}.&|]' && above =~ '[])}/|"'']\w*\%(\.freeze\)\=$'
    var from = code
    while from > 1 && (Within(from) || getline(from) ==# '')
      from -= 1
    endwhile
    if getline(from) =~ '^\s*[[:alnum:]_:@.]\+ \%(||\)\==\s'
      return indent(from)
    endif
  endif
  Styles(lnum)
  if line =~ '^\S' && above =~# '^\s*\%(private\|protected\|public\)\s*\%(#.*\)\=$' && below
    return indent(code) + shiftwidth()
  elseif line =~ '^["'']' && above =~ '["'']\s*\\$'
    # ("a" \  "b")
    if above =~ '^\s*["'']'
      return indent(code)
    elseif !vimzip#blocks#Typing() && indent(lnum) == match(above, '["'']')
      return indent(lnum)
    endif
  elseif above =~ '\%(&&\|||\)$' && !vimzip#blocks#Typing() && indent(lnum) > indent(code)
      && indent(lnum) == matchend(above, '\C^\s*\%(\%(next\|return\|break\|elsif\)\s\)\=\%(if\|unless\|while\|until\|(\)\s*\|^\s*\%(elsif\|return\)\s')
    # (under the first condition)
    return indent(lnum)
  endif
  var style = g:ruby_indent_assignment_style
  try
    g:ruby_indent_assignment_style = hanging ? 'hanging' : style
    return eval(own)
  catch /^Vim\%((\a\+)\)\=:E121:/
    # (an "end" vim's finds no beginning of)
    return vimzip#blocks#Typing() ? max([0, indent(code) - shiftwidth()]) : indent(lnum)
  finally
    g:ruby_indent_assignment_style = style
  endtry
enddef
def Kind(lnum: number): string
  return join(map(synstack(lnum, 1), (_, id) => synIDattr(id, 'name')))
enddef
# whether a line of Ruby starts in a text, a %w[] or a regular expression (its first line does not)
def Within(lnum: number): bool
  return getline(lnum) !~ '^\S' && Kind(lnum) =~# 'ruby\%(String\|Regexp\|Heredoc\|Symbol\|PercentStringArray\|PercentSymbolArray\)'
enddef
# how the file has it: methods a step below their "private"; what is in an x = if under the "if"
var below = false
var hanging = false
var styles = [0, 0]
def Styles(lnum: number)
  if styles != [bufnr(), lnum - 1]
    var at = search('\C^\s*\%(private\|protected\)\s*\%(#.*\)\=\n\%(\s*\n\)*\s*\S', 'nw')
    below = at > 0 && nextnonblank(at + 1) != lnum ? indent(nextnonblank(at + 1)) > indent(at) : at > 0 && !vimzip#blocks#Typing() && indent(lnum) > indent(at)
    at = search('\C^\s*[[:alnum:]_@.]\+ \%(||\)\== \%(if\|unless\|case\|begin\)\>.*\n\s*\S', 'nw')
    hanging = at > 0 && indent(nextnonblank(at + 1)) >= matchend(getline(at), '\%(||\)\== ')
  endif
  styles = [bufnr(), lnum]
enddef

# PHP: vim's takes no step after ") ) {" or "default:" below a "case", and moves the text of a string
export def Php(): number
  vimzip#blocks#Anew()
  var lnum = v:lnum
  var p = prevnonblank(lnum - 1)
  if p == 0
    return g:GetPhpIndent()
  endif
  var [line, above] = [getline(lnum), getline(p)]
  if !vimzip#blocks#Typing() && indexof(synstack(lnum, 1), (_, id) => synIDattr(id, 'name') =~# '^phpString\|^phpHereDoc') >= 0 && line !~ '^[''"]'
    return vimzip#blocks#Same(lnum)
  elseif line =~ '^\s*\*' && InText(lnum) && Starry(lnum, p)
    return indent(lnum)
  elseif above =~ '^\s*[])][])[:space:]]*{$' && line !~ '^\s*}' && !InText(p)
    return indent(p) + shiftwidth()
  elseif above =~# '^\s*default\s*:$' && line !~# '^\s*\%(}\|case\>\)'
    return indent(p) + shiftwidth()
  elseif line =~ '^\s*?>' && !vimzip#blocks#Typing() && indent(lnum) == indent(p)
    return indent(lnum)
  elseif above =~ '[;}]$' || above =~ '^\s*\%(//\|\*/\|#\)'
    # (further down in those)
    var l = p
    while l > 1 && l > p - 200 && (getline(l) !~ '\S' || indent(l) >= indent(p))
      l -= 1
    endwhile
    if indent(l) == indent(p) - shiftwidth() && (getline(l) =~# '^\s*default\s*:$' && line !~# '^\s*\%([})?]\|case\>\)' || getline(l) =~ '^\s*[])][])[:space:]]*{$' && line !~ '^\s*[})?]')
      return indent(p)
    endif
  endif
  return g:GetPhpIndent()
enddef

# Perl: vim's puts "if ..." below what it is for, and the rest of a statement, in line with its start
export def Perl(own: string): number
  var lnum = v:lnum
  var line = getline(lnum)
  var p = prevnonblank(lnum - 1)
  while p > 0 && getline(p) =~ '^\s*#'
    p = prevnonblank(p - 1)
  endwhile
  var n = eval(own)
  var on = p > 0 && Unended(p)
  var head = p
  while !on && head > 1 && head > p - 50 && getline(p) =~ ';\s*\%(#.*\)\=$' && Unended(Code(head)) && !InPerl(Code(head)) && getline(head) !~ '^\s*[])}]'
    head = Code(head)
  endwhile
  if line =~ '^\s*}' && head != p && !InPerl(lnum)
    # (the end of a block whose last statement is on several lines)
    var here = getcurpos()
    cursor(lnum, 1)
    var opener = searchpair('{', '', '}', 'bnW', () => InPerl(line('.'), col('.')), max([1, lnum - 500]), 50)
    setpos('.', here)
    return opener > 0 ? indent(opener) : n
  endif
  if p == 0 || n < 0 || line =~ '^\s*\%([])}{]\|=\a\|$\)' && !vimzip#blocks#Typing() || line =~ '^\s*[])}{]' || !on && head == p || InPerl(lnum) || InPerl(p)
    return n
  endif
  # (in brackets: vim's)
  var view = getcurpos()
  cursor(lnum, 1)
  var at = searchpair('[[({]', '', '[])}]', 'bnW', () => InPerl(line('.'), col('.')), max([1, lnum - 300]), 50)
  setpos('.', view)
  if at > 0 && getline(at) !~# '\%()\|\<\%(else\|do\|eval\|sub\|BEGIN\|END\)\|\<sub\s\+[[:alnum:]_:]\+\|^\)\s*{\s*\%(#.*\)\=$' || at >= head
    return n
  elseif !on
    return indent(head)
  endif
  var q = Code(p)
  return q > at && Unended(q) && !InPerl(q) ? indent(p) : indent(p) + shiftwidth()
enddef
def Code(lnum: number): number
  var q = prevnonblank(lnum - 1)
  while q > 0 && getline(q) =~ '^\s*#'
    q = prevnonblank(q - 1)
  endwhile
  return q
enddef
def InPerl(lnum: number, col = 1): bool
  return indexof(synstack(lnum, col), (_, id) => synIDattr(id, 'name') =~# 'POD\|Comment\|String\|HereDoc\|Match\|Substitution\|QW\|Data') >= 0
enddef
# whether the statement goes on after the line
def Unended(l: number): bool
  if l < 1
    return false
  endif
  var text = getline(l)
  var mark = match(text, '\s\zs#')
  while mark > 0 && indexof(synstack(l, mark + 1), (_, id) => synIDattr(id, 'name') =~# 'Comment') < 0
    mark = match(text, '\s\zs#', mark + 1)
  endwhile
  text = mark > 0 ? strpart(text, 0, mark) : text
  return text !~ '[;{}(\[]\s*$\|^\s*\%(#\|=\a\|__\|\w\+:$\)' && text !~# '^\s*\%(}\s*\)\=\%(sub\|package\|else\|elsif\|if\|unless\|while\|until\|for\|foreach\|do\|eval\|BEGIN\)\>'
enddef

# Vim script: a line that goes on, "\ ...", stays where it is put under the one before (= moved all of them)
export def Vim(): number
  vimzip#blocks#Anew()
  return !vimzip#blocks#Typing() && getline(v:lnum) =~ '^\s*\\' ? vimzip#blocks#Same(v:lnum) : g:VimIndent()
enddef
