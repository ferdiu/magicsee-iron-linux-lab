# Stable Standalone IRON+ Board DTS (v1.0) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Produce a stable, canonical standalone board DTS (`patches/iron-plus.dts`, v1.0) that is proven byte-equivalent to the hardware-validated v0.2.2 overlay result, with a reproducible stage/rollback path and full documentation.

**Architecture:** The standalone DTS `#include`s the pinned upstream `meson-gxm-q201.dts` and applies the four validated changes (RGMII PHY, uart_A BT, Wi-Fi GPIO preservation note, Mali 950 mV stub). Equivalence to the overlay pipeline is proven by decompiling both DTBs and diffing. Deployment stays SD-only via uEnv.ini DTB selection with backup/rollback.

**Tech Stack:** Devicetree (dts/dtc/fdtoverlay/cpp), bash scripts, pinned Linux DTS source snapshot.

**Spec:** `docs/BOARD-DTS-V1-DESIGN.md`

## Global Constraints

- Never write to internal eMMC; deployment is SD-only, file-level on the mounted BOOT partition.
- Never record MAC addresses, Wi-Fi BSSIDs, or serial numbers in any doc/log.
- One DT change per experiment; record image version, DTB, commit, boot result.
- Compilation uses `cpp` + `dtc` against the pinned snapshot in `artifacts/source-snapshots/linux-source` (per `config/linux-commit.txt`); no kernel defconfig/build.
- Model string exactly: `Magicsee IRON+ S912 3GiB`; compatible chain exactly: `"magicsee,iron-plus", "amlogic,q201", "amlogic,s912", "amlogic,meson-gxm"`.
- DT content must match the v0.2.2 overlay's validated changes and nothing more.
- The overlay pipeline (`scripts/compile-prototype-v0.2.sh`, `build-and-stage-prototype-v0.2.sh`, `verify-prototype-v0.2.sh`) must remain intact and working.

## Review Focus

- Wrong symbolic GPIO (e.g. GPIOX_17 vs GPIOX_6 swapped) would silently reuse the Wi-Fi reset line → Task 1 compile must show zero dtc warnings and Task 2 diff proves equivalence.
- Overlay pipeline regression from any script edits → Task 2 must run the existing v0.2.2 pipeline unmodified.
- Staging script must never write a raw disk image and must back up `uEnv.ini` before editing → Task 3 test inspects the uEnv backup.
- Diff that ignores the model string could also mask other unintended diffs → Task 2 test asserts the diff contains *only* the model line.
- Docs claiming "validated" before hardware boot → Task 4 marks experiment 009 as PENDING-HARDWARE until the user confirms boot results.

---

### Task 1: Standalone board DTS `patches/iron-plus.dts`

**Files:**
- Create: `patches/iron-plus.dts`
- Test: compile output + `scripts/verify-dtb.sh` on the resulting DTB

**Interfaces:**
- Consumes: pinned Linux snapshot at `artifacts/source-snapshots/linux-source` (existing `scripts/compile-dtb.sh` convention).
- Produces: `patches/iron-plus.dts` and compiled `artifacts/dtb/iron-plus.dtb`; node content used by Task 2's equivalence diff.

- [ ] **Step 1: Write `patches/iron-plus.dts`**

Base it on `patches/iron-plus-prototype-v0.1.dts` structure, but with DT content exactly matching the v0.2.2 overlay (`patches/iron-plus-prototype-v0.2-overlay.dts`): fixed 950 mV `vdd_mali_stub` regulator at `/`; `&ethmac` okay + `phy-handle` + `amlogic,tx-delay-ns = <2>` + `phy-mode = "rgmii"`; external PHY `ethernet-phy@0` on `&external_mdio` (reg 0, max-speed 1000, reset-assert-us 10000, reset-deassert-us 80000, `reset-gpios = <&gpio GPIOZ_14 GPIO_ACTIVE_LOW>`); `&uart_A` okay with RTS/CTS pinctrl, `uart-has-rtscts`, and the `qcom,qca9377-bt` child (`enable-gpios = <&gpio GPIOX_17 GPIO_ACTIVE_HIGH>`, max-speed 2000000, `clocks = <&wifi32k>` lpo); `&mali` gets `mali-supply = <&vdd_mali_stub>`. Header comment: state this is the stable v1.0 successor of the v0.2.2 overlay, that the overlay pipeline remains supported, and keep the GPIO-offset warning comment from v0.1. Include `#include <dt-bindings/gpio/meson-gxl-gpio.h>` and `#include "meson-gxm-q201.dts"` exactly as compile-dtb.sh expects (it resolves includes from the snapshot).

- [ ] **Step 2: Compile**

Run: `./scripts/compile-dtb.sh patches/iron-plus.dts`
Expected: `artifacts/dtb/iron-plus.dtb` produced; zero dtc warnings in output.

- [ ] **Step 3: Verify DTB structure**

Run: `./scripts/verify-dtb.sh artifacts/dtb/iron-plus.dtb`
Expected: PASS per script's own checks (existence of expected nodes/properties).

- [ ] **Step 4: Commit**

```bash
git add patches/iron-plus.dts
git commit -m "feat: add stable standalone IRON+ board DTS v1.0"
```

### Task 2: Equivalence gate vs v0.2.2 overlay pipeline

**Files:**
- Create: `scripts/diff-board-vs-overlay.sh`
- Test: run the script; inspect its output

**Interfaces:**
- Consumes: `artifacts/dtb/iron-plus.dtb` (Task 1) and the existing v0.2.2 pipeline scripts.
- Produces: exit 0 and a report showing the only decompiled diff is the model string; used as evidence in Task 4 docs.

- [ ] **Step 1: Write the failing check**

`scripts/diff-board-vs-overlay.sh`: rebuild the overlay-merged DTB exactly as `build-and-stage-prototype-v0.2.sh` does (compile overlay + `fdtoverlay` against the SD card's or a locally fetched `meson-gxm-q201.dtb` base), decompile both DTBs with `dtc -I dtb -O dts` into temp files, diff, then fail unless every diff line is attributable to the model string. Note: the overlay path needs the proven base DTB; the script must locate it the same way the stage script does (from the mounted card if present, else from `artifacts/images/` LibreELEC image extraction if that is what the existing pipeline does — reuse, don't reinvent).

- [ ] **Step 2: Run to verify it fails**

Run: `./scripts/diff-board-vs-overlay.sh`
Expected: FAIL or DIFF before Task 1 content is right / while only prototype files exist (sanity that the script actually compares).

- [ ] **Step 3: Run to verify it passes**

Run: `./scripts/diff-board-vs-overlay.sh`
Expected: PASS — diff output contains only the `model = ...` line difference (`Magicsee IRON+ S912 3GiB` vs `... (experimental prototype v0.2.2)`).

- [ ] **Step 4: Confirm overlay pipeline untouched**

Run: `git diff --stat` for `scripts/compile-prototype-v0.2.sh`, `build-and-stage-prototype-v0.2.sh`, `verify-prototype-v0.2.sh` and re-run `./scripts/verify-prototype-v0.2.sh`.
Expected: no modifications; verification still passes.

- [ ] **Step 5: Commit**

```bash
git add scripts/diff-board-vs-overlay.sh
git commit -m "feat: add equivalence check between standalone board DTS and v0.2.2 overlay pipeline"
```

### Task 3: Reproducible stage/rollback for the standalone DTB

**Files:**
- Create: `scripts/stage-board-dtb.sh` (or extend the existing stage script only if its structure already supports a plain-DTB path — prefer a new thin script)
- Test: dry inspection of uEnv.ini backup behavior on the mounted card

**Interfaces:**
- Consumes: `artifacts/dtb/iron-plus.dtb`; mounted BOOT partition path argument (same convention as `build-and-stage-prototype-v0.2.sh /run/media/$USER/LIBREELEC`).
- Produces: card with `iron-plus.dtb` copied, `uEnv.ini` backed up (`*.bak.<timestamp>` per repo `.gitignore` convention) and repointed, previous DTB left on the card for rollback; prints the exact rollback command.

- [ ] **Step 1: Write the failing test (script guard checks)**

Run without card mounted and with a bogus path: script must exit non-zero with clear messages and never create anything outside the BOOT partition.

- [ ] **Step 2: Implement the script**

File-level only: copy DTB, timestamped `uEnv.ini` backup, rewrite DTB name in uEnv.ini (reuse the sed/backup logic pattern from `prepare-uenv.sh`/`build-and-stage-prototype-v0.2.sh`), print rollback instructions. Must never write raw images, never address eMMC.

- [ ] **Step 3: Run guard checks**

Expected: non-zero exits and clear errors for missing mount / missing DTB; zero side effects.

- [ ] **Step 4: Commit**

```bash
git add scripts/stage-board-dtb.sh
git commit -m "feat: add SD-only staging script for standalone board DTB with uEnv backup/rollback"
```

### Task 4: Documentation and state updates

**Files:**
- Create: `experiments/009-stable-board-dts.md`
- Modify: `docs/EXPERIMENTS.md`, `docs/ROADMAP.md` (Phase 3), `README.md` (current state + experiment status), `config/prototype-state.txt`, `docs/BOARD-DTS-V1-DESIGN.md` (status line only if needed)

**Interfaces:**
- Consumes: results of Tasks 1–3 (compile log, verify output, equivalence diff report).
- Produces: experiment 009 marked PENDING-HARDWARE with an exact boot-verification checklist for the user; all status docs consistent.

- [ ] **Step 1: Write `experiments/009-stable-board-dts.md`**

Sections matching existing experiment format: Trigger, What was built (Task 1–3 evidence: compile log summary, zero-warning result, equivalence diff result), Deployment status: PENDING-HARDWARE, Boot-verification checklist (boot from SD; confirm model string via `cat /proc/device-tree/model`; confirm Ethernet link + traffic; `hci0` present / BT enumerates; Wi-Fi associates; `dmesg` shows no new errors; GL_RENDERER still Panfrost/Mali-T820 in Kodi log), Rollback instructions (restore uEnv.ini backup / repoint to previous DTB). No MACs/BSSIDs/serials.

- [ ] **Step 2: Update matrix, ROADMAP, README, prototype-state**

`docs/EXPERIMENTS.md`: add row `009 | patches/iron-plus.dts | Stable standalone board DTS v1.0 | BUILT / PENDING-HARDWARE`. ROADMAP Phase 3: check "Save a stable board-specific DTB and source DTS" with note "hardware confirmation tracked in experiment 009". README: current-state line + experiment status list add 009; note standalone DTS is canonical, overlay superseded-but-kept. `config/prototype-state.txt`: append v1.0 standalone DTS status (built, equivalence-proven, pending hardware).

- [ ] **Step 3: Consistency check**

Run: `grep -n "v0.2.2\|iron-plus.dts\|009" README.md docs/ROADMAP.md docs/EXPERIMENTS.md config/prototype-state.txt`
Expected: no contradictory statements (nothing says overlay is canonical, nothing claims hardware validation for 009 yet).

- [ ] **Step 4: Commit**

```bash
git add experiments/009-stable-board-dts.md docs/EXPERIMENTS.md docs/ROADMAP.md README.md config/prototype-state.txt
git commit -m "docs: add experiment 009 (stable standalone board DTS) and update status docs"
```

### Task 5 (user-gated): Hardware boot test

Performed by the user on the physical IRON+ following `experiments/009` checklist. On success: flip experiment 009 to DONE, ROADMAP Phase 3 fully checked, README/prototype-state updated, commit. On failure: roll back via uEnv backup, record findings in experiment 009, do not mark done.
