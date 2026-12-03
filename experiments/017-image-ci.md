# Experiment 017 — Image CI: ready-to-flash LibreELEC images from GitHub Actions

Date: 2026-12-03 — build-out of the image CI. First real CI run on the
pushed repo is **pending** (see Verification below).

## Design

Approved design: `docs/superpowers/specs/2026-12-03-image-ci-design.md`
(implementation plan: `docs/superpowers/plans/2026-12-03-le-image-ci.md`).
Note: per repo rule, nothing under `docs/superpowers/` or `.superpowers/`
is ever committed — the spec/plan live uncommitted in the working tree;
they are referenced here by path only.

Intent in one paragraph: the IRON+ bring-up is feature-complete on LE 13
(v1.0 board DTB hardware-verified, persistent Wi-Fi calibration, full IR
remote, HW decode fixed), so the remaining gap was a reproducible
flash-and-boot image that never rots. A weekly GitHub Actions workflow
detects the newest LibreELEC release, customizes the official box image
offline, and publishes it as a prerelease; a human still flashes and
verifies on real hardware before any image is trusted.

## What was built

- `scripts/ci/detect-latest-le.sh` — prints the newest LibreELEC release
  tag: lists non-draft releases via the GitHub API, keeps `X.Y.Z` tags,
  picks the highest semver (tuple compare), ignoring the prerelease flag.
  `--state-key` additionally prints a sha256 over (tag +
  `config/linux-commit.txt` + `patches/iron-plus.dts` +
  `artifacts/rc_keymaps/` + `scripts/ci/`) for change detection.
- `scripts/ci/fetch-image-by-tag.sh` — locates the box image for a tag on
  releases.libreelec.tv (tries `Amlogic` naming first, legacy `AMLGX`
  second), fetches the published sha256, and only reports the image after
  `sha256sum -c` passes. Prints `IMAGE_PATH=`/`IMAGE_SHA256=`.
- `scripts/ci/inject-image.sh` (+ `scripts/ci/lib/mount-image.sh`) —
  loop-mounts an uncompressed `.img` (FAT BOOT + ext4 storage), injects
  the compiled v1.0 DTB as `amlogic/meson-gxm-magicsee-iron-plus.dtb`,
  sets `dtb_name=` in `uEnv.ini` (idempotent replace), installs the IR
  remote config via `scripts/install-remote-config.sh`, verifies every
  file landed, and only then prints `INJECT_OK=1`.
- `.github/workflows/build-image.yml` — two jobs. `detect`: tag + state
  key vs. the previous key recorded on the `ci-state` branch. `build`
  (only when changed, or on manual `force` dispatch): fetch pinned
  upstreams, compile the v1.0 DTB, download + verify the stock image,
  inject, re-gzip, publish `le-<TAG>-build<n>` as a **prerelease** with
  image + `.sha256` + `manifest.json`, then record the new state key in
  `state.json` on the `ci-state` branch (never on main). Weekly cron
  (Mondays 06:00 UTC) + `workflow_dispatch` with a `force` boolean.
- `scripts/fetch-board2-upstream.sh` + `config/linux-firmware-commit.txt`
  — reproducible fetch of the pinned upstream linux-firmware
  `board-2.bin` (same honor-the-pin semantics as the fixed
  `fetch-upstreams.sh`; `--refresh` advances the pin), supporting the
  documented post-flash Wi-Fi calibration procedure.
- `docs/WIFI-BOARD2.md` — why CI images ship **without** `board-2.bin`
  (vendor firmware, not redistributable from a public repo), why that is
  fine (ath10k falls back to the generic `board.bin`; Wi-Fi works), and
  the full extract/build/install procedure for users who want the Fn-Link
  calibration. Linked from README and from every CI release's notes.
- Fix: `scripts/fetch-upstreams.sh` pin semantics (see Key discoveries).
- Docs sync: README "Flash-and-boot CI images" section, ROADMAP Phase 7
  entry, `config/prototype-state.txt` "CI images" paragraph.

## Key discoveries

1. **Beta tags publish no `.sha256` sidecar.** Verified 2026-12-03 for
   `12.95.1` (LE 13 Beta1): the image exists (HTTP 200, 170,901,266
   bytes) but `<image>.sha256` is 404; stable releases (12.2.1) do publish
   the sidecar. LibreELEC lists the hash only on the `<image>?mirrorlist`
   page ("Known hashes: SHA256 …"), so `fetch-image-by-tag.sh` scrapes
   that page as a fallback and normalizes it into sha256sum format (for
   12.2.1 the mirrorlist hash is byte-identical to the sidecar). The
   checksum gate stays mandatory either way — no published hash, no image
   (exit 4). When LE 13.0 final ships, the sidecar should reappear and the
   fallback goes dormant.
2. **`fetch-upstreams.sh` was floating, not pinned.** The old script
   shallow-cloned upstream master HEAD and unconditionally rewrote
   `config/linux-commit.txt` with whatever it fetched — "pinned" builds
   were green but unreproducible (reproduced: pin `5bf70485…` silently
   became master HEAD `0810bd27…`). Fixed: default mode checks out exactly
   the recorded pins (fetching precisely the pinned commit when the
   shallow clone lacks it — with `GIT_NO_LAZY_FETCH=1` on the probe, or a
   `blob:none` partial clone lazy-fetches the full commit graph); only an
   explicit `--refresh` advances the pins. This also hardens the local
   research workflow, not just CI.

## Verification

Local, all on 2026-12-03 (no CI run possible before the workflow is
pushed):

- `detect-latest-le.sh`: real API run → `TAG=12.95.1`; state key
  deterministic across runs; draft/non-`X.Y.Z` filtering and the
  empty-result exit-3 path unit-tested.
- `fetch-image-by-tag.sh`: real download of the 12.95.1 image
  (170,901,266 bytes) verified via the mirrorlist fallback; cache re-run
  skips the download; the legacy `AMLGX` naming + sidecar path proven on
  12.2.1; failure harnesses (checksum mismatch, no published checksum, no
  image) all fail loudly with exit 4 and never leave partial files.
- `inject-image.sh`: real **root** run on the uncompressed 12.95.1 image
  (575 MB) — `INJECT_OK=1`, run twice to prove idempotency (verification
  includes an exactly-one-`dtb_name` check). Non-root, missing-image,
  `.gz`-input and `--dry-run` paths all behave per contract.
- Workflow: YAML parsed + structural asserts, all `run:` blocks
  `bash -n`-clean, embedded python `ast.parse`-clean; `ci-state`
  orphan/extend/read-back mechanics proven on a throwaway repo with a
  local bare remote (found + fixed a real `git checkout -b` → `-B` bug);
  release-notes rendering and build-numbering logic verified with dummy
  data.
- `fetch-board2-upstream.sh`: real run at the pinned commit produced
  `artifacts/firmware/board-2-upstream.bin` (304,308 bytes, 37 entries
  per `inspect-board2.py`).

### First real CI run — PENDING (fill in after the first run on the pushed repo)

- Date:
- LE tag built:
- Release tag (`le-<TAG>-build<n>`):
- Image sha256 (`.img.gz`):
- `ci-state` branch created with `state.json`: yes/no
- Second run is a no-op (`changed=false`): yes/no
- Hardware flash test result (box boots from the CI image; Ethernet /
  Wi-Fi / BT / remote / Kodi checklist):

## Notes

- Published images are **untested until hardware-verified on a real
  box** — every release is marked prerelease and says so in its notes and
  `manifest.json`. Rollback path: flash an older CI image or the pinned
  stock image.
- No MACs/BSSIDs/serials recorded. SD-only as always; the eMMC is never
  touched by the CI or its images.
- Related: `experiments/014-stock-bdf-extraction.md` (board-2.bin
  rationale), `experiments/015-remote-keymap.md` (remote config injected
  by the CI), `experiments/012-nightly-probe.md` (LE 13 baseline the CI
  tracks).

## 2026-12-03 — First CI run + offline image verification

- First real CI run succeeded: release `le-12.95.1-build1` (prerelease),
  assets image.gz + .sha256 + manifest.json (manifest carries LE tag,
  stock+patched image hashes, DTB hash, linux pin, state key, date).
- Downloaded the release image and deep-verified it offline against the
  stock 12.95.1 image (17/17 checks): exactly the 5 intended changes
  (BOOT: DTB + uEnv line; storage: rc_maps.cfg, keytable, Kodi keymap);
  KERNEL/SYSTEM byte-identical; BOOT and storage otherwise identical to
  stock; injected DTB == repo iron-plus.dtb == manifest dtb_sha256; no
  vendor blobs.
- DISCOVERY: stock image uEnv.ini ships `dtb_name=/amlogic/@@DTB_NAME@@`
  (placeholder). Our injection replaces the whole line, which should be
  safe, but FIRST HARDWARE BOOT must confirm dtb_name survives (i.e. LE
  first-boot logic does not rewrite it) — tracked below in PENDING.

## 2026-12-03 — CI hardening round (B/C items)

- Workflow now also publishes the standalone device tree
  (`meson-gxm-magicsee-iron-plus.dtb` + .sha256 + `iron-plus.dts`) for
  other distros (Armbian/mainline).
- inject-image.sh now masks `display.service` via
  `.config/system.d/display.service -> /dev/null` (ROADMAP Phase 7 item
  closed); verify gate extended accordingly.
- The offline deep-verification script was generalized and committed as
  `scripts/ci/verify-image.sh <patched.img> <stock.img> [manifest.json]`.
- Deferred tickets TECH-4/5/6 recorded (kpartx dead dep, root-owned
  artifacts on local auto-compile, release-numbering after manual pruning).

## 2026-12-03 — Second CI run (hardened pipeline) — CI DECLARED A SUCCESS

Release `le-12.95.1-build2` verified end-to-end:
- 6 assets present: image.gz + .sha256 + manifest.json + standalone
  meson-gxm-magicsee-iron-plus.dtb + .sha256 + iron-plus.dts.
- Non-root checks: both sha256 sidecars OK; manifest correct (new state
  key, same DTB/stock hashes); DTS/DTB assets byte-identical to repo;
  release notes carry all required sections (.update upgrade reminder,
  docs/WIFI-BOARD2.md link, untested label, standalone-DT section).
- Offline deep verification (scripts/ci/verify-image.sh against stock):
  **19/19 PASS** — 5 injected changes + display.service mask, uEnv
  correct and otherwise stock, KERNEL/SYSTEM byte-identical, no extra
  diffs, no vendor blobs, DTB == repo == manifest.
- Hardware flash test: PASS (section at the end of this file).

## 2026-12-03 — HARDWARE FLASH TEST: PASS (CI image fully validated)

Flashed `le-12.95.1-build2` to the SD card, restored two configs
(connman network settings + storage-nfs.mount) and booted:

- Boots to Kodi; `dtb_name=/amlogic/meson-gxm-magicsee-iron-plus.dtb`
  SURVIVED first boot (the @@DTB_NAME@@ placeholder concern resolved —
  LE does not rewrite the line once replaced).
- Model string: "Magicsee IRON+ S912 3GiB"; kernel 7.3.4.
- IR remote works out of the box: 33 keytable entries auto-loaded at
  boot via the preinstalled rc_maps.cfg + keytable.
- display.service masked by the preinstalled symlink; zero failed units
  (the cosmetic TM16xx FAIL is gone).
- Ethernet 1000 Mb/s link; Wi-Fi associated via restored connman config
  (generic board.bin calibration — board-2.bin intentionally absent).
- BT hci0 up; DRI nodes present (card0/card1/renderD128, Panfrost).
- NFS: restored unit needed two fixes — mkdir /storage/nfs and
  `systemctl enable` (the wants-symlink is not part of the unit file);
  also repaired a pre-existing 4-byte truncation ("[Uni" missing since
  September, harmless: sections still parsed). Mounted and enabled now.

## 2026-12-03 — Resize-skip root cause + Wi-Fi calibration installed

- The first boot left /storage at 32 MB (100% full): NOT a CI bug.
  Stock and CI storage filesystems are both clean; the dirty-journal
  state came from the pre-first-boot config restore (card mounted on a
  PC, files copied, unplugged without clean unmount). LE's first-boot
  fsck recovered the journal and SKIPPED the resize (user saw the
  console message). Lesson for restore procedures: umount cleanly, or
  expect the skip. Manual fix (documented): `echo Yes | parted
  ---pretend-input-tty /dev/mmcblk0 resizepart 2 100%; partprobe;
  resize2fs /dev/mmcblk0p2` → 55.3 GB.
- Fn-Link Wi-Fi calibration installed on the new card: combined
  board-2.bin (byte-identical to the experiment-014 validated blob)
  placed at /storage/.config/firmware/ath10k/QCA9377/hw1.0/board-2.bin;
  after reboot `board_file api 2 crc32 f78b6418` — the exact validated
  hash. Persistent via the kernel-overlays mechanism.
- Deferred tickets TECH-4/5/6 resolved (kpartx dropped, SUDO_USER
  re-own, tag-based release numbering verified next=build3).

## 2026-12-03 — Third CI run (build3, LED-enabled) — 24/24 offline checks

Release `le-12.95.1-build3` verified: 6 assets, checksums OK, DTS/DTB
(the LED-enabled DTB, sha 5edc980c) match the repo byte-for-byte,
release notes carry all mandated sections, tag-based build numbering
(TECH-6) produced build3 correctly. Deep verification extended to 24
checks: LED helper script + service + timer + exec bit + enablement
symlink all present, everything else byte-identical to stock as before.
