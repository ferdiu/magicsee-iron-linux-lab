#!/usr/bin/env bash
# verify-image.sh — deep-verify a CI-patched IRON+ image against its stock
# counterpart. Run as root; mounts both images read-only via loop devices.
#
# usage: sudo ./scripts/ci/verify-image.sh <patched.img> <stock.img> [manifest.json]
#
# Checks: the injected files exist, uEnv selection is correct and otherwise
# stock, injected content matches the repo copies, KERNEL/SYSTEM and both
# partitions are otherwise byte-identical to stock, and no vendor firmware
# blobs leaked into the image.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

if [ $# -lt 2 ] || [ $# -gt 3 ]; then
  echo "usage: $0 <patched.img> <stock.img> [manifest.json]" >&2
  exit 2
fi
CI_IMG="$1"; STOCK_IMG="$2"; MANIFEST="${3:-}"
[ "$(id -u)" = "0" ] || { echo "ERROR: must run as root (loop mounting)" >&2; exit 1; }

PASS=0; FAIL=0
ok()  { echo "PASS: $1"; PASS=$((PASS+1)); }
bad() { echo "FAIL: $1"; FAIL=$((FAIL+1)); }

cleanup() {
  for m in /tmp/vfy-*; do mountpoint -q "$m" && umount "$m"; done
  for d in $(losetup -j "$CI_IMG" "$STOCK_IMG" 2>/dev/null | cut -d: -f1); do losetup -d "$d" 2>/dev/null; done
  rm -rf /tmp/vfy-*
}
trap cleanup EXIT

CI_LOOP=$(losetup -fP --show "$CI_IMG") || exit 1
ST_LOOP=$(losetup -fP --show "$STOCK_IMG") || exit 1
for n in stock-boot stock-stor img-boot img-stor; do mkdir -p /tmp/vfy-$n; done
mount -o ro "${ST_LOOP}p1" /tmp/vfy-stock-boot || exit 1
mount -o ro "${ST_LOOP}p2" /tmp/vfy-stock-stor || exit 1
mount -o ro "${CI_LOOP}p1" /tmp/vfy-img-boot || exit 1
mount -o ro "${CI_LOOP}p2" /tmp/vfy-img-stor || exit 1

echo "=== 1. injected files exist ==="
[ -f /tmp/vfy-img-boot/amlogic/meson-gxm-magicsee-iron-plus.dtb ] && ok "DTB injected" || bad "DTB missing"
for f in .config/rc_maps.cfg .config/rc_keymaps/magicsee-iron-plus.toml \
         .kodi/userdata/keymaps/keyboard.xml .config/system.d/display.service \
         .config/iron-led-status.sh .config/system.d/iron-led-status.service \
         .config/system.d/iron-led-status.timer; do
  [ -e "/tmp/vfy-img-stor/$f" ] && ok "storage: $f" || bad "storage missing: $f"
done
[ "$(readlink /tmp/vfy-img-stor/.config/system.d/display.service)" = "/dev/null" ] \
  && ok "display.service masked (-> /dev/null)" || bad "display.service mask wrong"
[ -x /tmp/vfy-img-stor/.config/iron-led-status.sh ] \
  && ok "iron-led-status.sh executable" || bad "iron-led-status.sh not executable"
[ "$(readlink /tmp/vfy-img-stor/.config/system.d/multi-user.target.wants/iron-led-status.timer)" = "../iron-led-status.timer" ] \
  && ok "led-status timer enabled (wants symlink)" || bad "led-status timer not enabled"

echo "=== 2. uEnv ==="
cnt=$(grep -c '^dtb_name=' /tmp/vfy-img-boot/uEnv.ini)
[ "$cnt" = "1" ] && ok "exactly one dtb_name line" || bad "dtb_name count=$cnt"
grep -q '^dtb_name=/amlogic/meson-gxm-magicsee-iron-plus.dtb$' /tmp/vfy-img-boot/uEnv.ini \
  && ok "dtb_name points at injected DTB" || bad "dtb_name wrong"
if diff <(grep -v '^dtb_name=' /tmp/vfy-stock-boot/uEnv.ini) \
        <(grep -v '^dtb_name=' /tmp/vfy-img-boot/uEnv.ini) >/dev/null; then
  ok "uEnv otherwise identical to stock"
else
  bad "uEnv differs beyond dtb_name"
fi

echo "=== 3. injected content matches repo ==="
ci_dtb=$(sha256sum /tmp/vfy-img-boot/amlogic/meson-gxm-magicsee-iron-plus.dtb | awk '{print $1}')
repo_dtb=$(sha256sum "$ROOT/artifacts/dtb/iron-plus.dtb" | awk '{print $1}')
[ "$ci_dtb" = "$repo_dtb" ] && ok "DTB == repo iron-plus.dtb" || bad "DTB mismatch: ci=$ci_dtb repo=$repo_dtb"
if [ -n "$MANIFEST" ] && [ -f "$MANIFEST" ]; then
  man_dtb=$(python3 -c "import json;print(json.load(open('$MANIFEST'))['dtb_sha256'])" 2>/dev/null)
  [ "$ci_dtb" = "$man_dtb" ] && ok "DTB == manifest dtb_sha256" || bad "DTB != manifest ($man_dtb)"
fi
cmp -s /tmp/vfy-img-stor/.config/rc_keymaps/magicsee-iron-plus.toml "$ROOT/artifacts/rc_keymaps/magicsee-iron-plus.toml" \
  && ok "keytable == repo" || bad "keytable differs"
cmp -s /tmp/vfy-img-stor/.kodi/userdata/keymaps/keyboard.xml "$ROOT/artifacts/rc_keymaps/keyboard.xml" \
  && ok "kodi keymap == repo" || bad "kodi keymap differs"
grep -qx 'meson-ir rc-empty magicsee-iron-plus.toml' /tmp/vfy-img-stor/.config/rc_maps.cfg \
  && ok "rc_maps.cfg content exact" || bad "rc_maps.cfg wrong"

echo "=== 4. stock content untouched (BOOT) ==="
d=$(diff -r --no-dereference /tmp/vfy-stock-boot /tmp/vfy-img-boot 2>&1 \
    | grep -vE 'meson-gxm-magicsee-iron-plus\.dtb|uEnv\.ini|^[0-9]+c[0-9]+$|^[<>] dtb_name|^---$')
[ -z "$d" ] && ok "BOOT identical to stock except DTB+uEnv" || { bad "BOOT extra diffs:"; echo "$d" | head -10; }
for f in KERNEL SYSTEM; do
  cmp -s "/tmp/vfy-stock-boot/$f" "/tmp/vfy-img-boot/$f" && ok "$f byte-identical" || bad "$f DIFFERS"
done

echo "=== 5. stock content untouched (storage) ==="
d=$(diff -r --no-dereference /tmp/vfy-stock-stor /tmp/vfy-img-stor 2>&1 \
    | grep -vE 'rc_maps\.cfg|rc_keymaps|keymaps/keyboard\.xml|system\.d|iron-led-status|^(Only in|Solo in) /tmp/vfy-img-stor: \.(config|kodi)$')
[ -z "$d" ] && ok "storage identical to stock except injected files" || { bad "storage extra diffs:"; echo "$d" | head -10; }

echo "=== 6. no vendor firmware blobs ==="
found=$(find /tmp/vfy-img-stor -name 'board-2*' -o -name 'bdwlan*' 2>/dev/null)
[ -z "$found" ] && ok "no board-2/BDF blobs in image" || bad "blob found: $found"

echo
echo "RESULT: $PASS passed, $FAIL failed"
exit "$([ "$FAIL" = "0" ] && echo 0 || echo 1)"
