#!/bin/sh
# Download static ctags, fzf, shellcheck, ripgrep into $1/bin (ARCH: x86_64 or aarch64, else this
# machine's).
set -eu
cd "$(dirname "$0")/.."
. ./versions.env
A=${ARCH:-$(scripts/arch.sh)}
case $A in aarch64) goarch=arm64 ;; *) goarch=amd64 ;; esac
OUT=$(mkdir -p "$1/bin" && cd "$1" && pwd)
W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT
gh=https://github.com
# GitHub sometimes answers 5xx for a moment: retry, then extract from a complete file
dl() { curl -fsSL --retry 12 --retry-all-errors --retry-delay 15 -o "$1" "$2"; }
get() { mkdir -p "$W/$1"; dl "$W/$1.tar" "$2"; tar -x${3}f "$W/$1.tar" -C "$W/$1"; }

d=${CTAGS_VERSION%%+*}
get ctags "$gh/universal-ctags/ctags-nightly-build/releases/download/$(echo "$CTAGS_VERSION" | sed 's/+/%2B/')/uctags-$d-linux-$A.release.tar.xz" J
get fzf "$gh/junegunn/fzf/releases/download/$FZF_VERSION/fzf-${FZF_VERSION#v}-linux_$goarch.tar.gz" z
get sc "$gh/koalaman/shellcheck/releases/download/$SHELLCHECK_VERSION/shellcheck-$SHELLCHECK_VERSION.linux.$A.tar.xz" J
get rg "$gh/BurntSushi/ripgrep/releases/download/$RG_VERSION/ripgrep-$RG_VERSION-$A-unknown-linux-musl.tar.gz" z

cp "$W"/ctags/*/bin/ctags "$W"/ctags/*/bin/readtags "$W/fzf/fzf" "$W"/sc/*/shellcheck "$W"/rg/*/rg "$OUT/bin/"

# fzf vim plugin, matching the binary version
mkdir -p "$OUT/pack/vimzip/start/fzf/plugin"
dl "$OUT/pack/vimzip/start/fzf/plugin/fzf.vim" "https://raw.githubusercontent.com/junegunn/fzf/$FZF_VERSION/plugin/fzf.vim"
