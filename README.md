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

This unpacks to `~/vimzip` and asks a few things (Enter keeps the usual choice):

- start it as `vim` (in place of vim for you: `vim`, `vi`, `view`, `vimdiff`), or as `vimzip`
  with your vim left as it is
- whether git and other programs open it (`EDITOR`, `VISUAL`)
- the status bar's theme, closing brackets as you type, formatting on save, line blame, and the AI
  agent for `Space a`
- whether it looks for a newer vimzip (below)

The answers go to `~/.config/vimzip/vimrc` (change them with `Space ,`, or run `install.sh` again) and
your shell's rc file (bash, zsh or fish). `install.sh --yes` takes the usual choices without
asking.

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
- **Panels:** file tree, terminal (`F4`), outline, and an AI agent you have installed (`Space a`)
- **Settings:** one searchable window (`Space ,`), shortcuts included

Files save themselves and vim's own keys all work. **`Space ?` shows every key.**

![vim .](docs/layout.png)

The [guide](docs/guide.md) covers every feature and setting.

## Is it for you?

vimzip is a finished editor to drop on a machine. Neovim is a base to build your own on, and
[LazyVim](https://github.com/LazyVim/LazyVim) is a ready-made setup for it.

| | vimzip | Neovim + LazyVim |
|---|---|---|
| To install | one archive | Neovim 0.11.2+, Git 2.19+, a C compiler |
| Oldest glibc | any (static) | 2.34 for Neovim's own x86-64 build ¹ |
| First start without internet | works | downloads its plugins first |
| Plugins | Vim plugins | Vim plugins and the much larger Lua ecosystem |
| Language servers | offers to install the common ones, no root | installs many more (mason.nvim) |
| Syntax colors | mostly by patterns | from a parsed syntax tree (treesitter) |
| Maintained by | one person | large communities |

**Take vimzip** if you work on servers over SSH, cannot install packages there, or do not want to spend
time on configuration. **Take Neovim** if you want to shape one editor over years on your own machine.

<sub>¹ Checked in December 2026 with Neovim 0.13.0: it did not start on CentOS 7, Rocky Linux 8 or Debian 10,
where vimzip did. For such systems there are
[unsupported builds](https://github.com/neovim/neovim-releases) made with glibc 2.17. LazyVim's needs are from its README.</sub>

### Compared to VS Code

| | vimzip | VS Code + C/C++ extension |
|---|---|---|
| Download | 22 MB | 357 MB |
| Installed | 77 MB | 1,033 MB |
| On an SSH server | the same 77 MB | VS Code Server 283 MB + extensions |
| Server needs | any x86-64 or ARM64 Linux | glibc 2.28+ |

`vim .` starts in about 0.15 s and uses about 18 MB of memory, about 0.23 s on LLVM (190,000 files).

## Update and uninstall

```sh
~/vimzip/update.sh                  # update now
~/vimzip/update.sh --rollback       # back to the one before
~/vimzip/install.sh --uninstall && rm -rf ~/vimzip ~/vimzip.old ~/vimzip.new ~/.cache/vimzip ~/.config/vimzip ~/.local/share/vimzip    # uninstall
```

Once a week vimzip looks on github.com for a newer release and says so (`:VimzipUpdate` gets it).
`let g:vimzip_update = 'auto'` downloads it too, `0` (or `VIMZIP_UPDATE=0`) never looks: for
machines where connections out are watched. Without a network route or a proxy nothing is sent at
all. A download is checked (sha256, its vim runs), unpacked to `~/vimzip.new` and put in place at
the next start while no vim of the old one is running; the old one stays as `~/vimzip.old`.

Undo history, sessions and tags live in `~/.cache/vimzip`. Entries unused for 90 days (tags, words)
or a year (undo, sessions) are removed automatically; `:VimzipInfo` shows the size.

## What's inside

vim (static musl build), ripgrep, fzf, universal-ctags, shellcheck, vimzip-view (pictures and PDF
text, in `tools/`), and the plugins ALE, fugitive, gitgutter, gv.vim, NERDTree with
nerdtree-git-plugin, fzf.vim, gutentags, tagbar, lightline and lightline-bufferline.

## Build

```sh
git clone --recursive https://github.com/PfClaKr/vimzip && cd vimzip
./build.sh                # on Alpine
CC=musl-gcc ./build.sh    # elsewhere (needs musl-tools)
```

It builds for the machine it runs on: x86-64 or ARM64 (ARM servers, a Raspberry Pi 3 or later with
a 64-bit system).

Versions are pinned in `versions.env`. A weekly workflow opens a pull request with newer ones, and
every push to main publishes a release. `patches/vim` holds fixes and speedups vim does not have yet.
