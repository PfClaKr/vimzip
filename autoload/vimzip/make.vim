vim9script
# 'indentexpr' for makefiles. A tab at the start of a line makes it a recipe: vim's own gave one to variables and
# rules after a recipe or an ifdef, took those of recipes, and moved what follows a \ by what is before it.

const Name = '\%(\$(\%([^()]\|([^()]*)\)*)\|\${[^}]*}\|[^[:blank:]:=#$]\|\$[^({]\)\+'
const Assign = '^\s*\%(\%(export\|override\|private\|unexport\)\s\+\)*' .. Name .. '\s*\%(:\{1,3}\|[+?!]\)\=='
const Rule = '^\s*\%(\$(\%([^()]\|([^()]*)\)*)\|\${[^}]*}\|[^:=#$]\|\$[^({]\)\+::\=\%([^:=]\|$\)'
const RuleVar = '^\s*\%(\$(\%([^()]\|([^()]*)\)*)\|\${[^}]*}\|[^:=#$]\|\$[^({]\)\+::\=\s*\%(\%(export\|override\|private\)\s\+\)*' .. Name .. '\s*\%(:\{1,3}\|[+?!]\)\=='
const If = '^\s*ifn\=\%(eq\|def\)\>'
const Middle = '^\s*\%(else\|endif\)\>'
const Word = '^\s*\%(-\=include\|sinclude\|export\|unexport\|override\|private\|define\|endef\|undefine\|vpath\|load\)\>'
# (nmake's, BSD's)
const Nmake = '^!\|^\.\s*\%(if\|el\|endif\|for\|endfor\)'
const Define = '^ *\%(\%(override\|export\)\s\+\)*define\>\%(.*=\s*\S\)\@!'
const Goes = '\%(^\|[^\\]\)\%(\\\\\)*\\$'

# the first line of what line n goes on from
def First(n: number): number
  var at = n
  while at > 1 && getline(at - 1) =~ Goes
    at -= 1
  endwhile
  return at
enddef

# the line before that is no comment and not empty, its first one
def Before(n: number): number
  var at = prevnonblank(n - 1)
  while at > 0
    at = First(at)
    if getline(at) !~ '^\s*#'
      return at
    endif
    at = prevnonblank(at - 1)
  endwhile
  return 0
enddef

# (a b \, c: d)
def Whole(n: number): string
  var line = getline(n)
  var at = n
  while line =~ Goes && line !~ '[:=]' && at < line('$')
    at += 1
    line = strpart(line, 0, strlen(line) - 1) .. getline(at)
  endwhile
  return line
enddef

def IsRule(line: string): bool
  return line !~ Assign && line =~ Rule && line !~ RuleVar && line !~ If && line !~ Middle && line !~ Word
enddef

# the rule whose recipe a line n may belong to, 0 if none
def RuleOf(n: number): number
  var at = Before(n)
  while at > 0
    var line = getline(at)
    if line[0] !=# "\t" && line !~ If && line !~ Middle && line !~ Nmake
      return IsRule(Whole(at)) ? at : 0
    endif
    at = Before(at)
  endwhile
  return 0
enddef

# the ifdef an else or endif is of, 0 if none
def Opener(n: number): number
  var depth = 1
  var at = n - 1
  while at > 0
    var line = getline(at)
    if line =~ '^ *endif\>'
      depth += 1
    elseif line =~ '^ *ifn\=\%(eq\|def\)\>'
      depth -= 1
      if depth == 0
        return at
      endif
    endif
    at -= 1
  endwhile
  return 0
enddef

# how far this file puts in what is in an ifdef
def Step(n: number): number
  for at in range(n - 1, max([1, n - 300]), -1)
    if getline(at) =~ '^ *ifn\=\%(eq\|def\)\>' && getline(at + 1) =~ '^ *[^[:blank:]#]'
      return max([0, indent(at + 1) - indent(at)])
    endif
  endfor
  return 2
enddef

# (in a define ... endef: read once for lines that follow each other)
augroup vimzip_make
augroup END
var last = [0, 0, 0]
var within = false
def InDefine(n: number): bool
  if last[0] == bufnr() && last[1] == n - 1 && b:changedtick - last[2] <= 1
    var line = getline(n - 1)
    within = line =~ Define ? true : line =~ '^ *endef\>' ? false : within
  else
    var view = winsaveview()
    cursor(n, 1)
    within = getline(search(Define .. '\|^ *endef\>', 'bnW')) =~ Define && n > 1
    winrestview(view)
  endif
  last = [bufnr(), n, b:changedtick]
  return within
enddef

# (a recipe: tabs)
var tabs = false
def Tabs(to: number): number
  tabs = true
  return to
enddef

# what goes on after a \
def GoesOn(n: number, line: string, typed: bool): number
  var first = First(n)
  var start = getline(first)
  if start =~ '^\s*#' || !typed && (start =~ '^\S' && start !~ '[:=]' || line =~ '^@\u\w*@')
    return typed ? indent(n - 1) : -1
  elseif start[0] ==# "\t" && RuleOf(first) > 0
    # (a shell's lines have their own shape)
    return typed ? Tabs(indent(n - 1) + (n - 1 == first ? &tabstop : 0)) : line[0] ==# "\t" ? -1 : Tabs(max([&tabstop, indent(n)]))
  elseif typed && n - 1 > first
    return Tabs(indent(n - 1))
  elseif typed || indent(n) <= indent(first) && line !~ '^\s*[)}]'
    if n - 1 > first && indent(n - 1) > indent(first)
      return indent(n - 1)
    endif
    var value = start =~ Assign ? matchstr(start, Assign .. '\s*\ze[^[:blank:]\\]') : ''
    var to = value !=# '' ? vimzip#field#Cells(value) : indent(first) + &tabstop
    return typed ? Tabs(to) : to
  elseif n - 1 > first && start =~ Assign && getline(first + 1)[0] ==# line[0] && join(getline(first, n)) !~ '[(){}]'
    # (a list: one under the other)
    return indent(first + 1) == indent(n) ? -1 : indent(first + 1)
  endif
  return -1
enddef

def Now(n: number, line: string, typed: bool): number
  if n > 1 && getline(n - 1) =~ Goes
    return GoesOn(n, line, typed)
  elseif InDefine(n) && line !~ '^\s*endef\>'
    return typed ? indent(prevnonblank(n - 1)) : -1
  elseif line =~ '^\s*#'
    return -1
  elseif line =~ Middle && (typed || line[0] !=# "\t" || RuleOf(n) == 0)
    var of = Opener(n)
    return of > 0 ? indent(of) : -1
  endif
  var rule = RuleOf(n)
  if typed && line =~ '^\s*[^[:blank:]#:]\+::\=$'
    # (a new rule's name, typed where a recipe was)
    return 0
  elseif typed && line !~ '\S'
    if getline(n - 1) !~ '\S'
      return 0
    endif
    var before = First(n - 1)
    if rule > 0 && (before == rule ? getline(rule) !~ '^\s*\.[A-Z_]\+\s*:' : getline(before)[0] ==# "\t" || getline(before) =~ If .. '\|' .. Middle && getline(Before(before))[0] ==# "\t")
      return Tabs(&tabstop)
    elseif getline(before) =~ '^ *\%(ifn\=\%(eq\|def\)\|else\)\>'
      return indent(before) + Step(before)
    endif
    return indent(before)
  elseif rule > 0 && line[0] ==# "\t"
    return Tabs(&tabstop)
  elseif rule > 0 && line[0] ==# ' ' && line !~ Assign && line !~ If && line !~ Word && !IsRule(line)
    return getline(rule) =~ '^\s*\.[A-Z_]\+\s*:' ? -1 : Tabs(&tabstop)
  endif
  if !typed && line[0] ==# "\t" && line !~ Assign && line !~ If && line !~ Middle && line !~ Word && !IsRule(line)
    # (a recipe, of what a makefile's own maker puts before it)
    return -1
  endif
  # beside the line before it, or in the ifdef that is before it
  var at = Before(n)
  while at > 0 && getline(at)[0] ==# "\t" && RuleOf(at) > 0
    at = Before(at)
  endwhile
  if at == 0
    return 0
  elseif getline(at) =~ '^ *\%(ifn\=\%(eq\|def\)\|else\)\>'
    var deep = indent(n) - indent(at)
    return typed || deep >= 0 && deep <= &tabstop ? -1 : indent(at)
  endif
  return typed ? -1 : indent(at)
enddef

# 'expandtab' and 'preserveindent' as they were, once the line has its indent
var own: list<any> = []
def Back()
  autocmd! vimzip_make
  if !empty(own)
    setbufvar(own[0], '&expandtab', own[1])
    setbufvar(own[0], '&preserveindent', own[2])
  endif
  own = []
enddef

export def Indent(): number
  Back()
  tabs = false
  var line = getline(v:lnum)
  var typed = line !~ '\S' || mode() =~# '^[iR]'
  var to = Now(v:lnum, line, typed)
  if typed ? !tabs && to >= &tabstop : !tabs || line[0] ==# "\t"
    # (the tabs and spaces that are there stay, and no new tab: that could make it a recipe)
    own = [bufnr(), &l:expandtab, &l:preserveindent]
    &l:preserveindent = !typed
    &l:expandtab = typed || !tabs && to >= 0 && to != indent(v:lnum)
    augroup vimzip_make
      autocmd SafeState,InsertCharPre,InsertLeave,InsertEnter,BufLeave * Back()
    augroup END
  endif
  return to
enddef
