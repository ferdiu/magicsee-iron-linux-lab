#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OVERLAY="$ROOT/patches/iron-plus-prototype-v0.2-overlay.dts"
OUTDIR="$ROOT/artifacts/dtb"
mkdir -p "$OUTDIR"
command -v dtc >/dev/null || { echo "ERROR: dtc is required" >&2; exit 1; }
command -v fdtoverlay >/dev/null || { echo "ERROR: fdtoverlay is required" >&2; exit 1; }
command -v cpp >/dev/null || { echo "ERROR: cpp is required" >&2; exit 1; }

# The overlay uses the upstream Meson GXL GPIO binding headers. No kernel
# configuration or kernel build is required; we only need the source headers.
SRC=""
for candidate in \
  "$ROOT/upstream/linux-source" \
  "$ROOT/artifacts/source-snapshots/linux-source"; do
  if [ -f "$candidate/include/dt-bindings/gpio/meson-gxl-gpio.h" ]; then
    SRC="$candidate"
    break
  fi
done
: "${SRC:?ERROR: Linux DTS source tree with include/dt-bindings is required. Run ./scripts/fetch-upstreams.sh first.}"

PRE="$OUTDIR/iron-plus-prototype-v0.2-overlay.pre.dts"
DTBO="$OUTDIR/iron-plus-prototype-v0.2-overlay.dtbo"

cpp -nostdinc -undef -D__DTS__ -x assembler-with-cpp \
  -I "$SRC/include" \
  -I "$SRC/include/dt-bindings" \
  -I "$ROOT/patches" \
  "$OVERLAY" > "$PRE"

dtc -@ -I dts -O dtb -o "$DTBO" "$PRE"

sha256sum "$DTBO" | tee "$DTBO.sha256"

echo "Overlay: $DTBO"
