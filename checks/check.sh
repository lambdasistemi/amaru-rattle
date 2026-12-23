#!/usr/bin/env bash
set -euo pipefail
umask 077
here=$(cd "$(dirname "$0")" && pwd)
results=$(realpath -m "${2:?pass a fresh AnTT output directory}")
rattle_src=$(realpath "${3:?pass the Rattle toolchain}")
cd "$here/.."
tmp=$(mktemp -d)
cleanup() {
    # The translator copies this directory from the read-only Nix store.
    # Make the local copy removable by the next checkout on a reused runner.
    local base="$results/tree/src/Base"
    if [[ -d "$base" && ! -L "$base" ]]; then chmod u+w "$base"; fi
    rm -r "$tmp"
}
trap cleanup EXIT
cp "$1"/{kernel,ledger,phase,native,certificates,validation,diff_bind,resettable,fees,price,scripts,native_scripts,inherent_value,inputs,treasury,outputs_source,proposals}.rs "$tmp/"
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
# Bind the generated Lean module to the pinned source files before Lake.
checks/lower.sh "$1" "$tmp" > "$tmp/FromRust.lean"
for module in FromRust FromWitness FromCoverage; do
    diff -u "lean/$module.lean" "$tmp/$module.lean"
done
python3 checks/leaves.py "$tmp"
python3 checks/stake.py "$tmp"
sed -n '/^pub fn size_fee(/,/^}/p' "$tmp/price.rs" > "$tmp/size_fee.rs"
sed -n '/^pub(crate) struct DeclaredFees</,/^}/p; /^fn validate<C>(/,/^}/p' "$tmp/fees.rs" > "$tmp/fee_body.rs"
sed -n '/^fn validate_collateral(/,/^}/p' "$tmp/fees.rs" > "$tmp/validate_collateral.rs"
test "$(grep -c '^fn validate_collateral(' "$tmp/validate_collateral.rs")" = 1
sed -n '/^fn collect_provided_scripts</,/^}/p; /^fn fail_on_script_symmetric_differences</,/^}/p' "$tmp/scripts.rs" > "$tmp/resolve.rs"
sed -n '/^pub(super) fn execute(/,/^}/p' "$tmp/native_scripts.rs" > "$tmp/native_check.rs"
grep -E '^    (super::native_scripts::execute|let required_scripts = fail_on_script_symmetric_differences)' "$tmp/scripts.rs" |
    diff -u - <(cat <<'RUST'
    super::native_scripts::execute(&provided_scripts, &required_script_hashes, witness_set, validity_interval)?;
    let required_scripts = fail_on_script_symmetric_differences(
RUST
)
sed -n '/^const UTXO_ENTRY_OVERHEAD:/p; /^pub fn execute(/,/^}/p' "$tmp/inherent_value.rs" > "$tmp/output_body.rs"
sed -n '/^pub(crate) fn when_valid</,/^}/p; /^pub(crate) fn when_invalid</,/^}/p' "$tmp/treasury.rs" > "$tmp/treasury_body.rs"
sed -n '/^pub(crate) fn when_valid</,/^}/p' "$tmp/inputs.rs" > "$tmp/ref_limit.rs"
sed -n '/^fn fail_on_too_many_ex_units(/,/^}/p' "$tmp/scripts.rs" > "$tmp/units.rs"
sed -n '/^pub(crate) struct ResolvedInputs {/,/^}/p; /^impl ResolvedInputs {/,/^}/p; /^pub(crate) struct ResolvedCollateral {/,/^}/p; /^pub(crate) fn when_valid</,/^}/p; /^pub(crate) fn when_invalid</,/^}/p; /^fn resolve_collateral</,/^}/p' "$tmp/inputs.rs" > "$tmp/resolver.rs"
sed -n '/^fn validate_network(/,/^}/p' "$tmp/outputs_source.rs" > "$tmp/address_body.rs"
for fn in when_valid when_invalid; do
    sed -n "/^pub(crate) fn $fn</,/^}/p" "$tmp/phase.rs" |
        sed -n '/^    let transaction_balance = context.balance();/,/^    }$/p' > "$tmp/$fn.block"
done
test "$(wc -l < "$tmp/when_valid.block")" = 4
cmp "$tmp/when_valid.block" "$tmp/when_invalid.block"
{
    echo 'fn validate_balance(context: &mut Context) -> Result<(), PhaseOneError> {'
    cat "$tmp/when_valid.block"
    echo '    Ok(())'
    echo '}'
} > "$tmp/balance_body.rs"
cp checks/{observe,accounts,pools,proposal_adapter,collateral,fees_adapter,witness,outputs,resources,input_domain,ledger_adapter}.rs "$tmp/"
rustc --edition 2024 -A dead_code -A private_interfaces "$tmp/observe.rs" -o "$tmp/observe"
"$tmp/observe" > "$tmp/rust"
checks/model.sh "$tmp/project"
diff -u checks/axioms.txt "$tmp/project/axioms.txt"
python3 checks/source_controls.py "$1" "$tmp/project"
cat "$tmp/project/axioms.txt"
(cd "$tmp/project" && lake env lean --run lean/Observe.lean) > "$tmp/lean"
cmp "$tmp/rust" "$tmp/lean"
"$here/sample.sh" "$rattle_src" "$tmp/sample"
"$tmp/sample" | sed -E 's/Some\(([^)]*)\)/\1/g; s/None/-/g' > "$tmp/rattle"
cmp "$tmp/rattle" "$tmp/lean"
python3 checks/counts.py "$tmp/lean" | tee "$(dirname "$results")/observations.txt"
lean-to-antt "$tmp/project" "$results" AmaruInterval TimeLeaves CardanoStake CardanoCollateral AmaruCollateral CardanoFees AmaruFees NativeChildren WitnessChecks CardanoMinCoin CardanoOutputs OutputChecks CardanoPreflight PreflightLinks CardanoResources CardanoTreasury ResourceLinks ResolvedInputs CardanoInputs CardanoUTXO UTXOLinks CardanoAddresses CardanoValue CardanoScripts LedgerDecision LedgerLinks CardanoMap CardanoTransition CardanoResolution MapDecision TransitionLinks CardanoAligned AlignedLinks CardanoFunding FundingLinks CardanoDeposits CardanoSequence CardanoConservation SequenceLinks CardanoAccounting StakeSequence CardanoDepositUpdate PoolDeposits ProposalDeposits CardanoBatch BatchLinks CardanoDepositTotal BookTotals NativeTree TreeWitnesses TreeFold WitnessFold ConwayExports ConwayTree NativePrefix NativeVisits NativeRust FromRust RustLinks FromWitness FailureSet FromCoverage ResponseLinks ResolveSources
manifest="$PWD/pins/translation.sha256"
(cd "$results/tree/src" && sha256sum --check "$manifest")
for theorem in includes_eq accepts_iff refusal_iff preflight_iff first_error; do
  grep -Fq "\"lean\":\"NodeSpec.AmaruInterval.$theorem\",\"kind\":\"thm\"" "$results/out/draft/AmaruInterval.jsonl"
done
for theorem in start_iff expire_iff; do
  grep -Fq "\"lean\":\"TimeLeaves.$theorem\",\"kind\":\"thm\"" "$results/out/draft/TimeLeaves.jsonl"
done
test -f "$results/left-out.tsv" && test -f "$results/out/fail.tsv" || exit 1
test ! -s "$results/left-out.tsv"
test ! -s "$results/out/fail.tsv"
for theorem in register_iff retire_iff edit_price delegate_iff join_vote_iff; do
  grep -Fq "\"lean\":\"NodeSpec.Stake.$theorem\",\"kind\":\"thm\"" "$results/out/draft/CardanoStake.jsonl"
done
for theorem in minimum_iff minimum_tight charge_iff; do
  grep -Fq "\"lean\":\"NodeSpec.Collateral.$theorem\",\"kind\":\"thm\"" "$results/out/draft/CardanoCollateral.jsonl"
done
grep -Fq '"lean":"AmaruCollateral.assess_iff","kind":"thm"' "$results/out/draft/AmaruCollateral.jsonl"
for theorem in check_iff empty_iff nonempty_iff linear_iff; do
  grep -Fq "\"lean\":\"NodeSpec.Fees.$theorem\",\"kind\":\"thm\"" "$results/out/draft/CardanoFees.jsonl"
done
grep -Fq '"lean":"AmaruFees.validate_iff","kind":"thm"' "$results/out/draft/AmaruFees.jsonl"
for theorem in successes_eq every_eq one_eq threshold_eq; do
  grep -Fq "\"lean\":\"NativeChildren.$theorem\",\"kind\":\"thm\"" "$results/out/draft/NativeChildren.jsonl"
done
for theorem in first_iff invalid_iff missing_iff extra_iff; do
  grep -Fq "\"lean\":\"WitnessChecks.$theorem\",\"kind\":\"thm\"" "$results/out/draft/WitnessChecks.jsonl"
done
for theorem in output_iff insufficient_iff too_large_iff batch_iff all_outputs_iff; do
  grep -Fq "\"lean\":\"OutputChecks.$theorem\",\"kind\":\"thm\"" "$results/out/draft/OutputChecks.jsonl"
done
grep -Fq '"lean":"PreflightLinks.code_zero_iff","kind":"thm"' "$results/out/draft/PreflightLinks.jsonl"
for theorem in treasury_iff resources_iff; do
  grep -Fq "\"lean\":\"ResourceLinks.$theorem\",\"kind\":\"thm\"" "$results/out/draft/ResourceLinks.jsonl"
done
for theorem in guard_iff resolved_iff; do
  grep -Fq "\"lean\":\"ResolvedInputs.$theorem\",\"kind\":\"thm\"" "$results/out/draft/ResolvedInputs.jsonl"
done
for theorem in inputs_iff fee_iff run_iff conditions_iff; do
  grep -Fq "\"lean\":\"UTXOLinks.$theorem\",\"kind\":\"thm\"" "$results/out/draft/UTXOLinks.jsonl"
done
for theorem in ordinary_iff collateral_iff refusal_iff; do
  grep -Fq "\"lean\":\"LedgerDecision.$theorem\",\"kind\":\"thm\"" "$results/out/draft/LedgerDecision.jsonl"
done
for theorem in address_iff addresses_iff ready_iff select_eq post_iff; do
  grep -Fq "\"lean\":\"LedgerLinks.$theorem\",\"kind\":\"thm\"" "$results/out/draft/LedgerLinks.jsonl"
done
for theorem in update_eq lookup_eq transition_eq resolved_eq resolved_lookup; do
  grep -Fq "\"lean\":\"TransitionLinks.$theorem\",\"kind\":\"thm\"" "$results/out/draft/TransitionLinks.jsonl"
done
for theorem in state_eq lookup_eq; do
  grep -Fq "\"lean\":\"AlignedLinks.$theorem\",\"kind\":\"thm\"" "$results/out/draft/AlignedLinks.jsonl"
done
for theorem in coin_balance spending_total collateral_total key_locks lookup_eq; do
  grep -Fq "\"lean\":\"FundingLinks.$theorem\",\"kind\":\"thm\"" "$results/out/draft/FundingLinks.jsonl"
done
for theorem in lookup_after stops; do
  grep -Fq "\"lean\":\"SequenceLinks.$theorem\",\"kind\":\"thm\"" "$results/out/draft/SequenceLinks.jsonl"
done
for theorem in close_iff later_price charge_refund settled; do
  grep -Fq "\"lean\":\"StakeSequence.$theorem\",\"kind\":\"thm\"" "$results/out/draft/StakeSequence.jsonl"
done
for theorem in delta repeated selected charged after_step; do
  grep -Fq "\"lean\":\"PoolDeposits.$theorem\",\"kind\":\"thm\"" "$results/out/draft/PoolDeposits.jsonl"
done
for theorem in candidate unchanged applied; do
  grep -Fq "\"lean\":\"ProposalDeposits.$theorem\",\"kind\":\"thm\"" "$results/out/draft/ProposalDeposits.jsonl"
done
for theorem in one cell earliest final_cell receipt_sum sequence_charges batch_charges; do
  grep -Fq "\"lean\":\"BatchLinks.$theorem\",\"kind\":\"thm\"" "$results/out/draft/BatchLinks.jsonl"
done
for theorem in fold selected covered; do
  grep -Fq "\"lean\":\"BookTotals.$theorem\",\"kind\":\"thm\"" "$results/out/draft/BookTotals.jsonl"
done
python3 checks/coverage.py "$CARDANO_LEAN" "$results/out/draft"
for theorem in all_report any_report pull_report report_eq decision_eq passes_iff conway_eq calls_eq calls_bound; do
  grep -Fq "\"lean\":\"RustLinks.$theorem\",\"kind\":\"thm\"" "$results/out/draft/RustLinks.jsonl"
done
for theorem in selected_iff rejected_iff outcome payload native_success payload_iff all_native diagnostic_eq coverage_iff; do
  grep -Fq "\"lean\":\"FailureSet.$theorem\",\"kind\":\"thm\"" "$results/out/draft/FailureSet.jsonl"
done
for theorem in absent_iff excess_iff all_provided all_allowed symmetric_eq priority projected_eq clean_iff native_payload missing_payload extra_payload no_payload; do
  grep -Fq "\"lean\":\"ResponseLinks.$theorem\",\"kind\":\"thm\"" "$results/out/draft/ResponseLinks.jsonl"
done
for theorem in last_present required_reference reference_wins direct_only listed merged_verdict merged_success; do
  grep -Fq "\"lean\":\"ResolveSources.$theorem\",\"kind\":\"thm\"" "$results/out/draft/ResolveSources.jsonl"
done
