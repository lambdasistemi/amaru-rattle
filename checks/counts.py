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
for line in Path(sys.argv[1]).read_text().splitlines():
    fields = line.split()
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
