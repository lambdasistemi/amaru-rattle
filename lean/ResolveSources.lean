import ResponseLinks

namespace ResolveSources

open FromWitness FromCoverage
open NodeSpec.Timelock (Context Coverage)

theorem last_present (xs : Entries) (k : Nat) :
    (lastAt xs k).isSome = (witnessedKeys xs).contains k := by
  have fold (ys : Entries) (o : Option Provided) :
      (ys.foldl (fun old w => bif k == w.1 then some w.2 else old) o).isSome =
        (o.isSome || (witnessedKeys ys).contains k) := by
    induction ys generalizing o with
    | nil => cases o <;> rfl
    | cons w ws ih =>
      rw [List.foldl_cons, ih, witnessedKeys, witnessedKeys, List.map_cons, List.contains_cons]
      cases he : (k == w.1) <;> cases o <;> rfl
  exact fold xs none

theorem required_reference (need : List Nat) (known : Entries) (k : Nat) (hk : k ∈ need) :
    (referencedKeys need known).contains k = (lastAt known k).isSome := by
  apply Bool.eq_iff_iff.mpr
  rw [List.contains_iff_mem, referencedKeys, List.mem_filter]
  exact ⟨And.right, fun h => ⟨hk, h⟩⟩

theorem reference_wins (need : List Nat) (known direct : Entries) (k : Nat)
    (hk : k ∈ need) (s : Provided) (present : lastAt known k = some s) :
    mergeSources need known direct k = some s := by
  rw [mergeSources, List.contains_iff_mem.mpr hk, present]; rfl

theorem direct_only (need : List Nat) (known direct : Entries) (k : Nat)
    (skip : k ∉ need ∨ lastAt known k = none) :
    mergeSources need known direct k = lastAt direct k := by
  rw [mergeSources]
  cases skip with
  | inl h => rw [Bool.eq_false_iff.mpr (mt List.contains_iff_mem.mp h)]; rfl
  | inr h => rw [h]; cases need.contains k <;> rfl

theorem listed (need : List Nat) (known direct : Entries) :
    ResponseLinks.Listed (mergeSources need known direct) need
      (referencedKeys need known) (witnessedKeys direct) := by
  intro k hk
  rw [required_reference need known k hk, ← last_present, WitnessChecks.available]
  cases he : lastAt known k with
  | none => rw [direct_only need known direct k (.inr he)]; rfl
  | some s => rw [reference_wins need known direct k hk s he]; rfl

theorem merged_verdict (c : Context) (need : List Nat) (known direct : Entries)
    (size : FailureSet.Sized (mergeSources need known direct) need) :
    (validateSources c need known direct).code =
      NativeTree.inspect c need (referencedKeys need known) (witnessedKeys direct)
        (FailureSet.project (mergeSources need known direct) need) :=
  ResponseLinks.projected_eq c _ need _ _ (listed need known direct) size

theorem merged_success (c : Context) (need : List Nat) (known direct : Entries)
    (size : FailureSet.Sized (mergeSources need known direct) need) :
    (validateSources c need known direct).code = 0 ↔
      checkRequired c (mergeSources need known direct) need = none ∧
        Coverage need (referencedKeys need known) (witnessedKeys direct) :=
  ResponseLinks.clean_iff c _ need _ _ (listed need known direct) size

end ResolveSources
