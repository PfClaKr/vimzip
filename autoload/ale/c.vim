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
