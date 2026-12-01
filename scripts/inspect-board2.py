#!/usr/bin/env python3
"""Parse an ath10k board-2.bin (v2 board data) file and list its entries.

Format (reverse-engineered, matches LibreELEC 12.2.1 / linux-firmware
QCA9377/hw1.0/board-2.bin):

    0x00  char[16]  magic "QCA-ATH10K-BOARD"
    0x10  u32       (checksum-ish padding of magic to 20 bytes)
    0x14  u32       version (0 in observed files)
    then repeated blocks:
        u32  block_len
        u32  reserved (0)
        u8[block_len] payload:
            u32      name_len
            char[name_len] board name, e.g.
                     "bus=sdio,vendor=0271,device=0701,..."
            u32      always 1
            u32      data_len
            u8[data_len] board data (itself starts with an internal u32 len)

Usage: inspect-board2.py <board-2.bin> [--dump-dir DIR]
Prints one line per entry: data length, payload md5, name.
With --dump-dir, writes each payload as <md5>.bin for comparison
with a standalone board.bin.
"""

import hashlib
import struct
import sys
import os


def parse(path):
    d = open(path, "rb").read()
    if d[:16] != b"QCA-ATH10K-BOARD":
        sys.exit("not an ath10k board-2.bin (bad magic)")
    pos = 0x14
    (version,) = struct.unpack_from("<I", d, pos)
    pos += 4
    entries = []
    while pos + 8 <= len(d):
        blen, _res = struct.unpack_from("<II", d, pos)
        pos += 8
        if blen == 0 or blen > len(d):
            break
        blk = d[pos:pos + blen]
        pos += blen
        (nlen,) = struct.unpack_from("<I", blk, 0)
        name = blk[4:4 + nlen].rstrip(b"\0").decode("ascii", "replace")
        one, dlen = struct.unpack_from("<II", blk, 4 + nlen)
        data = blk[4 + nlen + 8:4 + nlen + 8 + dlen]
        (inner,) = struct.unpack_from("<I", data, 0)
        payload = data[4:4 + inner]
        entries.append((name, one, dlen, payload))
    return version, entries


def main():
    path = sys.argv[1]
    dump = None
    if "--dump-dir" in sys.argv:
        dump = sys.argv[sys.argv.index("--dump-dir") + 1]
        os.makedirs(dump, exist_ok=True)
    version, entries = parse(path)
    print(f"version {version}, {len(entries)} entries")
    for name, one, dlen, payload in entries:
        h = hashlib.md5(payload).hexdigest()
        print(f"{len(payload):6d}  {h}  {name}")
        if dump:
            open(os.path.join(dump, h + ".bin"), "wb").write(payload)


if __name__ == "__main__":
    main()
