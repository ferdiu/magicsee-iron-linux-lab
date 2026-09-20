#!/usr/bin/env bash
set -euo pipefail
out="${1:-live.dtb}"
command -v dtc >/dev/null || { echo "ERROR: dtc required" >&2; exit 1; }
[ -d /sys/firmware/devicetree/base ] || { echo "ERROR: no live device tree" >&2; exit 1; }
dtc -I fs -O dtb -o "$out" /sys/firmware/devicetree/base
sha256sum "$out"
