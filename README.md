# Amaru ledger rules in Rattle

[![CI](https://github.com/lambdasistemi/amaru-rattle/actions/workflows/ci.yml/badge.svg)](https://github.com/lambdasistemi/amaru-rattle/actions/workflows/ci.yml)

This project translates selected [Amaru](https://github.com/pragma-org/amaru)
rules into Rattle and proves that their contracts agree with a Lean model.
The first translation covers three checks at the start of transaction validation.
A successful result means **continue to metadata validation**.

See [AGENTS.md](AGENTS.md) to reproduce the proofs and contribute a theorem.

## Run the checks

From the repository root on x86-64 Linux, use Nix with flakes and nix-command enabled.

```sh
nix run .
```

Nix supplies the compiler, checker, translator, Lean, Rust, Bazel and the
selected upstream sources. Allow network access for the initial downloads
and Bazel dependencies. The command prints the directory under `.work/`
containing the checked statements and logs. [CI](https://github.com/lambdasistemi/amaru-rattle/actions/workflows/ci.yml)
runs the same checks and publishes the three statements as `verified-statements`.

## Translate

See the [original phase-one guards](https://github.com/pragma-org/amaru/blob/b9229d7e70f03a01a3b6a859d02bb32eb765524f/crates/amaru-ledger/src/rules/transaction/phase_one/mod.rs#L388-L404) and [interval predicate](https://github.com/pragma-org/amaru/blob/b9229d7e70f03a01a3b6a859d02bb32eb765524f/crates/amaru-kernel/src/cardano/validity_interval.rs#L66-L73) at the initial revision.

The [source manifest](pins/amaru.json) identifies the exact Amaru commit and
hashes three Rust files. Both transaction paths check these guards in order.

| Order | Rule | Continue when | First failure code |
| --- | --- | --- | --- |
| 1 | Network | The transaction omits the tag or supplies the expected network | 1 |
| 2 | Transaction size | The byte length is at most the protocol limit | 2 |
| 3 | Validity interval | The slot meets the inclusive lower and exclusive upper bounds, when present | 3 |

Code 0 means all three checks passed. These codes belong to the translation.
For example, slot 42 is outside the interval [20, 42). If the transaction is
also too large, the result is 2. A wrong network takes precedence over both.

[The Lean interval rule](lean/Payment.lean) contains just the membership test,
its inductive definition and their equivalence. [Lean preflight](lean/AmaruInterval.lean)
models the three decisions and the order of refusals. Values are already
decoded. False represents Testnet and true represents Mainnet. The proof
embeds unsigned 64-bit slots and byte lengths and a 32-bit size limit into
natural numbers. Optional endpoints can be absent, equal or reversed.

## Prove

[Rattle](rattle/src/lib.rt) proves its two total functions satisfy their
[contracts](rattle/specs/Lib.antt). [Bridge.antt](Bridge.antt) imports those
same definitions and the regenerated Lean modules. Two AnTT kernels check
the correspondence for every representable input.

| Checked statement | Meaning |
| --- | --- |
| `interval-agrees` | Rattle and Lean compute the same membership boolean. |
| `includes-iff` | Membership holds exactly when the inductive interval rule holds. |
| `preflight-agrees` | The first outcome agrees with Lean for all combinations of inputs. |

The comparison depends on the Rattle frontend, the Lean translation and native
natural-number evaluation. The interval equality uses no axioms. The other
two statements use excluded middle. CI checks the dependencies of each theorem.

**What remains empirical.** The [Rust comparison](checks/observe.rs) runs
18,816 cases against extracted Amaru functions with scalar adapters. It also
compiles the Rattle function bodies with Rust after removing the annotations
and compares the error payloads. These comparisons do not prove equivalence
to the original Rust node, its decoding, or a linked binary.

Two controls check the proof boundary. Changing the upper bound to inclusive
must fail the Rattle proof. Changing the size error code in both the program
and its contract must pass Rattle and fail the Lean correspondence proof.

## Keep the translation pinned

[flake.lock](flake.lock) fixes the verifier toolchain. [The translation hashes](pins/translation.sha256)
fix the generated Lean-to-AnTT modules. Verification regenerates both files and
fails on any drift. Review the generated modules before changing those hashes.

Set `AMARU_COMMIT` to the full lowercase SHA of the revision you want to test.

```sh
nix run . -- update "$AMARU_COMMIT"
```

The command shows the Rust diff, runs the checks with the candidate sources,
and updates only `pins/amaru.json` after success. It never advances the proof
hashes or publishes a change. Review the diff for changes outside the extracted
predicates. The check cannot establish that an upstream refactor preserved
the surrounding ledger behavior.

## Feed back

The Amaru team will define how it wants to receive and use these results.
The source manifest, executable comparison, proof statements and limitations
are available for that discussion. No upstream change is implied.

## Source credit

The predicates are adapted from Amaru, copyright 2025–2026 PRAGMA, under the
[Apache License 2.0](LICENSES/Amaru-Apache-2.0.txt). This translation separates
the three checks from the ledger context and introduces explicit result codes.
