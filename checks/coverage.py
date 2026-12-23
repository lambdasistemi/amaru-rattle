"""Reconcile the pinned shared inventory with Lean and the actual AnTT draft names."""
from collections import Counter
import json
from pathlib import Path
import re
import sys


def require(ok, label):
    if not ok:
        raise ValueError(label)


# These proof names are the whole exception list. An extra nested declaration
# or a new caller obligation must be reviewed before it can enter the table.
TIMES = {
    "start_iff": "start_rule", "expire_iff": "expire_rule", "sig_iff": "sig_iff",
    "every_iff": "every_iff", "one_iff": "one_iff", "threshold_iff": "threshold_rule",
    "count_iff": "count_iff", "eval_iff": "tree_iff", "threshold_cap": "threshold_cap",
    "threshold_zero": "threshold_zero", "threshold_duplicate": "threshold_duplicate",
    "valid_stronger": "valid_stronger", "eval_stronger": "run_stronger",
    "checkScripts_iff": "checkScripts_iff", "authorize_iff": "authorize_iff",
    "authorize_specialization": "authorize_specialization",
}
CONWAY = {"native": "native_iff", "witnesses": "witness_iff",
          "start": "lower_bound", "expire": "upper_bound"}
FIELDS = ["Laws.plus", "Laws.commute", "Laws.inject",
          "Represents.fresh", "Represents.oldKeys", "Represents.newKeys"]


def dependencies(path):
    report = {}
    for line in path.read_text().splitlines():
        match = re.fullmatch(r"'([^']+)' (depends on axioms: \[[^]]+\]|does not depend on any axioms)", line)
        require(match and match[1] not in report, line)
        report[match[1]] = match[2]
    return report


def checked_rules(model, local):
    original = dependencies(model / "checks/axioms.txt")
    rules = {}
    for rule, entry in json.loads((model / "pins/conway.json").read_text())["rules"].items():
        for pair in [entry["model"], entry["bridge"], *entry.get("also", [])]:
            module, name = pair.split()
            require(name not in rules, name)
            rules[name] = (rule, module)
    require(set(original) == set(rules), "source inventory")
    for name in rules:
        require(local.get(name) == original[name], f"Lean dependencies of {name}")
    return rules


def export_index(folder):
    result = {}
    for file in sorted(folder.glob("*.jsonl")):
        for line in file.read_text().splitlines():
            item = json.loads(line)
            if item.get("kind") != "thm" or not item.get("lean"):
                continue
            name = item["lean"]
            require(name not in result, f"ambiguous theorem {name}")
            result[name] = f"ml.{file.stem}.{item['name']}"
    return result


def table(rules, local, exported, names):
    redirects = {"NodeSpec.Timelock."+k: "NativeTree."+v for k, v in TIMES.items()}
    redirects.update({"Conway."+k: "ConwayTree."+v for k, v in CONWAY.items()})
    fields = {"NodeSpec.Conservation."+k: "ConwayExports.select_"+k.split(".")[-1] for k in FIELDS}
    require(redirects.keys() <= rules.keys() and fields.keys() <= rules.keys(), "stale source mapping")
    selectors = Path("lean/ConwayExports.lean").read_text().splitlines()
    rows = ["rule\tsource\tkind\tlean\tclaim"]
    used = set()
    for source, (rule, module) in sorted(rules.items()):
        if source in redirects:
            kind, target = "tree", redirects[source]
            require(source not in exported, f"review direct export of {source}")
        elif source in fields:
            kind, target = "projection", fields[source]
            selector = target.split(".")[-1]
            require(f"theorem {selector} : type_of% (@{source}) := @{source}" in selectors, source)
        else:
            kind, target = "direct", source
            require(exported.get(target, "").startswith(f"ml.{module}."), source)
        claim = exported.get(target)
        require(target in local and claim in names and claim not in used, f"missing or reused {source}")
        used.add(claim)
        rows.append("\t".join((rule, source, kind, target, claim)))
    return "\n".join(rows)+"\n"


def main(model, draft, emit):
    local = dependencies(Path("checks/axioms.txt"))
    rules = checked_rules(model, local)
    exported = export_index(draft)
    names = {line.split()[0] for line in Path("pins/claims.tsv").read_text().splitlines()}
    result = table(rules, local, exported, names)
    if emit:
        print(result, end="")
        return
    require(result == Path("pins/coverage.tsv").read_text(), "review the changed shared proof map")
    counts = Counter(line.split("\t")[2] for line in result.splitlines()[1:])
    print(f"Bound {len(rules)} shared declarations to the checked claims {dict(counts)}.")


if __name__ == "__main__":
    if len(sys.argv) not in (3, 4) or (len(sys.argv) == 4 and sys.argv[3] != "--emit"):
        raise SystemExit("usage: coverage.py MODEL DRAFT [--emit]")
    main(Path(sys.argv[1]), Path(sys.argv[2]), len(sys.argv) == 4)
