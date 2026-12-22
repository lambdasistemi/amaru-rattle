"""Keep the public Lean model limited to the covered predicates."""
import re
from pathlib import Path

allowed = {
    "AmaruInterval.lean": [
        "includes", "Result", "execute", "includes_eq", "accepts_iff",
        "refusal_iff", "Preflight", "preflight", "preflight_iff", "code", "first_error",
    ],
    "AmaruFees.lean": ["validate", "projected", "validate_iff"],
    "AmaruCollateral.lean": ["assess", "assess_iff"],
    "TimeLeaves.lean": ["start", "expire", "start_iff", "expire_iff"],
    "TimeLinks.lean": ["start_eval", "expire_eval", "start_valid", "expire_valid"],
    "NativeChildren.lean": ["successes", "signedBy", "every", "one", "atLeast", "successes_eq",
                            "every_eq", "one_eq", "threshold_eq"],
    "NativeLinks.lean": ["run", "run_eval", "run_valid", "run_stronger"],
    "WitnessChecks.lean": ["nativeOK", "available", "allowed", "first",
                           "first_iff", "invalid_iff", "missing_iff", "extra_iff"],
    "WitnessLinks.lean": ["inspect", "inspect_iff", "inspect_valid", "direct_iff"],
    "OutputChecks.lean": ["code", "accept", "output_iff", "insufficient_iff", "too_large_iff",
                          "batch", "batch_iff", "all_outputs_iff"],
    "PreflightLinks.lean": ["network", "code_zero_iff"],
    "ResourceLinks.lean": ["resources", "resources_iff", "treasury", "treasury_iff"],
    "ResolvedInputs.lean": ["guard", "guard_iff", "resolved", "resolved_iff"],
    "UTXOLinks.lean": ["inputs", "inputs_iff", "fee_iff", "run", "run_iff", "conditions_iff"],
    "LedgerDecision.lean": ["address", "ready", "path", "ordinary_iff", "collateral_iff", "refusal_iff"],
    "LedgerLinks.lean": ["address_iff", "onAddresses", "onWithdrawals", "addresses_iff", "run",
                         "ready_iff", "select", "select_eq", "post_iff"],
    "MapDecision.lean": ["update", "lookup"],
    "TransitionLinks.lean": ["update_eq", "lookup_eq", "path", "transition_eq", "resolved_eq",
                             "resolved_lookup"],
    "AlignedLinks.lean": ["path", "state_eq", "lookup_eq"],
    "FundingLinks.lean": ["total", "amounts", "coin_balance", "spending_total", "collateral_total", "key_locks", "lookup_eq"],
    "SequenceLinks.lean": ["path", "extend", "lookup_after", "stops"],
    "StakeSequence.lean": ["finish", "close", "close_iff", "later_price", "pot", "charge_refund", "settled"],
    "PoolDeposits.lean": ["charge", "holding", "delta", "repeated", "selected", "charged", "after_step"],
    "ProposalDeposits.lean": ["increase", "candidate", "unchanged", "applied"],
    "BatchLinks.lean": ["poolStep", "contains", "one", "follow", "cell", "earliest", "final_cell", "receipt_sum", "sequence_charges", "batch_charges"],
    "BookTotals.lean": ["fold", "selected", "covered"],
    "Observe.lean": ["observeStake", "observeCollateral", "observeFees", "observeNative", "observeWitnesses", "observeOutputs", "observeResources", "keys", "observeFunding", "observeDomain", "observeLedger", "observeLookup", "main"],
    "Axioms.lean": [],
}
root = Path("lean")
if {p.name for p in root.glob("*.lean")} != set(allowed):
    raise SystemExit("Unexpected Lean file. Review the public scope.")
for file, names in allowed.items():
    text = (root / file).read_text()
    actual = re.findall(r"^\s*(?:private\s+)?(?:def|theorem|lemma|inductive|abbrev|structure|axiom|opaque)\s+(\w+)", text, re.M)
    if actual != names or re.search(r"\b(sorry|admit|axiom)\b", text):
        raise SystemExit(f"Review the declarations in {file}: {actual}")
print("Lean inventory matches preflight, native scripts, witnesses, outputs, treasury, resources, input resolution, UTXO, post-state, aligned lookups, funding, sequences, conservation, pool and proposal deposits, batches, stake sequences, stake, collateral and fee checks.")
