#!/bin/sh
# vimzip from its GitHub releases. Nothing is sent without a way out (a network route or a proxy),
# and the new one is unpacked beside this one, put in place when no vim of this one is running.
# vim runs --check or --get in the background (g:vimzip_update), the launcher --apply at start.
set -u
D=$(dirname "$(readlink -f "$0")")
NEW=$D.new OLD=$D.old
C=${VIMZIP_HOME:-$HOME}/.cache/vimzip
L=$C/update.lock
URL=https://github.com/PfClaKr/vimzip/releases
# (armv8l: a 32-bit shell on a 64-bit ARM machine)
case $(uname -m) in aarch64|arm64|armv8l) F=vimzip-linux-aarch64.tar.gz ;; *) F=vimzip-linux-x86_64.tar.gz ;; esac

usage() {
  echo "usage: update.sh [--check | --get | --apply | --rollback]
  (none)      download the latest and put it in place (at the next start while vims of it run)
  --check     only say whether a newer one is out
  --get       download it; the next vim starts it
  --apply     put a downloaded one in place
  --rollback  back to the one before" >&2
  exit 2
}

# a way out, checked without sending anything: a proxy, or a default route not on lo
# (an offline machine or a closed network without one gets no connection attempt at all)
online() {
  [ -n "${https_proxy:-}${HTTPS_PROXY:-}${all_proxy:-}${ALL_PROXY:-}" ] && return 0
  awk 'NR > 1 && $2 == "00000000" { f = 1 } END { exit !f }' /proc/net/route 2>/dev/null ||
    awk '$1 ~ /^0+$/ && $2 == "00" && $NF != "lo" { f = 1 } END { exit !f }' /proc/net/ipv6_route 2>/dev/null
}
# the latest release's tag: github.com's answer to releases/latest is a redirect to it (one short
# request, which is also the check that github.com answers at all)
latest() {
  curl -sI --connect-timeout 3 --max-time 10 "$URL/latest" 2>/dev/null |
    tr -d '\r' | sed -n 's|^[Ll]ocation: .*/releases/tag/||p' | head -n 1
}
# is tag $1 after $2 (2026.12.19.5: by each number)
newer() {
  awk -v a="$1" -v b="$2" 'BEGIN { n = split(a, x, "."); split(b, y, ".")
    for (i = 1; i <= n; i++) if (x[i] + 0 != y[i] + 0) exit !(x[i] + 0 > y[i] + 0); exit 1 }'
}
# a vim of this vimzip running: it reads files as it goes (autoload, plugins), so not under it
running() {
  # shellcheck disable=SC2010  # (one ls, not a readlink for each of thousands of processes)
  ls -l /proc/[0-9]*/exe 2>/dev/null | grep -qF -- "-> $D/bin/vim"
}
lock() {
  mkdir -p "$C"
  # (one left by an update cut short over an hour ago is stale)
  [ -n "$(find "$L" -maxdepth 0 -mmin +60 2>/dev/null)" ] && rmdir "$L" 2>/dev/null
  mkdir "$L" 2>/dev/null
}
unlock() { rmdir "$L" 2>/dev/null; }

# the newer tag into $tag, or a line why not and the exit code (1 up to date, 3 nothing sent or no
# answer, 2 cannot be updated)
find_new() {
  cur=$(cat "$D/VERSION" 2>/dev/null)
  case $cur in ''|dev) echo "vimzip: this one was built here, not a release: update it by hand"; exit 2 ;; esac
  command -v curl >/dev/null || { echo "vimzip: no curl to download with"; exit 2; }
  online || { echo "vimzip: no network: nothing was sent"; exit 3; }
  tag=$(latest)
  [ -n "$tag" ] || { echo "vimzip: github.com did not answer"; exit 3; }
  newer "$tag" "$cur" || { echo "vimzip: $cur is the latest"; exit 1; }
}

# download $tag, check its sha256 and that its vim runs, and leave it in $NEW
get() {
  [ -f "$NEW/VERSION" ] && [ "$(cat "$NEW/VERSION")" = "$tag" ] && return 0
  [ -w "$(dirname "$D")" ] || { echo "vimzip: $(dirname "$D") cannot be written: update it by hand"; exit 2; }
  lock || { echo "vimzip: another update is running"; exit 2; }
  W=$C/update T=$NEW.tmp
  # (stopped halfway, a closed terminal or a kill: its lock was left, and every try for an hour
  # after said "another update is running")
  trap 'rm -rf "$W" "$T"; unlock; exit 2' HUP INT TERM
  rm -rf "$W" "$T" && mkdir -p "$W" "$T"
  dl() { curl -fsSL --connect-timeout 5 --retry 2 -o "$W/$1" "$URL/download/$tag/$1"; }
  ok=0
  if dl "$F" && dl "$F.sha256" && (cd "$W" && sha256sum -c "$F.sha256" >/dev/null 2>&1) &&
    tar -xzf "$W/$F" -C "$T" && [ "$(cat "$T/vimzip/VERSION" 2>/dev/null)" = "$tag" ] &&
    "$T/vimzip/bin/vim" --version >/dev/null 2>&1; then
    rm -rf "$NEW" && mv "$T/vimzip" "$NEW" && ok=1
  fi
  rm -rf "$W" "$T"
  unlock
  trap - HUP INT TERM
  [ "$ok" = 1 ] || { echo "vimzip: the download of $tag failed or did not check out: nothing changed"; exit 2; }
}

# a folder as one types it: ~/vimzip
tilde() { case $1 in "$HOME"/*) echo "~/${1#"$HOME"/}" ;; *) echo "$1" ;; esac; }

# $NEW in place of this one, this one kept as $OLD (for --rollback); a line for the next vim to say
apply() {
  [ -d "$NEW" ] && ! running && lock || return 1
  rm -rf "$OLD"
  mv "$D" "$OLD" && { mv "$NEW" "$D" || mv "$OLD" "$D"; }
  unlock
  [ -d "$NEW" ] && return 1
  echo "vimzip: updated to $(cat "$D/VERSION") ($(tilde "$D")/update.sh --rollback goes back)" > "$C/update-note"
}

case ${1:-} in
  --check)
    find_new
    echo "vimzip: $tag is out (this is $cur)" ;;
  --get)
    find_new
    get
    echo "vimzip: $tag is downloaded: the next vim starts it" ;;
  --apply)
    apply ;;
  --rollback)
    [ -d "$OLD" ] || { echo "vimzip: no earlier one kept"; exit 2; }
    running && { echo "vimzip: close the vims of this one first"; exit 2; }
    # (one downloaded and waiting: the next vim put it in place, the rollback undone)
    rm -rf "$NEW"
    mv "$D" "$D.tmp" && mv "$OLD" "$D" && mv "$D.tmp" "$OLD" &&
      echo "vimzip: back to $(cat "$D/VERSION" 2>/dev/null); g:vimzip_update = 0 keeps it" ;;
  '')
    find_new
    get
    if apply; then
      rm -f "$C/update-note"
      echo "vimzip: updated to $tag"
    else
      echo "vimzip: $tag is downloaded: vims of this one are running, the next one starts it"
    fi ;;
  *) usage ;;
esac
