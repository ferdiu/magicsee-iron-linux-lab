# Design: stable standalone IRON+ board DTS (v1.0)

Date: 2026-12-01. Status: approved by user 2026-12-01.

## Intent and why

ROADMAP Phase 3, final open item: promote the hardware-validated v0.2.2
overlay into a **stable standalone board DTS** that becomes the canonical
IRON+ device tree. The overlay pipeline (official LibreELEC `meson-gxm-q201.dtb`
+ `fdtoverlay`) stays intact and reproducible — it remains the bootstrap path
and regression reference.

## Goals

- `patches/iron-plus.dts` (v1.0): standalone, `#include "meson-gxm-q201.dts"`,
  carrying exactly the hardware-validated v0.2.2 changes (external RGMII PHY
  with GPIOZ_14 reset, `uart_A` QCA9377-BT, GPIOX_6 Wi-Fi preserved from
  base, 950 mV fixed `mali-supply` stub).
- Model string `"Magicsee IRON+ S912 3GiB"` (drop "experimental prototype");
  compatible chain unchanged: `magicsee,iron-plus`, `amlogic,q201`,
  `amlogic,s912`, `amlogic,meson-gxm`.
- **Equivalence gate (pre-hardware)**: compile standalone DTS via
  `scripts/compile-dtb.sh`; build overlay-merged DTB via existing v0.2.2
  pipeline; compare **semantically** (`scripts/dtb-semantic-diff.py`:
  phandles resolved to node paths, order ignored) on exactly the
  overlay-touched surface. A byte/text diff is not possible: the LibreELEC
  card base DTB differs from the pinned upstream source in areas the overlay
  never touched (reserved-memory size, CPU cache props, vrtc/system-suspend
  nodes, sd-emmc props) — reported as informational for the boot test.
- Hardware boot-test as **experiment 009** with SD-only/uEnv.ini discipline;
  proven v0.2.2 overlay DTB kept on the card for instant rollback.
- Documentation: experiment 009, ROADMAP Phase 3 checkbox, README state,
  `config/prototype-state.txt`; overlay marked "superseded but kept".

## Non-goals / anti-goals

- No retirement or modification of the overlay pipeline scripts.
- No new DT functionality beyond what v0.2.2 validated on hardware.
- No eMMC writes, ever. No MACs/BSSIDs/serials in logs.
- Not upstreaming/submitting to LibreELEC or mainline (out of scope).

## Constraints

- Compile needs no kernel defconfig: `cpp` + `dtc` against the pinned Linux
  DTS source snapshot (`config/linux-commit.txt`).
- One DT change per experiment; record image version, DTB, commit, boot result.

## Approaches considered

1. **Standalone DTS as canonical** (chosen): matches Phase 3 intent; single
   artifact is easier to diff against upstream and eventually submit.
2. Keep overlay canonical, standalone as equivalent alternative: rejected —
   two deployable artifacts invite drift; user chose (1).
3. Decompile overlay-merged DTB and reformat: rejected — loses symbolic GPIO
   names/comments/include structure; unmaintainable.

## Builder's latitude

- Exact file name (`iron-plus.dts` vs versioned), script additions (an
  equivalence-diff helper script), and whether verification of the booted
  system reuses `scripts/capture-iron-plus.sh` are builder's calls.
