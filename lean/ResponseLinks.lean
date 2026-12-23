import FromCoverage
import FailureSet

namespace ResponseLinks

open FromWitness FromCoverage
open NodeSpec.Timelock (Context Coverage)
open FailureSet (Sized)
open WitnessChecks

/-- Only required hashes are queried. The supplied map has already merged
    direct and reference scripts. -/
def Listed (p : ProvidedAt) (need refs supplied : List Nat) : Prop :=
  ∀ k ∈ need, (p k).isSome = available (refs.contains k) (supplied.contains k)

theorem absent_iff (p : ProvidedAt) (need : List Nat) (k : Nat) :
    k ∈ absentKeys p need ↔ k ∈ need ∧ p k = none := by
  simp [absentKeys]

theorem excess_iff (need refs supplied : List Nat) (k : Nat) :
    k ∈ excessKeys need refs supplied ↔ k ∈ supplied ∧ (k ∉ need ∨ k ∈ refs) := by
  simp [excessKeys]

theorem all_provided (p : ProvidedAt) (need refs supplied : List Nat)
    (ok : Listed p need refs supplied) :
    (absentKeys p need).isEmpty =
      NativeChildren.every (need.map fun k => available (refs.contains k) (supplied.contains k)) := by
  rw [NativeChildren.every_eq]
  induction need with
  | nil => rfl
  | cons k ks ih =>
    have h := ok k (.head _)
    have tail := ih (fun j hj => ok j (.tail _ hj))
    rw [List.map_cons, List.all_cons, id_eq, ← h, ← tail]
    cases hp : p k <;> simp [absentKeys, hp]

theorem all_allowed (need refs supplied : List Nat) :
    (excessKeys need refs supplied).isEmpty =
      NativeChildren.every (supplied.map fun k => allowed (need.contains k) (refs.contains k)) := by
  rw [NativeChildren.every_eq]
  induction supplied with
  | nil => rfl
  | cons k ks ih =>
    rw [List.map_cons, List.all_cons, id_eq, ← ih]
    cases hn : need.contains k <;> cases hr : refs.contains k <;>
      simp only [excessKeys, List.filter_cons, allowed, hn, hr] <;> rfl

theorem symmetric_eq (p : ProvidedAt) (need refs supplied : List Nat)
    (ok : Listed p need refs supplied) :
    (symmetric p need refs supplied).code = first []
      (need.map fun k => available (refs.contains k) (supplied.contains k))
      (supplied.map fun k => allowed (need.contains k) (refs.contains k)) := by
  unfold symmetric first
  dsimp only
  rw [← all_provided p need refs supplied ok, ← all_allowed]
  cases (absentKeys p need).isEmpty <;> cases (excessKeys need refs supplied).isEmpty <;> rfl

theorem priority (c : Context) (p : ProvidedAt) (need refs supplied : List Nat)
    (ok : Listed p need refs supplied) :
    (checkSources c p need refs supplied).code = FailureSet.diagnose c p need refs supplied := by
  unfold checkSources FailureSet.diagnose
  cases checkRequired c p need with
  | none => exact symmetric_eq p need refs supplied ok
  | some => rfl

theorem projected_eq (c : Context) (p : ProvidedAt) (need refs supplied : List Nat)
    (ok : Listed p need refs supplied) (size : Sized p need) :
    (checkSources c p need refs supplied).code =
      NativeTree.inspect c need refs supplied (FailureSet.project p need) := by
  rw [priority c p need refs supplied ok, FailureSet.diagnostic_eq c p need refs supplied size]

theorem clean_iff (c : Context) (p : ProvidedAt) (need refs supplied : List Nat)
    (ok : Listed p need refs supplied) (size : Sized p need) :
    (checkSources c p need refs supplied).code = 0 ↔
      checkRequired c p need = none ∧ Coverage need refs supplied := by
  rw [priority c p need refs supplied ok, FailureSet.coverage_iff c p need refs supplied size]

theorem native_payload (c : Context) (p : ProvidedAt) (need refs supplied : List Nat)
    (bad : List Nat) (err : checkRequired c p need = some bad) :
    checkSources c p need refs supplied = ⟨1, bad⟩ := by
  rw [checkSources, err]

theorem missing_payload (c : Context) (p : ProvidedAt) (need refs supplied : List Nat)
    (valid : checkRequired c p need = none) (missing : absentKeys p need ≠ []) :
    checkSources c p need refs supplied = ⟨2, absentKeys p need⟩ := by
  rw [checkSources, valid]
  change symmetric p need refs supplied = _
  unfold symmetric
  cases h : absentKeys p need with
  | nil => exact False.elim (missing h)
  | cons => rfl

theorem extra_payload (c : Context) (p : ProvidedAt) (need refs supplied : List Nat)
    (valid : checkRequired c p need = none) (complete : absentKeys p need = [])
    (extra : excessKeys need refs supplied ≠ []) :
    checkSources c p need refs supplied = ⟨3, excessKeys need refs supplied⟩ := by
  rw [checkSources, valid]
  change symmetric p need refs supplied = _
  unfold symmetric
  rw [complete]
  cases h : excessKeys need refs supplied with
  | nil => exact False.elim (extra h)
  | cons => rfl

theorem no_payload (c : Context) (p : ProvidedAt) (need refs supplied : List Nat)
    (valid : checkRequired c p need = none) (complete : absentKeys p need = [])
    (exactKeys : excessKeys need refs supplied = []) :
    checkSources c p need refs supplied = ⟨0, []⟩ := by
  rw [checkSources, valid]
  change symmetric p need refs supplied = _
  rw [symmetric, complete, exactKeys]
  rfl

end ResponseLinks
