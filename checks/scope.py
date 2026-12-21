"""Keep the public Lean model limited to the covered preflight predicates."""
import re
from pathlib import Path

allowed = {
    "Payment.lean": ["validAt", "InInterval", "interval_iff"],
    "AmaruInterval.lean": [
        "includes", "Result", "execute", "includes_eq", "accepts_iff",
        "refusal_iff", "Preflight", "preflight", "preflight_iff", "code", "first_error",
    ],
    "Observe.lean": ["main"],
    "Axioms.lean": [],
}
root = Path("lean")
if {p.name for p in root.glob("*.lean")} != set(allowed):
    raise SystemExit("Unexpected Lean file. Review the public scope.")
for file, names in allowed.items():
    text = (root / file).read_text()
    actual = re.findall(r"^\s*(?:def|theorem|lemma|inductive|abbrev|structure|axiom|opaque)\s+(\w+)", text, re.M)
    if actual != names or re.search(r"\b(sorry|admit|axiom)\b", text):
        raise SystemExit(f"Review the declarations in {file}: {actual}")
print("Lean inventory matches the three preflight checks.")
