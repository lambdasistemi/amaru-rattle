import FromRust
import ConwayTree

namespace RustLinks

open NativeRust
open NativeTree (Tree Forest)
open NativeVisits (Report scan seek)
open NodeSpec.Timelock (Context)

mutual
  def asTree : Script → Tree
    | .key k => .sig k
    | .invalidBefore k => .start k
    | .invalidAfter k => .expire k
    | .all xs => .every (forest xs)
    | .any xs => .one (forest xs)
    | .atLeast m xs => .threshold m.toNat (forest xs)
  def forest : Children → Forest
    | .nil => .nil
    | .cons t ts => .cons (asTree t) (forest ts)
end

mutual
  def fits : Script → Prop
    | .key _ | .invalidBefore _ | .invalidAfter _ => True
    | .all xs | .any xs => inRange xs
    | .atLeast m xs => -9223372036854775808 ≤ m ∧ m ≤ 9223372036854775807 ∧ inRange xs
  def inRange : Children → Prop
    | .nil => True
    | .cons t ts => fits t ∧ inRange ts
end

def reports (c : Context) : Forest → List Report
  | .nil => []
  | .cons t ts => scan c t :: reports c ts

theorem all_report (c : Context) (xs : Forest) :
    allOf (reports c xs) = ⟨!(seek c xs false 1).pass, (seek c xs false 1).calls⟩ := by
  induction xs using Forest.rec (motive_1 := fun _ => True) with
  | nil => rfl
  | cons t ts _ ih =>
    rw [reports, allOf, ih, seek]
    cases h : (scan c t).pass <;> cases ts <;> rfl
  | _ => trivial

theorem any_report (c : Context) (xs : Forest) :
    anyOf (reports c xs) = seek c xs true 1 := by
  induction xs using Forest.rec (motive_1 := fun _ => True) with
  | nil => rfl
  | cons t ts _ ih =>
    rw [reports, anyOf, ih, seek]
    cases h : (scan c t).pass <;> cases ts <;> rfl
  | _ => trivial

def compareCount (n : Nat) (b : Pulled) : Report := ⟨b.count == n, b.calls⟩

theorem pull_report (c : Context) (xs : Forest) (n : Nat) :
    compareCount n (pull n (reports c xs)) = seek c xs true n := by
  induction xs using Forest.rec (motive_1 := fun _ => True) generalizing n with
  | nil => cases n <;> rfl
  | cons t ts _ ih =>
    cases n with
    | zero => rfl
    | succ n =>
      cases h : (scan c t).pass
      · rw [seek, reports, pull, h]
        exact congrArg (NativeVisits.charge (scan c t)) (ih (n+1))
      · rw [seek, reports, pull, h]
        simpa [compareCount, NativeVisits.charge] using
          congrArg (NativeVisits.charge (scan c t)) (ih n)
  | _ => trivial

theorem report_eq (c : Context) (t : Script) (ok : fits t) :
    FromRust.eval c t = scan c (asTree t) := by
  induction t using Script.rec
      (motive_2 := fun xs => inRange xs → FromRust.walkChildren c xs = reports c (forest xs)) with
  | key | invalidBefore | invalidAfter => rfl
  | all xs ih => rw [FromRust.eval, asTree, ih ok, all_report]; rfl
  | any xs ih => rw [FromRust.eval, asTree, ih ok, any_report]; rfl
  | atLeast m xs ih =>
    rw [fits] at ok
    rw [FromRust.eval, asTree, ih ok.2.2, NativePrefix.signed_cast m ok.2.1]
    exact congrArg parent (pull_report c (forest xs) m.toNat)
  | nil => rfl
  | cons t ts ht ih =>
    rename_i h
    rw [inRange] at h
    rw [FromRust.walkChildren, forest, reports, ht h.1, ih h.2]

theorem decision_eq (c : Context) (t : Script) (ok : fits t) :
    (FromRust.eval c t).pass = NativeTree.run c (asTree t) := by
  rw [report_eq c t ok, NativeVisits.same_decision]

theorem passes_iff (c : Context) (t : Script) (ok : fits t) :
    (FromRust.eval c t).pass = true ↔ NativeTree.Valid c (asTree t) := by
  rw [decision_eq c t ok, NativeTree.tree_iff]

theorem conway_eq (c : Context) (t : Script) (ok : fits t) :
    (FromRust.eval c t).pass = ConwayTree.evaluate c (asTree t) := by
  rw [decision_eq c t ok, ConwayTree.same]

theorem calls_eq (c : Context) (t : Script) (ok : fits t) :
    (FromRust.eval c t).calls = (scan c (asTree t)).calls := by
  rw [report_eq c t ok]

theorem calls_bound (c : Context) (t : Script) (ok : fits t) :
    1 ≤ (FromRust.eval c t).calls ∧ (FromRust.eval c t).calls ≤ NativeVisits.nodes (asTree t) := by
  rw [calls_eq c t ok]
  exact ⟨NativeVisits.positive c _, NativeVisits.within_size c _⟩

end RustLinks
