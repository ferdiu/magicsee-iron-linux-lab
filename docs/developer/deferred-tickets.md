# Deferred Tickets — Magicsee IRON+ Linux Lab

**Compaction config:** compact when file exceeds 400 lines; remove
DONE/WONTFIX tickets resolved more than 90 days ago.

## Counters

| Type | Next ID |
|------|---------|
| TECH | 4 |

## TECH — Technical debt

### TECH-1 · `set -euo pipefail` in sourced lib leaks into sourcing shell · OPEN · LOW · opened 2026-12-03
- **From:** Task 4 scoped re-review of image CI (2026-12-03, fix approved at `mount-image.sh`).
- **Problem:** `scripts/ci/lib/mount-image.sh` sets `set -euo pipefail` at file level; when sourced, it changes the sourcing script's shell options. Works today because `inject-image.sh` sets the same options, but it's a hidden coupling.
- **Action:** remove the `set` line from the lib and rely on function-local guards (every fallible command is already guarded), or document the contract.

### TECH-3 · CI detect job uses unauthenticated GitHub API (60 req/hr shared-IP limit) · OPEN · LOW · opened 2026-12-03
- **From:** Task 6 review of image CI workflow (2026-12-03).
- **Problem:** `detect-latest-le.sh` calls api.github.com without a token; on shared GitHub runner IPs the 60 req/hr unauthenticated limit can intermittently 403 the detect job. Fails safe (loud, self-heals next weekly run), so impact is a missed week, not a wrong build.
- **Action:** pass `${{ secrets.GITHUB_TOKEN }}` as an `Authorization: Bearer` header in the detect step (5000 req/hr), e.g. via an env var the script reads when present.

### TECH-2 · `losetup -d` on externally auto-detached loop keeps rc=1 forever · OPEN · LOW · opened 2026-12-03
- **From:** Task 4 scoped re-review of image CI (2026-12-03).
- **Problem:** in `image_umount`, if the loop device was auto-detached externally, `losetup -d` fails → rc=1 and IMG_* vars are kept, so a looping retry trap would retry forever. Single retry unaffected; mounts/loop still reported loudly.
- **Action:** tolerate "no such device" from `losetup -d` (check error text) or cap trap retries.
