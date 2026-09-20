#!/usr/bin/env bash
set -euo pipefail
if [ $# -ne 1 ]; then echo "usage: $0 path/to/file.dtb" >&2; exit 2; fi
command -v dtc >/dev/null || { echo "ERROR: dtc required" >&2; exit 1; }
out="${1%.dtb}.decoded.dts"
dtc -I dtb -O dts -o "$out" "$1"
printf 'Decoded: %s\n' "$out"
grep -n -A15 -B5 -E 'qca9377-bt|ethernet-phy@|phy-mode|reset-gpios' "$out" || true
