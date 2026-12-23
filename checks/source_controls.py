"""Re-translate changed inputs, then require a failure of the relevant proof."""
from pathlib import Path
import os
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
# Mutate one source operation at a time. Each replacement is valid Rust in
# the supported fragment and must change the specified generated expression.
CASES = (
    ("all", "native", "scripts.iter().all(", "scripts.iter().any(",
     ".all xs => parent (allOf", ".all xs => parent (anyOf"),
    ("any", "native", "scripts.iter().any(", "scripts.iter().all(",
     ".any xs => parent (anyOf", ".any xs => parent (allOf"),
    ("quota", "native", ".count() == n\n", ".count() != n\n",
     "batch.count == n", "batch.count != n"),
    ("start", "native", "lock_start <= &t.as_u64()", "lock_start < &t.as_u64()",
     "k ≤ t", "k < t"),
    ("expiry", "native", "&t.as_u64() <= lock_expire", "&t.as_u64() < lock_expire",
     "t ≤ k", "t < k"),
    ("getter", "kernel", "\n        self.lower_bound\n", "\n        self.upper_bound\n",
     "c.lower.any", "c.upper.any"),
    ("endpoint", "native", "validity_interval.upper_bound().is_some_and",
     "validity_interval.lower_bound().is_some_and", "c.upper.any", "c.lower.any"),
)


def replace_once(text, old, new):
    if text.count(old) != 1:
        raise ValueError(f"review mutation of {old!r}")
    return text.replace(old, new)


WITNESS = (
    ("predicate", "native_scripts", "(!script.eval(", "(script.eval(",
     "bif !(FromRust.eval", "bif (FromRust.eval",
     "FromWitness", "FailureSet", "rejected_iff", "outcome"),
    ("rejection", "native_scripts", "if !failing.is_empty()", "if failing.is_empty()",
     "bif !bad.isEmpty", "bif bad.isEmpty",
     "FromWitness", "FailureSet", "outcome", "native_success"),
    ("extra", "scripts", "!existing.contains(hash) || referenced.contains(hash)",
     "!existing.contains(hash) && referenced.contains(hash)",
     "!need.contains k || refs.contains k", "!need.contains k && refs.contains k",
     "FromCoverage", "ResponseLinks", "excess_iff", "all_provided"),
)


def verify(src, project, dest):
    cases = [(*case, "FromRust", "RustLinks", "report_eq", "decision_eq")
             for case in CASES] + list(WITNESS)
    for name, file, old, new, expr, altered, model, proof_name, start, end in cases:
        original = (ROOT / f"lean/{model}.lean").read_text()
        proof = (ROOT / f"lean/{proof_name}.lean").read_text()
        first = proof[:proof.index(f"theorem {start} ")].count("\n") + 1
        limit = proof[:proof.index(f"theorem {end} ")].count("\n") + 1
        work = dest / name
        work.mkdir()
        for module in ("native", "kernel", "native_scripts", "scripts"):
            text = (src / f"{module}.rs").read_text()
            if module == file:
                text = replace_once(text, old, new)
            (work / f"{module}.rs").write_text(text)
        program = subprocess.check_output(
            [ROOT / "checks/lower.sh", work, work], text=True)
        (work / "FromRust.lean").write_text(program)
        for module in ("FromRust", "FromWitness", "FromCoverage"):
            expected = (replace_once(original, expr, altered) if module == model else
                        (ROOT / f"lean/{module}.lean").read_text())
            if (work / f"{module}.lean").read_text() != expected:
                raise ValueError(f"wrong generated expression for {name} in {module}")
        (work / f"{proof_name}.lean").write_text(proof)
        env = dict(os.environ, LEAN_PATH=f"{work}:{project}/.lake/build/lib/lean")
        subprocess.run(["lean", "-o", f"{model}.olean", f"{model}.lean"],
                       env=env, cwd=work, check=True)
        result = subprocess.run(["lean", f"{proof_name}.lean"], env=env, cwd=work,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        lines = re.findall(rf"^{proof_name}\.lean:(\d+):\d+: error:", result.stdout, re.M)
        if result.returncode != 1 or not lines or not first <= int(lines[0]) < limit:
            raise ValueError(f"expected {start} rejection for {name}\n{result.stdout}")
        print(f"Rust source change rejected in {start}: {name}", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as dest:
        verify(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(), Path(dest))
