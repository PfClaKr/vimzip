vim9script
# The Markdown preview's layout (see s:MdPreview in vimrc): a file's lines in, the preview's lines,
# their marks and the line each source line is at out. Compiled: a 3600 line file took over a second
# at each update.
const entities = {nbsp: ' ', amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", copy: '©',
  reg: '®', trade: '™', mdash: '—', ndash: '–', hellip: '…', middot: '·', times: '×',
  rarr: '→', larr: '←', check: '✓'}

def Cap(s: string, chars: number): string
  return strlen(s) <= chars ? s : strcharpart(s, 0, chars) .. ' …'
enddef

# a letter right before or after _marked_ text: part of a name, in Korean too (함수_이름_변경)
def Letter(ch: string): bool
  return index([0, 1, 3], charclass(ch)) < 0
enddef
def InWord(before: string, after: string): bool
  return Letter(matchstr(strpart(before, max([0, len(before) - 32])), '.$')) || Letter(matchstr(after, '^.'))
enddef

# a line's text as it reads, and its marks [column, length, type]
def Inline(whole: string): list<any>
  # (no mark in it, as most lines of prose: as it is, without each mark tried at each place; a long
  # file's preview took seconds, again as typing paused)
  if whole !~ '[`!\[*_<\\~&]' && whole !~ 'https\=://'
    return [Cap(whole, 20000), []]
  endif
  # (a picture given as data, data:image/png;base64,...: its name is what is shown)
  var text = Cap(whole =~ '(data:' ? substitute(whole, '](\zsdata:[^)]\{64,}\ze)', 'data:…', 'g') : whole, 20000)
  var out = ''
  var props: list<any> = []
  var p = 0
  var size = len(text)
  while p < size
    var t = strpart(text, p, 1024)
    var c = strpart(t, 0, 1)
    var m: list<string> = []
    if c == '`'
      m = matchlist(t, '^\(`\+\)\(.\{-}\)\1')
      if !empty(m)
        # (`` a`b `` : the blank either side is not part of it)
        var code = m[2] =~ '^ .* $' ? strpart(m[2], 1, len(m[2]) - 2) : m[2]
        add(props, [len(out) + 1, len(code), 'vimzip_md_code'])
        out ..= code
        p += len(m[0])
        continue
      endif
    elseif c == '\'
      # (\* is a *: a mark taken as text)
      m = matchlist(t, '^\\\([[:punct:]]\)')
      if !empty(m)
        out ..= m[1]
        p += 2
        continue
      endif
    elseif c == '<'
      # HTML: a picture's name, a link, bold, italic, struck out and keys as Markdown has them; other
      # tags and comments not shown
      m = matchlist(t, '\c^<img\s\([^>]*\)>')
      if !empty(m)
        var alt = matchstr(m[1], '\c\<alt\s*=\s*\%("\zs[^"]*\ze"\|''\zs[^'']*\ze''\)')
        var label = '▣ ' .. (alt != '' ? alt : fnamemodify(matchstr(m[1], '\c\<src\s*=\s*["'']\=\zs[^"'' >]*'), ':t'))
        add(props, [len(out) + 1, len(label), 'vimzip_md_link'])
        out ..= label
        p += len(m[0])
        continue
      endif
      m = matchlist(t, '\c^<\(a\|b\|strong\|i\|em\|s\|del\|strike\|kbd\|code\|samp\)\%(\s[^>]*\)\=>\(.\{-}\)</\1>')
      if !empty(m)
        var tag = tolower(m[1])
        var type = tag == 'a' ? 'link' : tag =~ '^\(b\|strong\)$' ? 'bold' : tag =~ '^\(i\|em\)$' ? 'italic'
          : tag =~ '^\(s\|del\|strike\)$' ? 'strike' : 'code'
        out ..= Marked(m[2], type, len(out), props)
        p += len(m[0])
        continue
      endif
      m = matchlist(t, '^<\(https\=://[^>]*\)>')
      if !empty(m)
        add(props, [len(out) + 1, len(m[1]), 'vimzip_md_link'])
        out ..= m[1]
        p += len(m[0])
        continue
      endif
      var html = matchstr(t, '^\%(<!--.\{-}-->\|</\=\a[[:alnum:]-]*\%(\s[^>]*\)\=/\=>\)')
      if html != ''
        p += len(html)
        continue
      endif
    elseif c == '&'
      m = matchlist(t, '^&\(\a\+\|#\d\+\|#x\x\+\);')
      if !empty(m) && (m[1][0] == '#' || has_key(entities, m[1]))
        out ..= m[1][0] != '#' ? entities[m[1]]
          : nr2char(m[1][1] ==? 'x' ? str2nr(m[1][2 :], 16) : str2nr(m[1][1 :]))
        p += len(m[0])
        continue
      endif
    elseif c == '!' || c == '['
      # (a link's text may be a picture: a README's badges, [![CI](badge.svg)](actions))
      # (on the whole text: a link's address may be longer than that)
      m = matchlist(text, '^!\=\[\(\%(!\[[^\]]*\]([^)]*)\|[^\]]\)*\)\](\([^)]*\))', p)
      if !empty(m)
        if c == '!'
          var label = '▣ ' .. (m[1] != '' ? m[1] : fnamemodify(m[2], ':t'))
          add(props, [len(out) + 1, len(label), 'vimzip_md_link'])
          out ..= label
        else
          out ..= Marked(m[1], 'link', len(out), props)
        endif
        p += len(m[0])
        continue
      endif
    elseif c == 'h'
      # (a web address in the text is a link too, as GitHub has it)
      var url = matchstr(t, '^https\=://[^ \t<>"]*[^ \t<>".,;:!?)\]'']')
      if url != ''
        add(props, [len(out) + 1, len(url), 'vimzip_md_link'])
        out ..= url
        p += len(url)
        continue
      endif
    elseif c == '*' || c == '_' || c == '~'
      var type = 'bold'
      if c == '~'
        m = matchlist(t, '^\(\~\~\)\(\S.\{-}\)\~\~')
        type = 'strike'
      else
        m = matchlist(t, '^\(\*\*\|__\)\(\S.\{-}\)\1')
        if !empty(m) && m[1] == '__' && InWord(out, strpart(t, len(m[0])))
          m = []
        endif
      endif
      if empty(m)
        type = 'italic'
        # (* also inside a word, as Markdown has it; _ not: snake_case_names)
        if c == '*'
          m = matchlist(t, '^\(\*\)\(\S.\{-}\S\|\S\)\*')
        elseif c == '_'
          # (up to the first _ no letter follows)
          var end = t =~ '^_\S' && !InWord(out, '') ? match(t, '_', 2) : -1
          while end > 0 && InWord('', strpart(t, end + 1))
            end = match(t, '_', end + 1)
          endwhile
          m = end > 0 ? [strpart(t, 0, end + 1), '_', strpart(t, 1, end - 1)] : []
        endif
      endif
      if !empty(m)
        out ..= Marked(m[2], type, len(out), props)
        p += len(m[0])
        continue
      endif
    endif
    # (plain text up to the next possible mark)
    var n = match(t, '[`!\[*_<\\~&]', 1)
    var u = match(t, '\<https\=://', 1)
    n = n < 0 ? u : u < 0 ? n : min([n, u])
    n = n < 0 ? len(t) : n
    out ..= strpart(t, 0, n)
    p += n
  endwhile
  return [out, props]
enddef
def Marked(text: string, type: string, at: number, props: list<any>): string
  var [inner, ip] = Inline(text)
  add(props, [at + 1, len(inner), 'vimzip_md_' .. type])
  for q in ip
    add(props, [q[0] + at, q[1], q[2]])
  endfor
  return inner
enddef

# does a paragraph (or a quote with as many >) end before this line?
def Stops(l: string, quote: number): bool
  if quote > 0
    # (a quote goes on while its lines start with as many >)
    return l !~ '^\s*' .. repeat('>', quote) .. '\%(>\)\@!' || l =~ '^\s*>\+\s*$'
  endif
  return l !~ '\S' || l =~ '^\s\{,3}\%(#\{1,6}\%(\s\|$\)\|```\|\~\~\~\|>\|[-*+]\s\|\d\{1,9}[.)]\s\||\|<\%(/\=\%(p\|div\|h[1-6]\|details\|summary\|table\)\>\|!--\)\)'
    || l =~ '^\s\{,3}\([-*_]\)\%(\s*\1\)\{2,}\s*$' && l !~ '^\s\{,3}-\+\s*$'
    || l =~ '^\s*\%([-*+]\|\d\{1,9}[.)]\)\s'
enddef

# how many bytes of the text fit the width
def Fits(text: string, width: number): number
  return len(printf('%.' .. width .. 'S', text))
enddef

# the text in lines no wider than that, each with its marks
def Wrap(text: string, marks: list<any>, width: number): list<any>
  var out: list<any> = []
  var start = 0
  var n = len(text)
  # (in the order they start: each line looks at those from the first not ended yet, not all of
  # them, thousands in a long paragraph)
  var props = sort(copy(marks), (a, b) => a[0] - b[0])
  var first = 0
  while start < n
    # (what may fit a line, not all the rest: a long paragraph was copied again for each line)
    var rest = strpart(text, start, 4 * width + 16)
    var end = n
    if start + len(rest) < n || strwidth(rest) > width
      # (a blank just after the width is a place to break too)
      var b = strridx(strpart(rest, 0, Fits(rest, width + 1)), ' ')
      end = start + (b > 0 ? b : max([Fits(rest, width), len(strcharpart(rest, 0, 1))]))
    endif
    var lp: list<any> = []
    while first < len(props) && props[first][0] - 1 + props[first][1] <= start
      first += 1
    endwhile
    var k = first
    while k < len(props) && props[k][0] - 1 < end
      var [col, length, type] = props[k]
      var s0 = max([col - 1, start])
      var e0 = min([col - 1 + length, end])
      if e0 > s0
        add(lp, [s0 - start + 1, e0 - s0, type])
      endif
      k += 1
    endwhile
    add(out, [strpart(text, start, end - start), lp])
    start = end
    while start < n && strpart(text, start, 1) == ' '
      start += 1
    endwhile
  endwhile
  return empty(out) ? [['', []]] : out
enddef

def Untab(s: string): string
  if s !~ '\t'
    return s
  endif
  var out = ''
  for ch in split(s, '\zs')
    out ..= ch == "\t" ? repeat(' ', 4 - strwidth(out) % 4) : ch
  endfor
  return out
enddef

def Heading(lines: list<string>, props: list<any>, raw: string, level: number, width: number)
  var [text, tp] = Inline(trim(raw))
  if !empty(lines) && lines[-1] != ''
    add(lines, '')
  endif
  add(lines, text)
  add(props, [len(lines), 1, max([1, len(text)]), 'vimzip_md_h' .. min([level, 4])])
  for p in tp
    add(props, [len(lines)] + p)
  endfor
  if level <= 2
    add(lines, repeat(level == 1 ? '━' : '─', width))
    add(props, [len(lines), 1, len(lines[-1]), 'vimzip_md_dim'])
  endif
enddef

def Cells(line: string): list<string>
  var s = substitute(substitute(trim(line), '^|', '', ''), '\\\@<!|$', '', '')
  return mapnew(split(s, '\\\@<!|', true), (_, v) => trim(v))
enddef

# a table's rows drawn with lines; the line each row starts at
def Table(lines: list<string>, props: list<any>, rows: list<list<string>>, aligns: list<string>, width: number): list<number>
  var cols = max(mapnew(rows, (_, v) => len(v)))
  # each cell's parts (<br> breaks one) with their marks
  var cells: list<any> = []
  var widths = repeat([1], cols)
  for r in rows
    var row: list<any> = []
    for c in range(cols)
      var parts: list<any> = []
      for part in split(get(r, c, ''), '\c<br\s*/\=>', true)
        add(parts, Inline(trim(part)))
        widths[c] = max([widths[c], strwidth(parts[-1][0])])
      endfor
      add(row, parts)
    endfor
    add(cells, row)
  endfor
  var over = -(width - 3 * cols - 1)
  for w in widths
    over += w
  endfor
  while over > 0
    var big = index(widths, max(widths))
    if widths[big] <= 6
      break
    endif
    widths[big] -= 1
    over -= 1
  endwhile
  var wrapped: list<any> = []
  var tall = false
  var heights: list<number> = []
  for row in cells
    var wr: list<any> = []
    var height = 0
    for c in range(cols)
      var ls: list<any> = []
      for [text, tp] in row[c]
        extend(ls, Wrap(text, tp, widths[c]))
      endfor
      add(wr, ls)
      height = max([height, len(ls)])
    endfor
    # (a line between rows when some take more than one)
    tall = tall || height > 1 && !empty(wrapped)
    add(wrapped, wr)
    add(heights, height)
  endfor
  var Rule = (l: string, m: string, r: string, h: string): string =>
    l .. join(mapnew(widths, (_, w) => repeat(h, w + 2)), m) .. r
  add(lines, Rule('┌', '┬', '┐', '─'))
  add(props, [len(lines), 1, len(lines[-1]), 'vimzip_md_dim'])
  var between = Rule('├', '┼', '┤', '─')
  var bar = len('│')
  var starts: list<number> = []
  for r in range(len(wrapped))
    add(starts, len(lines) + 1)
    for k in range(heights[r])
      var line = '│'
      var l = len(lines) + 1
      add(props, [l, 1, bar, 'vimzip_md_dim'])
      for c in range(cols)
        var [text, tp] = get(wrapped[r][c], k, ['', []])
        var space = max([0, widths[c] - strwidth(text)])
        var a = get(aligns, c, '')
        var left = a == 'r' ? space : a == 'c' ? space / 2 : 0
        var at = len(line) + 1 + left
        if r == 0 && text != ''
          add(props, [l, at + 1, len(text), 'vimzip_md_bold'])
        endif
        for p in tp
          add(props, [l, at + p[0], p[1], p[2]])
        endfor
        line ..= ' ' .. repeat(' ', left) .. text .. repeat(' ', space - left) .. ' '
        add(props, [l, len(line) + 1, bar, 'vimzip_md_dim'])
        line ..= '│'
      endfor
      add(lines, line)
    endfor
    if r == 0 || tall && r < len(wrapped) - 1
      add(lines, r == 0 ? Rule('╞', '╪', '╡', '═') : between)
      add(props, [len(lines), 1, len(lines[-1]), 'vimzip_md_dim'])
    endif
  endfor
  add(lines, Rule('└', '┴', '┘', '─'))
  add(props, [len(lines), 1, len(lines[-1]), 'vimzip_md_dim'])
  return starts
enddef

def Pad(s: string, width: number): string
  return s .. repeat(' ', width - strwidth(s))
enddef

# text with its HTML names (&lt;) as what they mean
def Plain(s: string): string
  return substitute(s, '&\(\a\+\|#\d\+\|#x\x\+\);', (m) => m[1][0] != '#' ? get(entities, m[1], m[0])
    : nr2char(m[1][1] ==? 'x' ? str2nr(m[1][2 :], 16) : str2nr(m[1][1 :])), 'g')
enddef

# a line of a code block, going on in the next where it is longer than the preview is wide
def CodeLine(lines: list<string>, props: list<any>, ind: string, text: string, width: number)
  var code = text
  var room = max([10, width - len(ind) - 2])
  while true
    var k = strwidth(code) > room ? max([1, Fits(code, room)]) : len(code)
    add(lines, Pad(ind .. '  ' .. strpart(code, 0, k), width))
    add(props, [len(lines), len(ind) + 1, len(lines[-1]) - len(ind), 'vimzip_md_block'])
    code = strpart(code, k)
    if code == ''
      break
    endif
  endwhile
enddef

# [lines, marks [line, column, length, type], the line each source line is at, fenced code [language,
# first line, last line]]. Pictures(line, lines so far): a line of pictures alone drawn, its [lines,
# marks], or [] for text
export def Render(src: list<string>, width: number, Pictures: func): list<any>
  var lines: list<string> = []
  var props: list<any> = []
  var map: list<number> = []
  var codes: list<any> = []
  var in_code = -2
  var bullets: list<number> = []
  var alert = ''
  # the list items a line can be in, as [the column of their text, the one it is drawn at]; and
  # whether HTML goes on (until an empty line)
  var items: list<list<number>> = []
  var html = false
  var i = 0
  var n = len(src)
  # (the settings a site's pages begin with, --- to ---: not shown, as in VSCode; they were a paragraph)
  if n > 2 && src[0] =~ '^---\s*$' && src[1] =~ '^\%(#\|[[:alnum:]_][^:]*:\%(\s\|$\)\)'
    var end = match(src, '^\%(---\|\.\.\.\)\s*$', 1)
    if end > 0
      map = repeat([1], end + 1)
      i = end + 1
      while i < n && src[i] !~ '\S'
        add(map, 1)
        i += 1
      endwhile
    endif
  endif
  while i < n
    var t = src[i]
    add(map, len(lines) + 1)
    alert = t =~ '^\s*>' ? alert : ''
    html = t =~ '\S' && (html || t =~ '^\s\{,3}</\=\a')
    var at = strwidth(Untab(matchstr(t, '^\s*')))
    if t =~ '\S'
      while !empty(items) && at < items[-1][0]
        remove(items, -1)
      endwhile
    endif
    # an HTML comment, and lines of tags alone (<p align="center">, </div>, <details>): not shown
    if t =~ '^\s*<!--'
      while src[i] !~ '-->' && i + 1 < n
        i += 1
        add(map, len(lines) + 1)
      endwhile
      i += 1
      continue
    endif
    # <pre>: a code block, its tags left out (its lines were joined into one paragraph)
    if t =~? '^\s*<pre\>'
      var end = i
      while end < n && src[end] !~? '</pre>'
        end += 1
      endwhile
      if end < n
        var text = substitute(join(src[i : end], "\n"), '\c</pre>.*', '', '')
        var lang = tolower(matchstr(text, '\c^\s*<pre\_[^>]*>\=\_s*\%(<code\)\=\_[^>]\{-}\%(language-\|lang="\)\zs[^" >]\+'))
        var code = split(Plain(substitute(text, '</\=\a\_[^>]*>', '', 'g')), "\n", true)
        while len(code) > 1 && code[0] !~ '\S'
          remove(code, 0)
        endwhile
        while len(code) > 1 && code[-1] !~ '\S'
          remove(code, -1)
        endwhile
        var first = len(lines) + 1
        for l in code
          CodeLine(lines, props, '', Untab(Cap(l, 2000)), width)
        endfor
        add(codes, [lang, first, len(lines)])
        for k in range(1, end - i)
          add(map, min([first + k, len(lines)]))
        endfor
        i = end + 1
        continue
      endif
    endif
    if t =~ '^\s*<' && t !~? '<img\s\|^\s*<https\=:' && substitute(t, '<[^>]*>', '', 'g') !~ '\S'
      i += 1
      continue
    endif
    # fenced code: in its language's colors on a shaded block across the preview
    var fence = matchstr(t, '^\s*\zs\(```\+\|\~\~\~\+\)')
    if fence != ''
      var ind = matchstr(t, '^\s*')
      var lang = tolower(matchstr(trim(strpart(t, stridx(t, fence) + len(fence))), '^{\=\.\=\zs[^ {},]*'))
      add(lines, Pad(ind .. repeat(' ', max([0, width - len(ind) - strwidth(lang) - 1])) .. lang, width))
      add(props, [len(lines), len(ind) + 1, len(lines[-1]) - len(ind), 'vimzip_md_block'])
      if lang != ''
        add(props, [len(lines), len(lines[-1]) - len(lang), len(lang), 'vimzip_md_dim'])
      endif
      var first = len(lines) + 1
      i += 1
      # (in [ ]: a ~ alone is the last :s text to vim, E33, or a block of ~~~ that never closed)
      var close = '^\s*[' .. fence[0] .. ']\{' .. len(fence) .. ',}\s*$'
      while i < n && src[i] !~ close
        add(map, len(lines) + 1)
        # (a line longer than the block goes on in the next, the block's shade kept)
        # (a code line of a minified file: its start)
        var code = Untab(Cap(substitute(src[i], '^' .. ind, '', ''), 2000))
        CodeLine(lines, props, ind, code, width)
        i += 1
      endwhile
      add(codes, [lang, first, len(lines)])
      if i < n
        add(map, len(lines) + 1)
      endif
      add(lines, Pad(ind, width))
      add(props, [len(lines), len(ind) + 1, len(lines[-1]) - len(ind), 'vimzip_md_block'])
      i += 1
      continue
    endif
    # a table: columns lined up, drawn with lines
    if t =~ '|' && i + 1 < n && src[i + 1] =~ '|'
        && src[i + 1] =~ '^\s*|\=\s*:\=-\+:\=\s*\(|\s*:\=-\+:\=\s*\)*|\=\s*$'
      var aligns = mapnew(Cells(src[i + 1]), (_, v) => v =~ '^:.*:$' ? 'c' : v =~ ':$' ? 'r' : '')
      var rows = [Cells(t)]
      var j = i + 2
      while j < n && src[j] =~ '|' && src[j] =~ '\S'
        add(rows, Cells(src[j]))
        j += 1
      endwhile
      var starts = Table(lines, props, rows, aligns, width)
      add(map, starts[0])
      for k in range(1, len(rows) - 1)
        add(map, starts[k])
      endfor
      i = j
      continue
    endif
    # (closing #s only after a blank: # C# keeps its #)
    var m = matchlist(t, '^\s\{,3}\(#\{1,6}\)\%(\s\+\(.\{-}\)\)\=\%(\s\+#\+\)\=\s*$')
    var h = matchlist(t, '\c^\s*<h\([1-6]\)\%(\s[^>]*\)\=>\(.\{-}\)</h\1>\s*$')
    if !empty(m) || !empty(h)
      Heading(lines, props, !empty(m) ? m[2] : h[2], !empty(m) ? len(m[1]) : str2nr(h[1]), width)
      bullets = []
      i += 1
      continue
    endif
    # (a heading underlined, Title / =====, or with ----- under it: not a rule there)
    if t =~ '\S' && t !~ '^\%(\s*\%([-*+]\|\d\+[.)]\)\s\|\s*>\|    \|\t\)' && i + 1 < n
        && src[i + 1] =~ '^\s\{,3}\%(=\+\|-\+\)\s*$'
      Heading(lines, props, t, src[i + 1] =~ '=' ? 1 : 2, width)
      add(map, len(lines))
      i += 2
      continue
    endif
    if t =~ '^\s\{,3}\([-*_]\)\(\s*\1\)\{2,}\s*$'
      add(lines, repeat('─', width))
      add(props, [len(lines), 1, len(lines[-1]), 'vimzip_md_dim'])
      i += 1
      continue
    endif
    # (a code block indented by four, from the text of the list item it is in: the second paragraph of an
    # item, and a list in one after an empty line, were shown as code; so was the <img> of a <picture>)
    if t =~ '\S' && at >= 4 + (empty(items) ? 0 : items[-1][0]) && !html && (empty(lines) || lines[-1] == '' || in_code == i - 1)
      add(lines, Pad(Untab(Cap(t, 2000)), width))
      add(props, [len(lines), 1, len(lines[-1]), 'vimzip_md_block'])
      in_code = i
      i += 1
      continue
    endif
    # lists, quotes and paragraphs: the lines after joined into one (a line break in the file is a
    # space in Markdown; two spaces, \ or <br> at its end break it), then wrapped to the preview's
    # width, a list item's lines under its first letter
    if t !~ '\S'
      add(lines, '')
      i += 1
      continue
    endif
    # a line of pictures alone: drawn, side by side while they fit
    if t =~ '[!<]'
      var drawn = Pictures(t, len(lines))
      if !empty(drawn)
        extend(lines, drawn[0])
        extend(props, drawn[1])
        i += 1
        continue
      endif
    endif
    var lead = ''
    var body = t
    var quote = 0
    m = matchlist(t, '^\(\s*\)\([-*+]\)\s\+\(\[[ xX]\]\s\+\)\=\(.*\)$')
    var o = !empty(m) ? [] : matchlist(t, '^\(\s*\)\(\d\{1,9}[.)]\)\s\+\(.*\)$')
    var li = !empty(m) ? m : o
    if !empty(li)
      # (the nesting by how far the items are in: •, then ◦, then ▪)
      var depth = strwidth(li[1])
      while !empty(bullets) && bullets[-1] > depth
        remove(bullets, -1)
      endwhile
      if empty(bullets) || bullets[-1] < depth
        add(bullets, depth)
      endif
    elseif t !~ '^\s'
      bullets = []
    endif
    if !empty(m)
      var box = m[3] =~? 'x' ? '☑ ' : m[3] != '' ? '☐ ' : ''
      lead = m[1] .. (box != '' ? box : ['• ', '◦ ', '▪ '][(len(bullets) - 1) % 3])
      body = m[4]
    elseif !empty(o)
      lead = o[1] .. o[2] .. ' '
      body = o[3]
    elseif t !~ '^\s*>'
      lead = repeat(' ', empty(items) ? 0 : items[-1][1])
      body = trim(t, " \t", 1)
    else
      var q = matchlist(t, '^\(\s*>\+\)\s\=\(.*\)$')
      if !empty(q)
        quote = len(substitute(q[1], '[^>]', '', 'g'))
        lead = repeat('▎ ', quote)
        body = q[2]
      endif
    endif
    if !empty(li)
      var mark = matchstr(t, '^\s*\%([-*+]\|\d\{1,9}[.)]\)')
      var text = strwidth(Untab(matchstr(t, '^' .. repeat('.', strchars(mark)) .. '\s*')))
      add(items, [text > at + strwidth(trim(mark)) + 4 ? at + strwidth(trim(mark)) + 1 : text, strwidth(lead)])
    endif
    # (<summary> of <details>: what opens it)
    body = substitute(body, '\c^\s*<summary>', '▸ ', '')
    var next = quote > 0 ? lead : repeat(' ', strwidth(lead))
    var level = 0
    i += 1
    # (the lines in a list, joined once: a paragraph of 20000 lines was copied whole for each, and
    # its end searched each time, a minute)
    var parts = [body]
    while i < n && !Stops(src[i], quote)
      var c = src[i]
      # (Title / =====: the paragraph was a heading)
      if quote == 0 && empty(li) && c =~ '^\s\{,3}\%(=\+\|-\+\)\s*$'
        level = c =~ '=' ? 1 : 2
        add(map, len(lines) + 1)
        i += 1
        break
      endif
      c = quote > 0 ? substitute(c, '^\s*>\+\s\=', '', '') : c
      add(parts, (parts[-1] =~ '\%(  \|\\\|<br\s*/\=>\)$' ? "\n" : ' ') .. substitute(c, '^\s\+', '', ''))
      add(map, len(lines) + 1)
      i += 1
    endwhile
    body = join(parts, '')
    if level > 0
      Heading(lines, props, body, level, width)
      continue
    endif
    # (GitHub's notes: > [!NOTE], [!TIP], [!IMPORTANT], [!WARNING], [!CAUTION])
    var note = quote > 0 ? matchlist(body, '\c^\[!\(note\|tip\|important\|warning\|caution\)\]\s*') : []
    if !empty(note)
      alert = tolower(note[1])
      body = strpart(body, len(note[0]))
      var title = {note: 'ⓘ Note', tip: '✓ Tip', important: '❢ Important', warning: '△ Warning',
        caution: '⊘ Caution'}[alert]
      add(lines, lead .. title)
      add(props, [len(lines), 1, len(lines[-1]), 'vimzip_md_' .. alert])
      if body !~ '\S'
        continue
      endif
    endif
    body = substitute(body, '\c<br\s*/\=>\s*', "\n", 'g')
    var top = len(lines) + 1
    for part in split(body, "\n", true)
      var [text, tp] = Inline(trim(substitute(part, '\\$', '', ''), ' ', 2))
      for [l, lp] in Wrap(text, tp, max([10, width - strwidth(next)]))
        var pre = len(lines) >= top ? next : lead
        add(lines, pre .. l)
        if quote > 0
          add(props, [len(lines), 1, len(pre), alert != '' ? 'vimzip_md_' .. alert : 'vimzip_md_dim'])
          add(props, [len(lines), len(pre) + 1, len(l), 'vimzip_md_quote'])
        endif
        for p in lp
          add(props, [len(lines), len(pre) + p[0], p[1], p[2]])
        endfor
      endfor
    endfor
  endwhile
  return [lines, props, map, codes]
enddef
