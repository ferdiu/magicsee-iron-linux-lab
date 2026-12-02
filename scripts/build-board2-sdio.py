#!/usr/bin/env python3
"""Build a candidate ath10k board-2.bin containing a single SDIO entry for
the Magicsee IRON+'s Fn-Link 8223A-SR (QCA9377) module, wrapping the board
data extracted from the stock Android firmware
(artifacts/backups/stock-firmware/bdwlan30.bin).

The stock module's SDIO subsystem IDs are zero, which is why the generic
linux-firmware board-2.bin (37 PCI-only entries, see experiments/010) never
matches and ath10k falls back to the generic board.bin. This entry is named
exactly to match:

    bus=sdio,vendor=0271,device=0701,subsystem-vendor=0000,subsystem-device=0000

File format (reverse-engineered against the linux-firmware board-2.bin and
drivers/net/wireless/ath/ath10k/core.c ath10k_core_search_bd() /
ath10k_core_parse_bd_ie_board()):

    char[20]  magic "QCA-ATH10K-BOARD\\x00" padded with 'm' to 20 bytes
    fw_ie BOARD (id=0):
        u32 id=0, u32 len = payload length (4-byte aligned)
        payload:
            fw_ie BOARD_NAME (id=0): u32 id=0, u32 len=name_len,
                name bytes (with trailing NUL), padded to 4 with 'm'
            fw_ie BOARD_DATA (id=1): u32 id=1, u32 len=data_len,
                the raw 8124-byte BDF (with its own checksum header)

Note: scripts/inspect-board2.py was written for the same physical layout but
describes it differently (it reads the first BOARD IE header as a "version"
field); it still lists entries correctly.

Usage: build-board2-sdio.py [input-bdf] [output]
Defaults: artifacts/backups/stock-firmware/bdwlan30.bin ->
artifacts/backups/stock-firmware/board-2-sdio-candidate.bin

The result is a *candidate*: installation/validation on hardware is tracked
in experiments/014.
"""
import struct
import sys

STOCK = "artifacts/backups/stock-firmware/bdwlan30.bin"
OUT = "artifacts/backups/stock-firmware/board-2-sdio-candidate.bin"
NAME = b"bus=sdio,vendor=0271,device=0701,subsystem-vendor=0000,subsystem-device=0000"
# The BOARD_NAME IE length must equal strlen() of the boardname the driver
# constructs (ath10k_core_parse_bd_ie_board() compares board_ie_len against
# strlen(boardname) exactly), so the trailing NUL is NOT part of the field.

BOARD_IE = 0
BOARD_IE_NAME = 0
BOARD_IE_DATA = 1
PAD = b"m"  # ath10k pads name/magic fields with the 'm' character


def ie(ie_id, data):
    return struct.pack("<II", ie_id, len(data)) + data


def main():
    bdf_path = sys.argv[1] if len(sys.argv) > 1 else STOCK
    out_path = sys.argv[2] if len(sys.argv) > 2 else OUT
    bdf = open(bdf_path, "rb").read()

    name_padded = NAME + PAD * ((4 - len(NAME) % 4) % 4)
    # BOARD_NAME len is the unpadded name length (incl NUL), padding follows
    payload = struct.pack("<II", BOARD_IE_NAME, len(NAME)) + name_padded
    payload += ie(BOARD_IE_DATA, bdf)
    payload += b"\x00" * ((4 - len(payload) % 4) % 4)

    out = b"QCA-ATH10K-BOARD\x00mmm" + ie(BOARD_IE, payload)

    with open(out_path, "wb") as f:
        f.write(out)
    print(f"wrote {out_path} ({len(out)} bytes)")
    print(f"entry name: {NAME.decode()}")
    print(f"payload: {len(bdf)} bytes from {bdf_path}")
    print("validate with: python3 scripts/inspect-board2.py " + out_path)


def combine(sdio_path, upstream_path, out_path):
    """Prepend the SDIO candidate entry to an upstream board-2.bin, so the
    result is a drop-in replacement for the system file (our SDIO entry
    first, then the 37 upstream PCI entries)."""
    sdio = open(sdio_path, "rb").read()
    up = open(upstream_path, "rb").read()
    hdr_len = 20  # "QCA-ATH10K-BOARD\x00" padded with 'm'
    assert sdio[:hdr_len] == up[:hdr_len], "magic mismatch"
    out = sdio + up[hdr_len:]
    with open(out_path, "wb") as f:
        f.write(out)
    print(f"wrote {out_path} ({len(out)} bytes): SDIO entry + upstream entries")
    print("validate with: python3 scripts/inspect-board2.py " + out_path)


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--combine":
        combine(sys.argv[2], sys.argv[3], sys.argv[4])
    else:
        main()
