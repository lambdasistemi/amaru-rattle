#!/usr/bin/env bash
set -euo pipefail
umask 077
if [[ ! -f pins/amaru.json ]]; then
    echo "Run from the root of the amaru-rattle checkout." >&2
    exit 2
fi
mkdir -p .work
if [[ ${1:-} == update ]]; then
    shift
    exec python3 checks/update.py "$@"
fi
if (($#)); then
    echo 'Usage: nix run . [-- update <full Amaru commit>]' >&2
    exit 2
fi
out=$(mktemp -d "$PWD/.work/proofs.XXXXXXXX")
echo "Writing evidence to $out"
export BAZEL_ROOT="${BAZEL_ROOT:-$PWD/.work/bazel}"
shellcheck checks/*.sh
python3 checks/scope.py
checks/universal.sh "$AMARU_SOURCES" "$out" "$RATTLE_ROOT"
checks/controls.sh "$RATTLE_ROOT" > "$out/interval-control.log" || {
    cat "$out/interval-control.log"; exit 1;
}
echo "Rattle rejected the changed interval boundary."
echo "Verified transaction preflight. Evidence in $out"
