# Stock eMMC backup

Read-only backup of the IRON+ internal eMMC (stock Android firmware) taken
from a running LibreELEC system booted from SD. **Nothing is written to the
eMMC** — the script only reads block devices and streams data out over SSH.

## What gets saved

Per run, in the output directory (default `artifacts/backups/`), as
`iron-plus-emmc-stock-<date>.*`:

| File | Content |
|---|---|
| `.boot0.bin` / `.boot1.bin` | raw 4 MiB eMMC boot partitions (Amlogic bootloader) |
| `.img.gz` | full eMMC user area (~29.1 GiB raw), gzip/pigz-compressed host-side |
| `.img.sha256` | SHA-256 of the **raw** (uncompressed) image stream |
| `.bootN.bin.sha256` | SHA-256 of each boot partition |
| `.metadata.txt` | date, target, kernel, cmdline, os-release, eMMC CID name, sizes, partition table as seen by the kernel |

Note: Amlogic Android images do not carry a standard MBR/GPT — the kernel
sees the user area as a single unpartitioned `mmcblk1` device. The partition
layout (boot, system, data, …) can be analysed offline from the raw image.

## Usage

```bash
./scripts/backup-emmc.sh                    # defaults: root@10.20.1.204
./scripts/backup-emmc.sh -H 192.168.1.50 -u root -p 22 -o artifacts/backups
./scripts/backup-emmc.sh -k                 # keep image uncompressed
./scripts/backup-emmc.sh -d mmcblk1         # force device (default: auto-detect)
```

The eMMC device is auto-detected as the `/sys/block/mmcblk*` whose
`device/type` is `MMC` (the SD card reports `SD`). Override with `-d` if
needed.

### Non-interactive SSH

By default `ssh` prompts for the password interactively. For unattended runs
use an askpass helper (or an SSH key):

```bash
printf '#!/bin/sh\necho YOURPASSWORD\n' > /tmp/askpass.sh && chmod +x /tmp/askpass.sh
export SSH_ASKPASS=/tmp/askpass.sh SSH_ASKPASS_REQUIRE=force DISPLAY=:0
./scripts/backup-emmc.sh < /dev/null
```

## Duration / size

~29.1 GiB raw over gigabit Ethernet: roughly 5 minutes uncompressed, longer
with compression if the box-side CPU or host gzip is the bottleneck
(host-side `pigz` is used automatically when installed). Expect the
compressed image to be a few GiB depending on how full the stock partitions
are.

## Restoring

Restore/un-brick procedure: **`docs/RESTORE.md`** (writes to eMMC — Phase 6
scope, recovery only; **neither restore path has been tested on hardware
yet**). In short: boot from the SD card, verify checksums, stream the image
back to `/dev/mmcblk1`; the boot0/boot1 restore is only needed if the early
bootloader was damaged.
