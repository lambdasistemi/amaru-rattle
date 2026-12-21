#!/usr/bin/env bash
# Contradict the exclusive upper endpoint in a disposable copy. Require a proof refusal.
set -euo pipefail
toolchain=$(realpath "${1:?pass the Rattle checkout}")
cd "$(dirname "$0")/.."
tmp=$(mktemp -d "$PWD/rattle/control.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
cp -R rattle/{BUILD.bazel,src,specs,proofs} "$tmp/"
sed -i 's/slot < h/slot <= h/g' "$tmp/src/lib.rt"
grep -q 'slot <= h' "$tmp/src/lib.rt"
if checks/prove.sh "$toolchain" "//${tmp##*/}:preflight" > "$tmp/control.log" 2>&1; then
  echo 'Unexpectedly proved the inclusive upper endpoint' >&2
  exit 1
fi
grep -E 'goal .*includes|includes-returns' "$tmp/control.log" || { tail -30 "$tmp/control.log"; exit 1; }
