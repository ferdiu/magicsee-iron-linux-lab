# Deferred Tickets — Magicsee IRON+ Linux Lab

**Compaction config:** compact when file exceeds 400 lines; remove
DONE/WONTFIX tickets resolved more than 90 days ago.

## Counters

| Type | Next ID |
|------|---------|
| TECH | 4 |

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
