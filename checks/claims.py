"""Read the same reviewed theorem names for verification and CI packaging."""
from pathlib import Path
import re
import sys


def claims(source):
    seen = set()
    for line in source.splitlines():
        if not re.fullmatch(r"(?:ledger\.Proof|ml\.[A-Za-z0-9_]+)\.[A-Za-z0-9_-]+\t(?:none|Prim\.Axiom\.lem)", line):
            raise SystemExit(f"Invalid theorem or dependency in {line!r}")
        name, dep = line.split("\t")
        stem = name.split(".")[-1]
        if stem in seen or stem in ("controls", "observations", "commit", "axioms"):
            raise SystemExit(f"Duplicate evidence filename {stem}.txt")
        seen.add(stem)
        yield name, dep
    if not seen:
        raise SystemExit("Empty statement inventory")


def check(directory, statements):
    for name, dependency in statements:
        file = directory / (name.split(".")[-1] + ".txt")
        lines = file.read_text().splitlines()
        expected = "none" if dependency == "none" else f'"{dependency}"'
        if (len(lines) != 2 or not lines[0].startswith(f'"{name}" : ')
                or not lines[1].startswith("-- it rests on ")
                or not lines[1].endswith(f"; axioms: {expected}")):
            raise SystemExit(f"Unexpected statement or axiom dependency for {name}")


if __name__ == "__main__":
    entries = list(claims(Path("pins/claims.tsv").read_text()))
    if sys.argv[1:] == ["--names"]:
        for claim, _ in entries:
            print(claim)
    elif len(sys.argv) == 2:
        check(Path(sys.argv[1]), entries)
        bridges = sum(name.startswith("ledger.") for name, _ in entries)
        print(f"Checked {bridges} bridge statements and {len(entries) - bridges} translated Lean theorems.")
    else:
        raise SystemExit("Pass --names or the evidence directory")
