#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BASE="$ROOT/artifacts/source-snapshots"
PINFILE="$ROOT/config/linux-firmware-commit.txt"
OUT="$ROOT/artifacts/firmware/board-2-upstream.bin"
REPO="https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git"
mkdir -p "$BASE"

# Fetch the pinned upstream linux-firmware ath10k QCA9377 hw1.0 board-2.bin
# so users can build a combined board-2 locally with
# scripts/build-board2-sdio.py --combine (see docs/WIFI-BOARD2.md).
# The blob is proprietary vendor firmware: it is copied to the gitignored
# artifacts/firmware/ and must never be committed.
#
# Default mode checks out the commit pinned in config/linux-firmware-commit.txt
# and never modifies it. --refresh deliberately advances the pin to the current
# upstream main HEAD and records the new hash.
REFRESH=0
for arg in "$@"; do
  case "$arg" in
    --refresh) REFRESH=1 ;;
    -h|--help)
      echo "usage: $0 [--refresh]"
      echo "  (default)   check out the commit pinned in config/linux-firmware-commit.txt (pin is read-only)"
      echo "  --refresh   fetch upstream HEAD, advance the pin, check it out"
      exit 0
      ;;
    *) echo "usage: $0 [--refresh]" >&2; exit 2 ;;
  esac
done

# Shallow, sparse, blob-less clone of the upstream repo, reused on later runs.
# Note: git.kernel.org currently ignores --filter=blob:none ("filtering not
# recognized by server, ignoring"), so the first clone pulls the full depth-1
# tree (~820 MB); the flag is kept so partial clone kicks in if the server
# ever enables it.
ensure_clone() {
  local url="$1" dir="$2"
  if [ ! -d "$BASE/$dir/.git" ]; then
    git clone --depth=1 --filter=blob:none --sparse "$url" "$BASE/$dir"
  fi
}

# Print the commit to check out. Default: the recorded pin, fetching exactly
# that commit when the shallow clone does not have it. --refresh: upstream
# default-branch HEAD, recorded into the pin file before checkout.
resolve_commit() {
  local repo="$1" pinfile="$2" commit
  if [ "$REFRESH" -eq 1 ]; then
    git -C "$repo" fetch --depth=1 origin
    commit="$(git -C "$repo" rev-parse FETCH_HEAD)"
    echo "$commit" > "$pinfile"
  else
    [ -s "$pinfile" ] || { echo "ERROR: $pinfile missing or empty. Run: $0 --refresh" >&2; return 1; }
    commit="$(cat "$pinfile")"
    # GIT_NO_LAZY_FETCH: a plain cat-file -e in a blob:none partial clone
    # silently downloads the full commit history for a missing pin; probe
    # locally and fetch exactly the pinned commit, shallow, instead.
    if ! GIT_NO_LAZY_FETCH=1 git -C "$repo" cat-file -e "$commit^{commit}" 2>/dev/null; then
      git -C "$repo" fetch --depth=1 origin "$commit"
    fi
  fi
  printf '%s\n' "$commit"
}

ensure_clone "$REPO" linux-firmware
commit="$(resolve_commit "$BASE/linux-firmware" "$PINFILE")"
# Only the QCA9377 hw1.0 board data is needed from linux-firmware.
git -C "$BASE/linux-firmware" sparse-checkout set --no-cone /ath10k/QCA9377/hw1.0/board-2.bin
git -C "$BASE/linux-firmware" checkout -f "$commit" >/dev/null

mkdir -p "$(dirname "$OUT")"
cp "$BASE/linux-firmware/ath10k/QCA9377/hw1.0/board-2.bin" "$OUT"
echo "wrote $OUT (linux-firmware commit $commit)"
echo "validate with: python3 scripts/inspect-board2.py $OUT"
