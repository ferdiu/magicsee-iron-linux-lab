#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [ $# -ne 1 ]; then
  echo "usage: $0 /run/media/USER/LIBREELEC" >&2
  exit 2
fi
BOOT="$1"
[ -d "$BOOT/amlogic" ] || { echo "ERROR: expected LibreELEC BOOT/amlogic directory" >&2; exit 1; }
BASE="$BOOT/amlogic/meson-gxm-q201.dtb"
[ -f "$BASE" ] || { echo "ERROR: working base DTB not found: $BASE" >&2; exit 1; }
[ -f "$ROOT/artifacts/dtb/iron-plus-prototype-v0.2.dtb" ] || {
  echo "ERROR: build prototype first: ./scripts/compile-prototype-v0.2.sh && ./scripts/apply-prototype-v0.2.sh <base-q201.dtb>" >&2
  exit 1
}

TARGET="$BOOT/amlogic/meson-gxm-magicsee-iron-plus-v0.2.dtb"
cp -a "$TARGET" "$TARGET.previous" 2>/dev/null || true
cp "$ROOT/artifacts/dtb/iron-plus-prototype-v0.2.dtb" "$TARGET"

UENV="$BOOT/uEnv.ini"
[ -f "$UENV" ] || { echo "ERROR: uEnv.ini not found" >&2; exit 1; }
BACKUP="$UENV.q201-working-v0.2"
cp -n "$UENV" "$BACKUP" 2>/dev/null || true
sed -i -E 's#^[[:space:]]*dtb_name=.*$#dtb_name=/amlogic/meson-gxm-magicsee-iron-plus-v0.2.dtb#' "$UENV"

echo "Staged: $TARGET"
echo "uEnv.ini: $(grep '^dtb_name=' "$UENV")"
echo "Original uEnv backup: $BACKUP"
echo "The known-good meson-gxm-q201.dtb is preserved."
