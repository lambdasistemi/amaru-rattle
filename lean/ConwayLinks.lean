import TreeCorrespondence
import ConwayTree
import Correspondence

namespace ConwayLinks
open NodeSpec.Timelock TreeCorrespondence

theorem evaluate_eq (c : Context) (t : Script) :
    ConwayTree.evaluate c (encode t) = Conway.nativeEval c t := by
  induction t using Script.rec
      (motive_2 := fun xs => ConwayTree.children c (NativeTree.pack (xs.map encode)) =
        xs.map (Conway.nativeEval c)) with
  | sig | start | expire => simp only [encode, ConwayTree.evaluate, Conway.nativeEval]
  | every xs ih | one xs ih | threshold _ xs ih =>
    simp only [encode, ConwayTree.evaluate, Conway.nativeEval, ih]
  | nil => rfl
  | cons x xs hx ih => simp only [List.map_cons, NativeTree.pack, ConwayTree.children, hx, ih]

theorem witness_guard (c : Context) (need refs supplied : List Nat) (ws : Witnesses) :
    Conway.witnessGuard (· ∈ need) (· ∈ refs) (· ∈ supplied) (· ∈ witnesses ws) Prod.fst
      (fun w => NativeTree.Valid c w.2) ↔
    Conway.witnessGuard (· ∈ need) (· ∈ refs) (· ∈ supplied) (· ∈ ws) Prod.fst
      (fun w => Valid c w.2) := by
  rw [← ConwayTree.witness_iff, check_eq, Conway.witnesses]

end ConwayLinks
