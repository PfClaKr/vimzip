vim9script
# the problems of a build as "file:line:col: error: what", whichever tool says them: vim's own patterns
# took "5" for the text of TypeScript's a.ts:3:5 (npm run build) and Rust's --> a.rs:3:5, and knew
# nothing of ESLint's, esbuild's, Maven's, .NET's, Kotlin's, Python's and OCaml's

def Kind(word: string): string
  return word =~? '^w' ? 'warning' : 'error'
enddef

# (the others, which are most of them, are not looked at further)
const Told = '\C:\d\|--> \|[Ee]rror\|ERROR\|[Ww]arn\|WARNING\|Exception\|Exit\|Interrupt\|File "\|^\s\+at \|● \|(\d\+[,)]\|:\[\d\|^[/~.[:alnum:]]\S*\.\a\w*$'

export def Lines(lines: list<string>): list<string>
  var out: list<string> = []
  # the kind and text of a problem whose place comes after them; a place whose text does
  var said: list<string> = []
  var place = ''
  # the file ESLint's next lines are of
  var file = ''
  for full in vimzip#tools#Plain(lines)
    if place ==# '' && full !~ Told
      add(out, full)
      continue
    endif
    var line = substitute(full, '\s\+$', '', '')
    var m: list<string> = []
    if place !=# '' && line =~ '\S'
      m = matchlist(line, '^\C\(Error\|Warning\)[^:]*: \(.*\)')
      if place[0] !=# '"'
        # (Next.js, GHC: the line below)
        add(out, place .. ': error: ' .. substitute(trim(line), '^\%(Type error: \|• \)', '', ''))
        place = ''
        continue
      elseif !empty(m)
        add(out, strpart(place, 1) .. ': ' .. Kind(m[1]) .. ': ' .. m[2])
        place = ''
        continue
      endif
    endif
    # Rust
    m = matchlist(line, '^\C\(error\|warning\)\%(\[[[:alnum:]_:]\+\]\)\?: \(.*\)')
    if !empty(m)
      said = [m[1], m[2]]
      continue
    endif
    m = matchlist(line, '^\s*--> \(.\{-}:\d\+:\d\+\)$')
    if !empty(m)
      if !empty(said)
        add(out, m[1] .. ': ' .. said[0] .. ': ' .. said[1])
      endif
      said = []
      continue
    endif
    # esbuild, Vite
    m = matchlist(line, '^[^[:alnum:][:blank:]]\+ \[\(ERROR\|WARNING\)\] \(.*\)')
    if !empty(m)
      said = [Kind(m[1]), m[2]]
      continue
    endif
    m = matchlist(line, '^\s\+\(\S.\{-}:\d\+:\d\+\):$')
    if !empty(m) && !empty(said)
      add(out, m[1] .. ': ' .. said[0] .. ': ' .. said[1])
      said = []
      continue
    endif
    # TypeScript for a terminal
    m = matchlist(line, '^\(\S.\{-}:\d\+:\d\+\) - \(error\|warning\) TS\d\+: \(.*\)')
    if !empty(m)
      add(out, m[1] .. ': ' .. m[2] .. ': ' .. m[3])
      continue
    endif
    # Next.js; GHC
    m = matchlist(line, '^\(\./\S.\{-}:\d\+:\d\+\)$\|^\(\S.\{-}\.l\?hs:\d\+:\d\+\): error:\%( \[GHC-\d\+\]\)\?$')
    if !empty(m)
      place = m[1] .. m[2]
      continue
    endif
    # ESLint
    if line =~ '^\%([/~.]\|\a:\|\w\)[^:]*\.\a\w*$' && filereadable(line)
      file = line
      continue
    endif
    m = matchlist(line, '^\s\+\(\d\+:\d\+\)\s\+\(error\|warning\)\s\+\(.*\)')
    if !empty(m) && file !=# ''
      add(out, file .. ':' .. m[1] .. ': ' .. m[2] .. ': ' .. m[3])
      continue
    endif
    # Maven; sbt
    m = matchlist(line, '^\[\(ERROR\|WARNING\)\] \(\S.\{-}\):\[\(\d\+\),\(\d\+\)\] \(.*\)')
    if !empty(m)
      add(out, m[2] .. ':' .. m[3] .. ':' .. m[4] .. ': ' .. Kind(m[1]) .. ': ' .. m[5])
      continue
    endif
    m = matchlist(line, '^\[\(error\|warn\)\] \(\S.\{-}:\d\+:\%(\d\+:\)\?\) \(.*\)')
    if !empty(m)
      add(out, m[2] .. ' ' .. Kind(m[1]) .. ': ' .. m[3])
      continue
    endif
    # .NET, MSVC (their project file left out); Kotlin
    m = matchlist(line, '^\s*\(\S.\{-}\)(\(\d\+\)\%(,\(\d\+\)\)\?): \%(fatal \)\?\(error\|warning\) \u\+\d\+ \?: \(.\{-}\)\%( \[[^]]*proj\]\)\?$')
    if !empty(m)
      add(out, m[1] .. ':' .. m[2] .. ':' .. (m[3] ==# '' ? '' : m[3] .. ':') .. ' ' .. m[4] .. ': ' .. m[5])
      continue
    endif
    m = matchlist(line, '^\([ew]\): \%(file://\)\?\(/.\{-}\):\%( (\(\d\+\), \(\d\+\)):\|\(\d\+\):\(\d\+\):\?\) \(.*\)')
    if !empty(m)
      add(out, m[2] .. ':' .. m[3] .. m[5] .. ':' .. m[4] .. m[6] .. ': ' .. Kind(m[1]) .. ': ' .. m[7])
      continue
    endif
    # Python, whose last file is where it is, and OCaml, which says what below
    m = matchlist(line, '^\s*File "\([^"]\+\)", lines\? \(\d\+\)\%(-\d\+\)\?\(, characters \(\d\+\)\)\?')
    if !empty(m)
      if m[3] !=# '' || filereadable(m[1]) && m[1] !~ '/\%(site-packages\|lib/python[0-9.]\+\)/' || place ==# ''
        place = '"' .. m[1] .. ':' .. m[2] .. (m[3] ==# '' ? '' : ':' .. (str2nr(m[4]) + 1))
      endif
      continue
    endif
    m = matchlist(line, '^\([[:alnum:]_.]*\%(Error\|Exception\|Exit\|Interrupt\)\)\%(: \(.*\)\)\?$')
    if !empty(m)
      if place[0] ==# '"'
        add(out, strpart(place, 1) .. ': error: ' .. line)
        place = ''
      else
        said = ['error', line]
      endif
      continue
    endif
    # Node, Jest: the first of the project's files
    m = matchlist(line, '^\s*● \(.*\)')
    if !empty(m)
      said = ['error', m[1]]
      continue
    endif
    m = matchlist(line, '^\s\+at \%(.*(\)\?\%(file://\)\?\([^()]\{-}\):\(\d\+:\d\+\))\?$')
    if !empty(m)
      if !empty(said) && m[1] !~ '^node:\|node_modules/' && filereadable(m[1])
        add(out, m[1] .. ':' .. m[2] .. ': ' .. said[0] .. ': ' .. said[1])
        said = []
      endif
      continue
    endif
    add(out, line)
  endfor
  # (Maven says all of them twice)
  var seen: dict<bool> = {}
  return filter(out, (_, l) => {
    var again = has_key(seen, l) && l =~ ': \%(error\|warning\): '
    seen[l] = true
    return !again
  })
enddef
