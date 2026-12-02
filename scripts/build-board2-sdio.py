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

Usage: build-board2-sdio.py [input-bdf] [output]
Defaults: artifacts/backups/stock-firmware/bdwlan30.bin ->
artifacts/backups/stock-firmware/board-2-sdio-candidate.bin

File format mirrors scripts/inspect-board2.py. The resulting file is a
*candidate*: installing it on the box and validating Wi-Fi on hardware is a
separate experiment (it must not replace the system board-2.bin without a
test plan; see experiments/014).
"""
import struct
import sys

STOCK = "artifacts/backups/stock-firmware/bdwlan30.bin"
OUT = "artifacts/backups/stock-firmware/board-2-sdio-candidate.bin"
NAME = b"bus=sdio,vendor=0271,device=0701,subsystem-vendor=0000,subsystem-device=0000\x00"


def main():
    bdf_path = sys.argv[1] if len(sys.argv) > 1 else STOCK
    out_path = sys.argv[2] if len(sys.argv) > 2 else OUT
    bdf = open(bdf_path, "rb").read()

    name_field = NAME  # includes trailing NUL; nlen covers the NUL-padded string
    nlen = len(name_field)
    # entry block: u32 nlen, name, u32 one(1), u32 dlen, data
    payload = struct.pack("<I", nlen) + name_field
    payload += struct.pack("<II", 1, len(bdf)) + bdf
    header = b"QCA-ATH10K-BOARD" + b"\x6d\x6d\x00\x00" + struct.pack("<I", 0)
    block = struct.pack("<II", len(payload), 0) + payload
    out = header + block

    with open(out_path, "wb") as f:
        f.write(out)
    print(f"wrote {out_path} ({len(out)} bytes)")
    print(f"entry name: {NAME.rstrip(b'\x00').decode()}")
    print(f"payload: {len(bdf)} bytes from {bdf_path}")
    print("validate with: python3 scripts/inspect-board2.py " + out_path)


if __name__ == "__main__":
    main()
