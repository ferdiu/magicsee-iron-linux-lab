#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/config/releases.env"
BASE="$ROOT/artifacts/source-snapshots"
mkdir -p "$BASE"

clone_or_refresh() {
  local url="$1" dir="$2"
  if [ -d "$BASE/$dir/.git" ]; then
    git -C "$BASE/$dir" fetch --depth=1 origin
    git -C "$BASE/$dir" reset --hard origin/HEAD >/dev/null 2>&1 || true
  else
    git clone --depth=1 --filter=blob:none --sparse "$url" "$BASE/$dir"
  fi
}

clone_or_refresh "$CORELEC_DT_REPO" coreelec-device-trees
# Only the small historical Q201 family is needed from CoreELEC.
git -C "$BASE/coreelec-device-trees" sparse-checkout set --no-cone README.md gxm_q201_2g.dts gxm_q201_3g.dts gxm_q201_3g_1gbit.dts
git -C "$BASE/coreelec-device-trees" checkout -f

clone_or_refresh "$LIBREELEC_DT_REPO" libreelec-device-trees
git -C "$BASE/libreelec-device-trees" sparse-checkout set --no-cone README.md 'meson-gxm*.dts' 'gxm_q201*.dts'
git -C "$BASE/libreelec-device-trees" checkout -f

clone_or_refresh "$LINUX_REPO" linux-source
git -C "$BASE/linux-source" sparse-checkout set --cone arch/arm64/boot/dts/amlogic include/dt-bindings
# Keep kernel build scripts only as optional diagnostics; do not run defconfig for DT-only work.
git -C "$BASE/linux-source" sparse-checkout add scripts 2>/dev/null || true
git -C "$BASE/linux-source" checkout -f

git -C "$BASE/coreelec-device-trees" rev-parse HEAD > "$ROOT/config/coreelec-dt-commit.txt"
git -C "$BASE/libreelec-device-trees" rev-parse HEAD > "$ROOT/config/libreelec-dt-commit.txt"
git -C "$BASE/linux-source" rev-parse HEAD > "$ROOT/config/linux-commit.txt"
