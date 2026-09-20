#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [ $# -ne 1 ]; then
  echo "usage: $0 path/to/base-q201.dtb" >&2
  exit 2
fi
BASE="$1"
[ -f "$BASE" ] || { echo "ERROR: base DTB not found: $BASE" >&2; exit 1; }
OVERLAY="$ROOT/artifacts/dtb/iron-plus-prototype-v0.2-overlay.dtbo"
[ -f "$OVERLAY" ] || { echo "ERROR: overlay not built: $OVERLAY" >&2; exit 1; }
command -v fdtoverlay >/dev/null || { echo "ERROR: fdtoverlay is required" >&2; exit 1; }
command -v fdtdump >/dev/null || true
OUT="$ROOT/artifacts/dtb/iron-plus-prototype-v0.2.dtb"
fdtoverlay -v -i "$BASE" -o "$OUT" "$OVERLAY"
sha256sum "$OUT" | tee "$OUT.sha256"
printf 'Final DTB: %s\n' "$OUT"
