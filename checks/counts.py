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
# Enumerate the collateral domain independently of the observer programs.
maximum = 2**64 - 1
points = (0, 1, 2, 3, 5, maximum)
optional = ("-", *map(str, points))
rates = ((0, 0), (1, 1), (2, 150), (3, 150), (1, 100), (maximum, 100), (maximum, 65535))
charges = {(str(f), str(q), str(b), str(i), r, d)
           for (f, q), b, i, r, d in product(rates, range(8), points, optional, optional)}
collateral = Counter()
linear = {tuple(map(str, (z, a, b, p))) for z, a, b, p in product(points, repeat=4)
          if a * z + b <= maximum}
fees = {(str(m), str(p), str(b), str(i), r, d)
        for m, p, b, i, r, d in product((0, 2, maximum), points, range(16),
                                         (0, 5, maximum), optional, optional)}
mixed = set(product(range(4), range(4), range(4), range(6), range(6)))
mixed_decisions = Counter()
mixed_calls = Counter()


def calls(n, pairs):
    count = 1
    for hit, cost in pairs:
        if n == 0:
            break
        count += cost
        n -= int(hit)
    return count

native = {(length, mask, n) for length in range(7) for mask in range(1 << length)
          for n in [-(1 << 63), -1, *range(8), (1 << 63) - 1]}
witness = set(product(range(8), repeat=5))
u32 = (1 << 32) - 1
output_keys = {(b, p, i, s, l)
               for b, p, i, s, l in product((0, 1, 23, 24, 160, 161, 5000, u32),
                   (0, 1, 4310, u32, maximum // 160, maximum), range(4),
                   (0, 1, 23, 24, 4999, 5000, 5001, u32), (0, 23, 5000, u32))
               if (160 + b) * p <= maximum}
inputs = set(product(range(4), range(4), range(4), range(4), range(3)))
input_results = Counter()
bits = ("false", "true")
combined_cases = set(product(bits, ("-", "0", str(2**64 - 1)), ("0", "1", "2", "3", "255"), bits, bits, bits))
resolved = Counter()
addresses = set(product(("0", "1"), ("0", "1"), ("-", "0", "63", "64", "65", str(2**64 - 1))))
pairs = tuple(map(str, range(4)))
ready_cases = set(product(bits, pairs, pairs, bits, ("0", "1", str(2**64 - 1))))
paths = set(product(bits, repeat=4))
ledger = Counter()
entries = ("-", "0", "1", str(2**64 - 1))
queries = set(product(("0", "1", "2", "3", "255"), entries, bits, bits, entries, entries))
lookups = Counter()
amount_pairs = [(0, 0), (3, 7), (7, 3), (4, 4), (0, maximum), (maximum, 0),
                (maximum // 2, maximum // 2 + 1)]
funding = {(s, r, c, scripts, a, b) for s, r, c, scripts, (a, b) in
           product(range(1, 4), range(4), range(4), range(4), amount_pairs)}
funded = Counter()
wide = True
declarations = set(product(locks, bounds, bounds))
treasury = Counter()
limit_pairs = [(0, 0), (1, 0), (0, 1), (1, 1), (204799, 204800), (204800, 204800),
               (204801, 204800), (u32, u32), (maximum, u32)]
budgets = {a + b + c for a, b, c in product(limit_pairs, repeat=3)}
resources = Counter()
outputs = Counter()
errors = Counter()
payloads = Counter()
outcomes = Counter()
prices, payments = Counter(), Counter()
proposal_rows = {(p, n, b) for p, n, b in product(
    (0, 1, 2, 42, 100000000000, maximum), (0, 1, 2, 3, 7, 23, 24, 64), bits)
    if p * n <= maximum and (n == 0 or b == "true")}
wide_proposal = {maximum**2}
pool_steps = set(product(("-", "0", "42"), ("0", "5", "9"), ("0", "5", "9"), range(4), range(4)))
pool_rows = set(product(range(4), map(int, locks), (0, 1, 2, 42, 500000000, 2**63 - 1)))
close_rows = set(product(bits, locks, locks, locks, locks))
closed = Counter()
for line in Path(sys.argv[1]).read_text().splitlines():
    fields = line.split()
    if fields[0] == "proposals":
        _, price, n, supplied, due = fields
        proposal_rows.remove((int(price), int(n), supplied))
        if int(due) != int(price) * int(n):
            raise SystemExit(f"Wrong proposal charge {line}")
        continue
    if fields[0] == "wideproposals":
        _, value = fields
        wide_proposal.remove(int(value))
        continue
    if fields[0] == "poolsteps":
        _, old, p, q, a, b, first, last = fields
        pool_steps.remove((old, p, q, int(a), int(b)))
        mid = p if a == "3" and old == "-" else old
        end = q if b == "3" and mid == "-" else mid
        if first != mid or last != end:
            raise SystemExit(f"Wrong pool trajectory {line}")
        continue
    if fields[0] == "pool":
        view, old, price, due, held = map(int, fields[1:])
        pool_rows.remove((view, old, price))
        if due != (price if view == 0 else 0) or held != (old if view in (1, 2) else price):
            raise SystemExit(f"Wrong pool deposit {line}")
        continue
    if fields[0] == "close":
        _, live, p, d, q, r, result = fields
        close_rows.remove((live, p, d, q, r))
        wanted = live == "false" and d == p == r
        if result != str(wanted).lower():
            raise SystemExit(f"Wrong stake edit sequence {line}")
        closed[wanted] += 1
        continue
    if fields[0] == "funding":
        key = tuple(map(int, fields[1:7]))
        if key not in funding:
            raise SystemExit(f"Unexpected or repeated funding case {line}")
        funding.remove(key)
        s, r, c, scripts, a, b = key
        totals = [sum(x for i, x in enumerate([a, b]) if mask & (1 << i)) for mask in (s, c)]
        locks = not bool(scripts & c)
        if fields[7:] != [*map(str, totals), str(locks).lower()]:
            raise SystemExit(f"Wrong funding projection {line}")
        funded[locks] += 1
        continue
    if fields[0] == "wide":
        if not wide or fields[1:] != [str(2 * maximum)]:
            raise SystemExit(f"Wrong or repeated widened sum {line}")
        wide = False
        continue
    if fields[0] == "lookup":
        key = tuple(fields[1:7])
        if key not in queries:
            raise SystemExit(f"Unexpected or repeated lookup {line}")
        queries.remove(key)
        path, old, s, c, o, r = key
        accepted = path in ("1", "2")
        spent, generated = (s, o) if path == "1" else (c, r)
        value = old if old != "-" and spent == "false" else generated
        if fields[7:] != [str(accepted).lower(), value if accepted else "-"]:
            raise SystemExit(f"Wrong post-state lookup {line}")
        lookups[accepted, accepted and value != "-"] += 1
        continue
    if fields[0] in ("address", "ready", "path"):
        rule = fields[0]
        key = tuple(fields[1:-1])
        remaining_cases = {"address": addresses, "ready": ready_cases, "path": paths}[rule]
        if key not in remaining_cases:
            raise SystemExit(f"Unexpected or repeated {rule} row {line}")
        remaining_cases.remove(key)
        if rule == "address":
            e, n, attrs = key
            answer = str(e == n and (attrs == "-" or int(attrs) <= 64)).lower()
        elif rule == "ready":
            p, a, w, b, m = key
            answer = str(p == b == "true" and a == w == "3" and m == "0").lower()
        else:
            p, ev, tag, cert = key
            answer = "0"
            if p == "true" and ev == tag:
                if tag == "false":
                    answer = "2"
                elif cert == "true":
                    answer = "1"
        if fields[-1] != answer:
            raise SystemExit(f"Wrong {rule} result {line}")
        ledger[rule, answer] += 1
        continue
    if fields[0] == "inputs":
        key = tuple(map(int, fields[1:6]))
        if key not in inputs:
            raise SystemExit(f"Unexpected or repeated input row {line}")
        inputs.remove(key)
        s, r, c, u, k = key
        wanted = s != 0 and ((s | r | c) & ~u) == 0 and c.bit_count() <= k
        if fields[6:] != [str(wanted).lower()]:
            raise SystemExit(f"Wrong input result {line}")
        input_results[wanted] += 1
        continue
    if fields[0] == "resolved":
        key = tuple(fields[1:7])
        if key not in combined_cases:
            raise SystemExit(f"Unexpected or repeated combination {line}")
        combined_cases.remove(key)
        i, f, c, t, r, o = key
        wanted = f != "-" and c == "0" and i == t == r == o == "true"
        if fields[7:] != [str(wanted).lower()]:
            raise SystemExit(f"Wrong combined result {line}")
        resolved[wanted] += 1
        continue
    if fields[0] == "treasury":
        key = tuple(fields[1:4])
        if key not in declarations:
            raise SystemExit(f"Unexpected or repeated treasury row {line}")
        declarations.remove(key)
        amount, declared, donation = key
        wanted = declared in ("-", amount)
        if fields[4:] != [str(wanted).lower()]:
            raise SystemExit(f"Wrong treasury result {line}")
        treasury[wanted] += 1
        continue
    if fields[0] == "resources":
        key = tuple(map(int, fields[1:7]))
        if key not in budgets:
            raise SystemExit(f"Unexpected or repeated resource row {line}")
        budgets.remove(key)
        b, r, m, l, s, k = key
        facts = b <= r, m <= l, s <= k
        if fields[7:] != [str(ok).lower() for ok in (facts[0], all(facts[1:]), all(facts))]:
            raise SystemExit(f"Wrong resource result {line}")
        resources[facts] += 1
        continue
    if fields[0] == "output":
        b, p, i, coin, s, limit, required, code = map(int, fields[1:])
        key = b, p, i, s, limit
        if key not in output_keys:
            raise SystemExit(f"Unexpected or repeated output row {line}")
        output_keys.remove(key)
        amount = (b + 160) * p
        paid = (0, max(0, amount - 1), amount, maximum)[i]
        result = 1 if paid < amount else 2 if s > limit else 0
        if (coin, required, code) != (paid, amount, result):
            raise SystemExit(f"Wrong output row {line}")
        outputs[result, s > limit] += 1
        continue
    if fields[0] == "witness":
        key = tuple(map(int, fields[1:6]))
        if key not in witness:
            raise SystemExit(f"Unexpected or repeated witness row {line}")
        witness.remove(key)
        n, r, w, p, phase = key
        invalid = n & (w | r) & ~phase & ~p
        missing, extra = n & ~(r | w), w & (~n | r)
        bad = bool(invalid)
        coverage = 2 if missing else 3 if extra else 0
        keys = missing or extra
        payload = invalid or keys
        result = 1 if bad else coverage
        if fields[6:] != [str(bad).lower(), str(coverage), str(result), str(invalid), str(keys), str(payload)]:
            raise SystemExit(f"Wrong script witness row {line}")
        errors[result, coverage] += 1
        payloads[result, payload] += 1
        continue
    if fields[0] == "mixed":
        key = tuple(map(int, fields[1:6]))
        if key not in mixed:
            raise SystemExit(f"Unexpected or repeated mixed row {line}")
        mixed.remove(key)
        mask, lo, hi, m, n = key
        left = bool(mask & 1) or lo in (2, 3)
        right = bool(mask & 2) and hi in (1, 2)
        inner = 2 * left + right >= m
        outer = left + right + 2 * inner >= n
        a = (left, 2 if mask & 1 else 3)
        b = (right, 3 if mask & 2 else 2)
        x = (inner, calls(m, [a, b, a]))
        y = (outer, calls(n, [b, x, a, x]))
        mixed_calls[y[1]] += 1
        mixed_expected = [str(flag).lower() for flag, _ in (a, b, x, y)]
        mixed_expected.extend(str(cost) for _, cost in (a, b, x, y))
        if fields[6:] != mixed_expected:
            raise SystemExit(f"Wrong mixed row {line}")
        mixed_decisions[outer] += 1
        continue
    if fields[0] == "native":
        key = tuple(map(int, fields[1:4]))
        if key not in native:
            raise SystemExit(f"Unexpected or repeated native row {line}")
        native.remove(key)
        length, mask, n = key
        hits = mask.bit_count()
        flags = (hits == length, hits > 0, hits >= max(0, n))
        nested = sum(flags) >= 2
        examined = next((k for k in range(length+1)
                         if (mask & ((1 << k)-1)).bit_count() >= n), length)
        if fields[4:] != [str(hits), *(str(b).lower() for b in (*flags, nested)), str(examined)]:
            raise SystemExit(f"Wrong native row {line}")
        for label, decision in zip(("all", "any", "at_least", "nested"), (*flags, nested), strict=True):
            outcomes[label, decision] += 1
        continue
    if fields[0] == "linear":
        _, z, a, b, paid, amount, result = fields
        key = tuple(fields[1:5])
        cost = int(a) * int(z) + int(b)
        above = cost <= int(paid)
        if key not in linear or amount != str(cost) or result != str(above).lower():
            raise SystemExit(f"Unexpected linear fee row {line}")
        linear.remove(key)
        prices["accepted" if above else "rejected"] += 1
        continue
    if fields[0] == "fees":
        _, required, paid, flags, i, r, d, result = fields
        key = tuple(fields[1:-1])
        if key not in fees:
            raise SystemExit(f"Repeated or unexpected fee row {line}")
        fees.remove(key)
        active = int(flags) >= 8
        net = int(i) - (0 if r == "-" else int(r))
        ok = int(required) <= int(paid) and (not active or
             (flags == "15" and net * 100 >= int(paid) * 150 and d in ("-", str(net))))
        if result != (str(net if active else 0) if ok else "-"):
            raise SystemExit(f"Wrong conditional fee result {line}")
        payments[("active" if active else "inactive", "accepted" if ok else "rejected")] += 1
        continue
    if fields[0] == "collateral":
        _, f, q, b, i, r, d, least, result = fields
        key = tuple(fields[1:7])
        if key not in charges:
            raise SystemExit(f"Unexpected or repeated collateral case {line}")
        charges.remove(key)
        minimum = -(-(int(f) * int(q)) // 100)
        net = int(i) - (0 if r == "-" else int(r))
        ok = b == "7" and net >= minimum and d in ("-", str(net))
        if least != str(minimum) or result != (str(net) if ok else "-"):
            raise SystemExit(f"Wrong collateral amount {line}")
        collateral["accepted" if ok else "rejected"] += 1
        continue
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

if queries:
    raise SystemExit("Missing post-state queries")
if funding or wide:
    raise SystemExit("Missing funding or widened sum checks")
print("funding", dict(sorted(funded.items())), "plus one widened sum")
print("lookups", dict(sorted(lookups.items())))
if addresses or ready_cases or paths:
    raise SystemExit("Missing address, readiness or post-state decision rows")
print("ledger", dict(sorted(ledger.items())))
if inputs or combined_cases:
    raise SystemExit("Missing inputs or combined combined_cases")
print("inputs", dict(sorted(input_results.items())))
print("resolved", dict(sorted(resolved.items())))
if declarations or budgets:
    raise SystemExit("Missing treasury or resource examples")
print("treasury", dict(sorted(treasury.items())))
print("resources", dict(sorted(resources.items())))
if output_keys:
    raise SystemExit(f"Missing output example {min(output_keys)}")
print("output", dict(sorted(outputs.items())))
if witness:
    raise SystemExit(f"Missing witness example {min(witness)}")
print("witness", dict(sorted(errors.items())))
print("witness keys", dict(sorted(payloads.items())))
if mixed:
    raise SystemExit(f"Missing mixed example {min(mixed)}")
print("mixed", dict(sorted(mixed_decisions.items())))
print("mixed visits", dict(sorted(mixed_calls.items())))
if native:
    raise SystemExit(f"Missing native example {min(native)}")
print("native", dict(sorted(outcomes.items())))
if proposal_rows or wide_proposal:
    raise SystemExit("Missing proposal charge")
print("proposal charges", 48, "plus one widened product")
if pool_steps:
    raise SystemExit(f"Missing pool trajectory {min(pool_steps)}")
print("pool trajectories", 432)
if pool_rows:
    raise SystemExit(f"Missing pool registration pair {min(pool_rows)}")
print("pool registration pairs", 144)
if close_rows:
    raise SystemExit(f"Missing stake edit sequence {min(close_rows)}")
print("close", dict(sorted(closed.items())))
if expected:
    raise SystemExit(f"Missing stake decision {min(expected)}")
for rule, count in decisions.items():
    print(rule, dict(sorted(count.items())))

if charges:
    raise SystemExit(f"Missing collateral observation {min(charges)}")
print("collateral", dict(sorted(collateral.items())))

if linear or fees:
    raise SystemExit("Missing linear or conditional fee rows")
print("linear", dict(sorted(prices.items())))
print("fees", dict(sorted(payments.items())))
