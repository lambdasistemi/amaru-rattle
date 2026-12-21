#!/usr/bin/env bash
set -euo pipefail
umask 077
here=$(cd "$(dirname "$0")" && pwd)
results=$(realpath -m "${2:?pass a fresh AnTT output directory}")
rattle_src=$(realpath "${3:?pass the Rattle toolchain}")
cd "$here/.."
tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT
cp "$1"/{kernel,ledger,phase}.rs "$tmp/"
sed -n '/^pub fn execute(/,/^}/p' "$tmp/ledger.rs" > "$tmp/interval.rs"
sed -n '/^fn fail_on_tx_size_too_large(/,/^}/p; /^fn fail_on_network_mismatch(/,/^}/p' "$tmp/phase.rs" > "$tmp/guards.rs"
# Confirm both valid and invalid transactions have the same ordering.
for fn in when_valid when_invalid; do
  sed -n "/^pub(crate) fn $fn</,/^}/p" "$tmp/phase.rs" |
    grep -E '^    (fail_on_network_mismatch|fail_on_tx_size_too_large|validity_interval::execute)\(' |
    diff -u - <(cat <<'RUST'
    fail_on_network_mismatch(transaction_body.network, network)?;
    fail_on_tx_size_too_large(transaction.len(), protocol_parameters)?;
    validity_interval::execute(transaction_body.validity_interval(), pointer.slot)?;
RUST
)
done
# Erase only the target, totality marks and postconditions for rustc.
sed -e '/^[#]!\[targets(/d' -e '/^[#]\[total\]$/d' -e '/^    ensures { .* }$/d' \
    rattle/src/lib.rt > "$tmp/pure.rs"
cp checks/observe.rs "$tmp/"
rustc --edition 2024 -A dead_code -A private_interfaces "$tmp/observe.rs" -o "$tmp/observe"
"$tmp/observe" > "$tmp/rust"
lake build AmaruInterval
lake env lean -DwarningAsError=true lean/Axioms.lean > "$tmp/axioms"
cat "$tmp/axioms"
test "$(grep -Ec "depends on axioms: \[(propext|Quot[.]sound)(, (propext|Quot[.]sound))*\]$" "$tmp/axioms")" = 5
lake env lean --run lean/Observe.lean > "$tmp/lean"
test "$(wc -l < "$tmp/lean")" = 18816
cmp "$tmp/rust" "$tmp/lean"
"$here/sample.sh" "$rattle_src" "$tmp/sample"
"$tmp/sample" | sed -E 's/Some\(([^)]*)\)/\1/g; s/None/-/g' > "$tmp/rattle"
cmp "$tmp/rattle" "$tmp/lean"
awk '{counts[$NF]++} END {for (k in counts) print k,counts[k]}' "$tmp/lean" | sort
lean-to-antt "$PWD" "$results" AmaruInterval
manifest="$PWD/pins/translation.sha256"
(cd "$results/tree/src" && sha256sum --check "$manifest")
for theorem in includes_eq accepts_iff refusal_iff preflight_iff first_error; do
  grep -Fq "\"lean\":\"NodeSpec.AmaruInterval.$theorem\",\"kind\":\"thm\"" "$results/out/draft/AmaruInterval.jsonl"
done
test ! -s "$results/left-out.tsv"
test ! -s "$results/out/fail.tsv"
