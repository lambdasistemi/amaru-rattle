#!/usr/bin/env bash
# Independent runtime comparison. Only the Bazel library build checks proofs.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
out=$(realpath -m "$2")
observer=$(realpath "${3:-$here/observe.rt}")
cd "$1/rattle"
rattle build --unproved --threads 4 --crate-name sample --output "$out" \
    --library-crates core,os,access,heap,global,alloc,std \
    core=library/core/src/lib.rt os=library/os/src/lib.rt,core \
    access=library/access/src/lib.rt,core,os heap=library/heap/src/lib.rt,core,access,os \
    global=library/global/src/lib.rt,core alloc=library/alloc/src/lib.rt,core,global \
    std=library/std/src/lib.rt,core,access,alloc,global,heap,os \
    preflight="$here/../rattle/src/lib.rt",core sample="$observer",core,std,preflight
