#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

if [ $# -ne 1 ]; then
  echo "usage: $0 /run/media/USER/LIBREELEC" >&2
  exit 2
fi
BOOT="$1"
BASE="$BOOT/amlogic/meson-gxm-q201.dtb"

[ -d "$BOOT/amlogic" ] || { echo "ERROR: not a LibreELEC BOOT mount: $BOOT" >&2; exit 1; }
[ -f "$BASE" ] || { echo "ERROR: known-good base DTB not found: $BASE" >&2; exit 1; }
[ -f "$BOOT/uEnv.ini" ] || { echo "ERROR: $BOOT/uEnv.ini not found" >&2; exit 1; }

"$ROOT/scripts/compile-prototype-v0.2.sh"
"$ROOT/scripts/apply-prototype-v0.2.sh" "$BASE"

# Record the exact base/final hashes before staging.
sha256sum "$BASE" | tee "$ROOT/artifacts/dtb/base-q201-from-sd.sha256"
sha256sum "$ROOT/artifacts/dtb/iron-plus-prototype-v0.2.dtb" | tee "$ROOT/artifacts/dtb/iron-plus-prototype-v0.2.dtb.sha256"

"$ROOT/scripts/stage-prototype-v0.2.sh" "$BOOT"

echo
echo "=== DEPLOYMENT READY ==="
echo "Base DTB:    $BASE"
echo "Prototype:   $BOOT/amlogic/meson-gxm-magicsee-iron-plus-v0.2.dtb"
echo "DTB select:  $(grep '^dtb_name=' "$BOOT/uEnv.ini")"
echo
echo "Known-good base DTB remains untouched. eMMC was not accessed."
