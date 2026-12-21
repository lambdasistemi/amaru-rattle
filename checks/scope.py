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
    "Observe.lean": ["observeStake", "observeCollateral", "observeFees", "observeNative", "observeWitnesses", "main"],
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
print("Lean inventory matches preflight, native scripts, witnesses, stake, collateral and fee checks.")
