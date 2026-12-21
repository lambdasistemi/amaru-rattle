"""Extract the native-script match and its two time arms and keep each getter in kernel.rs."""
from pathlib import Path
import re
import sys

folder = Path(sys.argv[1])
native = (folder / "native.rs").read_text()
kernel = (folder / "kernel.rs").read_text()
arms = []
for variant, getter in (("InvalidBefore", "lower_bound"), ("InvalidAfter", "upper_bound")):
    # Only the eval match arms have this pattern and binding.
    ident = "lock_start" if variant == "InvalidBefore" else "lock_expire"
    pattern = rf"^            Self::{variant}\({ident}\) => \{{\n.*?^            \}}"
    [arm] = re.findall(pattern, native, re.M | re.S)
    if kernel.count(f"pub fn {getter}(&self)") != 1 or arm.count(f".{getter}()") != 1:
        raise SystemExit(f"Review the {variant} getter")
    arms.append(arm)
(folder / "leaves.rs").write_text("match self {\n" + "\n".join(arms) + "\n}\n")

# Keep the entire six-way match expression. Only the surrounding types
# and the stack-growth annotation are replaced in the observer.
[body] = re.findall(r"^    pub fn eval\(&self, verification_key_hashes: [^\n]+\n(        match self \{\n.*?^        \})\n    \}", native, re.M | re.S)
if body.count("            Self::") != 6 or not all(arm in body for arm in arms):
    raise SystemExit("Review the native script match")
(folder / "native_eval.rs").write_text(body + "\n")
