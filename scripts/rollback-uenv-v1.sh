#!/usr/bin/env bash
# Restore the uEnv.ini backup taken by scripts/stage-board-dtb.sh, repointing
# the card to whatever DTB was selected before the v1.0 standalone DTB was
# staged. File-level only; never touches eMMC.
set -euo pipefail
if [ $# -ne 1 ]; then
  echo "usage: $0 /run/media/USER/LIBREELEC" >&2
  exit 2
fi
BOOT="$1"
UENV="$BOOT/uEnv.ini"
BACKUP="$UENV.q201-working-v1"
[ -f "$BACKUP" ] || { echo "ERROR: backup not found: $BACKUP" >&2; exit 1; }
cp "$BACKUP" "$UENV"
echo "Restored: $UENV"
echo "Now using: $(grep '^dtb_name=' "$UENV")"
