#!/bin/sh
D=$(dirname "$(readlink -f "$0")")
# an update downloaded before (update.sh): put in place now, and this start is the new one's
if [ -d "$D.new" ] && [ -x "$D/update.sh" ] && "$D/update.sh" --apply; then exec "$0" "$@"; fi
export VIMZIP="$D" VIMRUNTIME="$D/runtime" PATH="$D/bin:$PATH"
# Can the terminal scroll between left and right margins (DECSLRM)? Then windows side by side
# scroll instead of redrawing every line (see vimrc). Asked with DECRQM; the DA1 query after it,
# which every terminal answers, ends the wait. VIMZIP_DECSLRM=0 or 1 skips the question. The answer
# goes to this vim only: programs in its terminals may run under tmux, which has no margins.
m=$VIMZIP_DECSLRM
if [ -z "$m" ] && [ -t 0 ] && [ -t 1 ] && [ -z "$TMUX$STY" ]; then
  if old=$(stty -g 2>/dev/null) && stty raw -echo min 0 time 5 2>/dev/null; then
    printf '\033[?69$p\033[c'
    r=
    for _ in 1 2 3; do
      got=$(dd bs=64 count=1 2>/dev/null)
      r="$r$got"
      case $r in *c) break ;; esac
      [ -n "$got" ] || break
    done
    stty "$old"
    case $r in *'[?69;'[12]'$y'*) m=1 ;; esac
  fi
fi
[ "$m" = 1 ] || m=0
# started as vimdiff or view (install.sh links them): vim tells those apart by its own name, which
# here is bin/vim, so the comparison or the read-only view is asked for
case ${0##*/} in
  vimdiff) set -- -d "$@" ;;
  view) set -- -R "$@" ;;
esac
exec "$D/bin/vim" -u "$D/vimrc" --cmd "let g:vimzip_decslrm = $m" "$@"
