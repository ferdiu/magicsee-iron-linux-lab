#!/usr/bin/env bash
# Stage the stable standalone board DTB (artifacts/dtb/iron-plus.dtb, v1.0)
# onto a mounted LibreELEC BOOT partition and select it in uEnv.ini.
#
# File-level only: copies one file and edits uEnv.ini with a backup. Never
# writes raw disk images and never addresses the eMMC. The previous DTB
# (from whichever pipeline was last staged) and the known-good
# meson-gxm-q201.dtb are preserved on the card for rollback.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [ $# -ne 1 ]; then
  echo "usage: $0 /run/media/USER/LIBREELEC" >&2
  exit 2
fi
BOOT="$1"
[ -d "$BOOT/amlogic" ] || { echo "ERROR: expected LibreELEC BOOT/amlogic directory at: $BOOT" >&2; exit 1; }
[ -f "$BOOT/amlogic/meson-gxm-q201.dtb" ] || {
  echo "ERROR: known-good base DTB not found on card: $BOOT/amlogic/meson-gxm-q201.dtb" >&2; exit 1; }
[ -f "$ROOT/artifacts/dtb/iron-plus.dtb" ] || {
  echo "ERROR: standalone DTB not built. Run: ./scripts/compile-dtb.sh patches/iron-plus.dts" >&2; exit 1; }

TARGET="$BOOT/amlogic/meson-gxm-magicsee-iron-plus.dtb"
cp -a "$TARGET" "$TARGET.previous" 2>/dev/null || true
cp "$ROOT/artifacts/dtb/iron-plus.dtb" "$TARGET"

UENV="$BOOT/uEnv.ini"
[ -f "$UENV" ] || { echo "ERROR: uEnv.ini not found: $UENV" >&2; exit 1; }
BACKUP="$UENV.q201-working-v1"
cp -n "$UENV" "$BACKUP" 2>/dev/null || true
sed -i -E 's#^[[:space:]]*dtb_name=.*$#dtb_name=/amlogic/meson-gxm-magicsee-iron-plus.dtb#' "$UENV"

echo "Staged: $TARGET"
echo "uEnv.ini: $(grep '^dtb_name=' "$UENV")"
echo "Original uEnv backup: $BACKUP"
echo "Previous staged DTB preserved as: $TARGET.previous"
echo "Known-good base meson-gxm-q201.dtb untouched."
echo
echo "Rollback: ./scripts/rollback-uenv-v1.sh $BOOT"
echo "eMMC was not accessed."
