# Roadmap

## Phase 0 — baseline (DONE)

- [x] Research exact Magicsee IRON+ / S912 support.
- [x] Identify historical exact board DT `gxm_q201_3g_1gbit.dts`.
- [x] Boot official LibreELEC 12.2.1 AMLGX box image from microSD.
- [x] Confirm current generic `meson-gxm-q201.dtb` boots the IRON+.
- [x] Confirm Wi-Fi + SSH.
- [x] Confirm HDMI/DRM, USB, IR, SD and eMMC detection.
- [x] Collect live DTS and first diagnostic logs.
- [x] Establish Ethernet and Bluetooth DT mismatches.
- [x] Establish QCA9377 firmware board-data warning.
- [x] Establish Panfrost regulator/GPU warning.

## Phase 1 — combined prototype (SUPERSEDED)

- [x] Compile a DT-only Bluetooth candidate (prior BT-only candidate produced a valid DTB).
- [x] Decode/inspect resulting DTB before boot — done via the v0.2.x overlay
      compile/verify path (`compile-prototype-v0.2.sh`, `verify-prototype-v0.2.sh`).
- [x] Boot BT from SD — validated on hardware via the combined v0.2.2 overlay
      (`experiments/008-ethernet-bt-confirmed.md`); the BT-only standalone
      boot was skipped as moot.
- [x] Confirm `hci0` / Bluetooth enumeration on hardware (experiment 008).

## Phase 2 — Ethernet (DONE on hardware)

- [x] Boot Ethernet from SD and confirm link/traffic — validated on hardware
      via the combined v0.2.2 overlay (`experiments/008-ethernet-bt-confirmed.md`);
      the Ethernet-only standalone boot was skipped as moot.
- [ ] Identify physical Ethernet PHY part number from PCB (optional; not
      required — the external RGMII PHY fragment works without it).
- [ ] Determine whether GPIOZ_4/GPIOZ_5 and legacy timing/calibration values
      are required (optional; current overlay works without them).

## Phase 3 — combined board DT

- [x] Build a combined v0.1 source tree for one-card deployment.
- [x] Re-test all baseline peripherals — v0.2.2 overlay hardware-verified:
      Ethernet, Bluetooth, Wi-Fi (008), GPU (007); baseline peripherals
      (HDMI/DRM, USB, IR, SD, eMMC detection) confirmed in Phase 0 and not
      regressed by the overlay.
- [x] Save a stable board-specific DTB and source DTS — `patches/iron-plus.dts`
      (v1.0), proven semantically equivalent to the validated v0.2.2 overlay
      result and hardware-verified 2026-12-02
      (`experiments/009-stable-board-dts.md`).

## Phase 4 — QCA9377 board data

- [x] Identify why SDIO subsystem IDs are zero — moot: zeroed sub IDs are
      cosmetic; even a perfect match would fail because the file has no SDIO
      entry at all (`experiments/010-qca9377-board2-inspection.md`).
- [x] Inspect LibreELEC's ath10k board-2.bin contents — 37 entries, all
      `bus=pci,168c:0042`; zero SDIO; byte-identical to current upstream
      linux-firmware (experiment 010, `scripts/inspect-board2.py`).
- [x] Compare module/board calibration data with known QCA9377 boards —
      the active fallback `board.bin` (generic QCA reference) matches none
      of the 37 PCI payloads; no Fn-Link 8223A-SR data exists upstream.
- [x] Determine whether current Wi-Fi is falling back to OTP/default
      calibration — board data comes from generic `board.bin`; the `cal otp`
      field is the separate pre-cal path and is expected on SDIO.
- [x] (Optional) Extract real Fn-Link 8223A-SR board data from stock Android
      firmware (Phase 6 dependency) and add a proper SDIO board-2 entry —
      done (`experiments/014-stock-bdf-extraction.md`): stock
      `bdwlan30.bin` (8124 B, genuine Fn-Link calibration, 940 bytes
      different from the generic fallback) recovered from `/system` of the
      eMMC backup; ath10k board-2 format pinned down against the driver
      source; SDIO entry validated on hardware (`board_file api 2`,
      Wi-Fi associates + passes traffic); installed persistently via the
      official LibreELEC user-firmware mechanism
      (`/storage/.config/firmware/ath10k/QCA9377/hw1.0/board-2.bin`,
      combined with the 37 upstream PCI entries) and re-verified across a
      full reboot — works on fresh installs too (copy one file onto the
      card's storage partition).

## Phase 5 — GPU (DONE)

- [x] Inspect current GXM Mali-T820 OPP/regulator nodes.
- [x] Compare known working mainline GXM board DTS.
- [x] Determine required fixed regulator/OPP/power-domain configuration
      (950 mV fixed `mali-supply` regulator; no other DT change required —
      see `experiments/007-gpu-confirmed.md`).
- [x] Validate Panfrost with actual Kodi rendering and GPU fault-free dmesg
      under sustained playback. `shader/tiler/l2 power transition timeout`
      spam is cosmetic (known upstream/Amlogic issue) and intentionally left
      as-is; it is not fixable from this board's DT.

## Phase 6 — optional eMMC

- [x] Read-only backup of the stock eMMC (boot0/boot1 + full user area,
      checksums + metadata): `scripts/backup-emmc.sh`, first backup
      2026-12-02 in `artifacts/backups/` (raw sha256
      `c0de7dfdabc5052376d787d3bdbff2f89bb79513e29e73f14d3544dbdc0a0160`).
- [x] Documented restore/un-brick procedure: `docs/RESTORE.md`
      (**untested** — needs a deliberate restore-test while the box is
      still healthy before it can be trusted).
- [ ] Obtain/recover exact stock Android firmware for this board revision.
- [ ] Determine safe recovery path.
- [ ] Only after SD boot is stable, investigate eMMC installation.

## Build note

For DTB-only experimentation we do **not** need `make defconfig`. A prior attempt failed with missing `scripts/Kbuild.include`, then with missing `init/Kconfig`, because the Linux checkout was sparse. The supported workflow is `scripts/compile-dtb.sh`, which runs the C preprocessor and `dtc` directly against the Linux DTS/include tree.

## Single-deploy v0.2

- [x] Build a combined overlay artifact without a full Linux Kbuild checkout.
- [x] Apply overlay offline to the known-good Q201 DTB to produce a normal DTB.
- [x] Boot v0.2 from SD (as the corrected v0.2.2 overlay).
- [x] Record Wi-Fi preservation (experiment 008).
- [x] Record Bluetooth enumeration / HCI (experiment 008).
- [x] Record external PHY detection / link (experiment 008).
- [x] Record Panfrost regulator message and GPU faults — regulator message
      resolved, GPU confirmed working under load, see
      `experiments/007-gpu-confirmed.md`.
- [x] Only after evidence, promote working parts into a stable board DTS —
      done as `patches/iron-plus.dts` v1.0 (see Phase 3 and
      `experiments/009-stable-board-dts.md`); hardware-verified 2026-12-02.

## Phase 7 — image polish (optional)

- [ ] Mask `display.service` by default in the deployed SD image (it drives
      TM16xx front-panel displays; the IRON+ has none — confirmed from the
      stock Android DTB, which has no TM16xx node — so the boot-time FAIL is
      cosmetic). Manually masked on the current card 2026-12-02 via
      `systemctl mask display.service`; make it part of the staging scripts
      so a freshly written card gets it automatically.
- [ ] Add `gpio-leds` nodes for the two status LEDs described by the stock
      Android DTB `sysled` node (`led_gpio = <0x35 0x4a 0x00>`,
      `led_gpio_1 = <0x36 0x09 0x01>` — decode the Amlogic GPIO encoding into
      proper specifiers; source: eMMC backup DTBs at offsets 0x2800000 /
      0x2840000, see `experiments/` notes or `docs/BACKUP.md`).

## Known issues (non-blocking, not part of GPU/board-bring-up scope)

- [x] `display.service` FAIL at boot: cosmetic — the IRON+ has no TM16xx
      front-panel display (confirmed in the stock Android DTB from the eMMC
      backup), so the generic LibreELEC TM16xx service can never bind.
      Worked around by masking the service; permanent fix tracked in
      Phase 7.

- [x] `meson-vdec`/`videobuf2`: on stream stop/seek, `c8820000.video-codec`
      logs "Couldn't find ref. frame" / "Buffer N done but can't match
      offset", and `__vb2_queue_cancel` warns that `stop_streaming` left
      decoder buffers in an active state. **User-visible impact confirmed:**
      seeking causes green block corruption or a fully black frame (audio
      unaffected). Root-caused to a known upstream `meson-vdec`
      STREAMON/STREAMOFF session-lifecycle race — **confirmed 2026-12-02
      (experiment 011) to be HW-decode-only: with hardware acceleration
      disabled, seeking is flawless**; an in-flight fix series
      exists but was reported by a LibreELEC/Amlogic kernel contributor to
      regress seeking into a full hang, so it must **not** be backported at
      this time. Decoder-path bug, unrelated to Panfrost/GPU; not fixable
      from this board's DT. Full detail and source link in
      `experiments/007-gpu-confirmed.md`.
- [x] `meson-vdec` HEVC **10-bit (Main10)**: playback never starts and the
      **whole SoC hangs** (SSH lost, hard reboot required) — confirmed on
      hardware with a 1080p HEVC Main10 file (experiment 011). Software
      decode works but stutters heavily (4×A53 too slow). Known upstream
      GXL/GXM limitation; not fixable from DT/firmware. Mitigation: avoid
      or transcode 10-bit HEVC content; keep HW accel enabled (8-bit
      H.264/HEVC decode is fine).
