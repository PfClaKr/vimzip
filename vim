#!/bin/sh
# (as few programs as can be before vim starts: each took over 1 ms)
D=$0
case $D in */*) ;; *) D=./$D ;; esac
[ -L "$D" ] && D=$(readlink -f "$D")
D=$(CDPATH= cd -P -- "${D%/*}/" && pwd)
# an update downloaded before (update.sh): put in place now, and this start is the new one's
if [ -d "$D.new" ] && [ -x "$D/update.sh" ] && "$D/update.sh" --apply; then exec "$0" "$@"; fi
export VIMZIP="$D" VIMRUNTIME="$D/runtime" PATH="$D/bin:$PATH"
# started as vimdiff or view (install.sh links them): vim tells those apart by its own name, which
# here is bin/vim, so the comparison or the read-only view is asked for
case ${0##*/} in
  vimdiff) set -- -d "$@" ;;
  view) set -- -R "$@" ;;
esac
exec "$D/bin/vim" -u "$D/vimrc" "$@"
