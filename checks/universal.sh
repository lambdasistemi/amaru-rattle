#!/usr/bin/env bash
# Check the actual Rattle library, the Lean translation and their common contract.
set -euo pipefail
umask 077
amaru=$(realpath "${1:?pass the Amaru source directory}")
out=$(realpath -m "${2:?pass a fresh output directory}")
toolchain=$(realpath "${3:?pass the Rattle checkout with rattle/build/rattle installed}")
cd "$(dirname "$0")/.."
mkdir -p "$out"
[[ -z $(ls -A "$out") ]] || { echo "Output must be empty" >&2; exit 1; }
for tool in antt antt-core jq bazel lean-to-antt; do command -v "$tool" >/dev/null; done

# Freeze the exact Rattle postconditions used in the composition. Review changes
# to their arguments or result representation before updating this binding.
echo '900d5a3dd6c25e8cdf1b93d681d17a6d63d0bd14ebafc530e897cbffd23cccc3  rattle/src/lib.rt' | sha256sum -c -
sha256sum rattle/{BUILD.bazel,MODULE.bazel,src/lib.rt,specs/Lib.antt,proofs/Lib.antt} \
    Bridge.antt lean/AmaruInterval.lean lean/Payment.lean > "$out/sources.sha256"
checks/prove.sh "$toolchain" 2>&1 | tee "$out/rattle.log"
checks/check.sh "$amaru" "$out/export" "$toolchain" 2>&1 | tee "$out/translation.log"

# Reuse the translator's actual modules, standard library and native extension.
# Each invocation starts with a new private cache, then rechecks its contents.
mkdir -p "$out/bridge/src"
jq '.name = "ledger"' "$out/export/top/antt-project.json" > "$out/bridge/antt-project.json"
test "$(jq -r '.mounts.ml' "$out/bridge/antt-project.json")" = "$out/export/tree"
printf 'pub mod Contract\npub mod Proof\n' > "$out/bridge/src/Lib.antt"
cp rattle/specs/Lib.antt "$out/bridge/src/Contract.antt"
cp Bridge.antt "$out/bridge/src/Proof.antt"
ANTT_CACHE_DIR="$out/cache" antt check -j 6 "$out/bridge/src" 2>&1 | tee "$out/bridge.log"
antt-core --kernel both -j 6 --allow-native-ext nat \
    --allow-axioms Prim.Axiom.ac,Prim.Axiom.lem,ml.Base.Choice.eps \
    --show ledger.Proof.preflight-agrees --show ledger.Proof.interval-agrees \
    --show ledger.Proof.includes-iff "$out/cache" > "$out/kernels.log" 2>&1 || {
    tail -20 "$out/kernels.log"; exit 1;
}
# The export as a whole contains choice. Check dependencies per theorem.
for kernel in new proved; do grep -Fxq "kernel: $kernel" "$out/kernels.log"; done
for theorem in preflight-agrees interval-agrees includes-iff; do
    awk -v name="\"ledger.Proof.$theorem\"" '
        $1 == name && $2 == ":" { print; getline; print; found++ }
        END { if (found != 1) exit 1 }
    ' "$out/kernels.log" > "$out/$theorem.txt"
    grep -Eq '^-- it rests on .*; axioms: (none|"Prim.Axiom.lem")$' "$out/$theorem.txt"
    echo "$theorem"
    tail -1 "$out/$theorem.txt"
done
cmp rattle/specs/Lib.antt "$out/bridge/src/Contract.antt"
cmp Bridge.antt "$out/bridge/src/Proof.antt"
sha256sum --quiet -c "$out/sources.sha256"

# A coherent error can satisfy both the program and its own contract.
# Change the size rejection to 4 on both sides. Require a successful Rattle
# verification and a specific mismatch against the unchanged Lean theorem.
control=$(mktemp -d "$PWD/rattle/control.XXXXXXXX")
trap 'rm -r "$control"' EXIT
cp -R rattle/{BUILD.bazel,src,specs,proofs} "$control/"
sed -i 's/return 2;/return 4;/' "$control/src/lib.rt"
sed -i 's/) 0 3) 2)/) 0 3) 4)/' "$control/specs/Lib.antt"
grep -q 'return 4;' "$control/src/lib.rt"
checks/prove.sh "$toolchain" "//${control##*/}:preflight" > "$out/control-build.log" 2>&1 || {
    tail -20 "$out/control-build.log"; exit 1;
}
cp -R "$out/bridge" "$out/control"
cp "$control/specs/Lib.antt" "$out/control/src/Contract.antt"
status=0
ANTT_CACHE_DIR="$out/control-cache" antt check -j 6 "$out/control/src" \
    > "$out/control.log" 2>&1 || status=$?
test "$status" = 1
# shellcheck disable=SC2016 # Literal backticks in AnTT diagnostics.
grep -F 'TypeMismatch: in `preflight-agrees`' "$out/control.log" | grep -F '`4` (expected) and the other has `2` (found)'
echo 'Verified both universal contracts and rejected the coordinated change.'
