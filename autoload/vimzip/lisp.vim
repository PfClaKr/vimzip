vim9script
# 'indentexpr' of the Lisps: vim's own put the lines of a docstring a step in, which changed the text, counted the
# brackets in it, and knew no form of Emacs Lisp (condition-case, with-temp-buffer): what is in them went under the first argument

# how many of its arguments come before the body, in Emacs Lisp
const Body = {let: 1, 'let*': 1, if: 2, when: 1, unless: 1, while: 1, dolist: 1, dotimes: 1, lambda: 1, progn: 0, prog1: 1, prog2: 2,
  'condition-case': 2, 'unwind-protect': 1, catch: 1, 'save-excursion': 0, 'save-restriction': 0, 'save-match-data': 0, 'save-window-excursion': 0,
  'eval-when-compile': 0, 'eval-and-compile': 0, 'eval-after-load': 1, pcase: 1, 'pcase-let': 1, 'pcase-let*': 1, 'pcase-dolist': 1, 'if-let': 2, 'if-let*': 2,
  'when-let': 1, 'when-let*': 1, 'cl-flet': 1, 'cl-labels': 1, 'cl-letf': 1, 'cl-case': 1, 'cl-dolist': 1, 'cl-dotimes': 1, 'cl-destructuring-bind': 2,
  'letrec': 1, 'named-let': 2, 'use-package': 1, 'let-alist': 1, 'with-local-quit': 0, 'ert-deftest': 2, 'with-temp-buffer': 0, 'with-no-warnings': 0, 'with-demoted-errors': 1,
  'with-output-to-string': 0, 'ignore-errors': 0, 'cl-block': 1, 'with-silent-modifications': 0, 'with-syntax-table': 1}

# what is open before a line: [its column, its line, the columns and lines of what is in it so far, whether quoted], and whether in a string
def Before(lnum: number): list<any>
  # (a "(" in the first column begins a form; one in a docstring may as well: from the start, up to 3000 lines)
  var from = max([1, lnum - 3000])
  while from > 1 && getline(from) !~ '^('
    from -= 1
  endwhile
  var stack: list<any> = []
  var text = false
  var tick = ''
  for l in range(from, lnum - 1)
    var line = getline(l)
    var i = 0
    var new = true
    while i < len(line)
      if text
        var e = matchend(line, '\%(\\.\|[^\\"]\)*"', i)
        if e < 0
          break
        endif
        text = false
        i = e
        new = true
        continue
      endif
      var c = line[i]
      if c =~ '\s'
        new = true
        i += 1
        continue
      elseif c ==# ';'
        break
      endif
      if new && !empty(stack) && c !~ '[])}]'
        add(stack[-1][2], [vimzip#field#Cells(strpart(line, 0, i)), l, i])
      endif
      new = false
      if c ==# '"'
        text = true
        i += 1
      elseif c ==# '\' || c ==# '?' && line[i + 1] ==# '\'
        i += c ==# '?' ? 3 : 2
      elseif c ==# '?' && line[i + 1] =~ '[]["();]'
        i += 2
      elseif c =~ '[[({]'
        add(stack, [vimzip#field#Cells(strpart(line, 0, i)), l, [], c !=# '(' || tick ==# "'" || tick ==# '#'])
        new = true
        i += 1
      elseif c =~ '[])}]'
        if !empty(stack)
          remove(stack, -1)
        endif
        new = true
        i += 1
      else
        i += 1
      endif
      tick = c
    endwhile
  endfor
  return [stack, text]
enddef

export def Indent(own: string): number
  vimzip#blocks#Anew()
  var lnum = v:lnum
  var [stack, text] = Before(lnum)
  if text
    return vimzip#blocks#Typing() ? indent(prevnonblank(lnum - 1)) : vimzip#blocks#Same(lnum)
  elseif own !=# ''
    return eval(own)
  elseif expand('%:e') !=# 'el'
    return lispindent(lnum)
  elseif empty(stack)
    return 0
  endif
  var [col, at, parts, quoted] = stack[-1]
  if empty(parts)
    return col + 1
  endif
  var head = strpart(getline(parts[0][1]), parts[0][2])->matchstr('^[^][ \t(){}";'']\+')
  if quoted || head ==# '' || head[0] =~ '[:0-9]'
    return col + 1
  elseif head =~# '^\%(cl-\)\=def\|^define-'
    return col + 2
  endif
  var args = len(parts) - 1
  var n = has_key(Body, head) ? Body[head] : head =~# '^\%(with\|save\|when\|while\|do\)-' ? 1 : -1
  if n >= 0
    return args >= n ? col + 2 : args == 0 || parts[-1][1] == at ? col + 4 : parts[-1][0]
  endif
  # (in line with the first argument beside the name, else with the name)
  return args > 0 && parts[1][1] == parts[0][1] ? parts[1][0] : col + 1
enddef
defcompile
