#!/bin/sh
# vimzip ssh [--settings] [ssh options] [user@]server [file or folder]
# Copies this vimzip (to ~/vimzip) and your settings to the server when it lacks them, then connects.
# The server needs no internet and no root: everything goes through ssh, with one login.
set -u
D=$(dirname "$(readlink -f "$0")")
C=${VIMZIP_HOME:-$HOME}/.cache/vimzip/ssh
CONF=${VIMZIP_HOME:-$HOME}/.config/vimzip
T= S= P= tmp= host= path= force=

say() { echo "vimzip: $*" >&2; }
die() { say "$*"; exit 1; }
usage() {
  echo "usage: vimzip ssh [--settings] [ssh options] [user@]server [file or folder]
  connects with vimzip and your settings there, copied to ~/vimzip the first time
  (none)            a shell, where vimzip starts it
  file or folder    opens it (from the home folder there)
  --settings        your settings replace those changed on the server" >&2
  exit 2
}
clean() {
  trap '' HUP INT TERM
  [ -z "$P" ] || kill "$P" 2>/dev/null
  [ ! -S "$S" ] || ssh -S "$S" -o ControlMaster=no -O exit "$host" 2>/dev/null
  [ -z "$tmp" ] || rm -f "${tmp:?}"
  [ -z "$T" ] || rm -rf "${T:?}"
}
# is tag $1 after $2 (2026.12.19.5: by each number)
newer() {
  awk -v a="$1" -v b="$2" 'BEGIN { n = split(a, x, "."); split(b, y, ".")
    for (i = 1; i <= n; i++) if (x[i] + 0 != y[i] + 0) exit !(x[i] + 0 > y[i] + 0); exit 1 }'
}
arch() {
  case $1 in
    x86_64|amd64) echo x86_64 ;;
    aarch64|arm64|armv8l) echo aarch64 ;;
    *) return 1 ;;
  esac
}
dl() {
  if command -v curl >/dev/null; then curl -fL "${3:--sS}" --connect-timeout 10 --retry 2 -o "$2" "$1"
  else wget -qO "$2" "$1"; fi
}
# the archive for a server of architecture $1 in $file: this vimzip packed, or for another
# architecture the same release's from github.com. Kept for the next server
archive() {
  file=$C/vimzip-linux-$1-$ver.tar.gz
  [ "$ver" = dev ] || [ ! -s "$file" ] || return 0
  mkdir -p "$C" || die "cannot write to $C"
  find "$C" -type f ! -name "*-$ver.tar.gz" -mmin +60 -exec rm -f {} +
  tmp=$file.$$
  if [ "$1" = "$(arch "$(uname -m)")" ]; then
    say "packing vimzip (once for every server)..."
    # (the status of tar too: a folder that could not be read whole is not sent)
    { tar -cf - -C "$D" . || echo bad > "$T/bad"; } | gzip > "$tmp" && [ ! -e "$T/bad" ] || die "could not pack $D"
  else
    f=vimzip-linux-$1.tar.gz
    u=https://github.com/PfClaKr/vimzip/releases
    if [ "$ver" = dev ]; then u=$u/latest/download; else u=$u/download/$ver; fi
    u=${VIMZIP_URL:-$u}
    say "the server is $1, this computer is not: downloading vimzip for it (22 MB)..."
    dl "$u/$f" "$tmp" --progress-bar && dl "$u/$f.sha256" "$T/sum" ||
      die "the download failed. Without internet here, get $u/$f elsewhere and save it as $file"
    [ "$(sha256sum < "$tmp" | cut -d ' ' -f 1)" = "$(cut -d ' ' -f 1 "$T/sum")" ] || die "the download is damaged"
  fi
  mv "$tmp" "$file"
  tmp=
}

# ssh's own options (those with a value apart too: -p 2222), the server, and what to open
n=$# need=
while [ "$n" -gt 0 ]; do
  a=$1 n=$((n - 1))
  shift
  if [ -n "$need" ]; then set -- "$@" "$a"; need=; continue; fi
  case $a in
    --settings) force=1 ;;
    --*|-h|-) usage ;;
    -*)
      set -- "$@" "$a"
      o=${a#-}
      while :; do case $o in [46AaCfGgKkMNnqsTtVvXxYy]?*) o=${o#?} ;; *) break ;; esac; done
      case $o in [BbcDEeFIiJLlmOoPpQRSWw]) need=1 ;; esac ;;
    *)
      if [ -z "$host" ]; then host=$a
      elif [ -z "$path" ]; then path=$a
      else usage; fi ;;
  esac
done
[ -n "$host" ] && [ -z "$need" ] || usage
# (an unquoted ~ became this computer's home folder: the server's is meant)
case $path in
  "$HOME"|"$HOME/"|'~'|'~/') path=. ;;
  "$HOME"/*) path=${path#"$HOME"/} ;;
  '~/'*) path=${path#??} ;;
esac
command -v ssh >/dev/null || die "needs ssh"
[ -t 0 ] && [ -t 1 ] || die "needs a terminal"
[ -x "$D/bin/vim" ] || die "$D is not an installed vimzip"
ver=$(cat "$D/VERSION" 2>/dev/null)
ver=${ver:-dev}

trap clean EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
# (/tmp: a socket's path may have 100 characters or so)
T=$(mktemp -d /tmp/vimzip-ssh.XXXXXX) || die "cannot write to /tmp"
S=$T/s id=${T##*.}
# (a RemoteCommand in ~/.ssh/config refuses ours; older ssh does not know the option)
if ssh -G "$@" "$host" 2>/dev/null | grep -qi '^remotecommand '; then set -- -o RemoteCommand=none "$@"; fi
# one login (password, key, code) for all that follows
ssh -M -S "$S" -o ControlPersist=600 -fN "$@" "$host" || exit 255

# what the server is and has. (through sh's input: the login shell there may be fish or tcsh)
cat > "$T/ask" <<'END'
cd || exit
find . -maxdepth 1 -name 'vimzip.in-*' -mmin +120 -exec rm -rf {} + 2>/dev/null
d=$(readlink -f vimzip 2>/dev/null)
if [ -x vimzip/bin/vim ]; then
  v=$(cat vimzip/VERSION 2>/dev/null)
  v=${v:-old}
  vimzip/bin/vim --version >/dev/null 2>&1 || v=broken
elif [ -e vimzip ] || [ -L vimzip ]; then v=other
else v=none; fi
n=$(cat "${d:-vimzip}.new/VERSION" 2>/dev/null)
k=$(df -Pk . 2>/dev/null | awk 'NR == 2 { print $4 }')
printf '#!/bin/sh\nexit 0\n' > ".vimzip-run.$$" && chmod +x ".vimzip-run.$$"
x=yes; "./.vimzip-run.$$" 2>/dev/null || [ ! -s ".vimzip-run.$$" ] || x=no
rm -f ".vimzip-run.$$"
w=yes; [ -w "$(dirname "${d:-$PWD/vimzip}")" ] || w=no
# (on a line of its own, after what the shell's settings say)
echo
echo "vimzip-ssh: $(uname -s) $(uname -m) $v ${n:-none} ${k:-unknown} $w $x"
END
got=$(ssh -S "$S" -o ControlMaster=no -o ClearAllForwardings=yes -T "$@" "$host" sh < "$T/ask" | sed -n 's/^vimzip-ssh: //p')
read -r os machine there next free writable runs <<END
$got
END
[ -n "$os" ] || die "the server ran no commands"
[ "$os" = Linux ] || die "runs on Linux servers only, this one is $os"
a=$(arch "$machine") || die "runs on x86-64 and ARM64 servers, this one is $machine"

# copied when the server has none, an older or a broken one; one built there by hand stays
send=
case $there in
  other) die "the server has a ~/vimzip that is not an installed vimzip: rename it first" ;;
  none|broken|old) send=1 ;;
  dev) [ "$ver" != dev ] || send=1 ;;
  *) if [ "$ver" = dev ] || { newer "$ver" "$there" && { [ "$next" = none ] || newer "$ver" "$next"; }; }; then send=1; fi ;;
esac
if [ -n "$send" ] && [ "$writable" = no ] && [ "$there" != none ] && [ "$there" != broken ]; then
  say "the older vimzip there ($there) stays: where it is cannot be written"
  send=
fi
if [ -n "$send" ]; then
  [ "$writable" = yes ] || die "the home folder on the server cannot be written"
  [ "$runs" = yes ] || die "programs cannot run in the home folder on the server (mounted noexec)"
  [ "$free" = unknown ] || [ "$free" -ge 120000 ] || die "the server's home folder needs 120 MB free, it has $((free / 1024)) MB"
  archive "$a"
  size=$(wc -c < "$file")
  say "copying vimzip to ~/vimzip on $host ($((size / 1000000)) MB)..."
  ssh -S "$S" -o ControlMaster=no -o ClearAllForwardings=yes -T "$@" "$host" \
    "sh -c 'cd && umask 022 && mkdir vimzip.in-$id && tar -xzof - -C vimzip.in-$id'" < "$file" > /dev/null &
  P=$!
  # (how far: where ssh is in the file)
  while [ -t 2 ] && at=$(awk '/^pos:/ { print $2 }' "/proc/$P/fdinfo/0" 2>/dev/null) && [ -n "$at" ]; do
    printf '\r%3d%%' $((at * 100 / size)) >&2
    sleep 0.3 2>/dev/null || sleep 1
  done
  [ ! -t 2 ] || printf '\r    \r' >&2
  wait "$P" || {
    P=
    # (a full disk or quota; with the connection gone too, a later one deletes it)
    ssh -S "$S" -o ControlMaster=no -o BatchMode=yes -o ConnectTimeout=5 -T "$@" "$host" "rm -rf vimzip.in-${id:?}" > /dev/null 2>&1
    die "the copy failed"
  }
  P=
fi

# the settings (not the list of this computer's projects) and what runs on the server
O=$T/out
mkdir -p "$O/settings"
if [ -d "$CONF" ]; then
  (cd "$CONF" && tar -chf - --exclude=./projects --exclude=.git . 2>/dev/null) | tar -xof - -C "$O/settings"
fi
[ -z "$force" ] || : > "$O/force"
[ -z "$path" ] || printf '%s\n' "$path" > "$O/path"

cat > "$O/go" <<'END'
W=$(CDPATH= cd -- "${0%/*}" && pwd)
I=$HOME/vimzip.in-${W##*.}
trap 'rm -rf "${W:?}" "${I:?}"' EXIT
trap 'exit 129' HUP
trap 'exit 143' TERM
cd || exit
export SHELL="${SHELL:-/bin/sh}"
say() { echo "vimzip: $*" >&2; }
find .cache/vimzip -maxdepth 1 -name 'ssh.*' -mtime +7 -exec rm -rf {} + 2>/dev/null

if [ -d "$I" ]; then
  n=$I
  [ ! -d "$I/vimzip" ] || n=$I/vimzip
  "$n/bin/vim" --version >/dev/null 2>&1 || { say "programs cannot run in $HOME on this server (noexec?)"; exit 1; }
  if [ "$(cat vimzip/VERSION 2>/dev/null)" = "$(cat "$n/VERSION")" ] && vimzip/bin/vim --version >/dev/null 2>&1 && ! grep -qx dev vimzip/VERSION; then
    : # (another terminal's copy came first)
  elif [ -e vimzip ]; then
    # (beside it, as update.sh does: not under a vim that is running)
    d=$(readlink -f vimzip)
    [ -n "$d" ] && rm -rf "${d:?}.new" && mv "$n" "$d.new" || exit 1
    if [ -x "$d/update.sh" ] && "$d/bin/vim" --version >/dev/null 2>&1; then "$d/update.sh" --apply
    else rm -rf "${d:?}.old"; mv "$d" "$d.old" && mv "$d.new" "$d"; fi
    if [ -d "$d.new" ]; then say "a vim is running here: the next start gets the new vimzip"
    else say "updated to $(cat vimzip/VERSION)"; fi
  else
    mv "$n" vimzip || exit 1
    say "copied. Here, vimzip starts it; ~/vimzip/install.sh makes it your vim"
  fi
  rm -rf "${I:?}"
fi
b=.local/bin/vimzip
[ -e "$b" ] || [ -L "$b" ] || { mkdir -p .local/bin && ln -s "$HOME/vimzip/vim" "$b"; } 2>/dev/null

# each settings file, unless it was changed here since it was last sent (ssh-sent is what was)
new=$W/settings sent=$HOME/.cache/vimzip/ssh-sent conf=$HOME/.config/vimzip kept= bad=
same() { [ -f "$1" ] && [ -f "$2" ] && [ "$(cksum < "$1")" = "$(cksum < "$2")" ]; }
files() { (cd "$1" 2>/dev/null && find . -type f) | sed 's|^\./||'; }
files "$new" > "$W/new"
files "$sent" > "$W/sent"
while IFS= read -r f; do
  same "$new/$f" "$conf/$f" && continue
  # (lsp.json without a choice: what installing a language server here leaves)
  [ "$f" != lsp.json ] || [ "$(cat "$conf/$f" 2>/dev/null)" != '{}' ] || [ -e "$sent/$f" ] || rm -f "${conf:?}/lsp.json"
  if [ ! -e "$conf/$f" ] || [ -e "$W/force" ] || same "$sent/$f" "$conf/$f"; then
    { mkdir -p "$(dirname "$conf/$f")" && cat "$new/$f" > "$conf/$f"; } 2>/dev/null || bad=1
  elif ! same "$new/$f" "$sent/$f"; then kept="$kept $f"; fi
done < "$W/new"
if [ -s "$W/new" ]; then
  # (one deleted on your computer goes here too, unless changed here)
  while IFS= read -r f; do
    [ -e "$new/$f" ] || ! same "$sent/$f" "$conf/$f" || rm -f "${conf:?}/${f:?}"
  done < "$W/sent"
  [ -n "$bad" ] || { rm -rf "${sent:?}" && mv "$new" "$sent"; }
fi
[ -z "$bad" ] || say "~/.config/vimzip cannot be written here: not all your settings are"
[ -z "$kept" ] || say "kept as they are on this server:$kept (vimzip ssh --settings replaces them)"

# your shell as at any login, with vimzip on PATH at the end; or the editor from there, so that it
# finds the language servers your shell's settings put on PATH
p='PATH=$HOME/.local/bin:$PATH; export PATH'
# (before it too: settings that go on to tmux or another shell never reach the end)
eval "$p"
[ ! -e "$W/path" ] || p="exec sh '$W/edit'"
case ${SHELL##*/} in
  bash)
    cat > "$W/rc" <<EOT
[ ! -r /etc/profile ] || . /etc/profile
if [ -r ~/.bash_profile ]; then . ~/.bash_profile
elif [ -r ~/.bash_login ]; then . ~/.bash_login
elif [ -r ~/.profile ]; then . ~/.profile; fi
alias logout=exit
$p
EOT
    "$SHELL" --rcfile "$W/rc" -i ;;
  zsh)
    # (its settings are read from your own folder after this first one)
    cat > "$W/.zshenv" <<EOT
unset ZDOTDIR
[[ ! -r ~/.zshenv ]] || . ~/.zshenv
vimzip_ssh() { precmd_functions=(\${precmd_functions:#vimzip_ssh}); unfunction vimzip_ssh; $p }
precmd_functions+=(vimzip_ssh)
EOT
    ZDOTDIR=$W "$SHELL" -l -i ;;
  fish)
    [ -e "$W/path" ] || p='set -gx PATH $HOME/.local/bin $PATH'
    # (fish before 2.7 has no -C)
    if "$SHELL" -C true -c true 2>/dev/null; then "$SHELL" -l -i -C "$p"
    elif [ -e "$W/path" ]; then "$SHELL" -l -c "$p"
    else "$SHELL" -l -i; fi ;;
  sh|dash|ash|ksh|mksh|busybox)
    { echo 'unset ENV'; echo "$p"; } > "$W/rc"
    ENV=$W/rc "$SHELL" -l -i ;;
  *)
    if [ -e "$W/path" ]; then "$SHELL" -c "sh '$W/edit'"
    else "$SHELL"; fi ;;
esac
END
cat > "$O/edit" <<'END'
p=$(cat "${0%/*}/path")
cd || exit
case $p in [-+]*) p=./$p ;; esac
if [ -d "$p" ]; then cd "$p" && exec "$HOME/vimzip/vim" .; fi
exec "$HOME/vimzip/vim" "$p"
END

w=.cache/vimzip/ssh.$id
tar -cf - -C "$O" . | ssh -S "$S" -o ControlMaster=no -o ClearAllForwardings=yes -T "$@" "$host" \
  "sh -c 'cd && mkdir -p .cache/vimzip && mkdir -m 700 $w && tar -xof - -C $w'" || die "cannot write to ~/.cache on the server"
ssh -S "$S" -o ControlMaster=no -t "$@" "$host" "sh $w/go"
