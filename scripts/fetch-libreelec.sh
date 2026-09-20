#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/config/releases.env"
mkdir -p "$ROOT/artifacts/images"
img="$ROOT/artifacts/images/$LIBREELEC_IMAGE"
sha="$ROOT/artifacts/images/$LIBREELEC_IMAGE.sha256"
curl --fail --location --retry 3 --connect-timeout 30 --output "$img" "$LIBREELEC_URL"
curl --fail --location --retry 3 --connect-timeout 30 --output "$sha" "$LIBREELEC_SHA256_URL"
( cd "$ROOT/artifacts/images" && sha256sum -c "$(basename "$sha")" )
printf 'Verified %s\n' "$img"
