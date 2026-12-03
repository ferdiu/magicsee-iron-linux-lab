#!/usr/bin/env bash
# fetch-image-by-tag.sh — locate and download the LibreELEC box image for a
# release tag, verified against the published sha256.
#
# The image name depends on the release line: the 12.x line ships
# LibreELEC-AMLGX.aarch64-<tag>-box.img.gz, while the 13 line (including the
# 12.95.x betas) ships LibreELEC-Amlogic.aarch64-<tag>-box.img.gz. Both
# candidates are HEAD-probed under https://releases.libreelec.tv/ and the
# first one that exists is used (Amlogic first — it is the current line).
#
# Checksum sources: stable releases publish a sidecar <image>.sha256 in
# sha256sum format; the 12.95.x beta line does not, and only lists the hash
# on the <image>?mirrorlist page ("Known hashes: SHA256 ..."). Both are
# supported — the mirrorlist hash is normalized into the same sha256sum
# format (where both exist they carry the same hash, verified for 12.2.1).
#
# Everything is gated on that published sha256: the image is only reported
# after `sha256sum -c` passes, and a cached image that already matches the
# freshly fetched checksum is not re-downloaded. The checksum is fetched on
# every run — it is tiny and doubles as the cache validator.
#
# Usage: fetch-image-by-tag.sh <tag>        (e.g. 12.95.1, or a nightly tag)
#
# Output (stdout, consumed by inject-image.sh — keep stdout to these lines):
#   IMAGE_PATH=<absolute path to the verified .img.gz>
#   IMAGE_SHA256=<published and verified sha256>
#
# Exit codes:
#   0  image downloaded (or served from cache) and sha256-verified
#   1  required tool missing, or network/download failure
#   2  usage
#   4  no image published for the tag, no published sha256, or checksum
#      mismatch — fail loudly, never hand downstream a wrong image
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

BASE_URL="https://releases.libreelec.tv"

if [ $# -ne 1 ] || [ -z "$1" ]; then
  echo "usage: $0 <release-tag>   (e.g. 12.95.1)" >&2
  exit 2
fi
TAG="$1"

command -v curl >/dev/null || { echo "ERROR: curl required" >&2; exit 1; }
command -v sha256sum >/dev/null || { echo "ERROR: sha256sum required" >&2; exit 1; }

IMGDIR="$ROOT/artifacts/images"
mkdir -p "$IMGDIR"

# HEAD-probe a URL. Returns 0 when it exists (HTTP 200), 1 when definitively
# absent (HTTP 404), 2 on any other failure (network, unexpected status).
probe() {
  local url="$1" code rc=0
  code="$(curl --fail --silent --show-error --location --head \
      --connect-timeout 30 --retry 3 \
      --output /dev/null --write-out '%{http_code}' "$url")" || rc=$?
  # Classify on curl's exit status first: --write-out prints the HTTP code
  # from the received headers even when the transfer itself failed, so a
  # nonzero rc means transport failure regardless of the printed code.
  # (With --fail an HTTP 404 also yields nonzero rc — keep it mapped to 1.)
  if [ "$rc" -ne 0 ]; then
    case "$code" in
      404) return 1 ;;
      *)   return 2 ;;
    esac
  fi
  case "$code" in
    200) return 0 ;;
    404) return 1 ;;
    *)   return 2 ;;
  esac
}

# Download URL to DEST. Returns 0 on success, 1 on HTTP 404, 2 otherwise.
# A failed transfer never leaves a partial file behind.
fetch() {
  local url="$1" dest="$2" code rc=0
  code="$(curl --fail --silent --show-error --location \
      --connect-timeout 30 --retry 3 \
      --output "$dest" --write-out '%{http_code}' "$url")" || rc=$?
  # Classify on curl's exit status first: --write-out prints the HTTP code
  # from the received headers even when the body transfer then fails (e.g.
  # a mid-body connection drop), which would otherwise pass a truncated
  # file off as a complete 200 download. Any nonzero rc is a transport
  # failure — except an HTTP 404 (curl --fail exits 22), which stays a
  # clean "not found" so the mirrorlist fallback still triggers.
  if [ "$rc" -ne 0 ]; then
    rm -f "$dest"
    case "$code" in
      404) return 1 ;;
      *)   return 2 ;;
    esac
  fi
  case "$code" in
    200) return 0 ;;
    404) rm -f "$dest"; return 1 ;;
    *)   rm -f "$dest"; return 2 ;;
  esac
}

# Fetch the published sha256 for the image at URL into DEST, normalized to
# sha256sum format ("<hash>  <name>"). Tries the <image>.sha256 sidecar
# first, then the ?mirrorlist page. Returns 0 on success, 1 when no checksum
# is published (or none can be parsed), 2 on network failure.
fetch_checksum() {
  local url="$1" name="$2" dest="$3" rc tmp hash

  rc=0
  fetch "$url.sha256" "$dest" || rc=$?
  case "$rc" in
    0) return 0 ;;
    2) return 2 ;;
  esac

  # 404: no sidecar file — scrape the mirrorlist page instead.
  tmp="$IMGDIR/.mirrorlist.$$.tmp"
  rc=0
  fetch "$url?mirrorlist" "$tmp" || rc=$?
  case "$rc" in
    0) ;;
    1) rm -f "$tmp"; return 1 ;;
    *) rm -f "$tmp"; return 2 ;;
  esac
  hash="$(sed -n 's/.*<td>SHA256<\/td><td[^>]*>\([0-9a-f]\{64\}\)<\/td>.*/\1/p' "$tmp")"
  rm -f "$tmp"
  hash="${hash%%$'\n'*}"
  [ -n "$hash" ] || return 1

  printf '%s  %s\n' "$hash" "$name" > "$dest"
  return 0
}

# Current naming (13 line, incl. 12.95.x betas) first, legacy AMLGX second.
candidates=(
  "LibreELEC-Amlogic.aarch64-$TAG-box.img.gz"
  "LibreELEC-AMLGX.aarch64-$TAG-box.img.gz"
)

name=""
probe_failed=0
for cand in "${candidates[@]}"; do
  rc=0
  probe "$BASE_URL/$cand" || rc=$?
  case "$rc" in
    0) name="$cand"; break ;;
    1) echo "not published: $cand" >&2 ;;
    *) probe_failed=1; echo "probe failed (network?) for $cand, trying next" >&2 ;;
  esac
done

if [ -z "$name" ]; then
  if [ "$probe_failed" -eq 1 ]; then
    echo "ERROR: could not determine whether an image exists for tag $TAG (probe failed)" >&2
    exit 1
  fi
  echo "ERROR: no LibreELEC box image published for tag $TAG (tried: ${candidates[*]})" >&2
  exit 4
fi

url="$BASE_URL/$name"
img="$IMGDIR/$name"
sha="$img.sha256"
sha_base="$(basename "$sha")"

echo "using image: $name" >&2

rc=0
fetch_checksum "$url" "$name" "$sha" || rc=$?
case "$rc" in
  0) ;;
  1) echo "ERROR: $name exists but no published sha256 could be retrieved — refusing to use an unverified image" >&2; exit 4 ;;
  *) echo "ERROR: failed to fetch the published checksum for $name" >&2; exit 1 ;;
esac

if [ -f "$img" ] && (cd "$IMGDIR" && sha256sum -c "$sha_base") >/dev/null 2>&1; then
  echo "cache hit: $img matches the published sha256" >&2
else
  rc=0
  fetch "$url" "$img" || rc=$?
  if [ "$rc" -ne 0 ]; then
    echo "ERROR: failed to download image $url (network/transport error; any partial file was removed)" >&2
    exit 1
  fi
  if ! (cd "$IMGDIR" && sha256sum -c "$sha_base") >&2; then
    echo "ERROR: sha256 mismatch for $name — corrupt or wrong image, refusing to continue" >&2
    exit 4
  fi
fi

# The checksum file is verified well-formed at this point (sha256sum -c
# parsed it), so field 1 of its first line is the verified hash.
image_sha256="$(awk 'NR==1 {print $1}' "$sha")"
printf 'IMAGE_PATH=%s\n' "$img"
printf 'IMAGE_SHA256=%s\n' "$image_sha256"
