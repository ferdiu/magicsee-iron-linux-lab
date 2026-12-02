# Experiment 014 — Stock Android firmware extraction (Fn-Link 8223A-SR board data)

Date: 2026-12-02

## Trigger

Optional follow-up to Phase 4 (experiment 010): LibreELEC's ath10k
`board-2.bin` has 37 PCI-only entries and zero SDIO entries, so the module's
`subsystem-vendor=0000,subsystem-device=0000` lookup always fails and ath10k
falls back to the generic `board.bin`. Goal: extract the real Fn-Link
8223A-SR board data from the stock Android firmware and build a proper SDIO
board-2 entry. Also a Phase 6 dependency (stock firmware inventory).

## Method (read-only, reproducible)

1. Decompressed the stock eMMC user-area backup
   `artifacts/backups/iron-plus-emmc-stock-2026-12-02.img.gz` to
   `artifacts/backups/emmc.img` (29.1 GiB; gitignored; can be deleted after
   extraction — re-derivable from the .gz).
2. The stock layout has **no standard MBR/GPT**; the kernel sees no eMMC
   partitions (Amlogic u-boot fixed layout). Filesystems were located by
   scanning for ext4 superblock signatures and validating group-descriptor
   sanity:
   - `/cache`  ext4 at **113246208** (0x6C00000), 512 MiB
   - `/system` ext4 at **918552576** (~0.9186 GB), 2 GiB
   - `/data`   ext4 at **3074424832** (~3.074 GB), 28.19 GiB
   - two `ANDROID!` boot images (~717 MB, ~876 MB: boot + recovery)
   - the stock vendor DTB (2 copies at 41943040 and 42205184, 45260 bytes
     each) — already known to Phase 6 work; contains the u-boot partition
     list (logo/recovery/rsv/tee/crypt/misc/boot/system/cache/data) with
     sizes but no offsets.
   Note: `/system`'s primary superblock offset is *not* the first
   superblock-signature candidate — several decoy copies exist nearby. The
   valid start is the one whose group descriptors are sane (bb=129, ib=131,
   inode tables clustered at block 262431 via flex_bg), so naive "first
   magic hit" carving fails. debugfs on the carved region lists the real
   Android tree (app, bin, build.prop, etc, kodi, lib, vendor, …).
3. Extracted via debugfs from `/system/etc/wifi/qca9377/`:
   - `bdwlan30.bin` (8124 B) — **board data file (BDF)**
   - `otp30.bin` (23773 B) — OTP image
   - `qwlan30.bin` (592500 B) — WLAN firmware image (qcacld variant)
   - `utf30.bin` (280785 B) — factory test image
   - `wlan/cfg.dat` (10842 B), `wlan/qcom_cfg.ini` (11170 B),
     `wlan/qcom_wlan_nv.bin` (29776 B) — qcacld config + NV calibration
   Stored (gitignored, proprietary stock firmware) under
   `artifacts/backups/stock-firmware/`.

## Analysis

- `bdwlan30.bin` has the **same legacy format and identical 8124-byte size**
  as the ath10k fallback `/usr/lib/firmware/ath10k/QCA9377/hw1.0/board.bin`
  on the box — the format ath10k accepts. Header signature
  `bc1f … 0201 0003` matches.
- It **differs from the generic board.bin in 940 bytes**: genuine Fn-Link
  board-specific calibration (channel/power tables), not just a copy.
- The stock system uses the **qcacld** driver stack (driver built by
  Magicsee at `/home/magicsee/work/s905/aml`, i.e. vendor-built), not
  ath10k — consistent with the zero subsystem IDs never being filled in.

## Candidate built

`scripts/build-board2-sdio.py` wraps the stock BDF into a single-entry
ath10k board-2.bin named exactly for the module's zero-ID lookup:

```
bus=sdio,vendor=0271,device=0701,subsystem-vendor=0000,subsystem-device=0000
```

Output: `artifacts/backups/stock-firmware/board-2-sdio-candidate.bin`
(8245 bytes). Validated with `scripts/inspect-board2.py`: parses cleanly
(1 entry), and the dumped payload round-trips byte-identically to the stock
BDF payload.

## Status

VALIDATED ON HARDWARE (2026-12-02), runtime-only install.

Three driver-enforced format details were discovered iteratively
(ath10k `core.c`, `ath10k_core_fetch_board_data_api_n` /
`ath10k_core_search_bd` / `ath10k_core_parse_bd_ie_board`):

1. The board-2 magic is a **20-byte field**: `"QCA-ATH10K-BOARD\x00"`
   padded to 20 bytes with `'m'` (0x6d) characters — the driver compares
   all 20 bytes (`found invalid board magic` otherwise).
2. There is **no version field**: after the magic come nested
   `ath10k_fw_ie {u32 id; u32 len; data}` TLVs — outer BOARD IE (id 0)
   wrapping a BOARD_NAME IE (id 0) and a BOARD_DATA IE (id 1). The
   BOARD_DATA payload is the **full 8124-byte stock BDF including its own
   4-byte checksum header** (identical in structure to every linux-firmware
   board-2 entry and to the standalone `board.bin` fallback).
3. The BOARD_NAME length must equal `strlen()` of the boardname the driver
   constructs — **without** trailing NUL (driver does
   `board_ie_len != strlen(boardname) → no match`). Name padded to 4 bytes
   with `'m'`.

Validation on the box (LibreELEC 12.2.1, kernel 6.16.0-rc3, runtime
`firmware_class` path override + `modprobe -r ath10k_sdio` reload):

- `board_file api 2 bmi_id N/A crc32 4d21ca03` — the SDIO entry was found
  and its data accepted (previously `api 1 ... crc32 544289f7` = generic
  `board.bin` fallback, with the "failed to fetch board data" warning).
- Wi-Fi still authenticates/associates and passes traffic (5 GHz, gateway
  ping OK) — Fn-Link-specific calibration is now loaded instead of the
  generic tables.
- Cleanup done afterwards: firmware path override reset, test files
  removed from the box (nothing persists; a reboot or module reload
  reverts to the generic `board.bin`).

## Persistence — APPLIED (2026-12-02, re-validated across reboot)

Installed via the official LibreELEC user-firmware mechanism
(`sbin/kernel-overlays-setup` copies `/storage/.config/firmware/*` into
`/run/kernel-overlays/firmware` at boot, and `/usr/lib/firmware` symlinks
there), using a **combined** file built with
`python3 scripts/build-board2-sdio.py --combine <sdio-candidate> <upstream-board-2> <out>`
— our SDIO entry first, then the 37 upstream PCI entries, so it is a
drop-in replacement:

```
/storage/.config/firmware/ath10k/QCA9377/hw1.0/board-2.bin
```

For fresh installs: copy that one file onto the card's storage partition
at the same path.

Re-validated after a full reboot: overlay picked up
(`/run/kernel-overlays/... → /storage/.config/firmware/...`),
`board_file api 2 crc32 f78b6418` at boot, Wi-Fi auto-associates
(5 GHz), gateway ping OK, zero `invalid msdu_id` warnings (the two seen
during the manual reload test were the known generic ath10k_sdio quirk,
not candidate-related), no new kernel errors.

Note on a scare during re-test: what looked like a device reboot when
toggling the network was a **Kodi userspace crash** (SIGSEGV in
`XBMCAddonUtils::GuiLock` with a Python-addon socket thread in the
trace — kodi_crashlog_20261202202622.log), not a kernel reboot: uptime
and journal show a single continuous boot. Unrelated to the board-2
change; kernel/network stayed up throughout. Worth tracking if it
recurs, but not blocking.

No DT change. No MACs/BSSIDs/serials recorded.
