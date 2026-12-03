#!/usr/bin/env bash
# Loop-mount helpers for LibreELEC images (Task 4 / image CI).
# Source this file; it defines:
#   image_mount <image.img>   -> sets IMG_LOOPDEV, IMG_BOOT_MNT, IMG_STORAGE_MNT
#   image_umount              -> unmounts and detaches everything set by image_mount
# Layout assumed: partition 1 = FAT BOOT (KERNEL/SYSTEM/amlogic/uEnv.ini),
# partition 2 = ext4 storage. Requires root and losetup with -P support.
#
# NOTE: this file deliberately does NOT set shell options (set -e etc.) —
# it is sourced, and changing the sourcing script's options would be a
# hidden coupling. Every fallible command below is guarded explicitly.

IMG_LOOPDEV=""
IMG_BOOT_MNT=""
IMG_STORAGE_MNT=""

image_mount() {
  local img="$1"
  [ -f "$img" ] || { echo "ERROR: image not found: $img" >&2; return 1; }
  [ "$(id -u)" = "0" ] || { echo "ERROR: image_mount requires root" >&2; return 1; }

  IMG_LOOPDEV="$(losetup -fP --show "$img")" || { echo "ERROR: losetup failed for $img" >&2; return 1; }
  [ -n "$IMG_LOOPDEV" ] || { echo "ERROR: losetup returned empty device" >&2; return 1; }
  IMG_BOOT_MNT="$(mktemp -d /tmp/leimg-boot.XXXXXX)" || return 1
  IMG_STORAGE_MNT="$(mktemp -d /tmp/leimg-storage.XXXXXX)" || return 1

  mount -o rw "${IMG_LOOPDEV}p1" "$IMG_BOOT_MNT" || { echo "ERROR: BOOT mount failed" >&2; image_umount; return 1; }
  mount -o rw "${IMG_LOOPDEV}p2" "$IMG_STORAGE_MNT" || { echo "ERROR: storage mount failed" >&2; image_umount; return 1; }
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
    if ! losetup -d "$IMG_LOOPDEV" 2>/dev/null; then
      # Tolerate an externally auto-detached loop: only a device that
      # STILL exists after a failed detach counts as a real failure.
      if losetup "$IMG_LOOPDEV" >/dev/null 2>&1; then
        rc=1
      fi
    fi
  fi
  if [ "$rc" = "0" ]; then
    IMG_LOOPDEV=""; IMG_BOOT_MNT=""; IMG_STORAGE_MNT=""
  else
    echo "WARNING: image_umount incomplete (mounts/loop may be left)" >&2
  fi
  return $rc
}
