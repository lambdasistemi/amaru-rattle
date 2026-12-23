"""Keep the public Lean model limited to the covered predicates."""
import re
from pathlib import Path

allowed = {
    "NativeVisits.lean": ["Report", "enter", "charge", "scan", "seek", "nodes", "total",
                          "flags", "positive", "within_size", "all_dual", "flags_true",
                          "same_decision", "costs", "prefixCost", "exact_cost"],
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
    "ConwayExports.lean": ["select_interval", "select_registration", "select_registration_image",
                          "select_explicit_agreement", "select_retirement", "select_delegation",
                          "select_collateral", "select_settlement", "select_fees",
                          "select_linearFee", "select_minCoin", "select_outputSize",
                          "select_preflight", "select_treasury", "select_inputs",
                          "select_resources", "select_combined", "select_addresses", "select_value",
                          "select_scripts", "select_entry", "select_generated", "select_funding",
                          "select_capital", "select_deposit", "select_commute", "select_plus",
                          "select_inject", "select_oldKeys", "select_newKeys", "select_fresh"],
    "ConwayTree.lean": ["lower_bound", "upper_bound", "evaluate", "children", "same", "native_iff",
                       "witness_iff"],
    "ConwayLinks.lean": ["evaluate_eq", "witness_guard"],
    "NativePrefix.lean": ["examined", "hits", "empty_quota", "skip_failure", "take_success", "bounded", "hit_limit", "first_sufficient", "exhausted",
                          "accepted", "decision", "suffix_irrelevant", "signed_cast"],
    "NativeTree.lean": ["Tree", "Forest", "items", "pack", "items_pack", "run", "results",
                       "results_pack", "pack_items", "results_items", "Valid", "start_rule",
                       "expire_rule", "sig_iff", "every_iff", "one_iff", "threshold_rule",
                       "count_iff", "tree_iff", "threshold_cap", "threshold_zero",
                       "threshold_duplicate", "valid_stronger", "run_stronger"],
    "TreeWitnesses.lean": ["Witnesses", "NativeValid", "checkScripts", "checkScripts_iff",
                          "authorize", "Policies", "projected_key", "authorize_iff",
                          "authorize_specialization", "inspect", "inspect_iff", "inspect_valid",
                          "direct_iff"],
    "TreeFold.lean": ["Decisions", "visit", "gather", "visit_eq"],
    "WitnessFold.lean": ["Checks", "verdict", "verdict_eq"],
    "TreeCorrespondence.lean": ["encode", "decode", "children", "decode_encode", "encode_decode",
                               "run_encode", "eval_eq", "valid_iff", "witnesses", "check_eq",
                               "authorize_eq", "inspect_eq", "filtered_count", "selected_sublist",
                               "needed_iff", "policies_iff", "labels"],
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
    "Observe.lean": ["observeStake", "observeCollateral", "observeFees", "observeNative", "observeMixed", "observeWitnesses", "observeOutputs", "observeResources", "keys", "observeFunding", "observeDomain", "observeLedger", "observeLookup", "main"],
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
