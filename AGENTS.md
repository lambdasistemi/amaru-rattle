# Contributing theorems to Amaru Rattle

This guide is for people and coding agents. Start with the [rule table](README.md#translate).
A successful preflight lets metadata validation begin. It says nothing about
the final outcome of transaction validation.

## Reproduce the baseline

On x86-64 Linux, enable Nix flakes and nix-command. Allow network access for
the initial downloads and Bazel dependencies. From the checkout root run

```sh
nix run .
```

Each run creates a fresh directory under `.work/`. Set the shell variable
`before` to the printed path, for example `before="$PWD/.work/proofs.ABC12345"`
with your own suffix. Read the statement and axiom dependencies in each
`*.txt`, then use `kernels.log` and `translation.log` to investigate failures.
`nix build` alone only builds the verifier.

## Choose a claim

1. Locate the Rust rule at the revision in [pins/amaru.json](pins/amaru.json).
   Describe the inputs, assumptions and expected result, including which
   error wins when several guards fail. Give a boundary example.
2. Keep the model limited to the rule being proved. [CardanoInterval.lean](https://github.com/lambdasistemi/cardano-lean/blob/fe44236e44fc648e14a41d5a4baa156dd732f0e1/lean/CardanoInterval.lean)
   defines interval membership. [AmaruInterval.lean](lean/AmaruInterval.lean)
   models the decoded guards and their order. [TimeLinks.lean](lean/TimeLinks.lean)
   relates the translated predicates to the shared native-script model. Preserve existing statements
   and report disagreements with the pinned source before changing semantics.
3. For a new translation, keep the functions in [lib.rt](rattle/src/lib.rt)
   total. Check their postconditions against [the contract](rattle/specs/Lib.antt)
   and supply [Rattle proofs](rattle/proofs/Lib.antt). Review arguments and
   result codes before updating the source digest in `checks/universal.sh`.

## Add a Lean theorem

For example, slot 42 is outside an interval ending at 42 for every lower
bound. Try this before `end NodeSpec.AmaruInterval` in `lean/AmaruInterval.lean`

```lean
theorem upper_exclusive (s : Nat) (lo : Option Nat) :
    includes s lo (some s) = false := by
  cases lo <;> simp [includes]
```

- Add `upper_exclusive` in declaration order in [checks/scope.py](checks/scope.py).
  Use a proof without `sorry`, `admit` or new axioms.
- Append `#print axioms NodeSpec.AmaruInterval.upper_exclusive` to
  [lean/Axioms.lean](lean/Axioms.lean). Inspect the reported dependencies.
- Add the qualified axiom report to [checks/axioms.txt](checks/axioms.txt)
  after reviewing it. This example depends on `propext`. Add the theorem
  name to the relevant export loop in [checks/check.sh](checks/check.sh).

## Work on the shared model

Change general rules in [cardano-lean](https://github.com/lambdasistemi/cardano-lean).
Test a local checkout with `nix run --override-input model path:/absolute/path/to/cardano-lean .`.
Once reviewed upstream, run `nix flake update model`, verify the exact
revision in `flake.lock` and refresh the source links. [checks/model.sh](checks/model.sh)
assembles a fresh Lake project with the pinned modules. Keep Amaru-specific
behavior here. The scalar time rules and [native-script aggregation](M6.md)
cross the AnTT boundary. Preserve the count and overflow invariant in
[rattle/proofs/Invariants.antt](rattle/proofs/Invariants.antt). Lean checks
the recursive evaluator against the shared relation in [NativeLinks](lean/NativeLinks.lean).
[Witness checks](M7.md) require distinct native validity, availability and
direct witness membership tests. Preserve both the combined decision and
the first reported failure. For [output checks](M8.md) distinguish the
serialized output size from the encoded value size. Observe both failure
payloads and check their order in addition to the successful result.
For [treasury and resources](M9.md), preserve absence as a distinct case
and vary each limit independently. Check donations on both paths.
For [input resolution](M10.md) keep spending, references and collateral
separate. Distinguish original resolver observations from adapter tests.
For [post-states](M11.md) separate tag agreement from certificate validity
and name the caller obligations for balances and effects.
For [lookups](M12.md), test rejection, successful absence and a present
zero label independently. Use different spending and collateral sets.
For [aligned outputs](M13.md), bind every observation to its original
index. Preserve the post-state and lookup claims when adjusting the
translator. Check the generated natural number equality instance before
updating the `eq-nat` import.
For [input balances](M14.md), keep key identity through resolution. Test
equal amounts at distinct keys, overlap, empty collateral and the widened
sum independently. State the coin projection laws on both balance claims.
For [sequences](M15.md), keep the equality between the prefix result
and the intermediate state in the statement. Preserve refusal, absence and
present zero separately. Check each conservation premise against the
projected data before applying the ordinary or collateral theorem.
For [stake edit pairs](M16.md), vary the later price independently.
Stop on rejection. On success check the final account and both balance
effects. Preserve the two ordinary settlement hypotheses in Lean.
For [pool registrations](M17.md), check both the local set and the
executing view. Use distinct prices and zero deposits. Separate observed
registration charges from the reconstructed deposit balance.
For [proposal deposits](M18.md), keep candidate and committed amounts
separate. Exercise absent and empty proposals independently and name
the range of amounts covered by the native comparison.
For [threshold evaluation](M24.md), check the exact number of child
evaluations, including quota zero, early success and failure after exhaustion.
For [source translation](M26.md), feed the complete pinned Rust files to
`checks/lower.sh`. Review the generated Lean diff before updating
`FromRust.lean`. Keep the wrapper, getter bodies, recursion, threshold
cast and iterator order in scope. Regenerate each changed source control
and require a failure of the relevant proof on a well-typed module.
For [native failures](M27.md), [priority](M28.md) and [resolution](M29.md),
check `FromWitness.lean` and `FromCoverage.lean` in the same step. Keep
the three sets of error keys, both component results and the combined
diagnostic distinct. Test all three Plutus variants as well as native scripts.
For [nested scripts](M22.md), preserve both tree round trips, filtering,
the shared validity relation and the exact diagnostic with resolved sources.
Keep the six Rattle operations separate from the traversal that composes them.
When changing the shared pin, compare [the proof map](pins/coverage.tsv)
with the generated draft using [the inventory check](M23.md).
A structure projection retrieves a premise. Keep it separate from model
theorems. Preserve the full types of all selected upstream proofs.
For [deposit totals](M21.md), preserve absent keys and present zero separately.
For [receipts](M20.md), keep a nonzero opening pot in the theorem domain.
For [batches](M19.md), include an earlier collateral settlement followed
by ordinary registration at another price. Distinguish a missing pool
from a pool with a zero deposit. Check intermediate and final entries.
[Stake account edits](M2.md) cross directly, including both levels of
optional output. [Special votes](M3.md) also require checking the target. Review the extractor and the distinction between failed
and successful edits whenever an upstream method changes.

## Review a changed export

Run `nix run .` again. A changed Lean export should fail the translation
hash check. Set `after` to that run's printed directory. With both variables
set to absolute paths, inspect the generated differences from the root.
A difference gives `diff` exit status 1.

```sh
diff -u "$before/export/tree/src/CardanoInterval.antt" "$after/export/tree/src/CardanoInterval.antt"
diff -u "$before/export/tree/src/CardanoStake.antt" "$after/export/tree/src/CardanoStake.antt"
diff -u "$before/export/tree/src/CardanoCollateral.antt" "$after/export/tree/src/CardanoCollateral.antt"
diff -u "$before/export/tree/src/AmaruCollateral.antt" "$after/export/tree/src/AmaruCollateral.antt"
diff -u "$before/export/tree/src/TimeLeaves.antt" "$after/export/tree/src/TimeLeaves.antt"
diff -u "$before/export/tree/src/AmaruInterval.antt" "$after/export/tree/src/AmaruInterval.antt"
```

Inspect all changed files in [the manifest](pins/translation.sha256).
When adding modules, include their generated dependencies. Keep all existing
entries unless the reviewed translation no longer emits them. From the
checkout root regenerate the hashes of the existing entries in order.

```sh
manifest="$PWD/pins/translation.sha256"
(cd "$after/export/tree/src" && awk '{print $2}' "$manifest" | xargs sha256sum) > "$after/reviewed.sha256"
diff -u "$manifest" "$after/reviewed.sha256"
```

Check every difference before replacing the manifest and rerunning
`nix run .`. Review the original and new statements when a name changes.

Keep generated trees and logs out of Git. For a separate, intentional
Amaru revision change, follow the [source update procedure](README.md#keep-the-translation-pinned).

## Prove correspondence and submit

A Lean lemma alone establishes a property of the model. To claim agreement
with Rattle, prove the statement in [Bridge.antt](Bridge.antt) using the
regenerated Lean definitions and the actual Rattle contract. Add the name
and reviewed AnTT axiom dependency to [pins/claims.tsv](pins/claims.tsv)
and describe the statement in the README. Both the kernel runner and the
CI artifact use this inventory. Keep theorem filenames unique.

For changed behavior, extend `checks/observe.rs`, `checks/observe.rt` and
`lean/Observe.lean` together. Review sample counts. Run `nix run .` and check
all eighty-five controls in the [README](README.md#prove). An inclusive upper bound must fail Rattle. A coordinated size
error change must pass Rattle and fail the bridge.

Open a PR against [lambdasistemi/amaru-rattle main](https://github.com/lambdasistemi/amaru-rattle/pulls)
using the [PR template](.github/pull_request_template.md). Include the pinned
source link, theorem name, premises, dependencies, verification result and
limits. Distinguish universal statements from sampled Rust comparisons.
Fork PRs skip self-hosted CI. Include local results so maintainers can review
and rerun on a trusted branch. The Amaru team will define upstream feedback.
