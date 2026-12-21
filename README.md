# Amaru ledger rules in Rattle

[![CI](https://github.com/lambdasistemi/amaru-rattle/actions/workflows/ci.yml/badge.svg)](https://github.com/lambdasistemi/amaru-rattle/actions/workflows/ci.yml)

This project translates selected [Amaru](https://github.com/pragma-org/amaru)
rules into Rattle and proves that their contracts agree with a Lean model.
The [shared Cardano model](https://github.com/lambdasistemi/cardano-lean/tree/9d8eed23d12d9bbe956be6901b35e412d85fc7a2)
supplies interval membership and native-script semantics. Its
[Conway proofs](https://github.com/lambdasistemi/cardano-lean/tree/9d8eed23d12d9bbe956be6901b35e412d85fc7a2#correspondence-with-the-conway-specification)
check those three rules against the pinned Agda specification. The shared
project checks that step separately. This repository
owns the Amaru adapters, guard order, error codes, Rattle contracts and
their proofs. [Milestone 1](M1.md) covers native-script start and expiry.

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
runs the same checks and publishes statements, dependencies, counts, controls
and pins as `verified-statements`.

## Translate

See the [original phase-one guards](https://github.com/pragma-org/amaru/blob/b9229d7e70f03a01a3b6a859d02bb32eb765524f/crates/amaru-ledger/src/rules/transaction/phase_one/mod.rs#L388-L404) and [interval predicate](https://github.com/pragma-org/amaru/blob/b9229d7e70f03a01a3b6a859d02bb32eb765524f/crates/amaru-kernel/src/cardano/validity_interval.rs#L66-L73) at the initial revision.

The [source manifest](pins/amaru.json) identifies the exact Amaru commit and
hashes four Rust files. Both transaction paths check these three guards in order.
A successful preflight means **continue to metadata validation**.

| Order | Rule | Continue when | First failure code |
| --- | --- | --- | --- |
| 1 | Network | The transaction omits the tag or supplies the expected network | 1 |
| 2 | Transaction size | The byte length is at most the protocol limit | 2 |
| 3 | Validity interval | The slot meets the inclusive lower and exclusive upper bounds, when present | 3 |

Code 0 means all three checks passed. These codes belong to the translation.
For example, slot 42 is outside the interval [20, 42). If the transaction is
also too large, the result is 2. A wrong network takes precedence over both.

[The Lean interval rule](https://github.com/lambdasistemi/cardano-lean/blob/9d8eed23d12d9bbe956be6901b35e412d85fc7a2/lean/CardanoInterval.lean) contains just the membership test,
its inductive definition and their equivalence. [Lean preflight](lean/AmaruInterval.lean)
models the three decisions and the order of refusals. Values are already
decoded. False represents Testnet and true represents Mainnet. The proof
embeds unsigned 64-bit slots and byte lengths and a 32-bit size limit into
natural numbers. Optional endpoints can be absent, equal or reversed.

Native scripts separately compare a lock with a transaction endpoint.
A start lock requires a lower bound at least as large as the lock. Expiry
requires an upper bound at most as large as the lock. A missing relevant
bound fails. [Lean links](lean/TimeLinks.lean) prove that the two
[scalar checks](lean/TimeLeaves.lean) agree with the shared evaluator and
inductive validity rule for arbitrary contexts and locks.

## Prove

[Rattle](rattle/src/lib.rt) proves its four total functions satisfy their
[contracts](rattle/specs/Lib.antt). [Bridge.antt](Bridge.antt) imports those
same definitions and the regenerated Lean modules. Two AnTT kernels check
the correspondence for every representable input.

| Checked statement | Meaning |
| --- | --- |
| `interval-agrees` | Rattle and Lean compute the same membership boolean. |
| `includes-iff` | Membership holds exactly when the inductive interval rule holds. |
| `preflight-agrees` | The first outcome agrees with Lean for all combinations of inputs. |
| `start-agrees` | Rattle and Lean agree on the start lock for every optional lower endpoint. |
| `expire-agrees` | Rattle and Lean agree on expiry for every optional upper endpoint. |

The comparison depends on the Rattle frontend, the Lean translation and native
natural-number evaluation. The interval, start and expiry equalities use no axioms. The other
two statements and the exported scalar equivalences use excluded middle. CI checks the dependencies of each theorem.

**What remains empirical.** The [Rust comparison](checks/observe.rs) runs
18,816 preflight cases and 588 time decisions against extracted Amaru
functions with scalar adapters. It also
compiles the Rattle function bodies with Rust after removing the annotations
and compares the error payloads. These comparisons do not prove equivalence
to the original Rust node, its decoding, or a linked binary.

Four controls check the proof boundary. Changing the upper bound to inclusive
must fail the Rattle proof. Changing the size error code in both the program
and its contract must pass Rattle and fail the Lean correspondence proof.
[M1](M1.md) describes the two native-script controls.

## Keep the translation pinned

[flake.lock](flake.lock) fixes the verifier toolchain and shared model. [The translation hashes](pins/translation.sha256)
fix the generated Lean-to-AnTT modules. Verification regenerates all three files and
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

The [review note](M1.md#review-note-for-amaru) records the precise claim.
The Amaru team will define how it wants to receive and use these results.
The source manifest, executable comparison, proof statements and limitations
are available for that discussion. No upstream change is implied.

## Source credit

The predicates are adapted from Amaru, copyright 2025–2026 PRAGMA, under the
[Apache License 2.0](LICENSES/Amaru-Apache-2.0.txt). This translation separates
the three checks from the ledger context and introduces explicit result codes.
