# Deferred Tickets — Magicsee IRON+ Linux Lab

**Compaction config:** compact when file exceeds 400 lines; remove
DONE/WONTFIX tickets resolved more than 90 days ago.

## Counters

| Type | Next ID |
|------|---------|
| TECH | 7 |

## TECH — Technical debt

### TECH-4 · CI installs kpartx but mount lib uses losetup -P only · OPEN · LOW · opened 2026-12-03
- **From:** final whole-branch review of image CI (2026-12-03, minor M2).
- **Problem:** `.github/workflows/build-image.yml` apt-installs `kpartx`, but `scripts/ci/lib/mount-image.sh` relies solely on `losetup -P` partition scanning. Harmless dead dependency.
- **Action:** drop `kpartx` from the workflow's install list (or keep deliberately as a documented fallback).

### TECH-5 · inject-image.sh DTB auto-compile writes root-owned artifacts locally · OPEN · LOW · opened 2026-12-03
- **From:** final whole-branch review (minor M3).
- **Problem:** when run with sudo on a dev machine and `artifacts/dtb/iron-plus.dtb` is missing, the auto-compile fallback runs `compile-dtb.sh` as root, leaving root-owned files in `artifacts/dtb/`. Dormant in CI (fresh workspace, single user).
- **Action:** either require a pre-built DTB (fail with instruction) or re-own artifacts after compile; check `stat -c %U` before writing.

### TECH-6 · Release numbering breaks if le-* releases are manually pruned · OPEN · LOW · opened 2026-12-03
- **From:** final whole-branch review (minor M4).
- **Problem:** build number = count of existing `le-<TAG>-build*` releases + 1; deleting older releases mid-sequence makes the next tag collide or go backwards (fails loudly on `gh release create`, so no silent corruption).
- **Action:** derive the build number from git tags instead of release listing, or accept the loud failure as the guard.

## Compaction log

- 2026-12-03: removed TECH-1, TECH-2, TECH-3 — all resolved same-day
  (see below). Lines before/after: 41/12.

### Resolved 2026-12-03 (removed tickets, summary)

- TECH-1 (set -e leak in mount-image.sh lib): lib no longer sets shell
  options; all fallible commands guarded explicitly.
- TECH-2 (losetup -d on auto-detached loop): detach failure now only
  counts when the device still exists afterwards.
- TECH-3 (unauthenticated GitHub API in detect): script sends
  `Authorization: Bearer $GITHUB_TOKEN` when set; workflow passes it.
