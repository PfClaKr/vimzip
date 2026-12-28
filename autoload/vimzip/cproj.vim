vim9script
# A C project without CMake: the include paths guessed for clangd and gcc (see s:GuessIncludes and
# s:HeaderEntries in vimrc). Compiled: in one with 12000 files this took 0.3 s, vim standing still.
def Dir(f: string): string
  var at = strridx(f, '/')
  return at > 0 ? strpart(f, 0, at) : fnamemodify(f, ':h')
enddef

# the C library's own headers, as a project may have one too (a stdint.h for MSVC, its own math.h)
const LIBC = 'assert complex ctype dirent errno fcntl features fenv float getopt grp iconv inttypes iso646 '
  .. 'langinfo limits locale malloc math memory netdb poll pthread pwd regex sched search semaphore setjmp '
  .. 'signal spawn stdalign stdarg stdatomic stdbool stddef stdint stdio stdlib stdnoreturn string strings '
  .. 'syslog termios tgmath threads time uchar unistd wchar wctype'
const libc = split(LIBC)->reduce((d: dict<bool>, n: string): dict<bool> => extend(d, {[n .. '.h']: true}), {})

# a compile_commands.json's entries: one for each source folder, with the folders that hold headers
# (and their parents, for "lib/x.h") as include paths; none when there are too many to guess from
export def Guess(root: string, files: list<string>): list<dict<any>>
  var incs: dict<bool> = {}
  var dirs: dict<string> = {}
  var after: dict<bool> = {}
  for f in files
    if f =~? '\.\(h\|hh\|hpp\|hxx\|inl\)$'
      var d = Dir(f)
      if has_key(libc, strpart(f, len(d) + 1))
        after[d] = true
      endif
      if !has_key(incs, d)
        incs[d] = true
        if stridx(Dir(d), root) == 0
          incs[Dir(d)] = true
        endif
        if len(incs) > 300
          return []
        endif
      endif
    else
      dirs[Dir(f)] = f
    endif
  endfor
  if len(dirs) > 2000
    return []
  endif
  # (a folder with a header named as one of the system's: for #include "x.h" only, and else after the
  # system's folders. As the others it gave <stdint.h> from jemalloc's msvc_compat, and every file of
  # redis 18 errors)
  var flags = mapnew(filter(sort(keys(incs)), (_, v) => !has_key(after, v)), (_, v) => '-I' .. v)
  for d in sort(keys(after))
    extend(flags, ['-iquote', d, '-idirafter', d])
  endfor
  return mapnew(values(dirs), (_, f): dict<any> => ({directory: root, file: f,
    arguments: [f =~? '\.c$' ? 'cc' : 'c++'] + flags + ['-c', f]}))
enddef

# an entry for each folder with headers but no source: a copy of the nearest source folder's; how
# many were added
export def Headers(root: string, db: list<any>): number
  var sources = Unity(db)
  # (from sources in the project's main language: a C++ header copying a C test's flags was C)
  var cxx = '\.\(cc\|cpp\|cxx\|c++\|C\|mm\)$'
  var ncxx = 0
  var have: dict<any> = {}
  for e in db
    ncxx += e.file =~# cxx ? 1 : 0
    have[fnamemodify(e.file[0] == '/' ? e.file : e.directory .. '/' .. e.file, ':h')] = e
  endfor
  var lang = ncxx * 2 > len(db) ? cxx : '\.\(c\|m\)$'
  var from = filter(copy(have), (_, v) => v.file =~# lang)
  from = empty(from) ? have : from
  var folders: dict<bool> = {}
  for f in systemlist('rg --no-config --files -g "*.{h,hh,hpp,hxx,inl}" ' .. shellescape(root))
    folders[Dir(f)] = true
  endfor
  # the nearest source folder: one under the deepest folder the two share (not a test's, if one as
  # near is not), found by walking up (comparing every pair took a minute on 1,500 folders)
  var near: dict<any> = {}
  for [sd, e] in items(from)
    var p = sd
    var t = sd =~# '/tests\=\(/\|$\)'
    while true
      if has_key(near, p) && (!near[p].test || t)
        break
      endif
      near[p] = {e: e, test: t}
      var up = fnamemodify(p, ':h')
      if up == p
        break
      endif
      p = up
    endwhile
  endfor
  var added = 0
  for d in sort(keys(folders))
    if has_key(have, d)
      continue
    endif
    var p = d
    while !has_key(near, p) && fnamemodify(p, ':h') != p
      p = fnamemodify(p, ':h')
    endwhile
    if !has_key(near, p) || added >= 2000
      break
    endif
    var best = near[p].e
    var e = deepcopy(best)
    var file = d .. '/vimzip-headers.' .. fnamemodify(best.file, ':e')
    if has_key(e, 'arguments')
      map(e.arguments, (_, v) => v ==# best.file ? file : v)
    elseif has_key(e, 'command')
      e.command = substitute(e.command, '\V' .. escape(best.file, '\'), escape(file, '&\'), 'g')
    endif
    e.file = file
    add(db, e)
    added += 1
  endfor
  return added + sources
enddef

# a unity build (UNITY_BUILD in CMake) lists only the files CMake made of several sources each: an
# entry for each of those sources, which else had no flags ("file not found" at their #includes)
def Unity(db: list<any>): number
  var more: list<any> = []
  for e in db
    var name = e.file[0] == '/' ? e.file : e.directory .. '/' .. e.file
    if name !~# '/Unity/unity_\d\+_\w\+\.\w\+$' || !filereadable(name)
      continue
    endif
    for l in readfile(name)
      var source = matchstr(l, '^#include "\zs/.*\ze"$')
      if source != ''
        var c = deepcopy(e)
        if has_key(c, 'command')
          c.command = substitute(c.command, '\V' .. escape(e.file, '\'), escape(shellescape(source), '&\'), 'g')
        elseif has_key(c, 'arguments')
          map(c.arguments, (_, v) => v ==# e.file ? source : v)
        endif
        c.file = source
        add(more, c)
      endif
    endfor
  endfor
  extend(db, more)
  return len(more)
enddef
