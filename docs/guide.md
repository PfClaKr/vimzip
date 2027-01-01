# vimzip guide

Every feature and setting. To install or try it, see the [README](../README.md).

## Use

```sh
cd myproject
vim .
```

Opens the file tree and the files you had open last time. Files save themselves; one that changed
on disk as well (git, another program) is left alone and `Ctrl+s` asks which to keep. What another
program waits for (a commit message, `crontab -e`, `kubectl edit`, bash's `Ctrl+x Ctrl+e`) is saved
by `:wq` only, and `:q!` leaves it as it was.

- **Find**: files (`Ctrl+p`), text in the project (`Ctrl+Shift+f` / `Space fs`), symbols; replace in
  the project with every change listed to check first (`Ctrl+Shift+h` / `Space fc`);
  `:UndoReplace` takes it back in every file
- **Code**: errors as you save, go to definition (`gd`, system headers too), completion that
  opens while typing (`Tab` or `Enter` takes it, `Ctrl+Space` opens it) and a call's parameters shown
  above it (both off in light mode, or in `Space ,`), rename everywhere (`Space cr`), format the file or the selection (`Space cf`), quick fixes (`Ctrl+.` / `Space
  ca`), the problems of the open files in one list (`Space cp`, or click `E`/`W` in the status bar),
  build (`Ctrl+Shift+b` / `Space cb`: CMake, make, cargo, go, npm, Maven, Gradle, .NET and
  more; errors join the problems), run the test at the cursor or the whole file (`Space ct` / `Space cT`:
  pytest, unittest or Django, cargo, go, CMake's ctest, Vitest, Jest, Mocha or `node --test`; in
  another file the last test again, `:Test all` the project's; failures join the problems)
- **Edit**: several places at once: `Ctrl+n` on a word picks it and each `Ctrl+n` more the next one
  (VSCode's `Ctrl+d`), then `c` retypes them all; `Ctrl+/` comments, `Alt+Up` / `Alt+Down` move the
  line or the selection; brackets and quotes close themselves
- **Snippets**: a name such as `for`, `main` or `iferr`, then `Tab`, puts its code in; `Tab` goes on to
  the next blank, `Shift+Tab` back, and a name used twice is typed once. `Space cs` lists those of the
  language. Your own go in `~/.config/vimzip/snippets` (`:Snippets edit`), in VSCode's format; a
  project's `.vscode/*.code-snippets` are read too
- **File tree** (`Space e`): `m` on a file or folder: new, rename or move, delete, copy, copy its path
- **Read**: the word under the cursor marked where else it is, indent guides, brackets colored by
  depth, the function or block you are in kept at the top while scrolling, the definition in a popup
  (`Alt+F12` / `Space cd`), the project's symbols from the language server (`Space fS`), the mouse
  resting on code shows its problem or documentation, and a Markdown preview beside the file
  (`Ctrl+Shift+v` / `Space cv`) as VSCode's: tables drawn and fitted to the width, code in its
  language's colors, pictures (also `<img>`, badges and ones on the web, kept in
  `~/.cache/vimzip/md`; SVG with `rsvg-convert` installed), GitHub's `> [!NOTE]` notes and README
  HTML (`<p align>`, `<details>`, `<kbd>`, `<br>`). `let g:vimzip_md_web_images = 0` fetches nothing
- **Git**: status (`Space gs`: `s` stages, `cc` commits), line blame, file history, a timeline under
  the tree, change marks at the window edge, merge conflicts colored with a key for each choice
  (`Space mc` / `mi` / `mb`), switch branch (`Space go`, or click it in the status bar), push and
  pull (`Space gP` / `Space gF`), stashes with a preview to put back or delete (`Space gz`)
- **Panels**: terminal (`F4`), outline (`F3`), an AI agent on the right (`Space a`; on a
  selection it puts that code, its place and its errors into the agent's prompt, and `Space ci` does so
  for the line you are on)
- **Links**: `Ctrl+click` (or `gx`) on a link opens it in the browser, on a file name
  (`src/main.c:12:5`, a Python traceback, a diff's `a/` `b/`) opens it at that line, in a file or
  in the terminal; on a name in the code it goes to its definition.
  `vim src/main.c:12:5` opens the file at that line too
- **Clipboard**: what is copied (`y`, or `Ctrl+c` on a selection, in the terminal panel too after
  `Ctrl+w N`) also goes to the system's clipboard, over SSH too: by the terminal (OSC 52), and by
  `wl-copy`, `xclip`, `xsel`, `pbcopy`, `clip.exe` (WSL) or tmux where there is one
- **Debug**: breakpoints and stepping (`F5`, `F9`, `F10`, `F11`; `Shift+F5` ends it) with gdb, and for
  Python with [debugpy](https://github.com/microsoft/debugpy) (`pip install debugpy`) and Go with
  [delve](https://github.com/go-delve/delve) (`go install github.com/go-delve/delve/cmd/dlv@latest`):
  `F5` starts the open file, package or test, a panel shows the call stack and the variables
  (`Enter` opens one), `K` the value under the cursor. The project's `.venv` is used by itself
- **Images and PDFs**: open like any file. Pictures are drawn in real pixels in terminals that can
  (sixel: Windows Terminal, Konsole, WezTerm, foot, xterm, GNOME Terminal and Terminator when their
  VTE has it; kitty and Ghostty); else GNOME Terminal and Terminator draw them with octants (2 x 4
  parts a cell), other terminals and tmux with half blocks. PDF pages are shown
  the same way when `pdftoppm` (poppler) is installed (`n` / `p` turn the page, `t` shows the text),
  else their text. `o` opens the file in the system viewer. The Markdown preview draws the
  pictures it links to. `let g:vimzip_images = 'blocks'` (or `'sixel'`, `'kitty'`, `'octants'`) chooses the way,
  `let g:vimzip_cell_pixels = [10, 20]` a cell's size when the terminal does not tell it

Vim's own keys all work. The added ones are grouped under `Space` by topic (`f` find, `g` git,
`c` code, `t` terminal, `d` debug). Every list takes the same keys: `Enter` opens, `Ctrl+v` beside,
`Ctrl+x` below (searches, the tree, problems, a peeked definition), and `q` closes a list or
panel. **`Space ?` (or `F1`) shows every key and `:` command**, and `Space` held a moment a menu of
the keys that can follow it. **`Space p`** (`Ctrl+Shift+p`) finds any action by name and does it, and a
right click (`Shift+F10`) in the code, on a tab or in the tree opens a menu of what can be done there.
The first start shows the few keys to begin with.

![Space ?](keys.png)

## On other servers

`vimzip ssh server` connects as `ssh server` does (the same `~/.ssh/config`, keys, and options such as
`-p 2222` or `-J jump`) and brings vimzip along. `vimzip ssh server ~/project` opens a file or folder there,
and the connection ends when you close it.

- **The program** goes to `~/vimzip` on the server when it has none or an older one, about 22 MB through the ssh
  connection: no internet and no root needed there. Its own `vim` and shell settings stay as they are;
  `~/vimzip/install.sh` there makes vimzip its `vim`.
- **Another architecture** (x86-64 to ARM64 or back): this computer downloads that archive once from github.com.
- **Your settings**, `~/.config/vimzip` except the list of projects, go along at every connection. A file changed
  on the server is kept; `vimzip ssh --settings server` replaces it. What your vimrc reads from
  elsewhere, and language servers, are not copied.

If `vimzip` is not found on this computer, run `~/vimzip/install.sh` once more, or use `~/vimzip/ssh.sh server`.

## Configure

**`Space ,`** (`Ctrl+,` where the terminal sends it, or `:Settings`) opens every setting in one window,
as VSCode's settings page: type to find one (`tab size`, `autosave`; the words in any order), the arrows
pick, `Enter` or a click turns it on or off or takes the next choice, `Ctrl+r` takes a change back. `Tab`
goes to the list, with the keys `j` `k` `h` `l` `r`, and `/` back to the search. A change counts at once and is
kept in `~/.config/vimzip/settings.vim`. `:Settings git` opens it with a search.

- **Shortcuts:** find one by its name or its key (`ctrl+p`), `Enter`, press the new keys, `Enter`. `a` in
  the list gives an action one more key, `Backspace` leaves it none. `Space ?` and the `Space` menu follow.
- **Formatters:** which program formats each language, or a command of your own (`e`) that reads the text
  and prints it formatted, `{file}` being its path.
- **Window sizes:** the tree, outline, AI agent, terminal, timeline and search window.
- **More vim options:** the less common ones, and a line for any other, as after `:set`.
- **About:** the author, the source code and the version.

The same can be written by hand in `~/.config/vimzip/vimrc`, with anything else vim knows (what the
window keeps is read after it, and wins). For example:

```vim
let g:vimzip_theme = 'nord'   " gray (default), gruvbox, nord, tokyonight, minimal, vimgreen, vscode
let g:vimzip_ai = 'codex'     " default: the first of claude, codex, gemini, aider, opencode found
```

On a small machine (under 2 CPUs or 1 GB of free memory, container limits included) vimzip runs
light: less work in the background, line blame off until `Space gb`. `:VimzipInfo` shows what it
found; `let g:vimzip_lite = 0` (or `1`) decides for it.

`Space fp` lists your projects: the ones you added (`Ctrl+a` adds the typed folder, or opens a
folder tree to pick one with `a`; `Ctrl+e` edits the list, `~/.config/vimzip/projects`), then the
recently opened ones; `Ctrl+d` takes one off.

`:Theme` lists the status bar themes and `:Theme nord` tries one. Code is colored like VSCode's
Dark+ (functions, variables, types and constants apart); `colorscheme habamax` (or any other) in
the vimrc gives vim's own look.

Language servers give errors, `gd`, `gr`, `K` and completion (`Ctrl+x Ctrl+o`). vimzip uses one
when it is installed: clangd (C/C++), rust-analyzer, pyright or pylsp (Python), gopls, dart (Dart
and Flutter), tsserver or TypeScript 7's tsc (TypeScript/JS), lua-language-server, bash-language-server, zls and
cmake-language-server (CMakeLists.txt).

Without one, opening a file of C/C++, Rust, Python, Go, TypeScript/JS, Lua or Zig asks in the corner
whether to install it: `Enter` installs, `Esc` asks again another day, `N` never for that language. For shell
scripts and CMake, which are not asked about, and for the others at any time: `:Lsp bash install`, or `Enter`
on it in `:Lsp`; the same again gets the newest, `:Lsp bash remove` takes it away. No root is needed: they go to
`~/.local/share/vimzip`, downloaded from pypi.org, registry.npmjs.org, nodejs.org or github.com, also for systems as
old as CentOS 7 and for Alpine. pyright and bash-language-server run on Node.js: one of their own is put there when
yours is missing or older than 20. Rust goes through `rustup` when you have it, Go builds its own (`gopls`), and a
server you installed yourself always comes first. `let g:vimzip_lsp_install = 0` never asks.

`:Lsp` (or `Space cl`) lists them and turns one on or off; `:Lsp rust off` does it directly, and the choice is kept. Defaults can go in the vimrc:
`let g:vimzip_lsp = {'python': 'pylsp', 'go': 0}`.

Saving (`Ctrl+s`, `:w`; not the autosave while typing) formats the file when the project has its
formatter's settings (`.clang-format`, `.prettierrc`, `rustfmt.toml`, `[tool.ruff.format]` or
`[tool.black]` in `pyproject.toml`...), and Go and Zig files always; `let g:vimzip_format_on_save = 0`
(or `1`: whenever a formatter is installed) decides for it. `let g:vimzip_build = 'make debug'` sets the build
command, `let g:vimzip_test = 'npx jest {file} -t {name}'` the test command. Each of the reading and typing aids can be turned off: `g:vimzip_autopairs`, `g:vimzip_snippets`,
`g:vimzip_word_highlight`, `g:vimzip_indent_guides`, `g:vimzip_bracket_colors`, `g:vimzip_sticky`
(`= 0`); so can saving by itself (`g:vimzip_autosave`), the git change marks (`g:vimzip_git_marks`) and
opening the last files again (`g:vimzip_session`).

C/C++ projects built with CMake get their include paths and defines from it: when the project has no
`compile_commands.json` of its own, vimzip configures it in the background (into its cache, the
project folder stays as it is) the first time a C/C++ file opens, and again when a file CMake reads
(`CMakeLists.txt`, `*.cmake`, `config.h.in`) is saved or changed by a `git pull`. What you gave
CMake for a build folder of your own (`cmake -B build -DWITH_X=ON`, a toolchain) is used here too.
If CMake fails (a missing package), what it found before is kept, else the project's folders with
headers are used instead, and `:CMake` tries again; so are they for projects without CMake (as
VSCode's default include path does). A project's own `compile_commands.json` always comes first.
`let g:vimzip_cmake = 0` turns this off.

## Updates and files

`install.sh` asks whether vimzip starts as `vim` or as `vimzip` with your vim left as it is, whether git and
other programs open it, and a few settings. The answers go to `~/.config/vimzip/vimrc` and your shell's rc
file (bash, zsh or fish); run it again to change them.

Once a week vimzip looks on github.com for a newer release and says so (`:VimzipUpdate` gets it).
`let g:vimzip_update = 'auto'` downloads it too, `0` (or `VIMZIP_UPDATE=0`) never looks: for
machines where connections out are watched. Without a network route or a proxy nothing is sent at
all. A download is checked (sha256, its vim runs), unpacked to `~/vimzip.new` and put in place at
the next start while no vim of the old one is running; the old one stays as `~/vimzip.old`.

Undo history, sessions and tags live in `~/.cache/vimzip`. Entries unused for 90 days (tags, words)
or a year (undo, sessions) are removed automatically; `:VimzipInfo` shows the size.
