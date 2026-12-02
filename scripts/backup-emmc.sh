#!/usr/bin/env bash
# backup-emmc.sh — read-only full backup of the IRON+ internal eMMC over SSH.
#
# Dumps, from a running LibreELEC box booted from SD:
#   - mmcblkXboot0 and mmcblkXboot1 (4 MiB Amlogic boot partitions, raw)
#   - the full eMMC user area (raw dd stream, compressed on the HOST)
# plus a metadata file with sizes, checksums and firmware identity.
#
# SAFETY: this script is strictly read-only on the target. It never writes
# to the eMMC (no dd of=, no dd seek= on the target, ever).
#
# Usage:
#   ./scripts/backup-emmc.sh [options]
#
# Options:
#   -H HOST     target host/IP            (default: 10.20.1.204)
#   -u USER     SSH user                  (default: root)
#   -p PORT     SSH port                  (default: 22)
#   -o OUTDIR   output directory          (default: artifacts/backups)
#   -d DEVICE   force eMMC device         (default: auto-detect, the
#               /sys/block/mmcblk* whose device/type is "MMC")
#   -k          keep the image uncompressed (no gzip/pigz)
#
# Authentication: interactive ssh prompt by default. For non-interactive
# use either set up an SSH key, or use an askpass helper, e.g.:
#   printf '#!/bin/sh\necho YOURPASSWORD\n' > /tmp/askpass.sh && chmod +x /tmp/askpass.sh
#   export SSH_ASKPASS=/tmp/askpass.sh SSH_ASKPASS_REQUIRE=force DISPLAY=:0
#   ./scripts/backup-emmc.sh < /dev/null
#
# Requires on the host: ssh, dd, sha256sum, gzip (or pigz if installed).
# Requires on the target: dd, sha256sum, cat (all present in LibreELEC).

set -euo pipefail

HOST="10.20.1.204"
USER_NAME="root"
PORT="22"
OUTDIR="artifacts/backups"
DEVICE=""
COMPRESS=1

usage() { sed -n '2,32p' "$0"; exit "${1:-0}"; }

while getopts "H:u:p:o:d:kh" opt; do
    case "$opt" in
        H) HOST="$OPTARG" ;;
        u) USER_NAME="$OPTARG" ;;
        p) PORT="$OPTARG" ;;
        o) OUTDIR="$OPTARG" ;;
        d) DEVICE="$OPTARG" ;;
        k) COMPRESS=0 ;;
        h) usage 0 ;;
        *) usage 1 ;;
    esac
done

SSH=(ssh -p "$PORT" -o StrictHostKeyChecking=no -o ConnectTimeout=10 "$USER_NAME@$HOST")

DATE="$(date +%F)"
BASENAME="iron-plus-emmc-stock-${DATE}"
mkdir -p "$OUTDIR"
OUT="$OUTDIR/$BASENAME"
if [ -e "${OUT}.img" ] || [ -e "${OUT}.img.gz" ]; then
    echo "error: output for today already exists in $OUTDIR" >&2
    exit 1
fi

remote() { "${SSH[@]}" "$@"; }

echo "== target: $USER_NAME@$HOST:$PORT =="

# --- identify the eMMC device on the target -------------------------------
if [ -z "$DEVICE" ]; then
    DEVICE="$(remote 'for d in /sys/block/mmcblk[0-9]; do
        [ "$(cat $d/device/type 2>/dev/null)" = "MMC" ] && { echo "${d##*/}"; break; }
    done')"
fi
[ -n "$DEVICE" ] || { echo "error: no eMMC (type MMC) device found on target" >&2; exit 1; }
echo "eMMC device: /dev/$DEVICE"

# --- collect identity / metadata (all read-only) ---------------------------
META="$OUT.metadata.txt"
{
    echo "# IRON+ stock eMMC backup metadata"
    echo "date:            $(date -Is)"
    echo "target:          $USER_NAME@$HOST:$PORT"
    echo "emmc_device:     /dev/$DEVICE"
    remote "echo \"kernel:          \$(uname -a)\"
            echo \"cmdline:         \$(cat /proc/cmdline)\"
            sed 's/^/os-release:      /' /etc/os-release | head -1
            echo \"emmc_size_bytes: \$(( \$(cat /sys/block/$DEVICE/size) * 512 ))\"
            echo \"emmc_cid_name:   \$(cat /sys/block/$DEVICE/device/name 2>/dev/null)\"
            echo '-- /proc/partitions --'
            cat /proc/partitions
            echo '-- dmesg mmc lines --'
            dmesg | grep -i 'mmcblk' | head -8"
} > "$META"
echo "metadata: $META"

# --- boot partitions (small, raw) ------------------------------------------
for bp in boot0 boot1; do
    SRC="/dev/${DEVICE}${bp}"
    SIZE="$(remote "cat /sys/block/$DEVICE/$DEVICE$bp/size 2>/dev/null || echo 0")"
    [ "$SIZE" -gt 0 ] || { echo "skip $SRC (absent)"; continue; }
    echo "dumping $SRC ($((SIZE / 2048)) MiB)..."
    remote "dd if=$SRC bs=1M 2>/dev/null" > "$OUT.$bp.bin"
    (cd "$OUTDIR" && sha256sum "$BASENAME.$bp.bin" > "$BASENAME.$bp.bin.sha256")
done

# --- full user area ---------------------------------------------------------
RAW_SHA="$OUT.img.sha256"
if [ "$COMPRESS" = 1 ]; then
    if command -v pigz > /dev/null 2>&1; then ZIP="pigz -1"; EXT="img.gz"; else ZIP="gzip -1"; EXT="img.gz"; fi
    echo "dumping /dev/$DEVICE (full user area) -> $OUT.$EXT (host-side $ZIP)"
    echo "this takes a while (gigabit link, ~29 GiB raw)..."
    # shellcheck disable=SC2086
    remote "dd if=/dev/$DEVICE bs=4M 2>/dev/null" \
        | tee >(sha256sum > "$RAW_SHA") \
        | $ZIP > "$OUT.$EXT"
else
    EXT="img"
    echo "dumping /dev/$DEVICE (full user area) -> $OUT.$EXT (uncompressed)"
    remote "dd if=/dev/$DEVICE bs=4M 2>/dev/null" \
        | tee >(sha256sum > "$RAW_SHA") \
        > "$OUT.$EXT"
fi
# sha256 recorded above is of the RAW (uncompressed) image stream.
RAW_HASH="$(cut -d' ' -f1 "$RAW_SHA")"
printf '%s  %s\n' "$RAW_HASH" "$BASENAME.img (raw, before compression)" > "$RAW_SHA"

{
    echo ""
    echo "-- output files --"
    ls -la "$OUTDIR/$BASENAME"* | sed "s|$OUTDIR/||"
    echo "raw_image_sha256: $RAW_HASH"
} >> "$META"

echo "== done =="
echo "  image:    $OUT.$EXT"
echo "  metadata: $META"
echo "  sha256:   $RAW_SHA"
