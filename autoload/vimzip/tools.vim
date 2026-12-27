vim9script
# what the tools say that put a problem in ways of their own, as "file:line:col: error: what" (see build.vim):
# they were not among the problems, or as ones of a file named "luac: a.lua", "Error" or "└─ lib/a.ex"

# on one line: [pattern, file, line, col, kind, text] (numbers: the pattern's groups; '' none, a text itself)
const Single: list<list<any>> = [
  # Dart
  ['^\s*\(error\|warning\|info\) \(•\|-\) \(.\{-}\) \2 \(\S\+\):\(\d\+\):\(\d\+\) \2 \S\+$', 4, 5, 6, 1, 3],
  ['^\s*\(error\|warning\|info\) - \(\S\+\):\(\d\+\):\(\d\+\) - \(.*\) - \S\+$', 2, 3, 4, 1, 5],
  # Elixir
  ['^\*\* (\w\+Error) \(\S\+\.exs\?\):\(\d\+\)\%(:\(\d\+\)\)\?: \(.*\)', 1, 2, 3, 'error', 4],
  # PHP
  ['^\%(PHP \)\?\(Parse error\|Fatal error\|Warning\|Notice\|Deprecated\): \+\(.\{-}\) in \(\S.\{-}\)\%( on line \|:\)\(\d\+\)$', 3, 4, '', 1, 2],
  # Ruby, RuboCop
  ['^\(\S.\{-}\):\(\d\+\):in [`''][^'']*'': \(.*\)', 1, 2, '', 'error', 3],
  ['^\(\S.\{-}\):\(\d\+\):\(\d\+\): \([CWREF]\): \(.*\)', 1, 2, 3, 4, 5],
  # Pylint, Flake8
  ['^\(\S.\{-}\.pyi\?\):\(\d\+\):\(\d\+\): \(\([CRWEF]\)\u*\d\+:\? .*\)', 1, 2, 3, 5, 4],
  # Perl
  ['^\(.\{-}\) at \(\S\+\) line \(\d\+\)\(\.$\|, near .*\)', 2, 3, '', 'error', 1],
  # Lua
  ['^luac\?[0-9.]*: \(\S.\{-}\):\(\d\+\): \(.*\)', 1, 2, '', 'error', 3],
  # Nim, D, Free Pascal
  ['^\(\S.\{-}\)(\(\d\+\)\%(, \?\(\d\+\)\)\?):\? \(Error\|Fatal\|Warning\|Deprecation\): \(.*\)', 1, 2, 3, 4, 5],
  # make, Bazel, a linker that knows the line
  ['^\([^:]\+\):\(\d\+\): \*\*\* \(.*\)', 1, 2, '', 'error', 3],
  ['^\(ERROR\|WARNING\): \(/\S.\{-}\):\(\d\+\):\(\d\+\): \(.*\)', 2, 3, 4, 1, 5],
  ['^\(\S.\{-}\):\(\d\+\):(\.\S\{-}+0x\x\+): \(.*\)', 1, 2, '', 'error', 3],
  # Angular, Rollup
  ['^\s*\%(\%(Error\|\[!\] .\{-}Error\): \)\?\(\S\+\):\(\d\+\):\(\d\+\) - \(error\|warning\) TS\d\+: \(.*\)', 1, 2, 3, 4, 5],
  # Vite
  ['^\%(\[!\] .\{-}Error: \)\?\(\S\+\.\w\+\) (\(\d\+\):\(\d\+\)): \(.*\)', 1, 2, 3, 'error', 4],
  # Verilator
  ['^%\(Error\|Warning\)\%(-\w\+\)\?: \(\S.\{-}\):\(\d\+\):\(\d\+\): \(.*\)', 2, 3, 4, 1, 5],
  # go vet
  ['^vet: \(\S.\{-}\):\(\d\+\):\(\d\+\): \(.*\)', 1, 2, 3, 'error', 4],
  # Cppcheck
  ['^\(\S.\{-}\):\(\d\+\):\(\d\+\): \%(style\|performance\|portability\|information\): \(.*\)', 1, 2, 3, 'warning', 4],
  # Docker, shells
  ['^.*[Dd]ockerfile parse error on line \(\d\+\): \(.*\)', 'Dockerfile', 1, '', 'error', 2],
  ['^\(\S\+\): line \(\d\+\): \(.*\)', 1, 2, '', 'error', 3],
  # Ant
  ['^\s\+\[\w\+\] \(\S.\{-}\):\(\d\+\): \(error\|warning\): \(.*\)', 1, 2, '', 3, 4],
  # Groovy
  ['^\(\S.\{-}\.\w\+\): \d\+: \(.\{-}\) @ line \(\d\+\), column \(\d\+\)\.\?$', 1, 3, 4, 'error', 2],
  # Black
  ['^error: \(cannot parse\): \(\S.\{-}\):\(\d\+\):\(\d\+\)$', 2, 3, 4, 'error', 1],
  ['^error: cannot format \(\S.\{-}\): \(Cannot parse.\{-}\): \(\d\+\):\(\d\+\): .*', 1, 3, 4, 'error', 2],
]
# the place on a line, its text on one of the next: [pattern, file, line, col, the text's pattern (its last group), kind]
const After: list<list<any>> = [
  # GHC's warnings
  ['^\(\S.\{-}\.l\?hs\):\(\d\+\):\(\d\+\): \(warning\|error\):\%( \[.*\]\)\?$', 1, 2, 3, '^\s\+\%(• \)\?\(\S.*\)', 4],
  # Rust's panic
  ['^thread ''.*'' \%((\d\+) \)\?panicked at \(\S.\{-}\):\(\d\+\):\(\d\+\):$', 1, 2, 3, '^\(.*\)', 'error'],
  # Crystal
  ['^In \(\S.\{-}\):\(\d\+\):\(\d\+\)$', 1, 2, 3, '^Error: \(.*\)', 'error'],
  # gfortran
  ['^\(\S.\{-}\.[fF]\w*\):\(\d\+\):\(\d\+\):$', 1, 2, 3, '^\%(Fatal \)\?\(Error\|Warning\): \(.*\)', ''],
  # PowerShell
  ['^\w*\%(Error\|Exception\): \(\S.\{-}\.ps[md]\?1\):\(\d\+\)\%(:\(\d\+\)\)\?$', 1, 2, 3, '^\s\+| \([^~[:blank:]].*\)', 'error'],
  # svelte-check
  ['^\(\S.\{-}\.svelte\):\(\d\+\):\(\d\+\)$', 1, 2, 3, '^\(Error\|Warn\): \(.*\)', ''],
  # Clojure
  ['^\%(Syntax error\|Execution error\).* at .*(\(\S\{-}\):\(\d\+\)\%(:\(\d\+\)\)\?)\.$', 1, 2, 3, '^\(.*\)', 'error'],
  # Biome
  ['^\(\S.\{-}\):\(\d\+\):\(\d\+\) \%(lint\|parse\|assist\|suppressions\)\S*.* ━\+$', 1, 2, 3, '^\s\+\([×!]\) \(.*\)', ''],
  # webpack
  ['^\(ERROR\|WARNING\)\%(\[\w\+\]\)\? in \(\S\{-}\)[: ]\(\d\+\):\(\d\+\)\%(-\S*\)\?$', 2, 3, 4, '^\s*\(\S.*\)', 1],
  ['^\[tsl\] \(ERROR\|WARNING\) in \(\S.\{-}\)(\(\d\+\),\(\d\+\))$', 2, 3, 4, '^\s*\(\S.*\)', 1],
  # Node
  ['^\%(file://\)\?\(/\S.\{-}\.[cm]\?[jt]s\):\(\d\+\)$', 1, 2, '', '^\(\w*Error: .*\)', 'error'],
  # Minitest
  ['^\S\+#test_\S\+ \[\(\S.\{-}\):\(\d\+\)\]:$', 1, 2, '', '^\(.*\)', 'error'],
]
# the text first: [pattern, kind, text]
const First: list<list<any>> = [
  ['^\s*\(error\|warning\)\%(\[[^]]*\]\)\?: \(.*\)', 1, 2], ['^\(Error\|Warning\)\%( (\d\+)\)\?: \(.*\)', 1, 2],
  ['^\(\u\{1,4}\d\{3,4} .*\)', 'warning', 1], ['^invalid-syntax: \(.*\)', 'error', 1],
  ['^│ \(Error\|Warning\): \(.*\)', 1, 2], ['^ERROR: \(.*\)', 'error', 1], ['^\s\+Failure/Error: \(.*\)', 'error', 1],
  ['^\(\w*Error: .*\)', 'error', 1],
]
# then its place: file, line, col
const Then = [
  # Elixir, Gleam, Solidity, Ruff
  '^\s*\%(└─\|┌─\|-->\|╭─\[\) \?\(\S.\{-}\):\(\d\+\)\%(:\(\d\+\)\)\?\%(\]\|:\%( .*\)\?\)\?$',
  # Terraform
  '^│ \+on \(\S.\{-}\) line \(\d\+\)\%(,.*\|:\)\?$',
  # Sass
  '^\s\+\(\S\+\.\%(scss\|sass\|css\)\) \(\d\+\):\(\d\+\)\s',
  # Vitest
  '^\s*❯ \%(.* \)\?\(\S\{-}\):\(\d\+\):\(\d\+\)$',
  # Julia, RSpec
  '^in expression starting at \(\S.\{-}\):\(\d\+\)$', '^\s\+# \(\./\S.\{-}\):\(\d\+\):in ',
]
const Any = '\d'
# (most lines of a long build, looked at no further)
const Usual = '^\[ *\d\+[%/]\|^\S*\%(cc\|++\|clang\|ld\|ar\|ccache\) \|^[^ :]\+:\d\+:\d\+: \%(fatal \)\?\%(error\|warning\|note\): [^[]\|^ *\d* | '

def Of(m: list<string>, what: any): string
  return type(what) == v:t_string ? what : m[what]
enddef
def Say(file: string, lnum: string, col: string, kind: string, text: string): string
  return file .. ':' .. lnum .. ':' .. (col ==# '' ? '' : col .. ':')
    .. (kind =~? '^\%(w\|info\|notice\|depr\|[cr!]$\)' ? ' warning: ' : ' error: ') .. trim(text)
enddef

export def Plain(lines: list<string>): list<string>
  var out: list<string> = []
  # [its line in out, kind, text]; [file, line, col, the text's pattern, kind, lines left]
  var said: list<any> = []
  var place: list<any> = []
  # Scala 3's and Elm's headline, PHPUnit's test
  var head: list<any> = []
  var file = ''
  for full in lines
    var line = substitute(full, '\s\+$', '', '')
    if !empty(place)
      var t = matchlist(line, place[3])
      place[5] -= 1
      if !empty(t) && line =~ '\S'
        var two = t[2] !=# '' && place[4] ==# ''
        add(out, Say(place[0], place[1], place[2], two ? t[1] : place[4], two ? t[2] : t[1]))
        place = []
        continue
      elseif place[5] <= 0
        place = []
      endif
    endif
    if !empty(head)
      # (Scala: what is under the ^; Elm: the text, then the line's number)
      var t = head[0] ==# 'scala' ? matchlist(line, '^\s\+|\s*\([^^[:blank:]].*\)') : matchlist(line, '^\(\d\+\)|')
      if head[0] ==# 'php'
        t = matchlist(line, '^\(/\S.*\.php\):\(\d\+\)$')
        if !empty(t)
          add(out, Say(t[1], t[2], '', 'error', head[1]))
          head = []
          continue
        elseif head[1] ==# ''
          head[1] = line
          continue
        endif
      elseif !empty(t)
        add(out, head[0] ==# 'scala' ? Say(head[1], head[2], head[3], head[4], t[1]) : Say(head[1], t[1], '', 'error', head[2]))
        head = []
        continue
      elseif head[0] ==# 'elm' && line =~ '\S' && head[3]
        head[2] ..= ': ' .. line
        head[3] = false
      endif
    endif
    # (Stylelint's next lines are of it)
    if line =~ '^[^: ][^:]*\.\a\w*$'
      file = line
    endif
    if line ==# '' || line =~ Usual || line !~ Any && line !~ ':' && line !~ '\.elm$'
      add(out, full)
      continue
    endif
    var m: list<string> = []
    var done = false
    for pat in Then
      m = empty(said) ? [] : matchlist(line, pat)
      if !empty(m) && m[1] !~ '\<node_modules/\|^node:'
        remove(out, said[0])
        add(out, Say(m[1], m[2], m[3], said[1], said[2]))
        said = []
        done = true
        break
      endif
    endfor
    if done
      continue
    endif
    for [pat, f, l, c, kind, text] in Single
      m = matchlist(line, pat)
      if !empty(m)
        add(out, Say(Of(m, f), Of(m, l), Of(m, c), Of(m, kind), Of(m, text) .. (pat =~ 'near' && m[4] !=# '.' ? m[4] : '')))
        done = true
        break
      endif
    endfor
    if done
      said = []
      continue
    endif
    for [pat, f, l, c, text, kind] in After
      m = matchlist(line, pat)
      if !empty(m)
        place = [Of(m, f), Of(m, l), Of(m, c), text, Of(m, kind), 12]
        done = true
        break
      endif
    endfor
    if done
      continue
    endif
    # (where it was called from, in Ruby and Lua; Elixir's, said again below; Free Pascal's, no problems)
    if line =~ '^\s\+from \S.*:\d\+:in \|^\t\S\+:\d\+: in \|^\*\* (\w\+Error) .* on \S\+:\d\+:\d\+:$\|^\S.*(\d\+,\d\+) \%(Hint\|Note\): '
      continue
    endif
    m = matchlist(line, '^\%(\w*Error\): \(/\S.\{-}\): \(.*\) (\(\d\+\):\(\d\+\))$')
    if !empty(m)
      # (Babel counts columns from 0)
      add(out, Say(m[1], m[3], string(str2nr(m[4]) + 1), 'error', matchstr(line, '^\w*: ') .. m[2]))
      continue
    endif
    m = matchlist(line, '^-- \%(\[E\d\+\] \)\?.\{-}\(Error\|Warning\): \(\S.\{-}\):\(\d\+\):\(\d\+\) -\+$')
    if !empty(m)
      head = ['scala', m[2], m[3], string(str2nr(m[4]) + 1), m[1]]
      continue
    endif
    m = matchlist(line, '^-- \(\u[[:upper:] ]*\) -\+ \(\S.*\.elm\)$')
    if !empty(m)
      head = ['elm', m[2], m[1], true]
      continue
    elseif line =~ '^\d\+) [[:alnum:]_\\]\+::\w\+'
      head = ['php', '']
      continue
    endif
    m = matchlist(line, '^\s\+\(\d\+\):\(\d\+\)\s\+\([✖✘×⚠]\)\s\+\(.*\)')
    if !empty(m) && file !=# ''
      add(out, Say(file, m[1], m[2], m[3] ==# '⚠' ? 'warning' : 'error', m[4]))
      continue
    endif
    for [pat, kind, text] in First
      m = matchlist(line, pat)
      if !empty(m)
        said = [len(out), Of(m, kind), Of(m, text)]
        break
      endif
    endfor
    add(out, full)
  endfor
  return out
enddef
