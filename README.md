# Amaru ledger rules in Rattle

[![CI](https://github.com/lambdasistemi/amaru-rattle/actions/workflows/ci.yml/badge.svg)](https://github.com/lambdasistemi/amaru-rattle/actions/workflows/ci.yml)

This project translates selected [Amaru](https://github.com/pragma-org/amaru)
rules into Rattle and proves that their contracts agree with a Lean model.
The [shared Cardano model](https://github.com/lambdasistemi/cardano-lean/tree/fe44236e44fc648e14a41d5a4baa156dd732f0e1)
supplies the projected Conway UTXO transition, native-script and stake account rules. Its
[Conway proofs](https://github.com/lambdasistemi/cardano-lean/tree/fe44236e44fc648e14a41d5a4baa156dd732f0e1#correspondence-with-the-conway-specification)
check the covered rules against the pinned Agda specification. The shared
project checks that step separately. This repository
owns the Amaru adapters, guard order, error codes, Rattle contracts and
their proofs. [Milestone 1](M1.md) covers native-script start and expiry.
[Milestone 2](M2.md) covers stake registration and refunds.
[Milestone 3](M3.md) covers voting with and without registration.
[Milestone 4](M4.md) covers collateral calculation and returns.
[Milestone 5](M5.md) covers minimum fees and conditional collateral.
[Milestone 6](M6.md) composes all six native-script constructors.
[Milestone 7](M7.md) checks native validity and exact script coverage.
[Milestone 8](M8.md) covers output costs, value size and Conway preflight.
[Milestone 9](M9.md) covers treasury declarations and resource limits.
[Milestone 10](M10.md) links input resolution and six decision groups to thirteen Conway UTXO premises.
[Milestone 11](M11.md) covers the remaining premises and selects the ordinary or collateral state.
[Milestone 12](M12.md) resolves input membership and proves lookups in the resulting UTXO.
[Milestone 13](M13.md) proves post-state selection and lookups from a common set of output records.

[Funding](M14.md) and [sequences](M15.md) connect input balances and prefix
lookups to the ledger. [Stake edits](M16.md), [pools](M17.md),
[proposals](M18.md) and [batches](M19.md) cover deposit updates and
accounting over successive settlements.
[Receipts](M20.md) and [deposit totals](M21.md) link the projected sums
to successful runs. [Nested scripts](M22.md) connect every finite tree
to the Rattle decisions. [The proof map](M23.md) tracks all 177 shared
declarations, including the six assumptions retrieved from structures.
[Short-circuit evaluation](M24.md) checks the first sufficient prefix.
[The recursive evaluator](M25.md) counts the subtrees entered before it stops.
[Source translation](M26.md) generates the six branches directly from
the pinned Rust tokens and proves the decision and visit count for every
finite decoded tree with signed 64-bit thresholds.
[Native failures](M27.md) identifies every failing required hash.
[Error priority](M28.md) takes the first failure and its payload.
[Source resolution](M29.md) starts the proof with separate reference
and direct collections.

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

## Compile a local observer

To run your own examples against the pinned Rattle library, put a
`main` function in a local `.rt` file. [The example](examples/deposits.rt)
skips a collateral registration, records the first ordinary price and
preserves it when the price changes.

```sh
nix run .#compile-observer -- examples/deposits.rt ./deposits
./deposits
```

The expected output is `Some(9) Some(9) 21`. From another repository,
replace `.#compile-observer` with
`github:lambdasistemi/amaru-rattle/<commit>#compile-observer`, using
the full commit ID. Both paths are relative to the calling directory.
The compiler reads your observer locally after Nix builds the tool.
Run only observers you trust. This runtime build uses `--unproved`.
Use `nix run .` to verify the contracts and correspondence separately.

## Translate

See the [original phase-one guards](https://github.com/pragma-org/amaru/blob/b9229d7e70f03a01a3b6a859d02bb32eb765524f/crates/amaru-ledger/src/rules/transaction/phase_one/mod.rs#L388-L404) and [interval predicate](https://github.com/pragma-org/amaru/blob/b9229d7e70f03a01a3b6a859d02bb32eb765524f/crates/amaru-kernel/src/cardano/validity_interval.rs#L66-L73) at the initial revision.

The [source manifest](pins/amaru.json) identifies the exact Amaru commit and
hashes seventeen Rust files. Both transaction paths check these three guards in order.
A successful preflight means **continue to metadata validation**.

| Order | Rule | Continue when | First failure code |
| --- | --- | --- | --- |
| 1 | Network | The transaction omits the tag or supplies the expected network | 1 |
| 2 | Transaction size | The byte length is at most the protocol limit | 2 |
| 3 | Validity interval | The slot meets the inclusive lower and exclusive upper bounds, when present | 3 |

Code 0 means all three checks passed. These codes belong to the translation.
For example, slot 42 is outside the interval [20, 42). If the transaction is
also too large, the result is 2. A wrong network takes precedence over both.

[The Lean interval rule](https://github.com/lambdasistemi/cardano-lean/blob/fe44236e44fc648e14a41d5a4baa156dd732f0e1/lean/CardanoInterval.lean) contains just the membership test,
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

Stake checks operate on one effective account. Explicit registration requires
an absent credential and exactly the protocol deposit. Deregistration requires
a registered account, zero rewards and the refund recorded in that account.
[M2](M2.md) explains how the Rust observer obtains the account after earlier
in-block changes and how the proofs handle legacy deposits.

For Abstain or No Confidence, delegation requires an existing account.
Combined registration requires an absent account and the exact deposit.
[M3](M3.md) explains why the certificate tag still matters at a zero price.

[Collateral](M4.md) uses the resolved coin total, optional return and declared
total. Three separate facts describe key locks, input presence and asset balance.

## Prove

[Rattle](rattle/src/lib.rt) proves its 41 total functions satisfy their
[contracts](rattle/specs/Lib.antt). [Bridge.antt](Bridge.antt) imports those
same definitions and the regenerated Lean modules. Two AnTT kernels check
the correspondence for every representable input.

| Checked statement | Meaning |
| --- | --- |
| `required-agrees`, `required-iff` | Select required native scripts and compare their check plus coverage with the Rattle verdict. |
| `response-agrees` | The generated diagnostic has the Rattle code when the provided map matches the declared sources on required keys. |
| `merged-agrees`, `merged-iff` | Build that map, prove the condition, recover the Rattle verdict and characterize success. |
| `source-agrees`, `source-valid-iff`, `source-visits` | On every decoded tree with signed 64-bit thresholds, the generated evaluator agrees with the Rattle composition, the validity relation and the short-circuit count. |
| `short-agrees`, `visit-cost-agrees` | Preserve the decision under short-circuit evaluation and compute the exact number of calls from child costs and the verified prefix. |
| `filter-take-agrees`, `examined-agrees` | Compare threshold acceptance and the exact number of child positions examined. |
| `tree-agrees`, `tree-valid-iff` | Compose all six operations on every tree and characterize exactly when it passes. |
| `inspection-agrees`, `inspection-valid-iff` | Preserve the first witness error and characterize success over resolved sources. |
| `conway-interval-iff` | Compare Rattle membership with the interval equation rendered from Agda. |
| `conway-tree-agrees`, `conway-witness-iff` | Connect the composed operations to Conway evaluation and witness coverage. |
| `interval-agrees` | Rattle and Lean compute the same membership boolean. |
| `includes-iff` | Membership holds exactly when the inductive interval rule holds. |
| `preflight-agrees` | The first outcome agrees with Lean for all combinations of inputs. |
| `start-agrees` | Rattle and Lean agree on the start lock for every optional lower endpoint. |
| `expire-agrees` | Rattle and Lean agree on expiry for every optional upper endpoint. |
| `register-agrees` | Accept exactly the fresh, correctly priced registration and return the new account. |
| `retire-agrees` | Compare removal with the full Lean edit, including the distinction between rejection and removal. |
| `delegate-agrees` | Overwrite the vote on an existing account, preserving rewards and deposit. |
| `join-vote-agrees` | Set the vote when registering at the current price. |
| `minimum-agrees` | Round the required collateral up to whole lovelace. |
| `covered-agrees`, `covered-iff` | Decide the scaled inequality and characterize it by the minimum. |
| `collateral-agrees` | Return the same optional net charge as Lean. |
| `size-fee-agrees` | Widen the operands before evaluating the linear fee. |
| `pays-size-fee-iff` | Decide fee sufficiency at a linear minimum without redeemers. |
| `fees-agree` | Check the supplied minimum first and return the conditional charge. |
| `signature-agrees` | Preserve the supplied key membership decision. |
| `successes-agree` | Count successful positions in an arbitrary child list. |
| `every-agrees`, `any-agrees` | Decide conjunction and disjunction including empty lists. |
| `at-least-agrees` | Accept exactly when enough positions succeed. |
| `native-ok-agrees` | Check validity only for a needed native script. |
| `available-agrees`, `allowed-agrees` | Cover needs and exclude extra direct witnesses. |
| `witness-agrees` | Report the first failing witness category in Amaru order. |
| `output-minimum-agrees` | Apply the fixed overhead before multiplying by the price. |
| `output-code-agrees` | Check coin before value size and return the same diagnostic. |
| `preflight-conway-iff` | Equate zero with the conjunction of the three shared guards. |
| `treasury-agrees` | Allow omission and check every supplied treasury amount. |
| `resources-agree` | Require all three inclusive resource limits. |
| `input-guard-agrees` | Require spending, membership and an inclusive distinct count limit. |
| `resolved-agrees` | Combine input, fee, preflight, treasury, resource and output results. |
| `address-agrees` | Check network and optional attribute size. |
| `ready-agrees` | Combine the earlier predicates with address, withdrawal and value conditions. |
| `post-path-agrees` | Select refusal, ordinary or collateral settlement. |
| `update-entry-agrees` | Preserve a survivor and permit replacement of a spent entry. |
| `post-entry-agrees` | Separate refusal, successful absence and successful presence. |
| `post-state-agrees` | Equate the Rattle branch selection with the guarded shared UTXOS step. |
| `aligned-lookup-agrees` | Compare Rattle's nested result with any lookup in the aligned Lean transition. |
| `balance-agrees` | Sum all amounts in a widened accumulator. |
| `spending-agrees` | Recover spent coin from the spending restriction. |
| `collateral-inputs-agree` | Recover input coin from the collateral restriction. |
| `prefix-lookup-agrees` | Read the intermediate UTxO after any successful prefix. |
| `close-fresh-agrees` | Compose a registration and retirement under any later price. |
| `pool-charge-agrees` | Charge only when both pool views are absent. |
| `pool-holding-agrees` | Keep the prior deposit when present. |
| `pool-update-agrees` | Recover the resulting pool lookup for any list containing its registration. |
| `proposal-charge-agrees` | Sum the increases in all proposal deposits for this transaction. |
| `pool-step-agrees` | Apply an observed pool registration only on ordinary settlement. |
| `batch-update-agrees` | Compare the selected entry with the deposit book at any batch step. |
| `sequence-receipt-agrees` | On every accepted sequence the [receipt sum](M20.md) equals the fee increase. |
| `batch-receipt-agrees` | Apply that result to a batch with computed deposit candidates. |
| `deposit-total-agrees` | [Count each live purpose once](M21.md) from any covering key list. |

[The inventory](pins/claims.tsv) includes 72 bridge statements and
310 translated Lean declarations. Sixteen bridges and two Lean results
report no axioms. The other 364 report excluded middle. CI checks the
dependencies of each named claim. The wider export uses choice and
native natural-number evaluation. The result depends on the Rattle
frontend and the Lean translation.

**What remains empirical.** The [Rust comparison](checks/observe.rs) runs
18,816 preflight cases, 588 time decisions, [16,848 stake edits](M2.md),
[18,144 vote edits](M3.md), [16,464 collateral checks](M4.md), [43,224 fee comparisons](M5.md),
[1,397 native-script rows](M6.md), [2,304 mixed trees with visit counts](M25.md), [32,768 witness rows with failure sets](M29.md), [4,096 output rows](M8.md),
[294 treasury and 729 resource cases](M9.md) and [768 input cases](M10.md) against extracted Amaru
functions with adapters. Another 240 cases check the combined decision alone.
[M11](M11.md) tests network and balance guards and adds 232 adapter rows.
[M12](M12.md) adds 1,280 post-state lookup combinations. [M14](M14.md) checks 1,344 funding cases.
[M16](M16.md) checks 2,592 pairs of stake edits.
[M17](M17.md) checks 144 pairs of pool registrations.
[M18](M18.md) checks 48 candidate proposal charges.
[M19](M19.md) checks 432 two-step pool histories.
The comparison also compiles the Rattle function bodies with Rust after removing the annotations
and compares the error payloads. These comparisons do not prove equivalence
to the original Rust node, its decoding, or a linked binary.

Eighty-five controls check the proof boundary. Changing the upper bound to inclusive
must fail the Rattle proof. Changing the size error code in both the program
and its contract must pass Rattle and fail the Lean correspondence proof.
[M1](M1.md) describes the two native-script controls. [M2](M2.md) covers
the three registration and refund controls. [M3](M3.md) adds two vote controls.
[M4](M4.md) adds three collateral controls. [M5](M5.md) adds three fee controls.
[M6](M6.md) adds three native-script controls. [M7](M7.md) adds three witness controls.
[M8](M8.md) adds three output controls. [M9](M9.md) adds two resource controls and one treasury control.
[M10](M10.md) covers three controls on input resolution and composition.
[M11](M11.md) adds three controls on the remaining guards and branch selection.
[M12](M12.md) adds three lookup controls. [M13](M13.md) changes two arguments in the state claims.
[M14](M14.md) changes the sum and each of the two input selectors.
[M15](M15.md) substitutes a stale UTxO in the prefix lookup. It also covers
deposit accounting and the two conditional coin conservation proofs.
[M16](M16.md) replaces the refund with each of the two prices.
[M17](M17.md) tests three changes to pool charges and holdings.
[M18](M18.md) changes the proposal formula and its price field.
[M19](M19.md) tests collateral preservation and the branch selector.
[M20](M20.md) checks both fee differences with arbitrary opening pots.
[M21](M21.md) requires the full deposit total even with repeated keys.

[M22](M22.md) checks child selection, truth polarity and two witness changes.
[M23](M23.md) checks the endpoints, recursive result and required keys.

[M24](M24.md) changes two loop decisions and two prefix claims.
[M25](M25.md) changes the stopping decision and adds an extra child.
[M26](M26.md) changes seven source operations and three correspondence statements.
[M27](M27.md), [M28](M28.md) and [M29](M29.md) check three more Rust
changes and five statements about the diagnosis and its sources.

## Keep the translation pinned

[flake.lock](flake.lock) fixes the verifier toolchain and shared model. [The translation hashes](pins/translation.sha256)
fix the generated Lean-to-AnTT modules. Verification regenerates all 80 pinned files and
fails on any drift. Review the generated modules before changing those hashes.
The [claim inventory](pins/claims.tsv) fixes each qualified theorem name and
its allowed axiom dependency. CI rechecks the same list when it packages
the verified statements.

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

The [time](M1.md#review-note-for-amaru), [stake](M2.md#review-note-for-amaru), [vote](M3.md#review-note-for-amaru), [collateral](M4.md#review-note-for-amaru), [fee](M5.md#review-note-for-amaru), [native-script](M6.md#review-note-for-amaru), [witness](M7.md#review-note-for-amaru), [output](M8.md#review-note-for-amaru), [treasury and resources](M9.md#review-note-for-amaru), [input resolution](M10.md#review-note-for-amaru), [settlement](M11.md#review-note-for-amaru), [lookup](M12.md#review-note-for-amaru), [alignment](M13.md#review-note-for-amaru), [input balances](M14.md#review-note-for-amaru), [sequences](M15.md#review-note-for-amaru), [stake edit pairs](M16.md#review-note-for-amaru), [pool registrations](M17.md#review-note-for-amaru), [proposal deposits](M18.md#review-note-for-amaru) [batches](M19.md#review-note-for-amaru) [fee receipts](M20.md#review-note-for-amaru) and [deposit totals](M21.md#review-note-for-amaru) notes record the precise claims.
The Amaru team will define how it wants to receive and use these results.
The source manifest, executable comparison, proof statements and limitations
are available for that discussion. No upstream change is implied.

## Source credit

The predicates are adapted from Amaru, copyright 2024–2026 PRAGMA, under the
[Apache License 2.0](LICENSES/Amaru-Apache-2.0.txt). This translation separates
the three checks from the ledger context and introduces explicit result codes.
