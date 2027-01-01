#!/bin/sh
# the file beside a list where there is no bash, which fzf.vim's own preview.sh needs (Alpine, BusyBox)
# preview.sh FILE[:LINE...] or --tag FILE:TAGFILE:EXCMD
[ -n "$1" ] || exit 0
if [ "$1" = --tag ]; then
  shift
  rest=$*
  file=${rest%%:*} rest=${rest#*:}
  tags=${rest%%:*} cmd=${rest#*:}
  case $file in /*) ;; *) file=$(dirname "$tags")/$file ;; esac
  [ -r "$file" ] && [ -n "$cmd" ] || exit 1
  line=$(vim -R -i NONE -u NONE -e -m -s "$file" -c 'set nomagic' \
    -c "silent sandbox execute '$(printf %s "$cmd" | sed "s/'/''/g")'" -c 'let l=line(".") | new | put =l | print | qa!') || exit
else
  # (a name may have a : in it)
  file= rest=$1
  while :; do
    file=$file${rest%%:*}
    case $file in "~/"*) file=$HOME/${file#??} ;; esac
    [ ! -e "$file" ] || break
    case $rest in *:*) rest=${rest#*:} file=$file: ;; *) echo "File not found $1"; exit 1 ;; esac
  done
  case $rest in *:*) rest=${rest#*:} line=${rest%%[!0-9]*} ;; *) line= ;; esac
fi
if [ -d "$file" ]; then
  exec ls -l "$file"
fi
# (a 0 byte near the top: no text)
if [ "$(head -c 4000 "$file" | tr -d '\000' | wc -c)" -ne "$(head -c 4000 "$file" | wc -c)" ]; then
  echo "binary file, $(wc -c < "$file") bytes"
  exit
fi
line=$((${line:-0}))
if [ "$1" != "${1#--}" ] || [ "$tags" ]; then
  # (from there on, in the middle: a list of tags does not scroll by itself)
  from=$((line - ${FZF_PREVIEW_LINES:-20} / 2))
  [ "$from" -gt 0 ] || from=1
else
  from=1
fi
exec awk -v l="$line" -v f="$from" 'NR >= f { if (NR == l) printf "\033[7m%s\033[m\n", $0; else print }' "$file"
