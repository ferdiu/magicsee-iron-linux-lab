#!/usr/bin/env bash
# Prove that the stable standalone board DTS (patches/iron-plus.dts)
# produces the same DTB as the hardware-validated v0.2.2 overlay pipeline
# (official LibreELEC meson-gxm-q201.dtb + fdtoverlay), modulo the model
# string.
#
# Reuses the existing overlay pipeline scripts unmodified. The proven base
# DTB is located in this order:
#   1. $1 (optional explicit path to a base meson-gxm-q201.dtb)
#   2. mounted LibreELEC BOOT partition ($BOOT_MOUNT env or /run/media/$USER/LIBREELEC)
#   3. extracted read-only from the pinned image in artifacts/images via mtools
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DTB_STANDALONE="$ROOT/artifacts/dtb/iron-plus.dtb"
MERGED="$ROOT/artifacts/dtb/iron-plus-prototype-v0.2.dtb"

fail() { echo "FAIL: $*" >&2; exit 1; }

# --- locate the proven base DTB -------------------------------------------
BASE=""
if [ $# -eq 1 ]; then
  [ -f "$1" ] || fail "explicit base DTB not found: $1"
  BASE="$1"
else
  CARD="${BOOT_MOUNT:-/run/media/$USER/LIBREELEC}"
  if [ -f "$CARD/amlogic/meson-gxm-q201.dtb" ]; then
    BASE="$CARD/amlogic/meson-gxm-q201.dtb"
  else
    IMG="$(ls "$ROOT"/artifacts/images/LibreELEC-AMLGX.aarch64-*-box.img.gz 2>/dev/null | head -1)"
    [ -n "$IMG" ] || fail "no base DTB source: card not mounted and no image in artifacts/images"
    command -v mcopy >/dev/null || fail "mtools (mcopy) required to extract base DTB from image"
    TMPIMG="$(mktemp --suffix=.img)"
    trap 'rm -f "$TMPIMG" /tmp/iron-plus-base-q201.dtb' EXIT
    gzip -dc "$IMG" > "$TMPIMG"
    # BOOT partition offset: determined from the pinned 12.2.1 image
    # (4194304 = 2048 * 512). Printed by mdir; do not hard-fail here, mcopy
    # below fails loudly if the layout ever changes.
    mcopy -i "$TMPIMG@@4194304" ::amlogic/meson-gxm-q201.dtb /tmp/iron-plus-base-q201.dtb \
      || fail "could not extract meson-gxm-q201.dtb from image (partition layout changed?)"
    BASE=/tmp/iron-plus-base-q201.dtb
    echo "Base DTB extracted read-only from $IMG"
  fi
fi
echo "Base DTB: $BASE"

# --- build both DTBs -------------------------------------------------------
[ -f "$DTB_STANDALONE" ] || fail "standalone DTB missing: $DTB_STANDALONE (run ./scripts/compile-dtb.sh patches/iron-plus.dts first)"

"$ROOT/scripts/compile-prototype-v0.2.sh" >/dev/null
"$ROOT/scripts/apply-prototype-v0.2.sh" "$BASE" >/dev/null
[ -f "$MERGED" ] || fail "overlay-merged DTB not produced"

# --- decompile and diff -----------------------------------------------------
A="$(mktemp --suffix=.dts)"; B="$(mktemp --suffix=.dts)"
trap 'rm -f "$A" "$B" ${TMPIMG:-} /tmp/iron-plus-base-q201.dtb' EXIT
dtc -I dtb -O dts -o "$A" "$DTB_STANDALONE" 2>/dev/null
dtc -I dtb -O dts -o "$B" "$MERGED" 2>/dev/null

command -v python3 >/dev/null || fail "python3 required for semantic comparison"

# A plain text diff is not an equivalence check here: fdtoverlay renumbers
# phandles and reorders properties, and the LibreELEC card base DTB differs
# from the pinned upstream source in areas the overlay never touched
# (reserved-memory size, CPU cache props, vrtc/system-suspend nodes, sd-emmc
# properties). The semantic comparator checks exactly the overlay-touched
# surface with phandles resolved to node paths; everything else is reported
# as informational for the boot test to watch.
python3 "$ROOT/scripts/dtb-semantic-diff.py" "$A" "$B"
echo "  standalone sha256: $(sha256sum "$DTB_STANDALONE" | cut -d' ' -f1)"
echo "  merged     sha256: $(sha256sum "$MERGED" | cut -d' ' -f1)"
