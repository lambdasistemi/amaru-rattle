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
2. Keep the model limited to the rule being proved. [Payment.lean](lean/Payment.lean)
   defines interval membership. [AmaruInterval.lean](lean/AmaruInterval.lean)
   models the decoded guards and their order. Preserve existing statements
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
- In [checks/check.sh](checks/check.sh), add the name to the export loop.
  This example uses `propext`, so the expected matching count goes from five
  to six. For an axiom-free proof check its exact output separately.
  For another namespace check its actual qualified name and export file.

## Review a changed export

Run `nix run .` again. A changed Lean export should fail the translation
hash check. Set `after` to that run's printed directory. With both variables
set to absolute paths, inspect the generated differences from the root.
A difference gives `diff` exit status 1.

```sh
diff -u "$before/export/tree/src/Payment.antt" "$after/export/tree/src/Payment.antt"
diff -u "$before/export/tree/src/AmaruInterval.antt" "$after/export/tree/src/AmaruInterval.antt"
```

For the example, expect the new theorem and its imports in `AmaruInterval.antt`
and no change in `Payment.antt`. Only after accounting for every change, run

```sh
(cd "$after/export/tree/src" && sha256sum AmaruInterval.antt Payment.antt) \
  > "$after/reviewed.sha256" && cp "$after/reviewed.sha256" pins/translation.sha256
nix run .
```

Keep generated trees and logs out of Git. For a separate, intentional
Amaru revision change, follow the [source update procedure](README.md#keep-the-translation-pinned).

## Prove correspondence and submit

A Lean lemma alone establishes a property of the model. To claim agreement
with Rattle, prove the statement in [Bridge.antt](Bridge.antt) using the
regenerated Lean definitions and the actual Rattle contract. Add the name
to both `--show` and the extraction loop in [checks/universal.sh](checks/universal.sh),
the artifact copy in [CI](.github/workflows/ci.yml) and the README table.

For changed behavior, extend `checks/observe.rs`, `checks/observe.rt` and
`lean/Observe.lean` together. Review sample counts. Run `nix run .` and check
both controls. An inclusive upper bound must fail Rattle. A coordinated size
error change must pass Rattle and fail the bridge.

Open a PR against [lambdasistemi/amaru-rattle main](https://github.com/lambdasistemi/amaru-rattle/pulls)
using the [PR template](.github/pull_request_template.md). Include the pinned
source link, theorem name, premises, dependencies, verification result and
limits. Distinguish universal statements from sampled Rust comparisons.
Fork PRs skip self-hosted CI. Include local results so maintainers can review
and rerun on a trusted branch. The Amaru team will define upstream feedback.
