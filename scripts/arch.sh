#!/bin/sh
# This machine's architecture as the archives name it: x86_64 or aarch64.
case $(uname -m) in
  x86_64|amd64) echo x86_64 ;;
  aarch64|arm64) echo aarch64 ;;
  *) echo "vimzip builds on x86_64 and aarch64, not $(uname -m)" >&2; exit 1 ;;
esac
