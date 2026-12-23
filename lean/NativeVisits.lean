import NativeTree
import NativePrefix

namespace NativeVisits

open NativeTree (Tree Forest run results items)
open NodeSpec.Timelock (Context)

structure Report where
  pass : Bool
  calls : Nat

def enter (invert : Bool) (r : Report) : Report :=
  ⟨bif invert then !r.pass else r.pass, 1 + r.calls⟩

def charge (a b : Report) : Report := ⟨b.pass, a.calls + b.calls⟩

/- Count actual visits. Seeking one failure and negating it implements All. -/
mutual
  def scan (c : Context) : Tree → Report
    | .sig k => ⟨NativeChildren.signedBy (c.keys.contains k), 1⟩
    | .start n => ⟨TimeLeaves.start c.lower n, 1⟩
    | .expire n => ⟨TimeLeaves.expire c.upper n, 1⟩
    | .every xs => enter true (seek c xs false 1)
    | .one xs => enter false (seek c xs true 1)
    | .threshold m xs => enter false (seek c xs true m)
  def seek (c : Context) : Forest → Bool → Nat → Report
    | .nil, _, m => ⟨m == 0, 0⟩
    | .cons _ _, _, 0 => ⟨true, 0⟩
    | .cons t ts, wanted, m+1 =>
      let child := scan c t
      charge child (seek c ts wanted (bif child.pass == wanted then m else m+1))
end

mutual
  def nodes : Tree → Nat
    | .sig _ | .start _ | .expire _ => 1
    | .every xs | .one xs | .threshold _ xs => 1 + total xs
  def total : Forest → Nat
    | .nil => 0
    | .cons t ts => nodes t + total ts
end

def flags (wanted : Bool) (bs : List Bool) := bs.map (· == wanted)

theorem positive (c : Context) (t : Tree) : 1 ≤ (scan c t).calls := by
  cases t <;> simp [scan, enter]

theorem within_size (c : Context) (t : Tree) : (scan c t).calls ≤ nodes t := by
  induction t using Tree.rec
      (motive_2 := fun xs => ∀ w n, (seek c xs w n).calls ≤ total xs) with
  | sig | start | expire => exact Nat.le_refl _
  | every xs ih => exact Nat.add_le_add_left (ih false 1) 1
  | one xs ih => exact Nat.add_le_add_left (ih true 1) 1
  | threshold n xs ih => exact Nat.add_le_add_left (ih true n) 1
  | nil => exact Nat.le_refl _
  | cons t ts ht ih =>
    rename_i w n
    cases n with
    | zero => exact Nat.zero_le _
    | succ n => exact Nat.add_le_add ht (ih w _)

theorem all_dual (bs : List Bool) :
    (!NativeChildren.atLeast 1 (flags false bs)) = NativeChildren.every bs := by
  change (!NativeChildren.one _) = _
  rw [NativeChildren.one_eq, NativeChildren.every_eq]
  induction bs with
  | nil => rfl
  | cons b bs ih => cases b <;> simp_all [flags]

theorem flags_true (bs : List Bool) : flags true bs = bs := by simp [flags]

theorem same_decision (c : Context) (t : Tree) : (scan c t).pass = run c t := by
  induction t using Tree.rec
      (motive_2 := fun xs => ∀ w n, (seek c xs w n).pass =
        NativeChildren.atLeast n (flags w (results c xs))) with
  | sig | start | expire => rfl
  | every xs ih => exact (congrArg Bool.not (ih false 1)).trans (all_dual _)
  | one xs ih => rw [scan, NativeTree.run]; exact (ih true 1).trans (by rw [flags_true]; rfl)
  | threshold n xs ih => rw [scan, NativeTree.run]; exact (ih true n).trans (by rw [flags_true])
  | nil =>
    rename_i w n
    cases n <;> rfl
  | cons t ts ht ih =>
    rename_i w n
    cases n with
    | zero => simp [seek, NativeChildren.threshold_eq]
    | succ n =>
      rw [seek, results]
      simp only [charge, ht, ih, flags, List.map_cons]
      cases h : run c t <;> cases w <;> simp [NativeChildren.threshold_eq]

/-- The subtrees have unequal weights, including those omitted by a short circuit. -/
def costs (c : Context) (xs : Forest) := (items xs).map fun t => (scan c t).calls

def prefixCost (c : Context) (xs : Forest) (k : Nat) := ((costs c xs).take k).sum

theorem exact_cost (c : Context) (xs : Forest) (w : Bool) (n : Nat) :
    (seek c xs w n).calls =
      prefixCost c xs (NativePrefix.examined n (flags w (results c xs))) := by
  induction xs using Forest.rec (motive_1 := fun _ => True) generalizing n with
  | nil => simp [seek, prefixCost, costs, items]
  | cons t ts _ ih =>
    cases n with
    | zero => simp [seek, NativePrefix.empty_quota, prefixCost]
    | succ n =>
      rw [seek, results]
      simp only [charge, same_decision, ih, flags, List.map_cons]
      cases h : run c t <;> cases w <;>
        simp [NativePrefix.skip_failure, NativePrefix.take_success, prefixCost, costs, items]
  | _ => trivial

end NativeVisits
