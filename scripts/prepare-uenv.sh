#!/usr/bin/env bash
set -euo pipefail
if [ $# -ne 2 ]; then echo "usage: $0 /run/media/$USER/LIBREELEC meson-gxm-q201.dtb" >&2; exit 2; fi
BOOT="$1"; DTB="$2"; FILE="$BOOT/uEnv.ini"
[ -f "$FILE" ] || { echo "ERROR: missing $FILE" >&2; exit 1; }
cp -a "$FILE" "$FILE.backup.$(date +%Y%m%d-%H%M%S)"
if grep -q '^dtb_name=' "$FILE"; then
  sed -i -E "s#^dtb_name=.*#dtb_name=/amlogic/$DTB#" "$FILE"
else
  printf '\ndtb_name=/amlogic/%s\n' "$DTB" >> "$FILE"
fi
grep '^dtb_name=' "$FILE"
