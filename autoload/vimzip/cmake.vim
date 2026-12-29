" CMake projects: what CMake says of itself, and the commands to configure and build (see "CMake
" projects" and s:BuildCommand in vimrc)

" the generator to ask for, '' to leave it to CMake: its own choice, make, stops where only ninja is
" installed, and one set in the shell for an IDE (Xcode) writes no compile_commands.json
function! vimzip#cmake#generator() abort
  if $CMAKE_GENERATOR =~# 'Makefiles\|Ninja'
    return ''
  elseif executable('make') || executable('gmake')
    return $CMAKE_GENERATOR ==# '' ? '' : 'Unix Makefiles'
  endif
  return executable('ninja') || executable('ninja-build') ? 'Ninja' : ''
endfunction

" the project's files CMake read for the build folder dir (each CMakeLists.txt, what they include,
" a config.h.in), by its file API, asked for with vimzip#cmake#ask; not CMake's own modules
function! vimzip#cmake#ask(dir) abort
  silent! call mkdir(a:dir . '/.cmake/api/v1/query', 'p')
  silent! call writefile([], a:dir . '/.cmake/api/v1/query/cmakeFiles-v1')
endfunction
function! vimzip#cmake#inputs(dir) abort
  let reply = glob(escape(a:dir, '[]*?{}\') . '/.cmake/api/v1/reply/cmakeFiles-v1-*.json', 1, 1)
  if empty(reply)
    return []
  endif
  try
    let got = json_decode(join(readfile(reply[-1]), ''))
    let own = filter(got.inputs, '!get(v:val, "isCMake") && !get(v:val, "isGenerated")')
    return map(own, '(v:val.path[0] ==# "/" ? "" : got.paths.source . "/") . v:val.path')
  catch
    return []
  endtry
endfunction

" CMake's errors and warnings as file:line: error: text, the text (several lines) on one; a file is
" named from the project's top folder
function! vimzip#cmake#errors(lines, top) abort
  let out = []
  let at = ''
  for l in a:lines
    let m = matchlist(l, '^CMake \(Error\|Warning\) \%(in\|at\) \(.\{-}\):\(\d\+\)\%( (.*)\)\=:\s*$')
    if !empty(m)
      let at = (m[2][0] ==# '/' ? '' : a:top . '/') . m[2] . ':' . m[3] . ': ' . tolower(m[1]) . ':'
      call add(out, at)
    elseif at !=# '' && l =~# '^  \s*\S'
      let out[-1] .= ' ' . trim(l)
    elseif l =~# '\S'
      let at = ''
    endif
  endfor
  return out
endfunction

" whether the build folder dir was configured to the end, for a project under top: one whose first
" configure failed has a CMakeCache.txt but nothing to build with, and "cmake --build" there stopped at
" "No rule to make target 'Makefile'" also after the mistake was mended; a copied project's build
" folder still built the project it was copied from
function! s:Home(dir) abort
  return matchstr(get(filter(readfile(a:dir . '/CMakeCache.txt'), 'v:val =~# "^CMAKE_HOME_DIRECTORY:"'), 0, ''), '=\zs.*')
endfunction
function! s:Ready(dir, top) abort
  let home = s:Home(a:dir)
  let made = filereadable(a:dir . '/Makefile') || !empty(glob(escape(a:dir, '[]*?{}\') . '/{*.ninja,*.xcodeproj,*.sln}', 1, 1))
  return made && (home ==# '' || stridx(resolve(home) . '/', resolve(fnamemodify(a:top, ':p:h')) . '/') == 0)
endfunction
" the build folders of the project at top: build first, then the last configured. (Also a preset's,
" build/debug or out/build/x: another was configured beside it in build/ and F5 found no program; those
" of this project only, not of one it downloads and builds)
function! vimzip#cmake#builds(top) abort
  let in = a:top ==# '.' ? '' : escape(a:top, '[]*?{}\') . '/'
  let caches = filter(glob(in . 'build*/CMakeCache.txt', 1, 1) + glob(in . 'cmake-build-*/CMakeCache.txt', 1, 1), 'filereadable(v:val)')
  for in_build in ['build*/*', 'out/*', 'out/build/*']
    let caches += filter(glob(in . in_build . '/CMakeCache.txt', 1, 1), 'filereadable(v:val)
          \ && resolve(s:Home(fnamemodify(v:val, ":h"))) ==# resolve(fnamemodify(a:top, ":p:h"))')
  endfor
  call sort(caches, {a, b -> getftime(b) - getftime(a)})
  let dirs = map(caches, 'fnamemodify(v:val, ":h")')
  let own = filereadable(in . 'CMakeCache.txt') ? [a:top] : []  " (cmake . in the project itself)
  return filter(copy(dirs), 'fnamemodify(v:val, ":t") ==# "build"') + filter(copy(dirs), 'fnamemodify(v:val, ":t") !=# "build"') + own
endfunction
" what the project's own build folder was configured with (cmake -B build -DWITH_X=ON, a toolchain, where
" a package is), as a script for cmake -C: vimzip asked CMake without it, and a package it did not find
" then, or an option left off, were errors in the files. With none yet, Debug, as Space cb makes it
function! vimzip#cmake#settings(top) abort
  let lists = a:top . '/CMakeLists.txt'
  for dir in filter(vimzip#cmake#builds(a:top), 's:Ready(v:val, a:top)')[: 0]
    let out = []
    for l in readfile(dir . '/CMakeCache.txt')
      let m = matchlist(l, '^\([A-Za-z_][A-Za-z0-9_.+-]*\):\(BOOL\|STRING\|PATH\|FILEPATH\|UNINITIALIZED\)=\(.*\)$')
      if !empty(m) && m[1] !~# '^CMAKE_\%(MAKE_PROGRAM\|EXPORT_COMPILE_COMMANDS\|INSTALL_\w\+\)$\|-ADVANCED$'
            \ && m[3] !~# '-NOTFOUND$' && (dir ==# a:top || stridx(m[3], fnamemodify(dir, ':p:h')) < 0) && stridx(m[3], ']==]') < 0
        call add(out, 'set(' . m[1] . ' [==[' . m[3] . ']==] CACHE ' . (m[2] ==# 'UNINITIALIZED' ? 'STRING' : m[2]) . ' "" FORCE)')
      endif
    endfor
    return sort(out)
  endfor
  return s:Debug(lists) ? ['set(CMAKE_BUILD_TYPE Debug CACHE STRING "")'] : []
endfunction
" (with debug info, for F5, as VSCode's CMake Tools, unless the project or the shell chooses)
function! s:Debug(lists) abort
  return $CMAKE_BUILD_TYPE ==# '' && match(readfile(a:lists), 'CMAKE_BUILD_TYPE') < 0
endfunction
" the folder the project at top is built in, there or not yet
function! vimzip#cmake#dir(top) abort
  let builds = vimzip#cmake#builds(a:top)
  return get(filter(copy(builds), 's:Ready(v:val, a:top)') + builds, 0, (a:top ==# '.' ? '' : a:top . '/') . 'build')
endfunction
" the command that builds it, jobs at a time ('' if CMake has nothing here): cmake --build with a bare
" -j started every compiler at once with make, hundreds in a large project
function! vimzip#cmake#command(top, jobs) abort
  let builds = vimzip#cmake#builds(a:top)
  let ready = filter(copy(builds), 's:Ready(v:val, a:top)')
  let lists = (a:top ==# '.' ? '' : a:top . '/') . 'CMakeLists.txt'
  if empty(ready) && !filereadable(lists)
    return ''
  endif
  let dir = vimzip#cmake#dir(a:top)
  let build = 'cmake --build ' . shellescape(dir) . ' -j ' . a:jobs
  if !empty(ready)
    return build
  endif
  let gen = filereadable(dir . '/CMakeCache.txt') ? '' : vimzip#cmake#generator()
  return 'cmake -S ' . shellescape(a:top) . ' -B ' . shellescape(dir) . (gen ==# '' ? '' : ' -G ' . shellescape(gen))
        \ . (s:Debug(lists) ? ' -DCMAKE_BUILD_TYPE=Debug' : '') . ' -DCMAKE_EXPORT_COMPILE_COMMANDS=ON && ' . build
endfunction

" the programs in its build folders, wherever the project's folders put them (build/src/app)
function! vimzip#cmake#programs(top) abort
  let dirs = filter(vimzip#cmake#builds(a:top), 'v:val !=# a:top')
  return empty(dirs) ? [] : systemlist('find ' . join(map(dirs, 'shellescape(v:val)'))
        \ . ' -maxdepth 6 \( -name CMakeFiles -o -name _deps \) -prune -o -type f -perm -u+x ! -name "*.so*" ! -name "*.dylib" -print 2>/dev/null')
endfunction

" a word of a command (see ale#c#ShellSplit) without its quotes
function! vimzip#cmake#bare(word) abort
  return substitute(a:word, '\\\(.\)\|''\([^'']*\)''\|"\(\%(\\.\|[^"\\]\)*\)"',
        \ '\=submatch(0)[0] ==# "\\" ? submatch(1) : submatch(0)[0] ==# "''" ? submatch(2)
        \ : substitute(submatch(3), "\\\\\\([$`\"\\\\]\\)", "\\1", "g")', 'g')
endfunction
