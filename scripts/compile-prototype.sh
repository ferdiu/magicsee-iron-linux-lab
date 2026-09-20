#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

DTS="$ROOT/patches/iron-plus-prototype-v0.1.dts"
"$ROOT/scripts/compile-dtb.sh" "$DTS"
DTB="$ROOT/artifacts/dtb/iron-plus-prototype-v0.1.dtb"

if command -v dtc >/dev/null 2>&1; then
  decoded="$ROOT/artifacts/dtb/iron-plus-prototype-v0.1.decoded.dts"
  dtc -I dtb -O dts -o "$decoded" "$DTB"
  echo
  echo '=== Prototype DT checks ==='
  grep -n -A12 -B4 -E 'qca9377-bt|ethernet-phy@0|phy-mode = "rgmii"|mali-supply|VDD_MALI_STUB|memory@0' "$decoded" || true
  echo
  echo "Decoded: $decoded"
fi

echo "Prototype DTB: $DTB"
