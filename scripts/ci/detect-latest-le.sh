#!/usr/bin/env bash
# detect-latest-le.sh — print the newest LibreELEC release tag for CI.
#
# GitHub's /releases/latest endpoint is unusable for LibreELEC: their
# prerelease flagging is inconsistent (12.95.1 = LE13 Beta1 is flagged
# non-prerelease, 11.95.x betas were flagged prerelease). This script lists
# non-draft releases instead and picks the highest semver tag matching
# ^\d+\.\d+\.\d+$, ignoring the prerelease flag entirely.
#
# Output:
#   TAG=<x.y.z>            always
#   STATE_KEY=<sha256>     only with --state-key: hash of the tag plus
#                          config/linux-commit.txt, patches/iron-plus.dts,
#                          artifacts/rc_keymaps/, artifacts/led-status/ and
#                          scripts/ci/ (file
#                          contents in fixed order) for CI change detection.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

API_URL="https://api.github.com/repos/LibreELEC/LibreELEC.tv/releases?per_page=100"

state_key=0
for arg in "$@"; do
  case "$arg" in
    --state-key) state_key=1 ;;
    *) echo "usage: $0 [--state-key]" >&2; exit 2 ;;
  esac
done

command -v curl >/dev/null || { echo "ERROR: curl required" >&2; exit 1; }
command -v python3 >/dev/null || { echo "ERROR: python3 required" >&2; exit 1; }

# One API request, up to 3 attempts. Unauthenticated rate limit is
# 60 req/hr (shared runner IPs can exhaust it); when GITHUB_TOKEN is set
# (CI passes it), authenticate for the 5000 req/hr limit.
auth_header=()
if [ -n "${GITHUB_TOKEN:-}" ]; then
  auth_header=(--header "Authorization: Bearer $GITHUB_TOKEN")
fi
attempt=1
while :; do
  if body="$(curl --fail --silent --show-error --location \
      --connect-timeout 30 \
      --header "Accept: application/vnd.github+json" \
      --header "User-Agent: magicsee-iron-linux-lab-ci" \
      "${auth_header[@]}" \
      "$API_URL")"; then
    break
  fi
  if [ "$attempt" -ge 3 ]; then
    echo "ERROR: failed to fetch $API_URL after $attempt attempts" >&2
    exit 1
  fi
  attempt=$((attempt + 1))
  sleep 2
done

# Filter to non-draft releases with a plain X.Y.Z tag and take the highest
# version via tuple compare. Exits 3 (with message) when nothing matches.
tag="$(printf '%s' "$body" | python3 -c '
import json, re, sys

try:
    releases = json.load(sys.stdin)
except json.JSONDecodeError as e:
    print(f"ERROR: GitHub API response is not valid JSON: {e}", file=sys.stderr)
    sys.exit(1)
if not isinstance(releases, list):
    print("ERROR: GitHub API response is not a release list", file=sys.stderr)
    sys.exit(1)

pattern = re.compile(r"^\d+\.\d+\.\d+$")
versions = []
for rel in releases:
    if rel.get("draft"):
        continue
    name = rel.get("tag_name") or ""
    if pattern.match(name):
        versions.append(tuple(int(part) for part in name.split(".")))

if not versions:
    print("ERROR: no non-draft LibreELEC release with an X.Y.Z tag found", file=sys.stderr)
    sys.exit(3)

print(".".join(str(part) for part in max(versions)))
')"

printf 'TAG=%s\n' "$tag"

if [ "$state_key" -eq 1 ]; then
  commit_file="$ROOT/config/linux-commit.txt"
  dts_file="$ROOT/patches/iron-plus.dts"
  keymap_dir="$ROOT/artifacts/rc_keymaps"
  led_dir="$ROOT/artifacts/led-status"
  ci_dir="$ROOT/scripts/ci"

  [ -f "$commit_file" ] || { echo "ERROR: state-key input not found: $commit_file" >&2; exit 1; }
  [ -f "$dts_file" ] || { echo "ERROR: state-key input not found: $dts_file" >&2; exit 1; }
  [ -d "$keymap_dir" ] || { echo "ERROR: state-key input not found: $keymap_dir" >&2; exit 1; }
  [ -d "$led_dir" ] || { echo "ERROR: state-key input not found: $led_dir" >&2; exit 1; }
  [ -d "$ci_dir" ] || { echo "ERROR: state-key input not found: $ci_dir" >&2; exit 1; }

  # Deterministic: fixed input order, directory listings byte-sorted.
  key="$(
    {
      printf '%s' "$tag"
      cat "$commit_file" "$dts_file"
      find "$keymap_dir" "$led_dir" -type f -print0 | LC_ALL=C sort -z | xargs -0 -r cat
      find "$ci_dir" -type f -print0 | LC_ALL=C sort -z | xargs -0 -r cat
    } | sha256sum | cut -d' ' -f1
  )"
  printf 'STATE_KEY=%s\n' "$key"
fi
