import TreeFold
import TreeWitnesses

namespace WitnessFold
open NodeSpec.Timelock (Context)
open NativeTree (Tree Witnesses)

structure Checks where
  evaluate : Context → Tree → Bool
  needed : Bool → Bool → Bool
  available : Bool → Bool → Bool
  allowed : Bool → Bool → Bool
  resolve : List Bool → List Bool → List Bool → Nat

/-- All script sources are already resolved. Only direct witnesses are in supplied. -/
def verdict (f : Checks) (c : Context) (need refs supplied : List Nat) (scripts : Witnesses) :=
  f.resolve
    (scripts.map (fun w => f.needed (need.contains w.1) (f.evaluate c w.2)))
    (need.map (fun k => f.available (refs.contains k) (supplied.contains k)))
    (supplied.map (fun k => f.allowed (need.contains k) (refs.contains k)))

theorem verdict_eq (f : Checks)
    (evaluate : ∀ c t, f.evaluate c t = NativeTree.run c t)
    (needed : ∀ n p, f.needed n p = WitnessChecks.nativeOK n p)
    (available : ∀ r w, f.available r w = WitnessChecks.available r w)
    (allowed : ∀ n r, f.allowed n r = WitnessChecks.allowed n r)
    (resolve : ∀ v a w, f.resolve v a w = WitnessChecks.first v a w)
    (c : Context) (need refs supplied : List Nat) (scripts : Witnesses) :
    verdict f c need refs supplied scripts = NativeTree.inspect c need refs supplied scripts := by
  simp only [verdict, NativeTree.inspect, evaluate, needed, available, allowed, resolve]

end WitnessFold
