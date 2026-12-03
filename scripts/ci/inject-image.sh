#!/usr/bin/env bash
# Inject the Magicsee IRON+ customizations into a stock LibreELEC image
# (Task 4 / image CI): compiled v1.0 board DTB onto BOOT, uEnv.ini
# dtb_name= selection (idempotent), and the IR remote config into the
# storage partition. Works on an UNCOMPRESSED .img file, modified in place.
#
# Usage:
#   sudo ./scripts/ci/inject-image.sh /path/to/image.img
#   ./scripts/ci/inject-image.sh --dry-run /path/to/image.img   # print actions only
#
# Prints INJECT_OK=1 only after verifying every expected file landed.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/scripts/ci/lib/mount-image.sh"

DRY_RUN=0
if [ "${1:-}" = "--dry-run" ]; then DRY_RUN=1; shift; fi
if [ $# -ne 1 ]; then
  echo "usage: $0 [--dry-run] /path/to/image.img" >&2
  exit 2
fi
IMG="$1"
[ -f "$IMG" ] || { echo "ERROR: image not found: $IMG" >&2; exit 1; }
case "$IMG" in *.gz) echo "ERROR: pass the uncompressed .img (gunzip first)" >&2; exit 2;; esac

DTB_SRC="$ROOT/artifacts/dtb/iron-plus.dtb"
DTB_NAME="meson-gxm-magicsee-iron-plus.dtb"

say() { printf '%s\n' "$*"; }
run() { if [ "$DRY_RUN" = "1" ]; then say "+ $*"; else "$@"; fi; }

if [ "$DRY_RUN" = "0" ] && [ "$(id -u)" != "0" ]; then
  echo "ERROR: must run as root (loop mounting). Use --dry-run to preview." >&2
  exit 1
fi

if [ "$DRY_RUN" = "1" ]; then
  say "DRY RUN: would inject into $IMG"
  say "+ ensure DTB compiled: ./scripts/compile-dtb.sh patches/iron-plus.dts"
  say "+ losetup -fP --show $IMG; mount p1 (BOOT) and p2 (storage)"
  say "+ cp artifacts/dtb/iron-plus.dtb BOOT/amlogic/$DTB_NAME"
  say "+ sed uEnv.ini: dtb_name=/amlogic/$DTB_NAME (idempotent replace)"
  say "+ ./scripts/install-remote-config.sh <storage mount>"
  say "+ mask display.service via .config/system.d symlink -> /dev/null"
  say "+ install iron-led-status.sh + service/timer (enabled via wants symlink)"
  say "+ verify injected files, unmount, detach"
  exit 0
fi

# Ensure the board DTB exists (compile from pinned sources if missing).
if [ ! -f "$DTB_SRC" ]; then
  say "DTB missing; compiling patches/iron-plus.dts ..."
  "$ROOT/scripts/compile-dtb.sh" patches/iron-plus.dts >/dev/null
  # When run via sudo locally, don't leave root-owned artifacts behind.
  if [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != "root" ]; then
    chown -R "$SUDO_USER:$(id -gn "$SUDO_USER")" "$ROOT/artifacts/dtb"
  fi
fi

trap 'image_umount >/dev/null 2>&1 || true' EXIT
image_mount "$IMG"
say "Mounted: BOOT=$IMG_BOOT_MNT STORAGE=$IMG_STORAGE_MNT (loop $IMG_LOOPDEV)"

[ -d "$IMG_BOOT_MNT/amlogic" ] || { echo "ERROR: not a LibreELEC BOOT partition (no amlogic/ dir)" >&2; exit 1; }
[ -f "$IMG_BOOT_MNT/uEnv.ini" ] || { echo "ERROR: uEnv.ini missing on BOOT" >&2; exit 1; }

# 1. Board DTB onto BOOT.
run cp "$DTB_SRC" "$IMG_BOOT_MNT/amlogic/$DTB_NAME"

# 2. uEnv.ini: idempotent dtb_name= selection (replace, never append).
sed -i -E "s#^[[:space:]]*dtb_name=.*#dtb_name=/amlogic/$DTB_NAME#" "$IMG_BOOT_MNT/uEnv.ini"

# 3. Remote config into the storage partition.
run "$ROOT/scripts/install-remote-config.sh" "$IMG_STORAGE_MNT" >/dev/null

# 3b. Mask display.service (drives TM16xx front-panel displays the IRON+
# does not have — confirmed from the stock Android DTB; the boot-time FAIL
# is cosmetic). Same effect as `systemctl mask display.service` on the box.
run mkdir -p "$IMG_STORAGE_MNT/.config/system.d"
run ln -sf /dev/null "$IMG_STORAGE_MNT/.config/system.d/display.service"

# 3c. Front-panel LED network-status helper (experiment 018): script +
# oneshot service + 5 s timer driving blue/red LEDs from connman state.
run cp "$ROOT/artifacts/led-status/iron-led-status.sh" "$IMG_STORAGE_MNT/.config/iron-led-status.sh"
run chmod +x "$IMG_STORAGE_MNT/.config/iron-led-status.sh"
run cp "$ROOT/artifacts/led-status/iron-led-status.service" "$ROOT/artifacts/led-status/iron-led-status.timer" \
  "$IMG_STORAGE_MNT/.config/system.d/"
run mkdir -p "$IMG_STORAGE_MNT/.config/system.d/multi-user.target.wants"
run ln -sf ../iron-led-status.timer \
  "$IMG_STORAGE_MNT/.config/system.d/multi-user.target.wants/iron-led-status.timer"

# 4. Verify everything landed (fail loudly otherwise).
fail=0
check() { if [ ! -e "$1" ]; then echo "VERIFY FAIL: missing $1" >&2; fail=1; fi; }
check "$IMG_BOOT_MNT/amlogic/$DTB_NAME"
grep -q "^dtb_name=/amlogic/$DTB_NAME\$" "$IMG_BOOT_MNT/uEnv.ini" || { echo "VERIFY FAIL: uEnv dtb_name" >&2; fail=1; }
[ "$(grep -c '^dtb_name=' "$IMG_BOOT_MNT/uEnv.ini")" = "1" ] || { echo "VERIFY FAIL: uEnv has !=1 dtb_name lines" >&2; fail=1; }
check "$IMG_STORAGE_MNT/.config/rc_maps.cfg"
check "$IMG_STORAGE_MNT/.config/rc_keymaps/magicsee-iron-plus.toml"
check "$IMG_STORAGE_MNT/.kodi/userdata/keymaps/keyboard.xml"
check "$IMG_STORAGE_MNT/.config/system.d/display.service"
check "$IMG_STORAGE_MNT/.config/iron-led-status.sh"
check "$IMG_STORAGE_MNT/.config/system.d/iron-led-status.timer"
check "$IMG_STORAGE_MNT/.config/system.d/multi-user.target.wants/iron-led-status.timer"
[ "$fail" = "0" ] || { echo "ERROR: injection verification failed" >&2; exit 1; }

image_umount
trap - EXIT
say "INJECT_OK=1"
