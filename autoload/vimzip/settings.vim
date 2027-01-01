" :Settings (Space ,): every setting of vimzip's in one window, as VSCode's settings page. A change
" counts at once and is kept in ~/.config/vimzip/settings.vim, which is read after the vimrc (see
" "settings" in the vimrc); r takes it out again. Typing searches, as there: the box at the top has the
" keys at first, Tab gives them to the list (j k h l r e).

" [section, [[name, variable, kind, default, what it does, extra], ...]]
" kind: 'switch', 'choice' (extra.of: [[value, shown], ...]), 'number' (extra.min, max, step), 'text';
" and 'keys' (a shortcut), 'link' (extra.url), 'info'. extra.free: a value of one's own can be typed too;
" extra.auto: 0 is automatic, this what it comes to; extra.later: when it counts, if not at once
function! s:Table() abort
  return [
        \ ['Look', [
        \   ['Status bar theme', 'g:vimzip_theme', 'choice', 'gray', 'The colors of the status bar. Your own go in ~/.config/vimzip/themes.', {'of': s:Same(VimzipThemes(1))}],
        \   ['Code colors', 'g:vimzip_colors', 'choice', 'vimzip', "The color scheme: vimzip is VSCode's Dark+, the others are vim's own.", {'of': s:Same(uniq(sort(['vimzip'] + getcompletion('', 'color'))))}],
        \   ['Tab bar', '&showtabline', 'switch', 2, 'The open files as tabs at the top.', {'vals': [0, 2]}],
        \   ['Line numbers', '&number', 'switch', 1, 'The number of each line at its left.', {}],
        \   ['Relative line numbers', '&relativenumber', 'switch', 0, 'How far each line is from the cursor, for keys such as 5j.', {}],
        \   ['Highlight the current line', '&cursorline', 'switch', 1, 'The line the cursor is on stands out.', {}],
        \   ['Word wrap', '&wrap', 'switch', 1, 'Long lines go on below; off, they are cut at the window edge.', {}],
        \   ['Ruler at column', '&colorcolumn', 'text', '', 'A vertical line at this column, or several: 80,120.', {'empty': 'none', 'like': '^\d*\%(,\d\+\)*$', 'hint': 'a column, or several: 80,120'}],
        \   ['Indent guides', 'g:vimzip_indent_guides', 'switch', 1, 'A thin line at each level of indentation.', {}],
        \   ['Bracket colors', 'g:vimzip_bracket_colors', 'switch', 1, 'Brackets colored by how deep they are.', {}],
        \   ['Sticky scroll', 'g:vimzip_sticky', 'switch', 1, 'The function or block you are in stays at the top while scrolling.', {}],
        \   ['Mark the word under the cursor', 'g:vimzip_word_highlight', 'switch', 1, 'Wherever else it is in view.', {}],
        \   ['Smooth scrolling', 'g:vimzip_smooth_scroll', 'switch', 1, 'The mouse wheel and the touchpad scroll in small steps.', {}],
        \   ['Lines kept around the cursor', '&scrolloff', 'number', 5, 'Scrolling begins this many lines before the edge of the window.', {'min': 0, 'max': 99, 'step': 1}]]],
        \ ['Window sizes', [
        \   ['File tree width', 'g:vimzip_tree_width', 'number', 0, 'In columns; 0 follows the screen, as does each below. An edge dragged counts until vim closes.', s:Size('tree', 100)],
        \   ['Outline width', 'g:vimzip_outline_width', 'number', 0, 'In columns; 0 follows the screen.', s:Size('tagbar', 100)],
        \   ['AI agent width', 'g:vimzip_ai_width', 'number', 0, 'In columns, up to three fifths of the screen; 0 follows the screen.', s:Size('ai', 200)],
        \   ['Terminal height', 'g:vimzip_terminal_height', 'number', 0, 'In lines, up to two thirds of the screen; 0 follows the screen.', s:Size('term', 100)],
        \   ['Timeline height', 'g:vimzip_timeline_height', 'number', 0, 'In lines, at most half of the column it is in; 0 follows the screen.', s:Size('timeline', 100)],
        \   ['Search window width (%)', 'g:vimzip_search_width', 'number', 90, 'Of the screen, for files, text and the other searches.', {'min': 40, 'max': 100, 'step': 5}],
        \   ['Search window height (%)', 'g:vimzip_search_height', 'number', 80, 'Of the screen, for files, text and the other searches.', {'min': 30, 'max': 100, 'step': 5}],
        \   ['Completion list height', '&pumheight', 'number', 12, 'The most lines it shows at once.', {'min': 3, 'max': 50, 'step': 1}]]],
        \ ['Editing', [
        \   ['Auto save', 'g:vimzip_autosave', 'switch', 1, 'Files save themselves; off, only Ctrl+s and :w save (and a terminal that is cut off, so that nothing is lost).', {}],
        \   ['Format on save', 'g:vimzip_format_on_save', 'choice', 'auto', "auto: when the project has its formatter's settings. always: whenever a formatter is installed.", {'of': [[0, 'never'], ['auto', 'auto'], [1, 'always']]}],
        \   ['Close brackets and quotes', 'g:vimzip_autopairs', 'switch', 1, 'The closing one is typed with the opening one.', {}],
        \   ['Snippets', 'g:vimzip_snippets', 'switch', 1, 'A name such as for or main, then Tab, puts its code in; Tab goes to the next blank (Space cs lists them).', {}],
        \   ['Indent width', '&shiftwidth', 'number', 4, 'For files that show no indentation of their own; the others keep theirs.', {'min': 1, 'max': 16, 'step': 1, 'with': '&tabstop'}],
        \   ['Indent with spaces', '&expandtab', 'switch', 0, 'For files that show no indentation of their own; the others keep theirs.', {}],
        \   ['Spell check', '&spell', 'switch', 0, 'English words not in the dictionary are marked (zg adds one, z= corrects it).', {}],
        \   ['Search ignores case', '&ignorecase', 'switch', 1, 'For / and ? in a file.', {}],
        \   ['Case counts once a capital is typed', '&smartcase', 'switch', 1, '/name finds Name as well, /Name only Name.', {}],
        \   ['Mouse', '&mouse', 'switch', 'a', "Off, the terminal's own selection works without Shift.", {'vals': ['', 'a']}],
        \   ['Space menu after (ms)', '&timeoutlen', 'number', 800, 'How long Space is held before the menu of its keys comes up.', {'min': 200, 'max': 5000, 'step': 100}]]],
        \ ['Code', [
        \   ['Completion while typing', 'g:vimzip_complete', 'switch', !get(g:, 'vimzip_light', 0), 'The list opens by itself; off, Ctrl+Space opens it. (Off by itself in light mode.)', {}],
        \   ['Letters before the list opens', 'g:vimzip_complete_chars', 'number', 1, 'Without a language server, the words of the open files come from 3 letters on.', {'min': 1, 'max': 10, 'step': 1}],
        \   ['Enter takes the completion', 'g:vimzip_complete_enter', 'switch', 1, 'Off, Enter is a new line until one is chosen with the arrows; Tab takes the first in any case.', {}],
        \   ['Parameter hints', 'g:vimzip_signature', 'switch', !get(g:, 'vimzip_light', 0), "A function's parameters above its call, the one being typed marked. (Off by itself in light mode.)", {}],
        \   ['Check for problems', 'g:ale_enabled', 'switch', 1, 'Errors and warnings from the language servers and checkers.', {}],
        \   ['Problem text beside the code', 'g:ale_virtualtext_cursor', 'choice', 'all', 'After each line with a problem, only the line the cursor is on, or nowhere.', {'of': [['disabled', 'off'], ['current', 'current line'], ['all', 'all lines']]}],
        \   ['Popup under the mouse', '&balloonevalterm', 'switch', 1, 'The mouse resting on code shows its problem or documentation.', {}],
        \   ['CMake include paths', 'g:vimzip_cmake', 'switch', 1, 'C/C++ projects are configured with CMake in the background, to find their headers.', {'later': 'for files opened from now on'}],
        \   ['Build command', 'g:vimzip_build', 'text', '', 'What Space cb runs; empty, it is found from the project (CMake, make, cargo, npm...).', {'empty': 'automatic'}],
        \   ['Test command', 'g:vimzip_test', 'text', '', 'What Space ct runs, as bun test {file} -t {name} ({line} too); empty: pytest, cargo, go, ctest, vitest, jest, mocha or node.', {'empty': 'automatic'}],
        \   ['Show the problems when a test fails', 'g:vimzip_test_problems', 'switch', 0, 'The list of Space cp opens by itself, with each failure.', {}]]],
        \ ['Formatters', s:Formatters()],
        \ ['Debugger', [
        \   ['Ask what to run', 'g:vimzip_debug_ask', 'switch', 1, 'F5 asks for the program and its arguments; off, it starts what it would suggest.', {}],
        \   ['Stop at the first line', 'g:vimzip_debug_stop_at_start', 'switch', 0, 'Python and Go: paused before anything ran, without a breakpoint.', {'later': 'from the next start'}],
        \   ['Stop at uncaught exceptions', 'g:vimzip_debug_exceptions', 'switch', 1, 'Python and Go: paused where an exception or a panic that nothing catches was raised.', {'later': 'from the next start'}],
        \   ['Step into libraries', 'g:vimzip_debug_libraries', 'switch', 0, "Python: F11 also goes into code that is not the project's.", {'later': 'from the next start'}],
        \   ['Variables and call stack', 'g:vimzip_debug_panel', 'switch', 1, 'Python and Go: a panel with them beside the source (:Var opens it too).', {'later': 'from the next start'}],
        \   ['Python to debug with', 'g:vimzip_debug_python', 'text', '', "A path; empty, the active environment, the project's .venv, or python3.", {'empty': 'automatic', 'later': 'from the next start'}],
        \   ['Go build flags', 'g:vimzip_debug_go_flags', 'text', '', 'Given to go build for the debugger, such as -tags=integration.', {'empty': 'none', 'later': 'from the next start'}]]],
        \ ['Language servers', [['Offer to install one', 'g:vimzip_lsp_install', 'switch', 1, 'Opening a file of a language without one asks, and installs it without root.', {}]] + s:Servers()],
        \ ['Git and files', [
        \   ['Line blame', 'g:vimzip_blame', 'switch', 1, 'Who last changed the line, faintly after its end (Space gb).', {}],
        \   ['Change marks', 'g:vimzip_git_marks', 'switch', 1, 'Lines added, changed and deleted since the last commit, beside them and at the window edge.', {}],
        \   ['Ask before deleting a stash', 'g:vimzip_stash_confirm', 'switch', 1, 'In the list of stashes (Space gz). Off, d deletes at once; u brings it back either way.', {}],
        \   ['Stash new files too', 'g:vimzip_stash_untracked', 'switch', 0, 'Files git does not know yet are put away with the changes (s in the list of stashes).', {}],
        \   ['Hidden files in the tree', 'g:NERDTreeShowHidden', 'switch', 1, 'Files whose name begins with a dot.', {}],
        \   ['Reopen the last files', 'g:vimzip_session', 'switch', 1, 'vim . opens the files that were open there last time.', {'later': 'from the next start'}]]],
        \ ['Pictures', [
        \   ['How pictures are drawn', 'g:vimzip_images', 'choice', 'auto', 'auto asks the terminal. sixel and kitty are real pixels, octants and blocks are characters.', {'of': s:Same(['auto', 'sixel', 'kitty', 'octants', 'blocks']), 'later': 'for pictures opened from now on'}],
        \   ['Cell size in pixels', 'g:vimzip_cell_pixels', 'text', [], 'Width x height of a character, such as 10x20, when pictures come out in the wrong size.', {'empty': 'automatic', 'like': '^\%(\d\+x\d\+\)\=$', 'hint': 'width x height: 10x20', 'later': 'for pictures opened from now on'}],
        \   ['Web pictures in the Markdown preview', 'g:vimzip_md_web_images', 'switch', 1, 'Off, the preview downloads nothing.', {'later': 'for previews opened from now on'}]]],
        \ ['AI agent', [
        \   ['Agent', 'g:vimzip_ai', 'choice', '', 'What Space a starts; auto takes the first one installed. e types another command.', {'of': [['', 'auto'], ['claude', 'claude'], ['codex', 'codex'], ['gemini', 'gemini'], ['aider', 'aider'], ['opencode', 'opencode']], 'free': 1, 'later': 'from the next agent started'}],
        \   ['Send code to it', 'g:vimzip_ai_send', 'choice', 'code', 'Space a on a selection, Space ci on a line: into its prompt, with file and line. place: without the code.', {'of': [[0, 'off'], ['place', 'place only'], ['code', 'place and code']]}],
        \   ['Problems sent along', 'g:vimzip_ai_problems', 'switch', 1, 'The errors and warnings on the lines sent.', {}],
        \   ['Go to it after sending', 'g:vimzip_ai_focus', 'switch', 1, 'To type the question; off, the cursor stays in the code.', {}]]],
        \ ['More vim options', [
        \   ['Show spaces and tabs', 'g:vimzip_whitespace', 'switch', 0, 'Spaces as dots, tabs as arrows.', {}],
        \   ['Highlight the current column', '&cursorcolumn', 'switch', 0, 'The column the cursor is in stands out.', {}],
        \   ['Wrap at words', '&linebreak', 'switch', 1, 'A long line goes on below from a whole word.', {}],
        \   ['Wrapped lines keep their indent', '&breakindent', 'switch', 1, 'What goes on below starts under the line it belongs to.', {}],
        \   ['Break lines while typing at', '&textwidth', 'number', 0, 'A line longer than this is broken as you type; 0 never. Some kinds of files have their own.', {'min': 0, 'max': 500, 'step': 10}],
        \   ['Columns kept beside the cursor', '&sidescrolloff', 'number', 0, 'Without word wrap: scrolling sideways begins this many columns before the edge.', {'min': 0, 'max': 99, 'step': 1}],
        \   ['Fold marks', '&foldcolumn', 'number', 0, 'Columns at the left that show what is folded (zc, zo).', {'min': 0, 'max': 12, 'step': 1}],
        \   ['Mark column', '&signcolumn', 'choice', 'yes', 'Where errors and changes are marked: always there, only when there is one, or never.', {'of': [['yes', 'always'], ['auto', 'when needed'], ['no', 'never']]}],
        \   ['Show the matching bracket', '&showmatch', 'switch', 1, 'The cursor goes to it for a moment when the closing one is typed.', {}],
        \   ['Cursor past the end of a line', '&virtualedit', 'choice', '', 'Where there is no text: nowhere, in a block selection, one past the end, or anywhere.', {'of': [['', 'no'], ['block', 'in blocks'], ['onemore', 'one past'], ['all', 'anywhere']]}],
        \   ['Keys that go on to the next line', '&whichwrap', 'text', 'b,s', "b,s: Backspace and Space; with <,>,[,] the arrows too, with h,l those.", {'empty': 'none', 'like': '^\%([][bshl<>~]\%(,[][bshl<>~]\)*\)\=$', 'hint': 'some of b,s,h,l,<,>,[,]'}],
        \   ['Search as you type', '&incsearch', 'switch', 1, '/ goes to the first match before Enter.', {}],
        \   ['Highlight all matches', '&hlsearch', 'switch', 1, 'What was searched for, wherever it is (:noh until the next search).', {}],
        \   ['Search goes round', '&wrapscan', 'switch', 1, 'After the last match n goes to the first.', {}],
        \   ['Replace every match in a line', '&gdefault', 'switch', 0, ':s/a/b/ replaces all in the line without g (g then means one).', {}],
        \   ['New windows on the right', '&splitright', 'switch', 1, 'Off, :vs opens on the left.', {}],
        \   ['New windows below', '&splitbelow', 'switch', 1, 'Off, :sp opens above.', {}],
        \   ['Undo after closing', '&undofile', 'switch', 1, 'The undo history is kept when a file or vim is closed.', {}],
        \   ['Undo steps', '&undolevels', 'number', 1000, 'How many changes can be undone.', {'min': 0, 'max': 100000, 'step': 100}],
        \   ['Backup of the file before', '&backup', 'switch', 0, 'The version before the last save is kept in ~/.cache/vimzip/backup.', {}],
        \   ['Swap files', '&swapfile', 'switch', 0, "vim's own copies while editing, to recover after a crash.", {}],
        \   ['Newline at the end of the file', '&fixendofline', 'switch', 0, 'Added on saving where it is missing.', {}],
        \   ['Encodings tried', '&fileencodings', 'text', 'ucs-bom,utf-8,cp949,latin1', 'For a file being opened, the first that fits.', {'like': '^[[:alnum:]_,-]\+$', 'hint': 'names with commas: utf-8,cp949'}],
        \   ['Spell check languages', '&spelllang', 'text', 'en,cjk', 'cjk leaves Korean, Chinese and Japanese alone.', {'like': '^[[:alnum:]_,-]\+$', 'hint': 'names with commas: en,cjk'}],
        \   ['Settings inside files', '&modeline', 'switch', 1, 'A line such as vim: set ts=2: in a file counts for it.', {}],
        \   ['Commands remembered', '&history', 'number', 200, 'How many : commands and searches are kept.', {'min': 0, 'max': 10000, 'step': 100}],
        \   ['No beep', '&belloff', 'switch', 'all', "Off, the terminal's bell rings on a mistake.", {'vals': ['', 'all']}],
        \   ['Terminal title', '&title', 'switch', 0, "The file's name as the title of the terminal window.", {}],
        \   ['Rest before things update (ms)', '&updatetime', 'number', 300, 'How long the keys rest before change marks, blame and the outline follow.', {'min': 50, 'max': 10000, 'step': 100}],
        \   ['Any other options', 'g:vimzip_set', 'text', '', 'As after :set, several with blanks between: nojoinspaces matchtime=2 (:h options has them all).', {'empty': 'none'}]]],
        \ ] + s:Shortcuts() + [
        \ ['vimzip', [
        \   ['Updates', 'g:vimzip_update', 'choice', 'ask', 'ask says when a newer vimzip is out, auto downloads it too, never sends nothing.', {'of': [[0, 'never'], ['ask', 'ask'], ['auto', 'auto']]}],
        \   ['Days between looks for an update', 'g:vimzip_update_days', 'number', 7, 'How often it looks on github.com.', {'min': 1, 'max': 365, 'step': 1}],
        \   ['Light mode', 'g:vimzip_lite', 'choice', 'auto', 'Less work in the background; auto: under 2 CPUs or 1 GB of free memory.', {'of': [[0, 'off'], ['auto', 'auto'], [1, 'on']], 'later': 'from the next start'}]]],
        \ ['About', [
        \   ['Author', 'about:maker', 'link', '', 'Who makes vimzip. Enter opens the page: github.com/PfClaKr', {'shown': 'PfClaKr', 'url': 'https://github.com/PfClaKr'}],
        \   ['Source code', 'about:source', 'link', '', 'Enter opens the page: github.com/PfClaKr/vimzip', {'shown': 'github.com/PfClaKr/vimzip', 'url': 'https://github.com/PfClaKr/vimzip'}],
        \   ['Report a problem', 'about:issues', 'link', '', 'Enter opens the page: github.com/PfClaKr/vimzip/issues', {'shown': 'GitHub issues', 'url': 'https://github.com/PfClaKr/vimzip/issues'}],
        \   ['Version', 'about:version', 'info', '', 'The release of vimzip in use (:VimzipUpdate looks for a newer one).', {'shown': VimzipVersion()}],
        \   ['Vim', 'about:vim', 'info', '', 'The vim it comes with.', {'shown': printf('%d.%d.%d', v:version / 100, v:version % 100, v:versionlong % 10000)}]]],
        \ ]
endfunction
function! s:Size(kind, max) abort
  return {'min': 0, 'max': a:max, 'step': 1, 'auto': VimzipPanelSize(a:kind)}
endfunction
function! s:Formatters() abort
  let rows = []
  for [name, id, progs] in VimzipFormatters()
    let of = [['auto', 'auto']] + map(copy(progs), {_, p -> [p[0], p[0] . (p[1] ? '' : ' (not installed)')]}) + [['off', 'off']]
    let what = 'For Space cf and on save. e types a command that reads the text and prints it formatted, {file} its path; that one runs on save only with Format on save: always.'
    call add(rows, [name, 'g:vimzip_formatter_' . id, 'choice', 'auto', what, {'of': of, 'free': 1, 'also': 'formatter ' . join(map(copy(progs), 'v:val[0]'))}])
  endfor
  return rows
endfunction
" a section for each group of shortcuts
function! s:Shortcuts() abort
  let [sections, all] = [[], vimzip#shortcuts#All()]
  for [group, rows] in vimzip#shortcuts#Groups()
    let out = []
    for r in rows
      let keys = map(copy(all[r[0]]), 'vimzip#shortcuts#Show(v:val)')
      call add(out, [r[1], 'g:vimzip_key_' . r[0], 'keys', join(r[2]), 'Enter, then the new keys. In the list, a gives it one more.',
            \ {'shown': empty(keys) ? 'none' : join(keys, '  '), 'also': 'shortcut keyboard keybinding ' . r[3] . ' ' . join(keys)}])
    endfor
    call add(sections, ['Shortcuts: ' . group, out])
  endfor
  return sections
endfunction
function! s:Same(values) abort
  return map(copy(a:values), '[v:val, v:val]')
endfunction
" a row for each language: off, on, or which server where several are installed
function! s:Servers() abort
  let rows = []
  for l in VimzipLspList()
    if l.state ==# 'missing'
      call add(rows, [l.name, 'lsp:' . l.id, 'info', '', vimzip#servers#Can(l.id) ? 'Enter installs one, without root (or your own way: ' . l.server . ').' : 'To get one: ' . l.server,
            \ {'shown': vimzip#servers#Busy(l.id) ? 'being installed...' : 'not installed'}])
    else
      let of = [[0, 'off']] + (len(l.servers) > 1 ? copy(l.servers) : [[1, l.server]])
      let value = l.state ==# 'off' ? 0 : len(l.servers) > 1 ? l.linter : 1
      call add(rows, [l.name, 'lsp:' . l.id, 'choice', 1, 'Errors, gd, K, completion and renaming from ' . l.server . '.', {'of': of, 'value': value}])
    endif
  endfor
  return rows
endfunction

" ─── values ──────────────────────────────────────────────────────────────────────────────────────
let s:file = g:vimzip_home . '/.config/vimzip/settings.vim'
function! s:Read() abort
  return filereadable(s:file) ? readfile(s:file) : ['" written by :Settings, read after the vimrc (which it wins over)']
endfunction
function! s:LineOf(lines, var) abort
  return match(a:lines, '\C^\s*let\s\+' . a:var . '\s*=')
endfunction
function! s:Kept(item) abort
  return a:item.var =~# '^lsp:' ? VimzipLspKept(a:item.var[4 :]) : s:LineOf(s:lines, a:item.var) >= 0
endfunction
" a line of the file set, or taken out (no value given); 0 when it cannot be written
function! s:Keep(var, ...) abort
  let s:lines = s:Read()
  let i = s:LineOf(s:lines, a:var)
  if a:0
    let line = 'let ' . a:var . ' = ' . string(a:1)
    if i < 0
      call add(s:lines, line)
    else
      let s:lines[i] = line
    endif
  elseif i >= 0
    call remove(s:lines, i)
  endif
  try
    call mkdir(fnamemodify(s:file, ':h'), 'p')
    return writefile(s:lines, s:file) == 0
  catch
    return 0
  endtry
endfunction

function! s:Value(item) abort
  if a:item.var =~# '^lsp:'
    return get(a:item.x, 'value', '')
  elseif a:item.var ==# 'g:vimzip_colors'
    return get(g:, 'colors_name', 'default')
  endif
  " (an option's global value: the tree's window, a Python file have their own)
  let var = substitute(a:item.var, '^&', '\&g:', '')
  return exists(var) ? eval(var) : a:item.default
endfunction
function! s:Shown(item) abort
  if has_key(a:item.x, 'shown')
    return a:item.x.shown
  endif
  let v = s:Value(a:item)
  if a:item.kind ==# 'switch'
    return s:On(a:item) ? 'on' : 'off'
  elseif a:item.kind ==# 'choice'
    let i = s:Index(a:item)
    return i >= 0 ? a:item.x.of[i][1] : type(v) == v:t_string ? v : string(v)
  endif
  if has_key(a:item.x, 'auto') && !v
    return 'automatic (' . a:item.x.auto . ')'
  endif
  if has_key(a:item.x, 'auto') && a:item.x.auto < v
    return v . ' (' . a:item.x.auto . ' fit here)'
  endif
  let v = type(v) == v:t_list ? join(v, 'x') : type(v) == v:t_string ? v : string(v)
  return v ==# '' ? get(a:item.x, 'empty', '') : v
endfunction
function! s:On(item) abort
  let v = s:Value(a:item)
  return type(v) == v:t_string ? v !=# '' && v !=# '0' : !empty(v)
endfunction
function! s:Index(item) abort
  let v = string(s:Value(a:item))
  return indexof(a:item.x.of, {_, o -> string(o[0]) ==# v})
endfunction

" ─── changes ─────────────────────────────────────────────────────────────────────────────────────
" the window's options (line numbers, wrap...): in every window with a file, and in the files open
" in none as they are shown again (vim gives each its old ones back)
let s:late = {}  " buffer: {option: value}
function! s:EditWins() abort
  return filter(map(getwininfo(), 'v:val.winid'), 'getbufvar(winbufnr(v:val), "&buftype") ==# "" && !has_key(getbufvar(winbufnr(v:val), ""), "vimzip_view")')
endfunction
function! s:SetOption(var, value) abort
  let name = a:var[1 :]
  if index(['number', 'relativenumber', 'cursorline', 'wrap', 'colorcolumn', 'spell', 'cursorcolumn', 'linebreak',
        \ 'breakindent', 'foldcolumn', 'signcolumn'], name) >= 0
    execute 'let &g:' . name '= a:value'
    for w in s:EditWins()
      call setwinvar(w, '&' . name, a:value)
    endfor
  elseif index(['shiftwidth', 'tabstop', 'expandtab', 'textwidth', 'fixendofline', 'undofile', 'swapfile', 'modeline', 'spelllang'], name) >= 0
    " (only where the file did not decide otherwise: looked at again after)
    let old = eval('&g:' . name)
    execute 'let &g:' . name '= a:value'
    for b in getbufinfo({'bufloaded': 1})
      if getbufvar(b.bufnr, '&buftype') ==# '' && getbufvar(b.bufnr, '&' . name) == old
            \ && (index(['shiftwidth', 'tabstop', 'expandtab'], name) < 0 || !getbufvar(b.bufnr, '&softtabstop'))
        call setbufvar(b.bufnr, '&' . name, a:value)
      endif
    endfor
    return
  else
    execute 'let' a:var '= a:value'
    return
  endif
  for b in getbufinfo({'bufloaded': 1})
    if empty(b.windows) && getbufvar(b.bufnr, '&buftype') ==# ''
      let s:late[b.bufnr] = extend(get(s:late, b.bufnr, {}), {name : a:value})
    endif
  endfor
endfunction
function! s:Late(buf) abort
  if has_key(s:late, a:buf)
    for [name, value] in items(remove(s:late, a:buf))
      execute 'let &l:' . name '= value'
    endfor
  endif
endfunction
augroup vimzip_settings
  autocmd!
  autocmd BufWinEnter * call s:Late(bufnr(''))
  autocmd VimResized * if get(s:, 'id', 0) | call s:Render() | endif
augroup END

" a variable or an option set now; no value: as it was before the settings file, or unset
function! s:Set(var, ...) abort
  if a:var[0] ==# '&'
    call s:SetOption(a:var, a:1)
  elseif a:0
    execute 'unlet!' a:var
    execute 'let' a:var '= a:1'
  else
    execute 'unlet!' a:var
  endif
endfunction
function! s:Change(item, value) abort
  let s:said = ''
  try
    if a:item.var =~# '^lsp:'
      call VimzipLspKeep(a:item.var[4 :], a:value)
    else
      if a:item.var ==# 'g:vimzip_set'
        " (not kept when vim does not take it)
        call VimzipSetMore(a:value)
      endif
      for var in [a:item.var] + (has_key(a:item.x, 'with') ? [a:item.x.with] : [])
        " (what r goes back to: the vimrc's, or none)
        if !has_key(g:vimzip_before, var)
          let g:vimzip_before[var] = var[0] ==# '&' ? eval('&g:' . var[1 :]) : exists(var) ? eval(var) : v:null
        endif
        if var ==# 'g:vimzip_lite' && a:value is# 'auto'
          call s:Set(var)
          let ok = s:Keep(var)
        else
          call s:Set(var, a:value)
          let ok = s:Keep(var, a:value)
        endif
        if !ok
          let s:said = 'Not kept after closing vim: ' . fnamemodify(s:file, ':~') . ' cannot be written'
        endif
      endfor
      call VimzipSettingChanged(a:item.var)
    endif
  catch
    let s:said = substitute(v:exception, '^Vim\%((\a\+)\)\=:', '', '')
  endtry
  call s:Load()
endfunction
function! s:Reset(item) abort
  let s:said = ''
  if !s:Kept(a:item)
    let s:said = 'Not changed here'
    return
  endif
  try
    if a:item.var =~# '^lsp:'
      call VimzipLspKeep(a:item.var[4 :], v:null)
    else
      for var in [a:item.var] + (has_key(a:item.x, 'with') ? [a:item.x.with] : [])
        let old = get(g:vimzip_before, var, v:null)
        if old isnot v:null
          call s:Set(var, old)
        elseif var[0] ==# '&'
          call s:Set(var, a:item.default)
        else
          " (a plugin reads its own without asking whether it is set)
          call call('s:Set', var =~# '^g:vimzip_' ? [var] : [var, a:item.default])
        endif
        if var ==# 'g:vimzip_set'
          call VimzipSetMore(old isnot v:null ? old : '')
        endif
        if !s:Keep(var)
          let s:said = fnamemodify(s:file, ':~') . ' cannot be written'
        endif
      endfor
      call VimzipSettingChanged(a:item.var)
    endif
  catch
    let s:said = substitute(v:exception, '^Vim\%((\a\+)\)\=:', '', '')
  endtry
  call s:Load()
endfunction

" ─── the window ──────────────────────────────────────────────────────────────────────────────────
function! s:Load() abort
  let s:lines = s:Read()
  let s:items = []
  for [section, rows] in s:Table()
    for [name, var, kind, default, what, x] in rows
      call add(s:items, {'section': section, 'name': name, 'var': var, 'kind': kind, 'default': default, 'what': what, 'x': x})
    endfor
  endfor
  call s:Match()
endfunction
" other words the settings are looked for by
let s:also = {'g:vimzip_tree_width': 'explorer sidebar panel', 'g:vimzip_ai_width': 'panel', '&textwidth': 'column', '&belloff': 'bell sound',
      \ 'g:vimzip_whitespace': 'render whitespace invisible list', 'g:vimzip_set': 'custom', 'about:maker': 'made by maker creator developer credits',
      \ 'about:issues': 'bug feedback', 'about:source': 'repository github', 'g:vimzip_theme': 'statusline appearance', 'g:vimzip_colors': 'theme syntax highlight dark appearance', '&showtabline': 'buffers editors',
      \ '&number': 'gutter', '&colorcolumn': 'margin', '&wrap': 'soft', '&scrolloff': 'padding', '&shiftwidth': 'tab size', '&expandtab': 'tab size',
      \ 'g:vimzip_format_on_save': 'formatter prettier', 'g:vimzip_autopairs': 'auto pairs parentheses', '&spell': 'dictionary',
      \ '&timeoutlen': 'leader delay timeout', 'g:vimzip_complete': 'autocomplete suggest intellisense popup',
      \ 'g:vimzip_complete_enter': 'autocomplete suggest accept', 'g:vimzip_complete_chars': 'autocomplete suggest', 'g:vimzip_signature': 'arguments popup',
      \ 'g:ale_enabled': 'lint diagnostics', 'g:ale_virtualtext_cursor': 'lint diagnostics inline error', '&balloonevalterm': 'hover tooltip',
      \ 'g:vimzip_blame': 'author annotate', 'g:vimzip_git_marks': 'gutter diff', 'g:NERDTreeShowHidden': 'explorer dotfiles',
      \ 'g:vimzip_session': 'restore workspace', 'g:vimzip_images': 'image preview', 'g:vimzip_lite': 'performance slow'}
" a setting has every word typed somewhere, in any order: 0 not, 2 all of them in its name; auto-save
" and wordwrap find Auto save and Word wrap; 3 it is the shortcut with that key
function! s:Has(item, words) abort
  " (a shortcut by its key: ctrl+p, space ff)
  if a:item.kind ==# 'keys' && index(split(a:item.x.shown, '\s\{2,}'), join(a:words), 0, 1) >= 0
    return 3
  endif
  " (those set here: @changed, or VSCode's @modified)
  let words = filter(copy(a:words), 'v:val !~# "^@\\%(c\\%[hanged]\\|m\\%[odified]\\)$"')
  if len(words) < len(a:words) && !s:Kept(a:item)
    return 0
  endif
  let name = tolower(a:item.name)
  let all = tolower(join([a:item.section, a:item.name, a:item.what, a:item.var, get(s:also, a:item.var, ''), get(a:item.x, 'also', '')]))
  let joined = substitute(name, '[^[:alnum:]]', '', 'g')
  let best = 2
  for w in words
    let bare = substitute(w, '[-_]', '', 'g')
    if stridx(name, w) >= 0 || strlen(bare) > 2 && stridx(joined, bare) >= 0
      continue
    elseif stridx(all, w) < 0
      return 0
    endif
    let best = 1
  endfor
  return best
endfunction
function! s:Words() abort
  return split(tolower(s:query))
endfunction
" after typing in the search: the cursor on the first with it in its name, else on the first
function! s:Search() abort
  let [s:at, s:top, s:said] = [0, 0, '']
  call s:Match()
  let words = s:Words()
  let has = map(empty(words) ? [] : copy(s:rows), {_, r -> type(r) == v:t_dict ? s:Has(r, words) : 0})
  let i = index(has, 3) >= 0 ? index(has, 3) : index(has, 2)
  let s:at = i < 0 ? s:at : i
endfunction
" the rows shown: a section's name (a string), or a setting
function! s:Match() abort
  let [s:rows, section, words] = [[], '', s:Words()]
  for item in s:items
    if !empty(words) && !s:Has(item, words)
      continue
    endif
    if item.section !=# section
      let section = item.section
      call add(s:rows, section)
    endif
    call add(s:rows, item)
  endfor
  let s:at = max([0, min([s:at, len(s:rows) - 1])])
  if !empty(s:rows) && type(s:rows[s:at]) == v:t_string
    let s:at += 1
  endif
endfunction
function! s:Item() abort
  return empty(s:rows) ? {} : s:rows[s:at]
endfunction

function! vimzip#settings#show(...) abort
  highlight default link VimzipSetSection Title
  highlight default link VimzipSetRow VimzipPeekLine
  highlight default link VimzipSetOn VimzipRulerAdd
  highlight default link VimzipSetOff VimzipBlame
  highlight default link VimzipSetValue Identifier
  highlight default link VimzipSetChanged Special
  highlight default link VimzipSetError WarningMsg
  highlight default VimzipSetCaret cterm=reverse gui=reverse
  highlight default VimzipSetFound cterm=bold,underline gui=bold,underline
  for name in ['Section', 'On', 'Off', 'Value', 'Changed', 'Error', 'Found', 'Row', 'Caret']
    if empty(prop_type_get('vimzip_set_' . name))
      call prop_type_add('vimzip_set_' . name, {'highlight': 'VimzipSet' . name, 'priority': name ==# 'Row' ? 5 : 10, 'combine': 1})
    endif
  endfor
  if get(s:, 'id', 0)
    call popup_close(s:id)
  endif
  let [s:query, s:mode, s:typed, s:caret, s:said, s:top] = [a:0 ? a:1 : '', 'search', '', 0, '', 0]
  let s:at = s:query ==# '' ? get(s:, 'at', 0) : 0
  call s:Load()
  if s:query !=# ''
    call s:Search()
  endif
  let s:id = popup_create('', {'border': [], 'borderchars': ['─', '│', '─', '│', '╭', '╮', '╯', '╰'],
        \ 'padding': [0, 1, 0, 1], 'filter': {id, key -> s:Filter(id, get(s:pad, key, key))}, 'mapping': 0, 'wrap': 0, 'zindex': 300,
        \ 'highlight': 'Normal', 'callback': {-> execute('let s:id = 0')}})
  call s:Render()
endfunction

" (a language server installed while it is open)
function! vimzip#settings#Fresh() abort
  if get(s:, 'id', 0) && s:mode !=# 'value' && s:mode !=# 'keys'
    call s:Load()
    call s:Render()
  endif
endfunction

function! s:Cut(text, w) abort
  if strdisplaywidth(a:text) <= a:w
    return a:text
  endif
  let text = strcharpart(a:text, 0, a:w)
  while strdisplaywidth(text) > a:w - 1
    let text = strcharpart(text, 0, strchars(text) - 1)
  endwhile
  return text . '…'
endfunction
function! s:Pad(text, w) abort
  let text = s:Cut(a:text, a:w)
  return text . repeat(' ', a:w - strdisplaywidth(text))
endfunction
" words in two lines of at most w cells
function! s:Two(text, w) abort
  let lines = ['']
  for word in split(a:text, ' ')
    if strdisplaywidth(lines[-1] . ' ' . word) > a:w && len(lines) < 2 && lines[0] !=# ''
      call add(lines, word)
    else
      let lines[-1] .= (lines[-1] ==# '' ? '' : ' ') . word
    endif
  endfor
  return map((lines + [''])[: 1], 's:Cut(v:val, a:w)')
endfunction

function! s:Render() abort
  let width = max([10, min([78, &columns - 6])])
  let s:namew = max([4, min([42, width - (width < 40 ? 9 : 16)])])
  " (a low terminal: without the lines between, and one line about the setting)
  let low = &lines < 20
  let s:head = low ? 1 : 2
  let s:height = max([1, min([26, &lines - (low ? 8 : 11)])])
  " (the section's name stays in view above its first setting)
  let s:top = min([s:top, s:at - (s:at > 0 && type(s:rows[s:at - 1]) == v:t_string)])
  let s:top = max([0, s:top, s:at - s:height + 1])
  let s:top = min([s:top, max([0, len(s:rows) - s:height])])
  let rule = repeat('─', width)
  let between = {'text': rule, 'props': [{'col': 1, 'length': strlen(rule), 'type': 'vimzip_set_Off'}]}
  let text = [s:Box(width)] + (low ? [] : [between])
  let words = s:Words()
  for i in range(s:top, s:top + s:height - 1)
    if i >= len(s:rows)
      call add(text, {'text': !i ? s:Pad((s:query =~# '^\s*@[cm]\a*\s*$' ? 'Nothing is changed here' : 'No setting has "' . trim(s:query) . '"') . ' (Esc shows them all)', width) : ''})
      continue
    endif
    let row = s:rows[i]
    if type(row) == v:t_string
      call add(text, {'text': s:Cut(row, width), 'props': [{'col': 1, 'length': strlen(row), 'type': 'vimzip_set_Section'}]})
      continue
    endif
    let mark = s:Kept(row) ? '●' : ' '
    let name = mark . ' ' . s:Pad(row.name, s:namew - 2) . ' '
    let typing = i == s:at && (s:mode ==# 'value' || s:mode ==# 'keys')
    let shown = !typing || s:mode ==# 'value' ? s:Shown(row) : s:typed ==# '' ? (s:none ? 'none' : 'press the keys') . '_' : vimzip#shortcuts#Show(s:typed) . '_'
    if i == s:at && !typing && index(['choice', 'number'], row.kind) >= 0
      let shown = '‹ ' . shown . ' ›'
    endif
    let [shown, caret] = [s:Cut(shown, width - s:namew - 1), []]
    if typing && s:mode ==# 'value'
      let [shown; caret] = vimzip#field#Show(s:typed, s:caret, width - s:namew - 1)
    endif
    let kind = typing ? 'Value' : row.kind ==# 'info' || s:Shown(row) =~# '^\%(off\|never\|none\)$' ? 'Off' : s:Shown(row) ==# 'on' ? 'On' : 'Value'
    let props = [{'col': 1, 'length': strlen(mark), 'type': 'vimzip_set_Changed'},
          \ {'col': strlen(name) + 1, 'length': strlen(shown), 'type': 'vimzip_set_' . kind}]
    if !empty(caret) && s:caret < strchars(s:typed)
      call add(props, {'col': strlen(name) + 1 + caret[0], 'length': caret[1], 'type': 'vimzip_set_Caret'})
    endif
    for w in words
      let from = stridx(tolower(name), w, strlen(mark))
      if from >= 0
        call add(props, {'col': from + 1, 'length': strlen(w), 'type': 'vimzip_set_Found'})
      endif
    endfor
    let line = s:Pad(name . shown, width)
    if i == s:at
      call add(props, {'col': 1, 'length': strlen(line), 'type': 'vimzip_set_Row'})
    endif
    call add(text, {'text': line, 'props': props})
  endfor
  " the one the cursor is on, in words
  let item = s:Item()
  let text += low ? [] : [between]
  let about = empty(item) ? ['', ''] : s:Two(vimzip#shortcuts#Told(item.what) . (has_key(item.x, 'later') ? ' Counts ' . item.x.later . '.' : ''), width)
  let var = empty(item) || item.var =~# '^\%(lsp\|about\):' ? '' : item.var . (s:Kept(item) && s:mode !=# 'value' && s:mode !=# 'keys' ? '  (changed here, ' . (s:mode ==# 'search' ? 'Ctrl+r' : 'r') . ' takes it back)' : '')
  " (a value longer than its column, in full)
  if !empty(item) && s:mode !=# 'value' && strdisplaywidth(s:Shown(item)) > width - s:namew - 1
    let var = 'Now: ' . s:Shown(item)
  endif
  let last = s:said !=# '' ? vimzip#shortcuts#Told(s:said) : var
  for l in low ? about[: 0] : about
    call add(text, {'text': l})
  endfor
  let last = s:Cut(last, width)
  call add(text, {'text': last, 'props': [{'col': 1, 'length': strlen(last), 'type': 'vimzip_set_' . (s:said !=# '' ? 'Error' : 'Off')}]})
  call popup_settext(s:id, text)
  call popup_setoptions(s:id, {'title': s:Cut(vimzip#field#Title(s:Title(), width), width), 'minwidth': width, 'maxwidth': width,
        \ 'minheight': len(text), 'maxheight': len(text)})
endfunction
function! s:Title() abort
  if s:mode ==# 'value'
    return ' Settings   Enter keep   Ctrl+u clear   Esc cancel '
  elseif s:mode ==# 'keys'
    return ' Shortcut   press the keys   Enter keep   Backspace none   Esc cancel '
  elseif s:mode ==# 'search'
    return ' Settings   ↑ ↓ pick   Enter change   Tab to the list   Esc ' . (s:query ==# '' ? 'close ' : 'clear ')
  endif
  return ' Settings   Enter change   ‹ › h l   / search   Tab section   q close '
endfunction
" the search at the top, with how many it found; its end in view when it is long
function! s:Box(width) abort
  let n = len(filter(copy(s:rows), 'type(v:val) == v:t_dict'))
  let found = s:query ==# '' ? n . ' settings' : n . ' of ' . len(s:items)
  let found = a:width < 40 ? "" : " " . found
  let room = a:width - strdisplaywidth(found) - 8
  let query = s:query
  while strdisplaywidth(query) > max([1, room - 1])
    let query = strcharpart(query, 1)
  endwhile
  let typing = s:mode ==# 'search'
  let shown = query . (typing ? '_' : '') . (query ==# '' ? typing ? ' type to find a setting (@changed: yours)' : '(/ to search)' : '')
  let line = 'Search: ' . s:Pad(shown, max([1, room]))
  let faint = query ==# '' ? 9 + typing : strlen(line) + 1
  return {'text': line . found, 'props': [{'col': 1, 'length': 7, 'type': 'vimzip_set_' . (typing ? 'Section' : 'Off')},
        \ {'col': faint, 'length': strlen(line . found) - faint + 1, 'type': 'vimzip_set_Off'}]}
endfunction

" ─── keys ────────────────────────────────────────────────────────────────────────────────────────
function! s:Move(n) abort
  if empty(s:rows)
    return
  endif
  let to = max([0, min([len(s:rows) - 1, s:at + a:n])])
  if type(s:rows[to]) == v:t_string
    let to += a:n < 0 && to > 0 ? -1 : 1
  endif
  let [s:at, s:said] = [to, '']
endfunction
function! s:Section(step) abort
  let heads = filter(range(len(s:rows)), 'type(s:rows[v:val]) == v:t_string')
  if empty(heads)
    return
  endif
  let here = indexof(copy(heads), {_, h -> h > s:at})
  let here = (here < 0 ? len(heads) : here) - 1
  let to = heads[(here + a:step + len(heads)) % len(heads)]
  " (shown from its name on)
  let [s:at, s:top, s:said] = [to + 1, to, '']
endfunction
function! s:Step(item, by) abort
  if a:item.kind ==# 'switch'
    call s:Change(a:item, get(a:item.x, 'vals', [0, 1])[!s:On(a:item)])
  elseif a:item.kind ==# 'choice'
    let n = len(a:item.x.of)
    let i = s:Index(a:item)
    call s:Change(a:item, a:item.x.of[i < 0 ? 0 : (i + a:by + n) % n][0])
  elseif a:item.kind ==# 'number'
    let v = s:Value(a:item)
    " (from the automatic size on; back to it is r, or 0 typed)
    let v = (has_key(a:item.x, 'auto') && !v ? a:item.x.auto : v) + a:by * a:item.x.step
    call s:Change(a:item, max([a:item.x.min, min([a:item.x.max, v])]))
  elseif a:item.kind ==# 'keys'
    call s:Press(a:item, 0)
  elseif a:item.kind ==# 'link'
    let s:said = VimzipOpen(a:item.x.url) ? 'Opened in the browser' : 'No browser here (over ssh?): ' . a:item.x.url
  elseif a:item.var =~# '^lsp:'
    if vimzip#servers#Can(a:item.var[4 :])
      call vimzip#servers#Install(a:item.var[4 :], a:item.name)
      let s:said = 'Being installed: this window can be closed meanwhile'
    else
      let s:said = 'No language server installed for it'
    endif
  endif
endfunction
" a shortcut's new keys pressed; add: beside those it has
function! s:Press(item, add) abort
  let [s:back, s:mode, s:said, s:typed, s:adding, s:none] = [s:mode, 'keys', '', '', a:add, 0]
endfunction
function! s:Pressed(item) abort
  let id = a:item.var[strlen('g:vimzip_key_') :]
  let s:mode = s:back
  if s:typed ==# ''
    if s:none
      call s:Change(a:item, '')
    endif
    return
  elseif s:typed ==# '<Space>'
    let s:said = 'Space alone opens the menu of its keys: press one more after it'
    return
  endif
  let keep = s:adding ? vimzip#shortcuts#Without(id, s:typed) : ''
  let value = trim(keep . ' ' . s:typed)
  let note = vimzip#shortcuts#Note(s:typed, id)
  " (taken from the one that had it: vimzip's give way by themselves, one's own are changed)
  let whose = vimzip#shortcuts#Whose(s:typed, id)
  if whose !=# ''
    let note = vimzip#shortcuts#Show(s:typed) . ' is taken from: ' . vimzip#shortcuts#Name(whose)
    if exists('g:vimzip_key_' . whose)
      let [left, theirs] = [vimzip#shortcuts#Without(whose, s:typed), s:items[indexof(s:items, {_, i -> i.var ==# 'g:vimzip_key_' . whose})]]
      " (its only one: back to vimzip's)
      if left ==# ''
        call s:Reset(theirs)
      else
        call s:Change(theirs, left)
      endif
    endif
  endif
  if vimzip#shortcuts#IsDefault(id, value)
    if s:Kept(a:item)
      call s:Reset(a:item)
    endif
  else
    call s:Change(a:item, value)
  endif
  let s:said = s:said ==# '' ? note : s:said
endfunction
function! s:Type(item) abort
  if a:item.kind ==# 'keys'
    call s:Press(a:item, 0)
    return
  elseif index(['text', 'number'], a:item.kind) < 0 && !get(a:item.x, 'free', 0)
    let s:said = 'Nothing to type here: Enter changes it'
    return
  endif
  let v = s:Value(a:item)
  let [s:back, s:mode, s:said] = [s:mode, 'value', '']
  " (a command of one's own is typed from the start, not after the choice's name)
  let s:typed = a:item.kind ==# 'choice' && s:Index(a:item) >= 0 ? '' : type(v) == v:t_list ? join(v, 'x') : type(v) == v:t_string ? v : string(v)
  let s:caret = strchars(s:typed)
endfunction
function! s:Typed(item) abort
  let text = trim(s:typed)
  if text ==# '' && a:item.kind ==# 'choice'
    let s:mode = s:back
    if s:Kept(a:item)
      call s:Reset(a:item)
    endif
    return
  endif
  if a:item.kind ==# 'number'
    if text !~# '^\d\{1,6}$' || text < a:item.x.min || text > a:item.x.max
      let s:said = 'A number from ' . a:item.x.min . ' to ' . a:item.x.max
      return
    endif
    let text = str2nr(text)
  elseif text !~# get(a:item.x, 'like', '')
    let s:said = 'Not understood; ' . a:item.x.hint
    return
  elseif type(a:item.default) == v:t_list
    let text = map(split(text, 'x'), 'str2nr(v:val)')
  endif
  let s:mode = s:back
  call s:Change(a:item, text)
endfunction
" (tmux and PuTTY send the number pad's Home and End for the plain ones)
let s:pad = {"\<kHome>": "\<Home>", "\<kEnd>": "\<End>", "\<kPageUp>": "\<PageUp>", "\<kPageDown>": "\<PageDown>", "\<kEnter>": "\<CR>"}
function! s:Filter(id, key) abort
  " (vim's own events: the cursor resting, the mouse moving)
  if index(["\<CursorHold>", "\<MouseMove>", "\<Ignore>", "\<FocusGained>", "\<FocusLost>"], a:key) >= 0
    return 0
  endif
  let item = s:Item()
  if a:key ==# "\<LeftMouse>" && (s:mode ==# 'value' || s:mode ==# 'keys')
    let s:mode = s:back  " (a click elsewhere drops the value being typed)
  endif
  if s:mode ==# 'keys'
    if a:key ==# "\<CR>"
      call s:Pressed(item)
    elseif a:key ==# "\<Esc>" || a:key ==# "\<C-c>"
      let s:mode = s:back
    elseif a:key ==# "\<BS>"
      let [s:typed, s:none] = ['', 1]
    else
      let [s:typed, s:none] = [s:typed . vimzip#shortcuts#Key(a:key), 0]
    endif
    call s:Render()
    return 1
  elseif s:mode ==# 'value'
    if a:key ==# "\<CR>"
      call s:Typed(item)
    elseif a:key ==# "\<Esc>" || a:key ==# "\<C-c>"
      let [s:mode, s:said] = [s:back, '']
    else
      let [s:typed, s:caret, _] = vimzip#field#Key(s:typed, s:caret, a:key)
    endif
    call s:Render()
    return 1
  elseif s:mode ==# 'search'
    " (the other keys, the arrows and Enter, are the list's)
    " (Left and Right change the value, Home and End are the list's)
    let [query, _, typed] = index(["\<Left>", "\<Right>", "\<Home>", "\<End>", "\<Del>"], a:key) >= 0 ? [s:query, 0, 0] : vimzip#field#Key(s:query, strchars(s:query), a:key)
    if typed || a:key ==# "\<Esc>" && s:query !=# ''
      let s:query = typed ? query : ''
      call s:Search()
      call s:Render()
      return 1
    elseif a:key ==# "\<Tab>" || a:key ==# "\<S-Tab>"
      let s:mode = ''
      call s:Render()
      return 1
    endif
  endif
  let moves = {'j': 1, "\<Down>": 1, "\<C-n>": 1, "\<ScrollWheelDown>": 3, 'k': -1, "\<Up>": -1, "\<C-p>": -1, "\<ScrollWheelUp>": -3,
        \ "\<C-d>": s:height / 2, "\<C-u>": -s:height / 2, "\<C-f>": s:height, "\<PageDown>": s:height,
        \ "\<C-b>": -s:height, "\<PageUp>": -s:height, 'g': -9999, "\<Home>": -9999, 'G': 9999, "\<End>": 9999}
  if a:key ==# "\<Esc>" && s:query !=# ''
    let s:query = ''
    call s:Search()
  elseif index(['q', 'x', "\<Esc>", "\<C-c>"], a:key) >= 0
    call popup_close(a:id)
    return 1
  elseif a:key ==# ':'
    call popup_close(a:id)
    return 0
  elseif has_key(moves, a:key)
    call s:Move(moves[a:key])
  elseif a:key ==# "\<Tab>" || a:key ==# "\<S-Tab>"
    call s:Section(a:key ==# "\<Tab>" ? 1 : -1)
  elseif a:key ==# '/'
    let [s:mode, s:said] = ['search', '']
  elseif a:key ==# "\<LeftMouse>"
    let m = getmousepos()
    if m.winid != a:id
      call popup_close(a:id)
      return 1
    endif
    let i = s:top + m.winrow - 2 - s:head
    if m.winrow == 2
      let s:mode = 'search'
    elseif m.winrow >= 2 + s:head && m.winrow <= s:height + s:head + 1 && i < len(s:rows) && type(s:rows[i]) != v:t_string
      let [s:at, s:said] = [i, '']
      " (on the value: changed; on the name: only picked)
      if m.wincol > s:namew + 2
        call s:Enter(s:rows[i])
      endif
    endif
  elseif empty(item)
    return 1
  elseif a:key ==# "\<CR>" || a:key ==# ' '
    call s:Enter(item)
  elseif a:key ==# 'l' || a:key ==# "\<Right>" || a:key ==# 'h' || a:key ==# "\<Left>"
    if item.kind ==# 'text'
      call s:Type(item)
    else
      call s:Step(item, a:key ==# 'l' || a:key ==# "\<Right>" ? 1 : -1)
    endif
  elseif a:key ==# 'e'
    call s:Type(item)
  elseif a:key ==# 'a' && item.kind ==# 'keys'
    call s:Press(item, 1)
  elseif a:key ==# 'r' || a:key ==# "\<C-r>"
    call s:Reset(item)
  endif
  if s:id
    call s:Render()
  endif
  return 1
endfunction
function! s:Enter(item) abort
  if index(['text', 'number'], a:item.kind) >= 0
    call s:Type(a:item)
  else
    call s:Step(a:item, 1)
  endif
endfunction
