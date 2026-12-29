#!/bin/sh
# Try vimzip without installing it: the latest release in a temporary folder, deleted when vim closes.
# Your vim, shell settings and home folder stay as they are; files you edit are really saved.
#   curl -fsSL https://github.com/PfClaKr/vimzip/releases/latest/download/try.sh | sh -s -- [file or folder]
set -u
# (another place to download from: a mirror)
URL=${VIMZIP_URL:-https://github.com/PfClaKr/vimzip/releases/latest/download}
T=

say() { echo "vimzip: $*" >&2; }
die() { say "$*"; exit 1; }
dl() {
  # (a third word: how far it is, on a slow line)
  if command -v curl >/dev/null; then curl -fL ${3:--sS} --connect-timeout 10 --retry 2 -o "$2" "$1"
  else wget -qO "$2" "$1"; fi
}

# texts without a name that a cut connection left unsaved are moved to the home folder, the rest deleted
clean() {
  trap '' HUP INT TERM
  [ -n "$T" ] || return 0
  find "$T/home/.cache/vimzip/unsaved" -type f 2>/dev/null | while read -r f; do
    k=$(mktemp "$HOME/vimzip-unsaved.XXXXXX") && cat "$f" > "$k" && say "your unsaved text is in $k"
  done
  # (a language server or ctags still ending may write once more)
  for _ in 1 2 3 4 5; do
    rm -rf "$T" 2>/dev/null
    [ -e "$T" ] || return 0
    sleep 1
  done
  say "could not delete $T"
}

# a folder of our own where programs may run (/tmp is often noexec on servers) with 120 MB free
place() {
  for d in "${TMPDIR:-/tmp}" /tmp /var/tmp /dev/shm "${XDG_RUNTIME_DIR:-/tmp}" "$HOME"; do
    case $d in *[!A-Za-z0-9/._+-]*) continue ;; esac
    [ "$(df -Pk "$d" 2>/dev/null | awk 'NR == 2 { print $4 }')" -ge 120000 ] 2>/dev/null || continue
    T=$(mktemp -d "$d/vimzip-try.XXXXXX" 2>/dev/null) || { T=; continue; }
    printf '#!/bin/sh\nexit 0\n' > "$T/run" && chmod +x "$T/run" && "$T/run" 2>/dev/null && return 0
    rm -rf "$T"
    T=
  done
  return 1
}

# (in a function: a script cut off while downloading runs nothing)
main() {
  [ "$(uname -s)" = Linux ] || die "runs on Linux only"
  case $(uname -m) in
    x86_64|amd64) a=x86_64 ;;
    aarch64|arm64|armv8l) a=aarch64 ;;
    *) die "runs on x86-64 and ARM64, not $(uname -m)" ;;
  esac
  { [ -t 1 ] && : < /dev/tty; } 2>/dev/null || die "needs a terminal"
  command -v curl >/dev/null || command -v wget >/dev/null || die "needs curl or wget"
  trap clean EXIT
  trap 'exit 129' HUP
  trap 'exit 130' INT
  trap 'exit 143' TERM
  place || die "no temporary folder with 120 MB free where programs may run (TMPDIR=folder chooses one)"

  f=vimzip-linux-$a.tar.gz
  say "downloading to $T (22 MB, deleted when you close it)..."
  dl "$URL/$f" "$T/$f" --progress-bar && dl "$URL/$f.sha256" "$T/$f.sha256" || die "the download failed"
  if command -v sha256sum >/dev/null; then
    (cd "$T" && sha256sum -c "$f.sha256" >/dev/null 2>&1) || die "the download is damaged"
  fi
  tar -xzf "$T/$f" -C "$T" && rm -f "$T/$f" && mkdir "$T/home" || die "could not unpack it"

  [ $# -gt 0 ] || set -- .
  VIMZIP_HOME=$T/home VIMZIP_UPDATE=0 "$T/vimzip/vim" "$@" < /dev/tty
  st=$?
  clean
  [ -e "$T" ] || say "closed and deleted. To keep it: https://github.com/PfClaKr/vimzip#install"
  T=
  exit $st
}
main "$@"
