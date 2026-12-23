#!/usr/bin/env bash
# Feed the four complete files to rustc as tokens. Never execute upstream macros.
set -euo pipefail
src=${1:?pass pinned sources}
dst=${2:?pass a scratch directory}
{
    cat "$(dirname "$0")/lower.rs"
    echo 'project! {'
    cat "$src/kernel.rs"
    echo
    cat "$src/native.rs"
    echo
    echo '}'
} > "$dst/project.rs"
rustc --edition 2024 -D warnings "$dst/project.rs" -o "$dst/project-rust"
"$dst/project-rust"
{
    cat "$(dirname "$0")/witness_lower.rs"
    echo 'check_natives! {'
    cat "$src/native_scripts.rs"
    echo
    echo '}'
} > "$dst/witness-project.rs"
rustc --edition 2024 -D warnings "$dst/witness-project.rs" -o "$dst/project-witness"
"$dst/project-witness" > "$dst/FromWitness.lean"
{
    cat "$(dirname "$0")/coverage_lower.rs"
    echo 'coverage! {'
    cat "$src/scripts.rs"
    echo
    echo '}'
} > "$dst/coverage-project.rs"
rustc --edition 2024 -D warnings "$dst/coverage-project.rs" -o "$dst/project-coverage"
"$dst/project-coverage" > "$dst/FromCoverage.lean"
