# vimzip

**A ready-to-use vim for any Linux server. One download, no root, nothing to configure.**

Completion, debugging, git and a file tree are built in, with many of the keys you know from VS Code.

One archive for x86-64 and ARM64. Every binary in it is statically linked, so it also runs on servers
too old for VS Code's and Neovim's official builds.

![Installing vimzip over SSH, then completion and debugging](docs/demo.gif)

<sub>Recorded on Ubuntu 18.04 over SSH. Python's language server (`pylsp`) and `debugpy` were already on
that server: they are not in the archive, but vimzip offers to install the language servers.</sub>

## Try it without installing

```sh
curl -fsSL https://github.com/PfClaKr/vimzip/releases/latest/download/try.sh | sh
```

This downloads vimzip (22 MB) to a temporary folder, opens the current folder in it, and deletes it when
you quit. Your own vim, its settings and your shell's are not touched. The files you edit are really
saved, though, and by themselves. To open one file, end the line with `sh -s -- src/main.c`.

## Install

```sh
curl -fsSL https://github.com/PfClaKr/vimzip/releases/latest/download/vimzip-linux-$(uname -m).tar.gz | tar -xz -C ~
~/vimzip/install.sh
source ~/.bashrc    # or ~/.zshrc
```

It asks a few things, such as whether `vim` should open vimzip or stay your own; Enter keeps the usual
choice, and `install.sh --yes` takes them all. Change them later with `Space ,`.

## Usage

```sh
vim .                  # a project: the file tree and the files of last time
vim src/main.c:12      # a file, at a line
```

| Key | |
|---|---|
| `Ctrl+p` / `Ctrl+Shift+f` | open a file / search the project |
| `gd` / `Space cr` | go to definition / rename everywhere |
| `Ctrl+Shift+b` / `Space ct` / `F5` | build / run the test at the cursor / debug |
| `Space gs` | git status |
| `Space e` / `F4` / `Space a` | file tree / terminal / AI agent |
| `Space p` / `Space ,` | find any action / settings |
| **`Space ?`** | **every key** |

Files save themselves and vim's own keys all work.

## Take it to a server

```sh
vimzip ssh user@server              # a shell there, with vimzip and your settings
vimzip ssh user@server src/main.c   # or straight into a file or folder
```

The first time this copies vimzip and your settings over ssh, so the server needs neither internet nor
root. It also works from x86-64 to ARM64 and back.

## What you get

- **Find:** `Ctrl+p` opens a file, `Ctrl+Shift+f` searches the project, and replacing across it shows every
  change first
- **Code:** completion as you type, errors, go to definition, rename, quick fixes, formatting, snippets; a
  missing language server is installed without root when you say yes
- **Run:** build (`Ctrl+Shift+b`), the test at the cursor (`Space ct`), and a debugger (`F5`) for C, C++, Rust,
  Python and Go
- **Git:** status, blame, history, stashes, merge conflicts with a key for each choice

![vim .](docs/layout.png)

The [guide](docs/guide.md) covers every feature and setting.

## In numbers

| | vimzip | VS Code | VS Code Server (for SSH) |
|---|---|---|---|
| Download | 22 MB | 294 MB | 245 MB |
| Installed | 76 MB | 1,154 MB | 728 MB |
| Needs | any x86-64 or ARM64 Linux | glibc 2.28+ and desktop libraries | glibc 2.28+ |

| `vim .` | Time until the file tree shows | Memory |
|---|---|---|
| this repository | 0.09 s | 13 MB |
| LLVM 18 (139,000 files) | 0.09 s | 13 MB |

It starts on CentOS 7, Rocky Linux 8, Debian 10 and Ubuntu 18.04 as they come, without a network.

<sub>Measured on 1 January 2027 on a 4-core 2.3 GHz x86-64 cloud machine: vimzip 2026.12.30.366, medians of 11
starts. Memory is vim's own; indexing a project takes more for a while. VS Code and its server 1.148.0,
as a .deb and a .tar.gz, without added extensions. Installed is the space taken on disk.</sub>

## vimzip or Neovim?

**Take vimzip** if you work on servers over SSH, cannot install packages there, or do not want to spend
time on configuration. **Take Neovim** (with [LazyVim](https://github.com/LazyVim/LazyVim), for example) if
you want to shape one editor over years on your own machine.

| | vimzip | Neovim + LazyVim |
|---|---|---|
| To install | one archive | Neovim 0.11.2+, Git 2.19+, a C compiler |
| Oldest glibc | any (static) | 2.34 for Neovim's own x86-64 build ¹ |
| First start without internet | works | downloads its plugins first |
| Plugins | Vim plugins | Vim plugins and the much larger Lua ecosystem |
| Language servers | offers to install the common ones, no root | installs many more (mason.nvim) |
| Syntax colors | mostly by patterns | from a parsed syntax tree (treesitter) |
| Maintained by | one person | large communities |

<sub>¹ Neovim 0.13.0, checked in December 2026; there are
[unsupported builds](https://github.com/neovim/neovim-releases) made with glibc 2.17. LazyVim's needs are from its README.</sub>

## Update and uninstall

```sh
~/vimzip/update.sh                  # update now
~/vimzip/update.sh --rollback       # back to the one before
~/vimzip/install.sh --uninstall && rm -rf ~/vimzip ~/vimzip.old ~/vimzip.new ~/.cache/vimzip ~/.config/vimzip ~/.local/share/vimzip    # uninstall
```

It looks for a newer release once a week and only tells you. Turning that off, or making it automatic, is in
the [guide](docs/guide.md#updates-and-files).

## What's inside

vim (static musl build), ripgrep, fzf, universal-ctags, shellcheck, vimzip-view (pictures and PDF
text, in `tools/`), and the plugins ALE, fugitive, gitgutter, gv.vim, NERDTree with
nerdtree-git-plugin, fzf.vim, gutentags, tagbar, lightline and lightline-bufferline.

To build it yourself, see [docs/build.md](docs/build.md).

## License

[MIT](LICENSE) for vimzip's own code. The programs and plugins in it keep their own licenses, and
`patches/vim` is under vim's.
