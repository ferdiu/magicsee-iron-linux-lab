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
- [x] Identify physical Ethernet PHY part number from PCB (optional; not
      required — the external RGMII PHY fragment works without it; moot
      since experiment 009's hardware pass).
- [x] Determine whether GPIOZ_4/GPIOZ_5 and legacy timing/calibration values
      are required (optional; current overlay works without them) —
      closed by `experiments/013-legacy-eth-values-analysis.md`: NOT
      required (empirical: v1.0 DT boots with 1000 Mb/s link + traffic);
      fallback knob if instability ever appears is `amlogic,tx-delay-ns`.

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
      spam on 12.2.1 was cosmetic (known upstream/Amlogic issue); it is
      **gone on LibreELEC-Amlogic.aarch64-13.0-nightly-20261113-23b6180 (kernel 7.3.4)** — verified 2026-12-02
      during HW playback (experiment 012 follow-up).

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

- [x] IR remote support — root-caused and fixed on LE 13 nightly
      (experiment 015): full NEC scancode table for the Magicsee N5-style
      remote captured on hardware; Kodi silently drops several extended
      evdev keycodes, so those buttons map to letter keys bound in a
      custom Kodi keymap. Automated install for fresh cards:
      `scripts/install-remote-config.sh` (rc_maps.cfg + keytable +
      userdata keymap).

- [x] Image CI — weekly GitHub Actions workflow
      (`.github/workflows/build-image.yml`, Mondays 06:00 UTC) detects the
      latest LibreELEC release (highest semver tag, beta or stable — LE's
      prerelease flag is set inconsistently and is ignored), builds a
      ready-to-flash customized image (stock box image + v1.0 board DTB +
      `uEnv.ini` selection + IR remote config) and publishes it as a
      prerelease tagged `le-<TAG>-build<n>` with `.sha256` + `manifest.json`.
      Manual `workflow_dispatch` with a `force` option rebuilds on demand;
      otherwise a build runs only when the state key changes. Images ship
      without `board-2.bin` by design (see `docs/WIFI-BOARD2.md`) and are
      **untested until hardware-verified on a real box**. Build-out log:
      `experiments/017-image-ci.md`.

- [x] Mask `display.service` by default in the deployed SD image (it drives
      TM16xx front-panel displays; the IRON+ has none — confirmed from the
      stock Android DTB, which has no TM16xx node — so the boot-time FAIL is
      cosmetic). Done 2026-12-03 in `scripts/ci/inject-image.sh`
      (`.config/system.d/display.service -> /dev/null`), so CI images and
      any freshly staged card get the mask automatically.
- [x] Add `gpio-leds` nodes for the two status LEDs described by the stock
      Android DTB `sysled` node — done 2026-12-03, experiment 018:
      decoded to GPIOAO_9 (blue) + GPIODV_25 (red), BOTH active-high on
      real hardware (vendor active-low flag on the blue LED was wrong);
      `leds` node in `patches/iron-plus.dts` plus a connman-driven
      status helper (`artifacts/led-status/`) installed by the image CI:
      violet = online, blue = connecting, red = no connection.

## Won't-fix hardware limitations

- **Wake-on-LAN from power-off (S5):** not possible on this board —
  PHY power is cut in S5 (link dies at poweroff), no RTL8211F PMEB/INT
  line is wired to any wake-capable GPIO, and the stock Android DTB
  disables WoL outright (`wol = <0>`). Additionally, mainline
  stmmac/phylib arm WoL only on suspend, never on poweroff. No DTS or
  driver change can fix this. Full analysis: experiment 019. IR remote
  remains the intended wake mechanism; Magic Packet does wake from
  *suspend*, but suspend-resume is unreliable (untracked).

## Known issues (non-blocking, not part of GPU/board-bring-up scope)

- [x] `display.service` FAIL at boot: cosmetic — the IRON+ has no TM16xx
      front-panel display (confirmed in the stock Android DTB from the eMMC
      backup), so the generic LibreELEC TM16xx service can never bind.
      Worked around by masking the service; permanent fix tracked in
      Phase 7.

- [x] `meson-vdec`/`videobuf2`: on stream stop/seek, `c8820000.video-codec`
      logs "Couldn't find ref. frame" / "Buffer N done but can't match
      offset", and `__vb2_queue_cancel` warns that `stop_streaming` left
      decoder buffers in an active state. **User-visible impact confirmed
      on 12.2.1 (kernel 6.16.0-rc3):** seeking causes green block
      corruption or a fully black frame; root-caused to a known upstream
      `meson-vdec` STREAMON/STREAMOFF session-lifecycle race, HW-decode-
      only (SW decode flawless) — experiment 011. **VERIFIED FIXED on
      LibreELEC 13 nightly 2026-11-13 (kernel 7.3.4):** seeking is smooth
      with HW accel enabled and dmesg shows zero vdec/videobuf messages
      during playback (experiment 012 follow-up, 2026-12-02).
- [x] `meson-vdec` HEVC **10-bit (Main10)**: on 12.2.1, playback never
      started and the **whole SoC hung** (experiment 011). **VERIFIED
      FIXED on LibreELEC-Amlogic.aarch64-13.0-nightly-20261113-23b6180 (kernel 7.3.4):** the same problematic
      10-bit file plays perfectly with HW acceleration enabled; cpu-thermal
      58 °C while playing (experiment 012 follow-up, 2026-12-02).
