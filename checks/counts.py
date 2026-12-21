"""Reject missing, duplicated or mislabeled observations even if all observers agree."""
from collections import Counter
from itertools import product
from pathlib import Path
import sys

locks = ("0", "1", "2", "42", str(2**64 - 2), str(2**64 - 1))
bounds = ("-", *locks)
rules = ("start", "expire")
remaining = set(product(rules, locks, bounds, bounds))
counts = {rule: Counter() for rule in rules}
preflight = Counter()
stake = set(product(map(str, range(6)), locks, locks, locks, locks))
expected = {(rule, *key) for key in stake for rule in ("register", "retire", "legacy")
            if rule != "legacy" or key[-1] == "0"}
votes = ("delegate", "join")
expected.update((rule, *key, target) for key in stake for rule in votes for target in ("false", "true")
                if rule != "delegate" or key[-1] == "0")
decisions = {rule: Counter() for rule in ("register", "retire", "legacy", *votes)}
for line in Path(sys.argv[1]).read_text().splitlines():
    fields = line.split()
    if fields[0] in decisions:
        rule, view, price, stored, rewards, amount, *target, result = fields
        key = tuple(fields[:-1])
        if key not in expected:
            raise SystemExit(f"Unexpected or repeated stake decision {line}")
        expected.remove(key)
        present = view not in ("0", "2")
        if rule in votes:
            ok = present if rule == "delegate" else (not present and price == amount)
            wanted = target[0] if ok else "-"
        elif rule == "retire":
            ok = present and (view in ("3", "4") or rewards == "0") and amount == stored
            wanted = str(ok).lower()
        else:
            ok = not present and (rule == "legacy" or price == amount)
            wanted = price if ok else "-"
        if result != wanted:
            raise SystemExit(f"Wrong stake decision {line}, expected {wanted}")
        decisions[rule]["accepted" if ok else "rejected"] += 1
        continue
    if len(fields) == 8:
        preflight[fields[-1]] += 1
        continue
    rule, lock, lo, hi, result = fields
    key = rule, lock, lo, hi
    if key not in remaining or result not in ("true", "false"):
        raise SystemExit(f"Unexpected or repeated observation {line}")
    remaining.remove(key)
    bound = lo if rule == "start" else hi
    counts[rule][result] += 1
    if bound == lock:
        counts[rule]["equal"] += 1
        if result != "true":
            raise SystemExit(line)
    if bound == "-":
        counts[rule]["missing"] += 1
        if result != "false":
            raise SystemExit(line)
if remaining:
    raise SystemExit(f"Missing observation {min(remaining)}")
for rule, count in counts.items():
    if count != dict(true=147, false=147, equal=42, missing=42):
        raise SystemExit(f"Review {rule} counts {count}")
    print(rule, dict(sorted(count.items())))
if preflight != dict(accepted=1792, network=6272, size=5376, interval=5376):
    raise SystemExit(f"Review preflight counts {preflight}")
print("preflight", dict(sorted(preflight.items())))

if expected:
    raise SystemExit(f"Missing stake decision {min(expected)}")
for rule, count in decisions.items():
    print(rule, dict(sorted(count.items())))
