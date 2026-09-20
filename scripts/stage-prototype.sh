#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

if [ $# -ne 1 ]; then
  echo "usage: $0 /run/media/$USER/LIBREELEC" >&2
  exit 2
fi

BOOT="$1"
DTB="$ROOT/artifacts/dtb/iron-plus-prototype-v0.1.dtb"
UENV="$BOOT/uEnv.ini"
DEST="$BOOT/amlogic/meson-gxm-magicsee-iron-plus-v0.1.dtb"

[ -f "$DTB" ] || { echo "ERROR: build the prototype first: ./scripts/compile-prototype.sh" >&2; exit 1; }
[ -f "$UENV" ] || { echo "ERROR: missing $UENV" >&2; exit 1; }
[ -d "$BOOT/amlogic" ] || { echo "ERROR: missing $BOOT/amlogic" >&2; exit 1; }

cp -a "$UENV" "$UENV.backup.$(date +%Y%m%d-%H%M%S)"
cp -f "$DTB" "$DEST"

sed -i -E 's#^dtb_name=.*#dtb_name=/amlogic/meson-gxm-magicsee-iron-plus-v0.1.dtb#' "$UENV"

echo "Staged: $DEST"
grep '^dtb_name=' "$UENV"
echo "Original uEnv.ini backup created."
echo "No raw disk/eMMC operation was performed."
