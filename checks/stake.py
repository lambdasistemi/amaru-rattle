"""Extract the pinned certificate branches and the methods on their account path."""
from pathlib import Path
import re
import sys

dst = Path(sys.argv[1])


def one(text, pattern):
    [block] = re.findall(pattern, text, re.S | re.M)
    return block


def method(text, name):
    return one(text, rf"^    (?:pub )?fn {name}\(.*?^    \}}")


certs = (dst / "certificates.rs").read_text()
certs = one(certs, r"^fn execute_one<C>.*?^}")
arms = [one(certs, rf"^        Certificate::{variant}\({args}\) => \{{\n.*?^        \}}")
        for variant, args in [("StakeRegistration", "credential"), ("Reg", "credential, deposit"),
                              ("UnReg", "credential, refund"), ("VoteDeleg", "credential, drep"),
                              ("VoteRegDeleg", "credential, drep, coin")]]
(dst / "stake_arms.rs").write_text("match cert {\n" + "\n".join(arms) + "\n}\n")

validation = (dst / "validation.rs").read_text()
lookup = one(validation, r"^impl AccountsSlice for DefaultValidationContext \{.*?^\}")
accounts = one(validation, r"^impl AccountsSliceMut for DefaultValidationContext \{.*?^\}")
(dst / "stake_methods.rs").write_text(
    lookup + "\nimpl AccountsSliceMut for DefaultValidationContext {\n" +
    method(accounts, "register") + "\n" + method(accounts, "delegate_vote") + "\n" + method(accounts, "unregister") + "\n}\n")

diff = (dst / "diff_bind.rs").read_text()
(dst / "diff_methods.rs").write_text(
    "impl<K: Ord, L, R, V> Diff<K, L, R, V> {\n" +
    method(diff, "register") + "\n" + method(diff, "bind_right") + "\n" + method(diff, "unregister") + "\n}\n")
# Keep the entire optional-binding implementation except for the serde derives.
reset = (dst / "resettable.rs").read_text()
if reset.count(", serde::Serialize, serde::Deserialize") != 1:
    raise ValueError("review Resettable derives")
(dst / "binding.rs").write_text(reset.replace(", serde::Serialize, serde::Deserialize", ""))

# Compare explicit pool registration with its independent balance-only arm.
source = (dst / "certificates.rs").read_text()
count = one(source, r"^fn count_lovelace_one<C>.*?^}")
for name, text, prefix in [("pool_action", certs, "Certificate::"), ("pool_count", count, "")]:
    arm = one(text, rf"^        {prefix}PoolRegistration\(params\) => \{{\n.*?^        \}}")
    (dst / f"{name}.rs").write_text("match certificate {\n" + arm + "\n}\n")
(dst / "pool_context.rs").write_text(
    one(source, r"^const MAX_POOL_METADATA_HASH_SIZE: usize = \d+;$") + "\n" +
    one(validation, r"^impl PoolsSlice for DefaultValidationContext \{.*?^\}") + "\n")

proposals = (dst / "proposals.rs").read_text()
invalid = one(proposals, r"^pub\(crate\) fn when_invalid<C>\(.*?^}")
(dst / "proposal_body.rs").write_text(invalid + "\n")
