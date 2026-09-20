#!/usr/bin/env bash
set -euo pipefail
if [ $# -ne 1 ]; then
  echo "usage: $0 /run/media/$USER/LIBREELEC" >&2
  exit 2
fi
BOOT="$1"
UENV="$BOOT/uEnv.ini"
backup="$(ls -1t "$UENV.backup."* 2>/dev/null | head -n1 || true)"
[ -n "$backup" ] || { echo "ERROR: no uEnv.ini backup found" >&2; exit 1; }
cp -f "$backup" "$UENV"
echo "Restored $backup -> $UENV"
