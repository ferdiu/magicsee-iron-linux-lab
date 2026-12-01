# Experiment 010 — QCA9377 board-2.bin inspection (Phase 4, offline part)

Date: 2026-12-01

## Trigger

ROADMAP Phase 4: inspect LibreELEC's ath10k `board-2.bin` contents and
establish why the IRON+ QCA9377 SDIO Wi-Fi logs "failed to fetch board data"
at boot. Offline analysis only — no hardware boot, no DT change.

## Method

- Extracted `usr/lib/kernel-overlays/base/lib/firmware/ath10k/QCA9377/hw1.0/`
  from the pinned LibreELEC 12.2.1 image
  (`artifacts/images/LibreELEC-AMLGX.aarch64-12.2.1-box.img.gz`):
  `SYSTEM` squashfs located inside the FAT32 partition, read with
  PySquashfsImage (no loop mounts needed).
- Parsed `board-2.bin` (304,308 bytes, `QCA-ATH10K-BOARD` magic) with the new
  `scripts/inspect-board2.py` (format documented in the script header).
- Fetched current upstream linux-firmware
  `ath10k/QCA9377/hw1.0/board-2.bin` (kernel.googlesource.com mirror) and
  compared hashes.

## Findings

1. **LibreELEC's `board-2.bin` contains zero SDIO entries.** All 37 entries
   are `bus=pci,vendor=168c,device=0042` (QCA9377 PCIe laptop modules:
   Lite-On/Foxconn/Samsung/Lenovo/Dell subsystem IDs). There is no
   `bus=sdio,vendor=0271,device=0701` entry at all — not even a generic one.
2. **Upstream is identical.** Current linux-firmware `board-2.bin` is
   byte-identical (md5 `0234621d41643e46243438b1661c2407`). This is not a
   LibreELEC packaging gap; no upstream board data for SDIO QCA9377 exists.
3. **The "subsystem IDs are zero" symptom is a red herring.** Even with
   correct subsystem IDs, the driver's fallback search names
   (full → without subsystem → chip-id-only) would match nothing, because no
   SDIO entry exists in the file at all. Zeroed sub IDs on this module are
   therefore harmless in practice.
4. **The board data actually in use is the generic reference `board.bin`.**
   After the `board-2.bin` name search fails, ath10k falls back to
   `board-sdio-<dev>.bin` then `board.bin` (api_1 path in
   `ath10k_core_fetch_board_data_api_1`), which requires no name match.
   `board.bin` (8,124 bytes, md5 `44349f6ae93cf9ceffb164f58d4fb124`) is the
   QCA reference design board data; it matches **none** of the 37 PCI entry
   payloads (which collapse to ~6 distinct blobs).
5. **`cal otp` in dmesg is expected and unrelated.** The `cal %s` field in
   the `htt-ver` line refers to the *pre-calibration* path
   (`ath10k_download_cal_data`): `cal-sdio-*.bin`/nvmem/DT `qcom,calibration-data`
   /EEPROM are all absent on this platform, so OTP is used. Board data
   (point 4) is a separate download and *is* served from `board.bin`.

## Conclusions

- Wi-Fi runs on generic QCA reference board data, not on
  Fn-Link 8223A-SR-specific calibration. Functional, but possibly with
  suboptimal RF parameters (TX power tables, antenna config).
- Fix options (future, all optional since Wi-Fi works):
  a. Append a synthetic `bus=sdio,vendor=0271,device=0701` entry to
     `board-2.bin` pointing at `board.bin`'s payload — silences the warning
     but changes nothing functionally (same blob the fallback already uses).
  b. Extract the real board data (`bdwlan30.bin`/`bdata`) from the stock
     Android firmware (Phase 6 dependency) and add it as a proper SDIO
     entry — the only way to get module-accurate calibration.
- Remaining Phase 4 items 1, 3, 4 are answered above (zeroed sub IDs are
  cosmetic; no matching board exists upstream; current Wi-Fi uses the
  generic `board.bin` fallback, calibration from OTP).

## Artifacts

- `scripts/inspect-board2.py` — board-2.bin parser/lister/dumper.
- Extracted firmware blobs were analyzed in a scratch dir and not committed
  (licensing); reproducible from the pinned image via the steps above.
