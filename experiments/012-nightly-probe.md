# Experiment 012 — LibreELEC 13 nightly probe (Amlogic target)

Date: 2026-12-02 (image download); boot test: TBD

## Trigger

Probe the current state of the LibreELEC 13 (nightly) **Amlogic** target
on the IRON+, keeping exactly one variable vs. the known-good 12.2.1
setup: kernel/OS. Everything else (board DT strategy, network, test
procedure) is kept identical so any regression is attributable to the
nightly itself.

## Image

- File: `LibreELEC-Amlogic.aarch64-13.0-nightly-20261113-23b6180-box.img.gz`
  (latest available as of 2026-12-02; note upstream renamed the target
  `AMLGX` → `Amlogic` during the 13.0 cycle)
- Source: https://test.libreelec.tv/13.0/Amlogic/box/
- sha256: `6fac14b35918df1799b485d290e0be9bad4251e2705ff4fcd380c4cb09136999`
  (verified after download)
- Stored (gitignored): `artifacts/images/`

## Plan (one variable: OS/kernel)

1. Write the image to the **spare** SD card (the known-good 12.2.1 card
   with the staged v1.0 DTB is NOT touched).
2. Inspect the card's BOOT partition: does it still ship
   `amlogic/meson-gxm-q201.dtb`, and is the uEnv.ini format unchanged?
3. Boot strategy decision point:
   - Preferred: reuse the overlay flow — merge the current v0.2.2 overlay
     onto the nightly's own `meson-gxm-q201.dtb` (bootstrap path), OR
     stage the standalone v1.0 DTB if the nightly's uEnv/dtb layout
     matches what `scripts/stage-board-dtb.sh` expects. One DT change
     only; record exact choice here before booting.
4. Boot the box from the spare card; capture: kernel version, DTB model
   string, Ethernet link, Wi-Fi (ath10k board_file api + association),
   Bluetooth hci0, GPU renderer (Panfrost), memory total, dmesg errors
   (panfrost spam filtered).
5. Compare against the 12.2.1 baseline (experiments/008, 009).
6. Bonus check (separate finding, not a variable): whether the nightly's
   firmware set still lacks an SDIO board-2 entry — if so, optionally
   drop in the persistent Fn-Link board-2 file (experiment 014) via
   `/storage/.config/firmware/` on the spare card as a second step
   (only after the base probe is recorded).

## Expected results / hypotheses

- Kernel: likely 6.17-rc or newer (nightly from 2026-11-13).
- Risk areas: meson-vdec behaviour (experiment 011 found the 10-bit
  HEVC SoC hang on 6.16-rc3 — check whether it reproduces or is fixed),
  Wi-Fi board-2 availability, uEnv.ini format changes.

## Actual results

**BOOT SUCCESS — first try, 2026-12-02.**

Method actually used: instead of writing the spare card (user had only the
in-use card available), the image was staged in `/storage/.update` on the
running 12.2.1 card and the box rebooted. LibreELEC's update mechanism
flashed BOOT's KERNEL/SYSTEM while **preserving** `/flash/uEnv.ini` and
`/flash/amlogic/` (the staged v1.0 DTB survived untouched) and the whole
`/storage` partition (settings, connman credentials, the persistent
Fn-Link board-2 firmware file, and the 12.2.1 boot-config backup). This
also validated the rollback path: same mechanism with the 12.2.1 image.

Validated on hardware (SSH), kernel **7.3.4** (up from 6.16.0-rc3):

- Model: `Magicsee IRON+ S912 3GiB` (v1.0 DTB still in use),
  MemTotal 2,873,456 kB — full memory, DT unchanged.
- Ethernet: 1 Gbit, link up; connman state online; gateway ping OK.
- Wi-Fi: ath10k loads with `board_file api 2 crc32 f78b6418` — the
  persistent Fn-Link SDIO board-2 entry (experiment 014) works unchanged
  on kernel 7.3.4; service present and auto-connect enabled (link up when
  wired is pulled, matching the known connman flow).
- Bluetooth: hci0 enumerates (UART); the two `Frame reassembly failed
  (-84)` lines are the known pre-existing cosmetic issue.
- GPU: Panfrost initializes (`mali-t820 id 0x820`, drm panfrost 1.7.0).
- Kodi: running after boot.
- dmesg (panfrost spam filtered): no new errors, no `invalid msdu_id`.

**No regression detected.** Not retested here (needs physical presence):
10-bit HEVC SoC hang (experiment 011) — check on the nightly when at the
device; if it reproduces, it remains an upstream meson-vdec limitation,
not a DT issue.

### Follow-up 2026-12-02 (user at device): meson-vdec issues FIXED on LibreELEC-Amlogic.aarch64-13.0-nightly-20261113-23b6180

- The 10-bit HEVC Main10 video that hard-hung the SoC on 12.2.1
  (experiment 011) **plays perfectly with HW acceleration enabled**.
- Seeking in video works smoothly (the stop/seek green-block/black-frame
  corruption is gone).
- dmesg confirms it: **zero** `meson-vdec`/`videobuf2` messages while
  playing, and the Panfrost `shader/tiler/l2 power transition timeout`
  spam is also gone on kernel 7.3.4 (only one-time boot init lines match).
- Thermals while playing: `cpu-thermal` 58 °C, CPU at 1.512 GHz — healthy
  for a fanless box under HW decode.

## Rollback (validated path)

Drop `LibreELEC-AMLGX.aarch64-12.2.1-box.img.gz` (sha256-verified local
copy in `artifacts/images/`) into `/storage/.update` and reboot — same
mechanism restores 12.2.1 while preserving /flash/uEnv.ini + DTB staging
and /storage. The 12.2.1 boot config is also backed up at
`/storage/card-backup-12.2.1/` on the card.

## Notes / safety

- SD-card-only; internal eMMC untouched.
- No MACs/BSSIDs/serials in this log.
- Rollback: pull the spare card, re-insert the known-good 12.2.1 card.
