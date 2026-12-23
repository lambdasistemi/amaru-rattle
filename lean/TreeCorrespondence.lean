import TreeWitnesses
import WitnessLinks

/- The original nested inductive stays on the Lean side of the translator.
   Prove an isomorphism before using a translated result on a shared script. -/
namespace TreeCorrespondence
open NodeSpec.Timelock
open NativeTree (Tree Forest items pack)

def encode : Script → Tree
  | .sig k => .sig k
  | .start n => .start n
  | .expire n => .expire n
  | .every xs => .every (pack (xs.map encode))
  | .one xs => .one (pack (xs.map encode))
  | .threshold m xs => .threshold m (pack (xs.map encode))

mutual
  def decode : Tree → Script
    | .sig k => .sig k
    | .start n => .start n
    | .expire n => .expire n
    | .every xs => .every (children xs)
    | .one xs => .one (children xs)
    | .threshold m xs => .threshold m (children xs)
  def children : Forest → List Script
    | .nil => []
    | .cons t ts => decode t :: children ts
end

theorem decode_encode (t : Script) : decode (encode t) = t := by
  induction t using Script.rec
      (motive_2 := fun xs => children (pack (xs.map encode)) = xs) with
  | sig | start | expire => simp [encode, decode]
  | every xs ih | one xs ih | threshold _ xs ih => simp [encode, decode, ih]
  | nil => rfl
  | cons x xs hx ih => simp [pack, children, hx, ih]

theorem encode_decode (t : Tree) : encode (decode t) = t := by
  induction t using Tree.rec
      (motive_2 := fun xs => pack ((children xs).map encode) = xs) with
  | sig | start | expire => simp [decode, encode]
  | every xs ih | one xs ih | threshold _ xs ih => simp [decode, encode, ih]
  | nil => rfl
  | cons x xs hx ih => simp [children, pack, hx, ih]

theorem run_encode (c : Context) (t : Script) :
    NativeTree.run c (encode t) = NativeLinks.run c t := by
  induction t using Script.rec
      (motive_2 := fun xs => NativeTree.results c (pack (xs.map encode)) =
        xs.map (NativeLinks.run c)) with
  | sig | start | expire => simp [encode, NativeTree.run, NativeLinks.run]
  | every xs ih | one xs ih | threshold _ xs ih =>
    simp [encode, NativeTree.run, NativeLinks.run, ih]
  | nil => rfl
  | cons x xs hx ih => simp [pack, NativeTree.results, hx, ih]

theorem eval_eq (c : Context) (t : Script) : NativeTree.run c (encode t) = eval c t :=
  (run_encode c t).trans (NativeLinks.run_eval c t)

theorem valid_iff (c : Context) (t : Script) :
    NativeTree.Valid c (encode t) ↔ Valid c t := by
  rw [← NativeTree.tree_iff, eval_eq, eval_iff]

def witnesses (ws : Witnesses) : NativeTree.Witnesses :=
  ws.map fun w => (w.1, encode w.2)

theorem check_eq (c : Context) (need refs supplied : List Nat) (ws : Witnesses) :
    NativeTree.checkScripts c need refs supplied (witnesses ws) =
      checkScripts c need refs supplied ws := by
  simp only [NativeTree.checkScripts, checkScripts, witnesses, List.all_map, Function.comp_def,
    eval_eq]

theorem authorize_eq (c : Context) (need : List Nat) (ws : Witnesses) :
    NativeTree.authorize c need (witnesses ws) = authorize c need ws := by
  simp only [NativeTree.authorize, authorize, witnesses, List.all_map, List.map_map,
    Function.comp_def, eval_eq]

theorem inspect_eq (c : Context) (need refs supplied : List Nat) (ws : Witnesses) :
    NativeTree.inspect c need refs supplied (witnesses ws) =
      WitnessLinks.inspect c need refs supplied ws := by
  simp only [NativeTree.inspect, WitnessLinks.inspect, witnesses, List.map_map,
    Function.comp_def, run_encode]

/-- Transport an arbitrary predicate on scripts, preserving the number of occurrences. -/
theorem filtered_count (p : Script → Bool) (xs : List Script) :
    ((xs.map encode).filter (p ∘ decode)).length = (xs.filter p).length := by
  induction xs with
  | nil => rfl
  | cons t ts ih =>
    cases h : p t <;> simp [h, decode_encode, ih]

theorem selected_sublist (p : Script → Bool) (m : Nat) (xs : List Script) :
    (∃ ys : List Tree, ys.length = m ∧ ys.Sublist (xs.map encode) ∧
        ∀ y ∈ ys, (p ∘ decode) y = true) ↔
    (∃ ys : List Script, ys.length = m ∧ ys.Sublist xs ∧ ∀ y ∈ ys, p y = true) := by
  rw [← NativeTree.count_iff, ← count_iff, filtered_count]

theorem needed_iff (c : Context) (need : List Nat) (ws : Witnesses) :
    NativeTree.NativeValid c need (witnesses ws) ↔ NativeValid c need ws := by
  simp only [NativeTree.NativeValid, NativeValid, witnesses, List.forall_mem_map, valid_iff]

theorem policies_iff (c : Context) (need : List Nat) (ws : Witnesses) :
    NativeTree.Policies c need (witnesses ws) ↔ Policies c need ws := by
  rw [← NativeTree.authorize_iff, authorize_eq, authorize_iff]

theorem labels (ws : Witnesses) : (witnesses ws).map Prod.fst = ws.map Prod.fst := by
  simp only [witnesses, List.map_map, Function.comp_def]

end TreeCorrespondence
