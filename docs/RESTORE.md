# Restoring / un-bricking from the stock eMMC backup

How to return the IRON+ to its stock Android state using the images produced
by `scripts/backup-emmc.sh` (see `docs/BACKUP.md`).

> ⚠️ **UNTESTED — read this first.** Neither restore path below has ever been
> executed on real hardware. The backup itself is verified (checksums match,
> archive integrity OK), but the *restore* procedure is theoretical until
> proven. Do not rely on it as your only safety net: keep a known-good
> bootable SD card at all times, and prefer testing a restore *before* you
> actually need it (e.g. restore immediately after a backup, while the box
> is still working — the result should be an unchanged stock system).
>
> ⚠️ **This procedure WRITES to the internal eMMC.** It exists for recovery
> (un-brick) and for a deliberate return-to-stock. It is Phase 6 territory:
> do not run it as part of normal SD-card experimentation.

## What the backup contains

| File | Restores | Notes |
|---|---|---|
| `*.img.gz` | full eMMC user area (29.1 GiB raw) | includes Android partitions **and** the bootloader copies Amlogic keeps at the start of the user area |
| `*.boot0.bin`, `*.boot1.bin` | 4 MiB eMMC hardware boot partitions | early Amlogic bootloader (FIP: BL2/BL301/…) |
| `*.img.sha256`, `*.bootN.bin.sha256` | integrity check | SHA-256 of the **raw** data |

Key fact for un-bricking: the GXM **boot ROM always tries SD card first**
(when a bootable SD signature is present) and falls back to eMMC, then to
USB burning mode. So as long as you have a working LibreELEC SD card, you
can boot from SD and rewrite the eMMC — that is the primary recovery path.

## Recovery path A — box still boots from SD (normal case)

1. Boot the known-good LibreELEC SD card (the eMMC content is irrelevant).
2. Copy the backup files to the host and verify integrity:

   ```bash
   cd artifacts/backups
   gunzip -c iron-plus-emmc-stock-YYYY-MM-DD.img.gz | sha256sum
   # must match the hash in iron-plus-emmc-stock-YYYY-MM-DD.img.sha256
   sha256sum -c iron-plus-emmc-stock-YYYY-MM-DD.boot0.bin.sha256
   sha256sum -c iron-plus-emmc-stock-YYYY-MM-DD.boot1.bin.sha256
   ```

3. Restore the full user area (streamed over SSH; ~10–30 min):

   ```bash
   gunzip -c iron-plus-emmc-stock-YYYY-MM-DD.img.gz | \
       ssh root@<box-ip> 'dd of=/dev/mmcblk1 bs=4M conv=fsync'
   ```

4. Restore the boot partitions (usually unnecessary — see below, but do it
   if the early bootloader was damaged):

   ```bash
   ssh root@<box-ip> 'echo 0 > /sys/block/mmcblk1boot0/force_ro &&
                      echo 0 > /sys/block/mmcblk1boot1/force_ro'
   ssh root@<box-ip> 'dd of=/dev/mmcblk1boot0 bs=1M conv=fsync' < iron-plus-emmc-stock-YYYY-MM-DD.boot0.bin
   ssh root@<box-ip> 'dd of=/dev/mmcblk1boot1 bs=1M conv=fsync' < iron-plus-emmc-stock-YYYY-MM-DD.boot1.bin
   ```

5. `ssh root@<box-ip> sync && ssh root@<box-ip> reboot`, remove the SD card.
   The box should boot into stock Android.

### Do I need step 4?

Almost never. The early bootloader (boot0/user-area FIP) is what gets the
box to the point of loading anything else; if the box still boots from SD
you know the boot ROM path is fine, and the user-area restore (step 3)
already rewrites the bootloader copies in the user area. Only touch
boot0/boot1 if those were explicitly damaged. **Never touch `mmcblk1rpmb`**
(replay-protected; not backed up, not restorable, and not needed).

## Recovery path B — box does not boot from SD either

If neither SD nor eMMC boots (e.g. corrupted early bootloader), the SoC
falls back to **Amlogic USB burning mode**: the box appears as a USB device
on its OTG port and can be re-flashed with vendor tools (Amlogic USB Burning
Tool / `aml-flash` open-source equivalents) using the stock firmware.
That flow requires the *original Android firmware package* rather than this
raw backup — tracked under Phase 6 in `docs/ROADMAP.md` ("obtain/recover
exact stock Android firmware"). The raw backup here is still useful in that
scenario for extracting partition contents, but it is not itself a
burning-tool package.

## Notes / discipline

- The backup is host-specific (contains this unit's data). Do not publish
  it; it may contain device identifiers.
- After a restore, re-verify: boot once into stock Android, then optionally
  re-dump a few MiB from the start of `/dev/mmcblk1` and compare against
  the backup to confirm the write took.
- Keep at least one copy of this backup set outside the lab machine.
