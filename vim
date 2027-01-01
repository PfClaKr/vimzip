#!/bin/sh
# (as few programs as can be before vim starts: each took over 1 ms)
D=$0
case $D in */*) ;; *) D=./$D ;; esac
[ -L "$D" ] && D=$(readlink -f "$D")
D=$(CDPATH= cd -P -- "${D%/*}/" && pwd)
# (vimzip only: as vim, "ssh" is a file to open)
case ${0##*/}:${1:-} in vimzip:ssh) shift; exec "$D/ssh.sh" "$@" ;; esac
# an update downloaded before (update.sh): put in place now, and this start is the new one's
if [ -d "$D.new" ] && [ -x "$D/update.sh" ] && "$D/update.sh" --apply; then exec "$0" "$@"; fi
export VIMZIP="$D" VIMRUNTIME="$D/runtime" PATH="$D/bin:$PATH"
# a terminal this computer does not know (kitty, Alacritty, Ghostty ... over SSH): vim listed the ones it has for
# 2 s and then had no colors and no mouse. They all understand xterm's codes
case $TERM in
  ''|dumb|ansi|linux|vt*|xterm) ;;
  *)
    known= t=xterm f=$IFS
    IFS=:
    for d in $TERMINFO $TERMINFO_DIRS "$HOME/.terminfo" /etc/terminfo /lib/terminfo /usr/share/terminfo /usr/lib/terminfo; do
      [ ! -e "$d/${TERM%"${TERM#?}"}/$TERM" ] || { known=1; break; }
      [ ! -e "$d/x/xterm-256color" ] || t=xterm-256color
    done
    IFS=$f
    [ -n "$known" ] || export VIMZIP_TERM="$TERM" TERM="$t" ;;
esac
# started as vimdiff or view (install.sh links them): vim tells those apart by its own name, which
# here is bin/vim, so the comparison or the read-only view is asked for
case ${0##*/} in
  vimdiff) set -- -d "$@" ;;
  view) set -- -R "$@" ;;
esac
exec "$D/bin/vim" -u "$D/vimrc" "$@"
