#!/usr/bin/env bash
set -u

printf '%-14s %s\n' tool status
printf '%-14s %s\n' '--------------' '------'
for tool in git curl sha256sum gzip tar dtc fdtoverlay fdtdump cpp; do
    if command -v "$tool" >/dev/null 2>&1; then
        printf '%-14s %s\n' "$tool" OK
    else
        printf '%-14s %s\n' "$tool" MISSING
    fi
done
