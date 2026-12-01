# Experiment 009 — Stable standalone board DTS v1.0

Date: 2026-12-01

## Trigger

ROADMAP Phase 3, final open item: promote the hardware-validated v0.2.2
overlay (`experiments/007`, `experiments/008`) into a stable, canonical
standalone board device tree. Design doc: `docs/BOARD-DTS-V1-DESIGN.md`.

## What was built

- `patches/iron-plus.dts` — standalone board DTS v1.0, `#include`ing the
  pinned upstream `meson-gxm-q201.dts`, carrying exactly the validated
  changes: external RGMII PHY (GPIOZ_14 reset), QCA9377-BT on UART A,
  950 mV Mali stub. Model: `Magicsee IRON+ S912 3GiB` (prototype label
  dropped). Compiled via `scripts/compile-dtb.sh` with zero *new* warnings
  (the 4 warnings come from upstream `meson-gxl.dtsi` and appear when
  compiling the plain Q201 base too).
- `scripts/diff-board-vs-overlay.sh` + `scripts/dtb-semantic-diff.py` —
  reproducible equivalence gate. Rebuilds the v0.2.2 overlay-merged DTB via
  the existing pipeline (base DTB from the mounted card, an explicit path,
  or read-only mtools extraction from the pinned LibreELEC image) and
  compares it to the standalone DTB semantically: phandles resolved to node
  paths, property order ignored. Result: **PASS — the overlay-touched
  surface is identical** (including `pinctrl-0` on both ethmac and uart_A;
  a probe removing the RTS/CTS pinctrl correctly fails the gate). Only the
  model string differs (documented). Property-level differences in shared
  nodes outside the surface are reported as INFO (cache props, CMA size,
  sd-uhs/max-frequency on the SDIO nodes, etc.); props containing phandle
  references that cannot be normalized safely are skipped rather than
  guessed at.
- `scripts/stage-board-dtb.sh` / `scripts/rollback-uenv-v1.sh` — SD-only
  staging with timestamped uEnv.ini backup and printed rollback. Stage →
  repoint → rollback cycle tested against a fake BOOT mount; base DTB and
  previously staged DTB preserved; eMMC never addressed.
- Fixed pre-existing bugs in `scripts/verify-prototype-v0.2.sh` (malformed
  ERE patterns that never matched decoded hex output, a static-3GiB memory
  check contradicted by the actual 2 GiB static + boot-time fixup, and
  abort-on-first-FAIL). All 13 checks now pass.

## Known base-provenance differences (informational)

The standalone DTS compiles from the pinned upstream source, while the
validated card DTB is LibreELEC's build. The semantic diff reports these
differences outside the overlay surface; they are expected and were also
present during baseline experiment 001, but the boot test must watch them:

- `reserved-memory` size differs (upstream 0x10000000 vs card 0x38000000).
- CPU cache properties present in the standalone DTB, absent in the card DTB.
- `vrtc` and `system-suspend` nodes present only in the card DTB.
- sd-emmc properties differ: the card DTB carries `sd-uhs-sdr12/25/50/104`
  and `max-frequency = <100000000>` on the Wi-Fi SDIO node; the standalone
  (pinned upstream) has no `sd-uhs-*` properties and caps that node at
  50 MHz, i.e. v1.0 is *more* conservative than the proven card DTB on the
  Wi-Fi SDIO path. Watch the "Wi-Fi associates" checklist item with this in
  mind (possible SDIO mode/throughput difference; non-fatal, since baseline
  experiment 001 booted this same upstream-derived DT fine).
- `memory@0` statically declares 2 GiB in both; boot firmware fixes up the
  observed ~2.878 GiB.

## Deployment status

PENDING-HARDWARE. Stage with:

```bash
./scripts/build-and-stage-prototype-v0.2.sh /run/media/$USER/LIBREELEC   # overlay path (still supported)
# or the new canonical path:
./scripts/compile-dtb.sh patches/iron-plus.dts
./scripts/diff-board-vs-overlay.sh        # equivalence gate (should PASS)
./scripts/stage-board-dtb.sh /run/media/$USER/LIBREELEC
sync
```

Rollback at any time: `./scripts/rollback-uenv-v1.sh /run/media/$USER/LIBREELEC`
(repoints uEnv.ini to the previously selected DTB; all DTBs remain on the card).

## Boot-verification checklist (for the hardware test)

- [ ] Boots to Kodi from SD.
- [ ] `cat /proc/device-tree/model` → `Magicsee IRON+ S912 3GiB`.
- [ ] `MemTotal` ≈ 2.878 GB (confirms boot-time memory fixup unaffected by
      the reserved-memory provenance difference).
- [ ] Ethernet: link up and traffic (external RGMII PHY, as in 008).
- [ ] Bluetooth: `hci0` present / enumerates (as in 008).
- [ ] Wi-Fi: associates to an AP (as in 008; ath10k board-2.bin warning
      still expected — Phase 4 territory).
- [ ] GPU: Kodi log shows `GL_RENDERER = Mali-T820 (Panfrost)`; no scheduler
      timeouts/page faults in dmesg (as in 007).
- [ ] Baseline peripherals unregressed: HDMI/DRM, USB, IR, SD, eMMC
      detection (eMMC detection only — never written).
- [ ] dmesg shows no new errors beyond the known-cosmetic Mali
      power-transition-timeout spam and the known meson-vdec issue.

Do not record MAC addresses, BSSIDs, or serial numbers in the results.

On success: flip this experiment to DONE, check ROADMAP Phase 3 fully, and
update README/prototype-state. On failure: roll back via the uEnv backup,
record findings here, do not mark done.
