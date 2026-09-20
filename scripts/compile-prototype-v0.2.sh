#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OVERLAY="$ROOT/patches/iron-plus-prototype-v0.2-overlay.dts"
OUTDIR="$ROOT/artifacts/dtb"
mkdir -p "$OUTDIR"
command -v dtc >/dev/null || { echo "ERROR: dtc is required" >&2; exit 1; }
command -v fdtoverlay >/dev/null || { echo "ERROR: fdtoverlay is required" >&2; exit 1; }
command -v cpp >/dev/null || { echo "ERROR: cpp is required" >&2; exit 1; }

# No full Linux kernel checkout is required for v0.2: the overlay only uses
# labels exported by the already-built Q201 base DTB.
PRE="$OUTDIR/iron-plus-prototype-v0.2-overlay.pre.dts"
DTBO="$OUTDIR/iron-plus-prototype-v0.2-overlay.dtbo"

cpp -nostdinc -undef -D__DTS__ -x assembler-with-cpp \
  -I "$ROOT/patches" \
  "$OVERLAY" > "$PRE"

dtc -@ -I dts -O dtb -o "$DTBO" "$PRE"

sha256sum "$DTBO" | tee "$DTBO.sha256"

echo "Overlay: $DTBO"
