# Deferred Tickets — Magicsee IRON+ Linux Lab

**Compaction config:** compact when file exceeds 400 lines; remove
DONE/WONTFIX tickets resolved more than 90 days ago.

## Counters

| Type | Next ID |
|------|---------|
| TECH | 7 |

## Compaction log

- 2026-12-03: removed TECH-1, TECH-2, TECH-3 — all resolved same-day
  (set -e leak in mount lib; losetup -d tolerance; GITHUB_TOKEN auth).
- 2026-12-03: removed TECH-4, TECH-5, TECH-6 — all resolved same-day
  (see below). Lines before/after: 39/13.

### Resolved 2026-12-03 (removed tickets, summary)

- TECH-4 (kpartx dead dependency): dropped from the workflow's apt
  install list; the mount lib uses `losetup -P` only.
- TECH-5 (root-owned artifacts on local auto-compile): inject-image.sh
  re-owns `artifacts/dtb/` to `$SUDO_USER` after a sudo auto-compile.
- TECH-6 (release numbering after manual pruning): build number now
  derives from `git ls-remote --tags` (max existing + 1) — tags survive
  release pruning, verified against the live repo (next = build3).
