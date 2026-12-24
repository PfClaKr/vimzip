" ALE's own file of this name, with compile_commands.json looked for by plain names: each folder above
" the file times each build folder's name was made a full path first (77 of them, three times as a C
" file opened: 4 ms), the absolute ones the same for every folder
runtime pack/vimzip/start/ale/autoload/ale/c.vim

function! ale#c#FindCompileCommands(buffer) abort
  let file = ale#path#FindNearestFile(a:buffer, 'compile_commands.json')
  if !empty(file)
    return [fnamemodify(file, ':h'), file]
  endif
  let dirs = ale#Var(a:buffer, 'c_build_dir_names')
  for path in ale#path#Upwards(expand('#' . a:buffer . ':p:h'))
    for name in dirs
      if filereadable((name[0] ==# '/' ? '' : path . '/') . name . '/compile_commands.json')
        let dir = ale#path#GetAbsPath(path, name)
        return [ale#path#IsAbsolute(name) ? fnamemodify(dir, ':h') : path, dir . '/compile_commands.json']
      endif
    endfor
    let dirs = filter(copy(dirs), 'v:val[0] !=# "/"')
  endfor
  return ['', '']
endfunction

" a build's command cut into its words as the shell does it. ALE took a ' inside "..." for a quote and a
" ( for one to be closed, and cut "\"my app\"" at the space: after one such define (CMake's
" NAME="my app", or it's) every option was one word with it, or the command ended in an open quote, and
" the file was checked with the wrong options or not at all
let s:word = '\%(\$([^)]*)\|\\.\|''[^'']*''\|"\%(\\.\|[^"\\]\)*"\|`[^`]*`\|[^ \t''"\\`]\|[''"\\`]\)\+'
function! ale#c#ShellSplit(line) abort
  let words = []
  let at = 0
  while 1
    let [w, _, at] = matchstrpos(a:line, s:word, at)
    if at < 0
      return empty(words) ? [''] : words
    endif
    call add(words, w)
  endwhile
endfunction
" (given to ALE as plain words, for it to quote; not those of a make line with a command in it,
" `pkg-config --cflags x`, which the shell is to run)
function! s:Live(word) abort
  return substitute(a:word, '\\.\|''[^'']*''\|"\%(\\.\|[^"\\]\)*"',
        \ '\=submatch(0)[0] ==# "\"" ? substitute(submatch(0), "\\\\.", "", "g") : ""', 'g')
endfunction
" of the build's -f, -m, -O and -W options, those that change what the code means. The others only tell its
" compiler how to make the program, and clang knows few of gcc's (-fanalyzer, -fconcepts) and none for
" another processor (-mcpu=cortex-m4): it stopped at that, an error at line 1, and nothing in the file was
" checked. Nor what makes a warning an error, or stops at the first: the checker's warnings are others
let s:means = '^-\%(f\%(no-\)\=\%(exceptions\|rtti\|pic\|PIC\|pie\|PIE\|short-\%(enums\|wchar\)\|\%(un\)\=signed-char\|openmp\%(-simd\|=\S\+\)\='
      \ . '\|blocks\|coroutines\|char8_t\|ms-extensions\|gnu89-inline\|sized-deallocation\|aligned-\%(allocation\|new\)\|freestanding'
      \ . '\|hosted\|builtin\%(-\w\+\)\=\|\%(lax-vector-conversions\|declspec\|gnu-keywords\|asm\|trigraphs\|operator-names\|permissive'
      \ . '\|access-control\|fast-math\|experimental-library\)\|constexpr-\%(depth\|steps\)=\d\+\|template-depth[=-]\d\+\)'
      \ . '\|m\%(\%(no-\)\=\%(sse[0-9.]*\|ssse3\|sse4a\|avx\%(2\|512\w\+\|vnni\)\=\|fma4\=\|bmi2\=\|aes\|pclmul\|popcnt\|f16c\|sha\|lzcnt\|cx16'
      \ . '\|rdrnd\|rdseed\|adx\|movbe\|crc32\|gfni\|vaes\|rtm\|xsave\)\|32\|64\|arch=\%(arm\|rv\|mips\|la\|power\)\@!\S\+\)'
      \ . '\|O[0-3sgz]\=\|W\%(error\|fatal-errors\|a,\|l,\|p,\)\@!.*\|w\)$'
function! s:Meant(words) abort
  let kept = []
  let skip = 0
  for w in a:words
    if skip
      let skip = 0
    elseif w ==# '-Xclang'
      let skip = 1
    elseif w !~# '^-[fmOWw]' || w =~# s:means
      call add(kept, w)
    endif
  endfor
  return kept
endfunction
let s:ParseCFlags = funcref('ale#c#ParseCFlags')
function! ale#c#ParseCFlags(path_prefix, should_quote, raw) abort
  if !a:should_quote && match(map(copy(a:raw), 's:Live(v:val)'), '`\|\$(') >= 0
    return s:ParseCFlags(a:path_prefix, 0, a:raw)
  endif
  let words = []
  for w in a:raw
    if w[0] ==# '@'
      let words += map(ale#c#ExpandAtArgs(a:path_prefix, [w]), 'vimzip#cmake#bare(v:val)')
    else
      call add(words, a:should_quote ? w : vimzip#cmake#bare(w))
    endif
  endfor
  return s:ParseCFlags(a:path_prefix, 1, s:Meant(words))
endfunction
