"""Test an explicit upstream revision before replacing its source manifest."""
import difflib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

if len(sys.argv) != 2 or not re.fullmatch("[0-9a-f]{40}", sys.argv[1]):
    raise SystemExit("Usage: nix run . -- update <full lowercase Amaru commit>")
manifest = Path("pins/amaru.json")
original = manifest.read_bytes()
pin = json.loads(original)
revision = sys.argv[1]
print(f"Checking Amaru {pin['revision']} -> {revision}", flush=True)
pin["revision"] = revision
with tempfile.TemporaryDirectory(dir=".work") as d:
    candidate = Path(d).resolve()
    for name, info in pin["files"].items():
        url = f"https://raw.githubusercontent.com/pragma-org/amaru/{revision}/crates/{info['path']}"
        obj = json.loads(subprocess.check_output(["nix", "store", "prefetch-file", "--json", url]))
        target = candidate / name
        target.symlink_to(obj["storePath"])
        old = Path(os.environ["AMARU_SOURCES"]) / name
        changes = difflib.unified_diff(old.read_text().splitlines(True), target.read_text().splitlines(True),
                                       "old/" + info["path"], "new/" + info["path"])
        sys.stdout.writelines(changes)
        info["hash"] = obj["hash"]
    sys.stdout.flush()
    subprocess.run(["bash", "checks/verify.sh"], check=True,
                   env={**os.environ, "AMARU_SOURCES": str(candidate)})
    if manifest.read_bytes() != original:
        raise SystemExit("The source manifest changed during verification. Retry.")
    updated = (json.dumps(pin, indent=2) + "\n").encode()
    if updated != original:
        staged = candidate / "amaru.json"
        staged.write_bytes(updated)
        staged.chmod(0o644)
        staged.replace(manifest)
        print("Updated pins/amaru.json. Review the diff before committing.")
    else:
        print("Already pinned. No changes.")
