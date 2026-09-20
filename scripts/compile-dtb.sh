#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

if [ $# -ne 1 ]; then
  echo "usage: $0 path/to/board.dts" >&2
  exit 2
fi

DTS_ARG="$1"
if [[ "$DTS_ARG" = /* ]]; then DTS="$DTS_ARG"; else DTS="$ROOT/$DTS_ARG"; fi
[ -f "$DTS" ] || { echo "ERROR: DTS not found: $DTS" >&2; exit 1; }

# Support both layouts used by this lab over its history.
for candidate in \
  "$ROOT/artifacts/source-snapshots/linux-source" \
  "$ROOT/upstream/linux-source"; do
  if [ -f "$candidate/arch/arm64/boot/dts/amlogic/meson-gxm-q201.dts" ]; then
    SRC="$candidate"
    break
  fi
done
: "${SRC:?ERROR: Linux DTS sources not found. Run ./scripts/fetch-upstreams.sh first.}"

command -v cpp >/dev/null || { echo "ERROR: cpp required" >&2; exit 1; }
command -v dtc >/dev/null || { echo "ERROR: dtc required" >&2; exit 1; }

OUTDIR="$ROOT/artifacts/dtb"
mkdir -p "$OUTDIR"
base="$(basename "$DTS" .dts)"
pre="$OUTDIR/$base.pre.dts"
out="$OUTDIR/$base.dtb"

cpp -nostdinc -undef -D__DTS__ -x assembler-with-cpp \
  -I "$SRC/arch/arm64/boot/dts" \
  -I "$SRC/arch/arm64/boot/dts/amlogic" \
  -I "$SRC/include" \
  -I "$SRC/include/dt-bindings" \
  -I "$(dirname "$DTS")" \
  "$DTS" > "$pre"

dtc -@ -I dts -O dtb -o "$out" "$pre"

sha256sum "$out" | tee "$out.sha256"
printf 'Compiled: %s\n' "$out"
