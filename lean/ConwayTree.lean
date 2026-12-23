import TreeWitnesses
import Bounds
import WitnessGuard

namespace ConwayTree
open NodeSpec.Timelock (Context Coverage)
open NativeTree (Tree Forest Valid Witnesses)

theorem lower_bound (c : Context) (n : Nat) :
    Valid c (.start n) ↔ Conway.Bounds.start n c.lower c.upper := by
  rw [NativeTree.start_rule]
  cases c.lower <;> simp [Conway.Bounds.start]

theorem upper_bound (c : Context) (n : Nat) :
    Valid c (.expire n) ↔ Conway.Bounds.expire n c.lower c.upper := by
  rw [NativeTree.expire_rule]
  cases c.upper <;> simp [Conway.Bounds.expire]

/- Separate the logical evaluator from the native decision functions.
   These equations use the six branches of the generated Conway evaluator. -/
mutual
  def evaluate (c : Context) : Tree → Bool
    | .sig k => c.keys.contains k
    | .start n => c.lower.any (n ≤ ·)
    | .expire n => c.upper.any (· ≤ n)
    | .every xs => (children c xs).all id
    | .one xs => (children c xs).any id
    | .threshold m xs => decide (m ≤ ((children c xs).filter id).length)
  def children (c : Context) : Forest → List Bool
    | .nil => []
    | .cons t ts => evaluate c t :: children c ts
end

theorem same (c : Context) (t : Tree) : NativeTree.run c t = evaluate c t := by
  induction t using Tree.rec
      (motive_2 := fun xs => NativeTree.results c xs = children c xs) with
  | sig | start | expire => rfl
  | every xs ih => rw [NativeTree.run, evaluate, ih, NativeChildren.every_eq]
  | one xs ih => rw [NativeTree.run, evaluate, ih, NativeChildren.one_eq]
  | threshold m xs ih => rw [NativeTree.run, evaluate, ih, NativeChildren.threshold_eq]
  | nil => rfl
  | cons x xs hx ih => rw [NativeTree.results, children, hx, ih]

theorem native_iff (c : Context) (t : Tree) : Valid c t ↔ evaluate c t = true := by
  rw [← same, NativeTree.tree_iff]

theorem witness_iff (c : Context) (need refs supplied : List Nat) (scripts : Witnesses) :
    NativeTree.checkScripts c need refs supplied scripts = true ↔
      Conway.witnessGuard (· ∈ need) (· ∈ refs) (· ∈ supplied) (· ∈ scripts) Prod.fst
        (fun w => Valid c w.2) := by
  simp only [NativeTree.checkScripts_iff, NativeTree.NativeValid, Coverage, Conway.witnessGuard]

end ConwayTree
