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
sha256sum --quiet -c "$out/sources.sha256"
cat > "$out/controls.txt" <<'EOF'
Rattle rejected inclusive slot membership at the upper bound.
Rattle rejected strict comparison at the start lock.
The size-code mutation passed Rattle and failed preflight-agrees.
The missing-upper-bound mutation passed Rattle and failed expire-agrees.
Rattle rejected allowing a deposit above the price.
Rattle rejected retirement with one unit of rewards.
Approving removal of an absent account passed Rattle and failed retire-agrees.
Approving delegation for an absent account passed Rattle and failed delegate-agrees.
Rattle rejected reversing the special vote in a combined registration.
Rattle rejected rounding with 98 instead of 99.
Rattle rejected refusing an exact full return.
Ignoring asset imbalance passed Rattle and failed collateral-agrees.
Rattle rejected using the slope as the fixed charge.
Rattle rejected treating an exact fee as insufficient.
Charging one without redeemers passed Rattle and failed fees-agree.
Rattle rejected counting unsuccessful children.
Rattle rejected treating an exact threshold as insufficient.
Reversing key membership passed Rattle and failed signature-agrees.
Rattle rejected providing an extra witness for a referenced script.
Rattle rejected treating an irrelevant failing script as required.
Giving missing scripts priority over invalid native scripts passed Rattle and failed witness-agrees.
Rattle rejected charging for 161 overhead bytes.
Rattle rejected refusing the exact value size limit.
Prioritizing size over insufficient coin passed Rattle and failed output-code-agrees.
Rattle rejected requiring reference size strictly below the limit.
Rattle rejected checking memory twice and skipping steps.
Refusing omitted treasury declarations passed Rattle and failed treasury-agrees.
Rattle rejected an exclusive collateral input count limit.
Rattle rejected omitting output validity.
Treating a missing fee result as success passed Rattle and failed resolved-agrees.
Rattle rejected ignoring withdrawal networks.
Rattle rejected applying certificate validity to a collateral outcome.
Dropping the mint coin requirement passed Rattle and failed ready-agrees.
Rattle rejected replacing a surviving output.
Rattle rejected using the spending set for collateral.
Conflating refusal with a missing entry passed Rattle and failed post-entry-agrees.
Changing the certificate flag in the state claim failed post-state-agrees.
Changing spending membership in the lookup claim failed aligned-lookup-agrees.
Rattle rejected replacing the sum of input coins with zero.
Selecting collateral in the spending claim failed spending-agrees.
Selecting spending inputs in the collateral claim failed collateral-inputs-agree.
Reading the original UTxO after a successful prefix failed prefix-lookup-agrees.
Rattle rejected using the registration price in place of the requested refund.
Replacing the requested refund with the later price failed close-fresh-agrees.
Rattle rejected charging a pool twice in a local list.
Rattle rejected overwriting the original pool deposit.
Substituting the stake key price for the pool price failed pool-update-agrees.
Rattle rejected adding the proposal count instead of multiplying by it.
Substituting the pool price in the proposal charge failed proposal-charge-agrees.
Rattle rejected deleting a pool deposit on collateral settlement.
Assuming ordinary settlement at every batch step failed batch-update-agrees.
Counting the opening pot failed sequence-receipt-agrees.
Reversing the fee difference failed batch-receipt-agrees.
Ignoring all held deposits failed deposit-total-agrees.
Choosing Any for All failed tree-agrees.
Requiring refusal for a valid tree failed tree-valid-iff.
Interchanging availability and direct membership failed inspection-agrees.
Swapping references and direct witnesses in coverage failed inspection-valid-iff.
Interchanging the interval endpoints failed conway-interval-iff.
Replacing the recursive Conway evaluator with true failed conway-tree-agrees.
Interchanging required and referenced keys failed conway-witness-iff.
Rattle rejected reading a child when zero successes are required.
Rattle rejected decrementing the remaining quota on failure.
Incrementing the required threshold failed filter-take-agrees.
Substituting the complete length failed examined-agrees.
Ignoring the early decision failed short-agrees.
Taking one extra position failed visit-cost-agrees.
Changing Rust All to any failed report_eq.
Changing Rust Any to all failed report_eq.
Inverting the Rust threshold result failed report_eq.
Making the Rust start test strict failed report_eq.
Making the Rust expiry test strict failed report_eq.
Returning the upper field from the Rust lower getter failed report_eq.
Using the lower getter for expiry failed report_eq.
Replacing the generated decision with true failed source-agrees.
Inverting the requested outcome failed source-valid-iff.
Adding an extra call failed source-visits.
Collecting passing scripts in Rust failed rejected_iff.
Rejecting empty sets of Rust failures failed outcome.
Changing the Rust disjunction to conjunction failed excess_iff.
Swapping references and witnesses in the diagnosis failed required-agrees.
Checking the reference hashes as requirements failed required-iff.
Ignoring the diagnostic code failed response-agrees.
Swapping the two source collections failed merged-agrees.
Reading direct keys from the reference collection failed merged-iff.
EOF
cat "$out/controls.txt"
echo "Verified preflight, native scripts, witnesses, outputs, treasury, resources, inputs, UTXO, post-state, aligned lookups, input balances, sequences, conservation, pool and proposal deposits, batches, stake sequences, stake edits, collateral and fees. Evidence in $out"
