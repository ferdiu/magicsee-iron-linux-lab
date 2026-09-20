#!/usr/bin/env bash
set -euo pipefail
if [ $# -ne 2 ]; then echo "usage: $0 image.img.gz /dev/sdX" >&2; exit 2; fi
IMG="$1"; DEV="$2"
cat <<MSG
WARNING: this will overwrite the entire target block device:
  $DEV
All existing data on it will be destroyed.

The internal IRON+ eMMC is normally /dev/mmcblk1 on the running LibreELEC baseline; DO NOT pass that device.
MSG
read -r -p 'Type WRITE-SD to continue: ' ans
[ "$ans" = WRITE-SD ] || { echo 'Aborted.'; exit 1; }
case "$DEV" in /dev/mmcblk1|/dev/mmcblk1boot*) echo 'Refusing to target known IRON+ eMMC path.' >&2; exit 1;; esac
sudo umount "${DEV}"* 2>/dev/null || true
gzip -dc -- "$IMG" | sudo dd of="$DEV" bs=4M status=progress conv=fsync
sync
