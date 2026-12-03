#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/config/releases.env"
BASE="$ROOT/artifacts/source-snapshots"
mkdir -p "$BASE"

# Default mode checks out the commits pinned in config/*-commit.txt and never
# modifies them. --refresh deliberately advances all pins to the current
# upstream default-branch HEAD and records the new hashes.
REFRESH=0
for arg in "$@"; do
  case "$arg" in
    --refresh) REFRESH=1 ;;
    -h|--help)
      echo "usage: $0 [--refresh]"
      echo "  (default)   check out the commits pinned in config/*-commit.txt (pins are read-only)"
      echo "  --refresh   fetch upstream HEAD, advance the config/*-commit.txt pins, check them out"
      exit 0
      ;;
    *) echo "usage: $0 [--refresh]" >&2; exit 2 ;;
  esac
done

# Shallow, sparse, blob-less clone of an upstream repo, reused on later runs.
ensure_clone() {
  local url="$1" dir="$2"
  if [ ! -d "$BASE/$dir/.git" ]; then
    git clone --depth=1 --filter=blob:none --sparse "$url" "$BASE/$dir"
  fi
}

# Print the commit to check out for a repo. Default: the recorded pin, fetching
# exactly that commit when the shallow clone does not have it. --refresh:
# upstream default-branch HEAD, recorded into the pin file before checkout.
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

ensure_clone "$CORELEC_DT_REPO" coreelec-device-trees
commit="$(resolve_commit "$BASE/coreelec-device-trees" "$ROOT/config/coreelec-dt-commit.txt")"
# Only the small historical Q201 family is needed from CoreELEC.
git -C "$BASE/coreelec-device-trees" sparse-checkout set --no-cone README.md gxm_q201_2g.dts gxm_q201_3g.dts gxm_q201_3g_1gbit.dts
git -C "$BASE/coreelec-device-trees" checkout -f "$commit" >/dev/null

ensure_clone "$LIBREELEC_DT_REPO" libreelec-device-trees
commit="$(resolve_commit "$BASE/libreelec-device-trees" "$ROOT/config/libreelec-dt-commit.txt")"
git -C "$BASE/libreelec-device-trees" sparse-checkout set --no-cone README.md 'meson-gxm*.dts' 'gxm_q201*.dts'
git -C "$BASE/libreelec-device-trees" checkout -f "$commit" >/dev/null

ensure_clone "$LINUX_REPO" linux-source
commit="$(resolve_commit "$BASE/linux-source" "$ROOT/config/linux-commit.txt")"
git -C "$BASE/linux-source" sparse-checkout set --cone arch/arm64/boot/dts/amlogic include/dt-bindings
# Keep kernel build scripts only as optional diagnostics; do not run defconfig for DT-only work.
git -C "$BASE/linux-source" sparse-checkout add scripts 2>/dev/null || true
git -C "$BASE/linux-source" checkout -f "$commit" >/dev/null
