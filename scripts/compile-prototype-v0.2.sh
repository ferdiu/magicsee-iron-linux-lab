#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OVERLAY="$ROOT/patches/iron-plus-prototype-v0.2.2-overlay.dts"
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

PRE="$OUTDIR/iron-plus-prototype-v0.2.2-overlay.pre.dts"
DTBO="$OUTDIR/iron-plus-prototype-v0.2-overlay.dtbo"

cpp -nostdinc -undef -D__DTS__ -x assembler-with-cpp \
  -I "$SRC/include" \
  -I "$SRC/include/dt-bindings" \
  -I "$ROOT/patches" \
  "$OVERLAY" > "$PRE"

LOG="$DTBO.dtc.log"
if ! dtc -@ -I dts -O dtb -o "$DTBO" "$PRE" >"$LOG" 2>&1; then
  cat "$LOG" >&2
  exit 1
fi
cat "$LOG"

# These warnings indicate malformed cell/address handling in an overlay and
# should not be accepted for a prototype we are about to merge into a DTB.
if grep -Eq 'Warning \(reg_format\)|Warning \(avoid_default_addr_size\)|Warning \(unit_address_vs_reg\)|Warning \(simple_bus_reg\)|Warning \(unique_unit_address\)|Warning \(pci_device_reg\)|Warning \(pci_device_bus_num\)|Warning \(i2c_bus_reg\)|Warning \(spi_bus_reg\)' "$LOG"; then
  echo "ERROR: structural device-tree warnings found; refusing to stage this overlay." >&2
  exit 1
fi

sha256sum "$DTBO" | tee "$DTBO.sha256"

echo "Overlay: $DTBO"
