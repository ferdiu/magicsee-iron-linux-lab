#!/usr/bin/env bash
set -u
for t in git curl sha256sum gzip tar cpp dtc; do
  if command -v "$t" >/dev/null 2>&1; then printf '%-12s OK\n' "$t"; else printf '%-12s MISSING\n' "$t"; fi
done
