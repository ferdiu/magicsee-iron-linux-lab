# AGENTS.md — Magicsee IRON+ Linux Lab

Research/bring-up lab for running LibreELEC/mainline Linux on the Magicsee IRON+ (Amlogic S912 / Meson GXM). This is **not** a buildable application: it is shell scripts, device-tree patches (`.dts`), and experiment logs. There are no tests, linters, or CI.

## Hard safety rules

- **Never write to internal eMMC** — deployment is SD-card-only, file-level, on the mounted BOOT partition.
- **Never publish real MAC addresses, Wi-Fi BSSIDs, or serial numbers** in docs/logs.
- One device-tree change per experiment where practical; record image version, DTB, commit, and boot result in `experiments/` (numbered `NNN-name.md`, see existing files for format).

## Setup / command order

```bash
./scripts/check-tools.sh        # needs: cpp, dtc, fdtoverlay, ...
./scripts/fetch-upstreams.sh    # pins CoreELEC/LibreELEC DT repos + Linux tree (config/*-commit.txt)
./scripts/fetch-libreelec.sh    # downloads pinned image (config/releases.env)
```

- Linux DTS sources land in `artifacts/source-snapshots/linux-source` (legacy `upstream/linux-source` also supported by scripts). Compilation **does not** need a kernel defconfig/build — scripts use DTS sources + headers directly via `cpp` + `dtc`.
- Compile a standalone board DTS: `./scripts/compile-dtb.sh patches/<file>.dts` → `artifacts/dtb/`.
- Read-only stock eMMC backup over SSH (box booted from SD): `./scripts/backup-emmc.sh` — see `docs/BACKUP.md`.
- Overlay prototypes (v0.2.x): `./scripts/compile-prototype-v0.2.sh` produces a `.dtbo`; `build-and-stage-prototype-v0.2.sh /run/media/$USER/LIBREELEC` merges with `fdtoverlay` onto the card's proven `meson-gxm-q201.dtb` and edits `uEnv.ini` (with backup). `verify-prototype-v0.2.sh` inspects the final DTB before boot.
- Pinned upstream state lives in `config/` (`linux-commit.txt`, `*-dt-commit.txt`, `linux-firmware-commit.txt`, `releases.env`, `prototype-state.txt`) — change deliberately, keep pins in sync with docs claims.

## Domain facts that bite

- Legacy CoreELEC IRON+ tree (`gxm_q201_3g_1gbit.dts`) uses an **external RGMII PHY**; upstream `meson-gxm-q201.dts` describes an internal RMII PHY — Gigabit Ethernet requires a custom DT/overlay. Same story for BT (`uart_A`) and `mali-supply` regulator; all fixed by the current **v0.2.2 overlay** (`patches/iron-plus-prototype-v0.2-overlay.dts`).
- The first v0.2 overlay draft is superseded (overlay-root syntax error, wrong hard-coded GXL GPIO offsets) — use the latest committed overlay.
- `dtc -@` is required for overlay compilation; treat address/size-cell warnings as fatal indicators of malformed overlays.
- Known-cosmetic, do **not** chase: Mali `shader/tiler/l2 power transition timeout` log spam (known Amlogic issue, not DT-fixable). Known non-blocking bug: `meson-vdec`/`videobuf2` buffers left active on stop/seek — decoder-path issue, tracked in `docs/ROADMAP.md`.

## Docs discipline

- `README.md` holds current hardware status; `docs/ROADMAP.md` tracks open issues; `docs/EXPERIMENTS.md` + `experiments/NNN-*.md` are the experiment log. Update these when hardware findings change; keep `README.md` "Current state" date and `config/prototype-state.txt` in sync with reality.
