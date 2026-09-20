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

## Phase 1 — combined prototype

- [x] Compile a DT-only Bluetooth candidate (prior BT-only candidate produced a valid DTB).
- [ ] Decode/inspect resulting DTB before boot.
- [ ] Boot BT-only DT from SD.
- [ ] Collect UART/HCI/QCA logs.
- [ ] Confirm `hci0` and scan for devices.

## Phase 2 — Ethernet

- [ ] Identify physical Ethernet PHY part number from PCB.
- [ ] Keep subsystem-only candidates available for regression if v0.1 fails.
- [ ] Boot Ethernet-only DT from SD.
- [ ] Test MDIO detection and 1000BASE-T link.
- [ ] Determine whether GPIOZ_4/GPIOZ_5 and legacy timing/calibration values are required.

## Phase 3 — combined board DT

- [x] Build a combined v0.1 source tree for one-card deployment.
- [ ] Re-test all baseline peripherals.
- [ ] Save a stable board-specific DTB and source DTS.

## Phase 4 — QCA9377 board data

- [ ] Identify why SDIO subsystem IDs are zero.
- [ ] Inspect LibreELEC's ath10k board-2.bin contents.
- [ ] Compare module/board calibration data with known QCA9377 boards.
- [ ] Determine whether current Wi-Fi is falling back to OTP/default calibration.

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

- [ ] Obtain/recover exact stock Android firmware for this board revision.
- [ ] Determine safe recovery path.
- [ ] Only after SD boot is stable, investigate eMMC installation.

## Build note

For DTB-only experimentation we do **not** need `make defconfig`. A prior attempt failed with missing `scripts/Kbuild.include`, then with missing `init/Kconfig`, because the Linux checkout was sparse. The supported workflow is `scripts/compile-dtb.sh`, which runs the C preprocessor and `dtc` directly against the Linux DTS/include tree.

## Single-deploy v0.2

- [x] Build a combined overlay artifact without a full Linux Kbuild checkout.
- [x] Apply overlay offline to the known-good Q201 DTB to produce a normal DTB.
- [ ] Boot v0.2 once from SD.
- [ ] Record Wi-Fi preservation.
- [ ] Record Bluetooth enumeration / HCI.
- [ ] Record external PHY detection / 1 Gbit link.
- [x] Record Panfrost regulator message and GPU faults — regulator message
      resolved, GPU confirmed working under load, see
      `experiments/007-gpu-confirmed.md`.
- [ ] Only after evidence, promote working parts into a stable board DTS.

## Known issues (non-blocking, not part of GPU/board-bring-up scope)

- [x] `meson-vdec`/`videobuf2`: on stream stop/seek, `c8820000.video-codec`
      logs "Couldn't find ref. frame" / "Buffer N done but can't match
      offset", and `__vb2_queue_cancel` warns that `stop_streaming` left
      decoder buffers in an active state. **User-visible impact confirmed:**
      seeking causes green block corruption or a fully black frame (audio
      unaffected). Root-caused to a known upstream `meson-vdec`
      STREAMON/STREAMOFF session-lifecycle race; an in-flight fix series
      exists but was reported by a LibreELEC/Amlogic kernel contributor to
      regress seeking into a full hang, so it must **not** be backported at
      this time. Decoder-path bug, unrelated to Panfrost/GPU; not fixable
      from this board's DT. Full detail and source link in
      `experiments/007-gpu-confirmed.md`.
