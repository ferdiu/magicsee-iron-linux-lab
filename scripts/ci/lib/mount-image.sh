#!/usr/bin/env bash
# Loop-mount helpers for LibreELEC images (Task 4 / image CI).
# Source this file; it defines:
#   image_mount <image.img>   -> sets IMG_LOOPDEV, IMG_BOOT_MNT, IMG_STORAGE_MNT
#   image_umount              -> unmounts and detaches everything set by image_mount
# Layout assumed: partition 1 = FAT BOOT (KERNEL/SYSTEM/amlogic/uEnv.ini),
# partition 2 = ext4 storage. Requires root and losetup with -P support.
set -euo pipefail

IMG_LOOPDEV=""
IMG_BOOT_MNT=""
IMG_STORAGE_MNT=""

image_mount() {
  local img="$1"
  [ -f "$img" ] || { echo "ERROR: image not found: $img" >&2; return 1; }
  [ "$(id -u)" = "0" ] || { echo "ERROR: image_mount requires root" >&2; return 1; }

  IMG_LOOPDEV="$(losetup -fP --show "$img")"
  IMG_BOOT_MNT="$(mktemp -d /tmp/leimg-boot.XXXXXX)"
  IMG_STORAGE_MNT="$(mktemp -d /tmp/leimg-storage.XXXXXX)"

  mount -o rw "${IMG_LOOPDEV}p1" "$IMG_BOOT_MNT"
  mount -o rw "${IMG_LOOPDEV}p2" "$IMG_STORAGE_MNT"
}

image_umount() {
  # Idempotent: returns 0 when nothing is mounted. Returns non-zero ONLY
  # on a real umount/detach failure; on failure the IMG_* vars are kept so
  # an EXIT-trap retry can still act (no silent mount/loop leak).
  local rc=0
  if [ -n "$IMG_STORAGE_MNT" ] && mountpoint -q "$IMG_STORAGE_MNT"; then
    umount "$IMG_STORAGE_MNT" || rc=1
  fi
  if [ -n "$IMG_BOOT_MNT" ] && mountpoint -q "$IMG_BOOT_MNT"; then
    umount "$IMG_BOOT_MNT" || rc=1
  fi
  if [ -n "$IMG_BOOT_MNT" ] && ! mountpoint -q "$IMG_BOOT_MNT"; then
    rmdir "$IMG_BOOT_MNT" 2>/dev/null || true
  fi
  if [ -n "$IMG_STORAGE_MNT" ] && ! mountpoint -q "$IMG_STORAGE_MNT"; then
    rmdir "$IMG_STORAGE_MNT" 2>/dev/null || true
  fi
  if [ -n "$IMG_LOOPDEV" ]; then
    losetup -d "$IMG_LOOPDEV" || rc=1
  fi
  if [ "$rc" = "0" ]; then
    IMG_LOOPDEV=""; IMG_BOOT_MNT=""; IMG_STORAGE_MNT=""
  else
    echo "WARNING: image_umount incomplete (mounts/loop may be left)" >&2
  fi
  return $rc
}
