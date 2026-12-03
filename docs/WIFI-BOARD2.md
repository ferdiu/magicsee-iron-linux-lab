# Wi-Fi board data (`board-2.bin`) — optional Fn-Link calibration

The CI images ship **without** a custom ath10k `board-2.bin`. Wi-Fi works
out of the box anyway; the custom entry described here only improves
calibration. This page explains why the blob is absent, why that is fine,
and how to build and install your own.

## Why the blob is not included

The SDIO entry that matches the IRON+'s Fn-Link 8223A-SR module wraps the
module vendor's proprietary board data file (BDF), extracted from the stock
Android firmware (`bdwlan30.bin` — see
`experiments/014-stock-bdf-extraction.md`). It is vendor firmware, not
redistributable by this project, so it must not be committed to this
repository (which is public) and is not shipped in the images. All
extraction artifacts stay under the gitignored `artifacts/` tree.

The upstream half of the combined file is fetched at a pinned commit by
`scripts/fetch-board2-upstream.sh` into the gitignored
`artifacts/firmware/board-2-upstream.bin` — likewise never committed.

## Why it is optional

Upstream linux-firmware `board-2.bin` contains 37 PCI-only entries and zero
SDIO entries, and the module's SDIO subsystem IDs are zero, so the ath10k
board-data lookup always fails and the driver falls back to the generic
`board.bin` (`experiments/010-qca9377-board2-inspection.md`). With the
fallback, Wi-Fi associates and passes traffic normally — the only symptoms
are the "failed to fetch board data" warning and generic (not Fn-Link-tuned)
calibration tables.

The custom entry replaces the generic tables with the module's real
Fn-Link-specific channel/power calibration. Validated on hardware in
experiment 014: `board_file api 2 ... crc32 ...` instead of the `api 1`
fallback, Wi-Fi auto-associates (5 GHz), traffic OK, re-validated across a
full reboot. It is a calibration improvement, not a functional fix.

## Extract your own BDF (read-only)

Never write to the eMMC — extraction works from a read-only backup:

1. `./scripts/backup-emmc.sh` — see `docs/BACKUP.md` (or use an existing
   stock backup of your own box).
2. Locate and carve the stock `/system` ext4 inside the raw image and pull
   `etc/wifi/qca9377/bdwlan30.bin` (8124 bytes) with debugfs. The full
   procedure, filesystem offsets and validation are in
   `experiments/014-stock-bdf-extraction.md`.
3. Keep everything under `artifacts/backups/` (gitignored). Do not publish
   the blobs, and never publish MAC addresses, BSSIDs or serial numbers.

## Build the combined `board-2.bin`

```bash
./scripts/fetch-board2-upstream.sh        # pinned upstream board-2.bin -> artifacts/firmware/board-2-upstream.bin
python3 scripts/build-board2-sdio.py      # bdwlan30.bin -> artifacts/backups/stock-firmware/board-2-sdio-candidate.bin
python3 scripts/build-board2-sdio.py --combine \
    artifacts/backups/stock-firmware/board-2-sdio-candidate.bin \
    artifacts/firmware/board-2-upstream.bin \
    artifacts/backups/stock-firmware/board-2-combined.bin
python3 scripts/inspect-board2.py artifacts/backups/stock-firmware/board-2-combined.bin
```

The combined file is a drop-in replacement for the system file: the SDIO
entry first, then the 37 upstream PCI entries (38 entries total in
`inspect-board2.py`).

The upstream pin lives in `config/linux-firmware-commit.txt` (default mode
of the fetch script is read-only against the pin);
`./scripts/fetch-board2-upstream.sh --refresh` deliberately advances the
pin to the current upstream `main` HEAD.

## Install

Copy the combined file onto the LibreELEC storage partition at:

```
/storage/.config/firmware/ath10k/QCA9377/hw1.0/board-2.bin
```

LibreELEC's `kernel-overlays-setup` copies `/storage/.config/firmware/*`
into the firmware overlay at boot, so the file is picked up on the next
boot (validated across a reboot in experiment 014). For a fresh install,
copy that one file onto the card's storage partition at the same path.
Check with:

```bash
dmesg | grep ath10k    # expect: board_file api 2 bmi_id N/A crc32 ...
```

To revert, delete the file and reboot — the driver falls back to the
generic `board.bin` again. (A runtime-only test method that does not
persist anything is described in experiment 014.)
