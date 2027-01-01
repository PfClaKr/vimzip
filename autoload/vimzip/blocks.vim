vim9script
# 'indentexpr' for R, Lua, SCSS, Less, CSS, PowerShell, fish, shell, Nix, Prisma, DOT, CUE, Go, Meson: vim's look at the line above alone, or (R) put all of a call's
# lines under its "(" and took half a minute for a file of 1000 lines.
# Only brackets, and in Lua, fish and shell their words, are counted, in what is no text and no comment.

const Texts = {
  'r': '#\|["''`]',
  'lua': '--\[=*\[\|--\|\[=*\[\|["'']',
  'scss': '/\*\|:\@1<!//\|["'']',
  'less': '/\*\|:\@1<!//\|["'']',
  'css': '/\*\|["'']',
  'ps1': '<#\|\%(^\|[[:blank:];({]\)\zs#\|@["'']$\|["'']',
  'fish': '\%(^\|[[:blank:];(]\)\zs#\|["'']',
  'nix': '#\|/\*\|"\|''''',
  'prisma': '//\|"',
  'dot': '/\*\|//\|^#\|"',
  'cue': '//\|"""\|"',
  'meson': '#\|''''''\|''',
  'go': '/\*\|//\|["''`]',
  'sh': '\%(^\|[[:blank:];(]\)\zs#\|["'']\|<\@1<!<<<\@!-\=\s*\\\=["'']\=\h\w*["'']\=',
}
const Sign = '[][(){}]'
const Signs = {'lua': Sign .. '\|\<\%(function\|if\|do\|repeat\|end\|until\)\>',
  'nix': Sign .. '\|\<\%(let\|in\)\>',
  'meson': Sign .. '\|^\%(if\|foreach\|endif\|endforeach\)\>',
  'fish': '[()]\|\%(^\|[;(]\s*\|\<\%(and\|or\|not\|if\|while\|command\)\s\+\)\@20<=\%(function\|if\|for\|while\|switch\|begin\|end\)\>',
  'sh': '[()]\|\%(^\|[[:blank:];&|()]\)\@1<=[{}]\ze\%($\|[[:blank:];&|()]\)\|\%(^\|[;&|(){}!]\s*\|\<\%(then\|do\|else\|elif\|if\|while\|until\|time\|for\s\+\h\w*\)\s\+\)\@40<=\%(if\|case\|do\|fi\|esac\|done\)\>=\@!'}
const Close = {'lua': '^\%([])}]\|\%(end\|until\|then\|else\|elseif\)\>\)', 'fish': '^\%()\|\%(end\|else\)\>\)',
  'nix': '^\%([])}]\|in\>\)',
  'meson': '^\%([])}]\|\%(endif\|endforeach\|else\|elif\)\>\)',
  'sh': '^\%()\|}\|\%(fi\|esac\|done\|then\|else\|elif\)\>\)'}
# it goes on in the next line, it goes on from the last
const On = {
  'r': '\%(%[^% ]*%\||>\|[-+*/~=^&|<>!:]\|\<function([^()]*)\|\<else\)$',
  'lua': '\%([^=<>~]=\|[=<>~]=\|\.\.\|[-+*/%^<>]\|\<\%(and\|or\|not\|return\)\)$',
  'nix': '\%([^=<>!]=\|[^+]+\|++\|//\|&&\|||\|->\|\<\%(then\|else\|or\)\|\<inherit\%(\s*([^()]*)\)\=\)$',
  'go': '\%([^+]+\|[^-]-\|[*/%&|^<>=!]\|[[:alnum:]_)\]}]\.\|^\%(return\|case\)\>.*,\)$',
  'meson': '\%(\\\|[^=<>!]=\|[^+]+\|\<\%(and\|or\|not\)\)$',
  'ps1': '\%(`\||\|=\|[^+]+\|\s-\%(and\|or\|eq\|ne\|f\|join\|match\|like\)\)$',
  'fish': '\%(\\\||\)$',
  'sh': '\%(\\\||\|&&\)$',
}
const From = {
  'lua': '^\%(\%(and\|or\)\>\|\.\.\|\%(--\)\@![-+*/%^]\|[.:]\a\|[<>=~]=\)',
  'ps1': '^\.\a',
  'nix': '^\%(++\|//\|&&\|||\|->\|==\)',
}

# as read last: what is code in each line, what is open after it: [the sign, its line], [what ends a text, its line]
var code: list<string> = []
var open: list<list<any>> = []
var lines: list<string> = []
var buf = 0
var tick = 0

def ReadOn(kind: string, line: string, lnum: number, before: list<any>)
  var stack = copy(before)
  var text = trim(line)
  if len(text) > 5000
    add(code, 'x')
    add(open, stack)
    return
  endif
  if text =~ '^)' && !empty(stack) && len(stack[-1]) > 2
    # (the end of x="$(: in its text again)
    stack[-1] = ['"', stack[-1][1]]
  endif
  var got = ''
  var doc = ''
  var i = 0
  if !empty(stack) && stack[-1][0] !~ '^' .. Signs->get(kind, Sign) .. '$'
    # (in a text or a comment)
    i = stack[-1][0][0] ==# "\n" ? ((stack[-1][0][1] ==# '-' ? text : line) ==# strpart(stack[-1][0], 2) ? len(text) : -1) : Past(text, stack[-1][0], 0)
    if i < 0
      add(code, '')
      add(open, stack)
      return
    endif
    got = stack[-1][0][0] ==# "\n" ? '' : 'x'
    remove(stack, -1)
  endif
  while true
    var at = match(text, Texts[kind], i)
    if at < 0
      got ..= strpart(text, i)
      break
    endif
    got ..= strpart(text, i, at - i)
    var sign = matchstr(text, Texts[kind], at)
    if sign ==# '#' || sign ==# '--' || sign ==# '//'
      break
    endif
    if sign =~ '^<<'
      # (a text of its own from the next line on)
      doc = "\n" .. (sign[2] ==# '-' ? '-' : ' ') .. matchstr(sign, '\h\w*')
      got ..= 'x'
      i = at + len(sign)
      continue
    elseif kind ==# 'sh' && sign ==# '"' && strpart(text, at) =~ '^"[^"]*\$($' && matchend(text, '"\%(\\.\|[^\\"]\)*"', at) < 0
      Count(kind, got, lnum, stack)
      add(code, trim(got .. strpart(text, at + 1)))
      add(open, add(stack, ['(', lnum, 1]))
      return
    endif
    var ends = sign ==# '/*' ? '*/' : sign ==# '<#' ? '#>' : sign =~ '^@' ? sign[1] .. '@' : sign =~ '\[$' ? substitute(matchstr(sign, '\[=*\[$'), '\[', ']', 'g') : sign
    i = Past(text, ends, at + len(sign))
    if sign !~ '^\%(--\|/\*\|<#\)'
      got ..= 'x'
    endif
    if i < 0
      # (a ' or " ends with its line in some)
      if len(ends) > 1 || ends ==# '`' && kind ==# 'go' || kind =~# '^\%(r\|ps1\|fish\|sh\)$'
        Count(kind, got, lnum, stack)
        add(code, trim(got))
        add(open, add(stack, [ends, lnum]))
        return
      endif
      break
    endif
  endwhile
  Count(kind, got, lnum, stack)
  add(code, trim(got))
  add(open, doc ==# '' ? stack : add(stack, [doc, lnum]))
enddef

# the byte after the end of a text
def Past(text: string, ends: string, from: number): number
  if ends ==# "''"
    # (Nix: ''' and ''$ are in it)
    return matchend(text, '\%(''''[$''\\]\|''\=[^'']\)*''''\%([$''\\]\)\@!', from)
  elseif ends ==# "'" && &filetype =~# '^\%(sh\|bash\|zsh\|ps1\)$'
    # (no \' in these)
    return matchend(text, "'", from)
  elseif ends ==# '`' && &filetype ==# 'go'
    return matchend(text, '`', from)
  endif
  return len(ends) == 1 ? matchend(text, '\%(' .. (&filetype ==# 'ps1' ? '`' : '\\') .. '.\|[^' .. (&filetype ==# 'ps1' ? '`' : '\\') .. ends .. ']\)*' .. ends, from) : stridx(text, ends, from) < 0 ? -1 : stridx(text, ends, from) + len(ends)
enddef

def Count(kind: string, all: string, lnum: number, stack: list<any>)
  var i = 0
  var text = all
  if kind ==# 'sh'
    while text =~ '\${[^{}]*}'
      text = substitute(text, '\${[^{}]*}', 'x', 'g')
    endwhile
    # (the ")" of "a)")
    if !empty(stack) && stack[-1][0] ==# 'case' && Label(lnum)
      text = substitute(text, '^\s*(\=\%(esac\>\)\@![^();]*)', 'x ;', '')
    endif
    text = substitute(text, '\%(;;&\=\|;&\|\<case\s.\{-}\sin\)\s\+\zs(\=\%(esac\>\)\@![^();]*)', 'x ;', 'g')
  endif
  while true
    var [sign, from, to] = matchstrpos(text, '\C' .. get(Signs, kind, Sign), i, 1)
    if from < 0
      return
    endif
    if sign ==# 'if' && kind ==# 'fish' && strpart(text, 0, from) =~# '\<else\s\+$'
      # (else if)
    elseif sign =~# '^\%([])}]\|end\|until\|fi\|esac\|done\|in\|endif\|endforeach\)$'
      if !empty(stack)
        remove(stack, -1)
      endif
    else
      add(stack, [sign, lnum])
    endif
    i = to
  endwhile
enddef

# whether a line of a "case" begins with its "a)"
def Label(lnum: number): bool
  var above = Above(lnum)
  return above > 0 && code[above - 1] =~# ';;&\=$\|;&$\|^case\>.*\<in$\||\s*\\\=$'
enddef

# whether the labels are in line with their "case", by what the file has
def InLine(at: number): bool
  for n in range(at - 1, 1, -1) + range(at + 1, min([line('$') - 1, at + 2000]))
    if getline(n) =~# '^\s*case\>.*\<in\s*$'
      var next = nextnonblank(n + 1)
      if next != v:lnum && next > 0
        return indent(next) <= indent(n)
      endif
    endif
  endfor
  return false
enddef

# the line above with code in it (0: none)
def Above(lnum: number): number
  var l = lnum - 1
  while l > 0 && code[l - 1] ==# ''
    l -= 1
  endwhile
  return l
enddef

def Depth(lnum: number): number
  return lnum > 1 ? len(open[lnum - 2]) : 0
enddef

# the first line of what ends in it: "f(a," of "  b)"
def First(lnum: number, depth: number): number
  var l = lnum
  while Depth(l) > depth
    l = open[l - 2][depth][1]
  endwhile
  return l
enddef

# a property and its value: no selector, h1:hover span
const Value = '^[-$@[:alnum:]_]\+\s*:\%(:\|\%(hover\|focus\|active\|visited\|link\|first\|last\|only\|nth\|before\|after\|checked\|disabled\|enabled\|empty\|target\)\|\%(not\|is\|where\|has\|lang\|host\)(\)\@!'

# whether it goes on from the line above
def Goes(kind: string, line: string, above: number, inside: string): bool
  if kind =~# 'css$\|^less$'
    # (.a / > .b {, and a map's "key": / value)
    if line =~ '^[>+~]\s' && code[above - 1] !~ '[,;{}]$' || inside ==# '(' && code[above - 1] =~ '^[-$[:alnum:]_]\+\s*:$'
      return true
    endif
    return inside !=# '(' && code[above - 1] =~ ':$\|,$'
      && (code[above - 1] =~ '^[-$@[:alnum:]_]\+\s*:\%(\s\|$\)' || above > 1 && code[above - 1] =~ ',$' && Above(above) > 0
        && Depth(above) == Depth(Above(above)) && code[Above(above) - 1] =~ '\%(' .. Value .. '.*,\|:\)$')
  endif
  if kind ==# 'nix' && inside =~# '^\%({\|let\)$' && code[above - 1] !~ '[;,]$'
    return true
  endif
  if kind ==# 'lua' && inside !~ '[[({]' && code[above - 1] =~ ',$'
    # (local a, b = c,)
    return true
  endif
  return code[above - 1] =~# get(On, kind, '^$a') || line =~# get(From, kind, '^$a')
enddef

# a line = leaves as it is, to the letter: vim writes its indent anew, and 8 blanks in a <<EOF, a list or a
# text on several lines became a tab. Not with 'preserveindent', on until the next line or the end
var kept = 0
export def Same(lnum: number): number
  if !&l:preserveindent
    &l:preserveindent = true
    kept = bufnr()
    autocmd_add([{group: 'vimzip_same', event: 'SafeState', pattern: '*', once: true, replace: true, cmd: 'call vimzip#blocks#Anew()'}])
  endif
  return indent(lnum)
enddef
export def Anew()
  if kept > 0
    setbufvar(kept, '&preserveindent', false)
    kept = 0
  endif
enddef

export def Indent(): number
  Anew()
  var lnum = v:lnum
  var kind = &filetype =~# '^\%(bash\|zsh\)$' ? 'sh' : &filetype
  # (gg=G: the line after the last one asked for)
  if buf != bufnr() || b:changedtick - tick > 1 || len(lines) != lnum - 2 || lnum > 2 && getline(lnum - 2) !=# lines[-1]
    var now = getline(1, lnum - 1)
    var same = buf == bufnr() ? min([len(lines), len(now)]) : 0
    if same > 0 && lines[: same - 1] != now[: same - 1]
      var most = same
      same = 0
      while same < most && trim(lines[same]) ==# trim(now[same])
        same += 1
      endwhile
    endif
    if len(code) > same
      remove(code, same, -1)
      remove(open, same, -1)
    endif
    lines = now
  elseif lnum > 1
    add(lines, getline(lnum - 1))
  endif
  while len(code) < lnum - 1
    ReadOn(kind, lines[len(code)], len(code) + 1, empty(open) ? [] : open[-1])
  endwhile
  buf = bufnr()
  tick = b:changedtick

  var line = trim(getline(lnum))
  var stack: list<any> = lnum > 1 ? open[lnum - 2] : []
  if !empty(stack) && stack[-1][0] !~ '^' .. get(Signs, kind, Sign) .. '$'
    # (a text is left as it is; one of <<EOF begins at the left)
    if stack[-1][0][0] ==# "\n" && stack[-1][1] == lnum - 1 && Typing()
      return stack[-1][0][1] ==# '-' ? indent(lnum - 1) : 0
    endif
    return stack[-1][0] ==# '*/' && line =~ '^\*' && (kind !=# 'go' || Typing()) ? indent(stack[-1][1]) + 1 : Typing() ? indent(prevnonblank(lnum - 1)) : Same(lnum)
  endif
  var depth = len(stack)
  var p = Above(lnum)
  if p == 0
    return 0
  endif
  var at = 0
  var base = 0
  if depth > 0
    at = stack[-1][1]
    var from = code[at - 1] =~# get(Close, kind, '^[])}]') ? at : First(at, depth - 1)
    # (the "while" of a "do" some lines below it)
    while (stack[-1][0] ==# 'do' && code[from - 1] !~# '^\%(while\|until\|for\|select\|do\)\>' || kind ==# 'go' && stack[-1][0] ==# '{'
        || kind =~# 'css$\|^less$' && code[from - 1] =~ '^[>+~]\s') && Above(from) > 0
        && Depth(from) >= depth - 1 && Goes(kind, code[from - 1], Above(from), '')
      from = First(Above(from), depth - 1)
    endwhile
    if line =~# get(Close, kind, '^[])}]')
      return indent(from)
    endif
    base = indent(from) + shiftwidth()
  elseif line =~# get(Close, kind, '^[])}]') && Above(p + 1) == 0
    return 0
  endif
  var inside = depth > 0 ? stack[-1][0] : ''
  if kind ==# 'go'
    return Go(line, lnum, p, at, base, inside)
  endif
  var s = First(p, depth)
  if kind ==# 'sh' && line =~# '^do\>'
    # (the "while" it is of)
    return s <= at ? base : indent(s)
  elseif kind ==# 'sh' && inside ==# 'case'
    var here = Label(lnum) && line !~ '^;'
    while s > at && !Label(s)
      s = Above(s) > at ? First(Above(s), depth) : at
    endwhile
    if s <= at
      return InLine(at) ? base - shiftwidth() : base
    elseif here
      return indent(s) + (line =~ '^|' ? shiftwidth() : 0)
    elseif First(p, depth) == s
      # (a)  cmd: the next ones in line with it, where the file has them so)
      var beside = matchend(getline(s), '^\s*(\=[^()]*)\s\+\ze[^#[:blank:]]')
      return !Typing() && beside > 0 && indent(lnum) == vimzip#field#Cells(strpart(getline(s), 0, beside)) ? indent(lnum) : indent(s) + shiftwidth()
    endif
    at = s
    base = indent(s) + shiftwidth()
    s = First(p, depth)
  elseif kind ==# 'fish' && depth > 0 && code[at - 1] =~# '\<switch\>'
    # (a step in from its "case")
    while s > at && code[s - 1] !~# '^case\>'
      s = Above(s) > at ? First(Above(s), depth) : at
    endwhile
    if s <= at || line =~# '^case\>'
      return s <= at ? base : indent(s)
    elseif First(p, depth) == s
      return indent(s) + shiftwidth()
    endif
    at = s
    base = indent(s) + shiftwidth()
    s = First(p, depth)
  endif
  const Middle = kind ==# 'lua' ? '^\%(then\|else\|elseif\)\>' : kind ==# 'fish' ? '^else\>' : kind ==# 'meson' ? '^\%(else\|elif\)\>' : kind ==# 'sh' ? '^\%(then\|else\|elif\)\>' : '^$'
  if s <= at || code[s - 1] =~# Middle
    return base
  endif
  if at > 0 && code[at - 1] =~# '\%(^\|\s\)if$' && line =~# '^\%(and\|or\)\>'
    # (an "if" alone, its conditions below)
    return base
  endif
  var going = Goes(kind, line, p, inside)
  # (the first of a statement, or its second line, which the others are in line with)
  var last = s
  while true
    var q = Above(s)
    if going && q == at && at > 0 && kind =~# '^\%(lua\|sh\|r\|ps1\)$' && Goes(kind, code[s - 1], q, inside)
      # (the third line of "if a and")
      return indent(last)
    endif
    if q <= at || !Goes(kind, code[s - 1], q, inside)
      return going ? indent(last) + (last == s ? shiftwidth() : 0) : indent(s)
    endif
    last = s
    s = First(q, depth)
    if s <= at || code[s - 1] =~# Middle
      return going ? indent(last) : base
    endif
  endwhile
  return -1
enddef

# Go as gofmt has it (vim's: nothing further in after "f(a,", "a &&" and "case 1: // one")
def Go(line: string, lnum: number, p: number, at: number, base: number, inside: string): number
  const Case = '^\%(case\>\|default\s*:\)'
  if inside ==# '{'
    if line =~# Case || !Typing() && line =~ '^\h\w*:\s*\%(//.*\)\=$'
      return base - shiftwidth()
    elseif line =~ '^//' && !Typing() && indent(lnum) == base - shiftwidth()
      # (above a "case": in line with it or with what is above)
      var next = nextnonblank(lnum + 1)
      while next > 0 && getline(next) =~ '^\s*//'
        next = nextnonblank(next + 1)
      endwhile
      if trim(getline(next)) =~# '^\%(case\>\|default\s*:\)'
        return indent(lnum)
      endif
    endif
  endif
  var depth = Depth(lnum)
  var s = First(p, depth)
  if s <= at || !Goes('go', line, p, inside)
    return base
  endif
  var q = Above(s)
  return indent(s) + (q > at && Goes('go', code[s - 1], q, inside) ? 0 : shiftwidth())
enddef

# the ones no rule is known of (Markdown, plain text, a patch, Dockerfile, Nim, Haskell ...): = took them
# for C, and a list lost its levels, the Python of a ``` block its indent. They stay as they are
# (an empty line is o's or O's, which vim opens before insert mode: = does not ask about one)
export def Typing(): bool
  return mode() ==# 'i' || getline(v:lnum) !~ '\S'
enddef
export def Keep(): number
  return Typing() ? vimzip#enter#Indent() : Same(v:lnum)
enddef

# SQL, reStructuredText, Nix, YAML: = has as many styles to break as there are, and in YAML the meaning (a
# "---" went into the list above it, a script in a "|" lost its levels). Enter goes by vim's
export def KeepLines(): number
  if !Typing()
    return Same(v:lnum)
  elseif &filetype ==# 'yaml'
    var line = trim(getline(v:lnum))
    var p = prevnonblank(v:lnum - 1)
    if line =~ '^\%(---\|\.\.\.\)\%(\s\|$\)'
      return 0
    elseif line =~ '^-\%(\s\|$\)' && getline(p) =~ ':\s*\%(#.*\)\?$' && Flat(p)
      # (the lists in line with their key, as Kubernetes' files have them)
      return len(matchstr(getline(p), '^\s*\%(-\s\+\)*'))
    endif
  endif
  return eval(b:vimzip_typed_indent)
enddef

# whether the list nearest above, else below, is in line with its key
def Flat(p: number): bool
  const Key = '^\s*\%(-\s\+\)*[^#[:blank:]-].*:\s*\%(#.*\)\?$'
  for l in range(p - 1, max([1, p - 2000]), -1) + range(p + 2, min([line('$') - 1, p + 2000]))
    if getline(l) =~ Key && getline(l + 1) =~ '^\s*-\s'
      return indent(l + 1) <= len(matchstr(getline(l), '^\s*\%(-\s\+\)*'))
    endif
  endfor
  return false
enddef
