#!/usr/bin/env bash
set -euo pipefail
if [ $# -ne 1 ]; then
  echo "usage: $0 /run/media/USER/LIBREELEC" >&2
  exit 2
fi
BOOT="$1"
UENV="$BOOT/uEnv.ini"
BACKUP="$UENV.q201-working-v0.2"
[ -f "$BACKUP" ] || { echo "ERROR: backup not found: $BACKUP" >&2; exit 1; }
cp "$BACKUP" "$UENV"
echo "Restored: $UENV"
echo "Now using: $(grep '^dtb_name=' "$UENV")"
