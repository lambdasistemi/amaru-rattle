import CardanoTimelock
import NativeChildren
import TimeLeaves

namespace NativeTree

open NodeSpec.Timelock (Context Stronger)

mutual
  inductive Tree where
    | sig : Nat → Tree
    | start : Nat → Tree
    | expire : Nat → Tree
    | every : Forest → Tree
    | one : Forest → Tree
    | threshold : Nat → Forest → Tree
  inductive Forest where
    | nil : Forest
    | cons : Tree → Forest → Forest
end

def items : Forest → List Tree
  | .nil => []
  | .cons t ts => t :: items ts

def pack : List Tree → Forest
  | [] => .nil
  | t :: ts => .cons t (pack ts)

theorem items_pack (xs : List Tree) : items (pack xs) = xs := by
  induction xs with
  | nil => rfl
  | cons t ts ih => simp [pack, items, ih]

mutual
  def run (c : Context) : Tree → Bool
    | .sig k => NativeChildren.signedBy (c.keys.contains k)
    | .start n => TimeLeaves.start c.lower n
    | .expire n => TimeLeaves.expire c.upper n
    | .every xs => NativeChildren.every (results c xs)
    | .one xs => NativeChildren.one (results c xs)
    | .threshold m xs => NativeChildren.atLeast m (results c xs)
  def results (c : Context) : Forest → List Bool
    | .nil => []
    | .cons t ts => run c t :: results c ts
end

theorem results_pack (c : Context) (xs : List Tree) :
    results c (pack xs) = xs.map (run c) := by
  induction xs with
  | nil => rfl
  | cons t ts ih => simp [pack, results, ih]


theorem pack_items (fs : Forest) : pack (items fs) = fs := by
  induction fs using Forest.rec (motive_1 := fun _ => True) with
  | cons _ _ _ ih => simp [pack, items, ih]
  | nil => rfl
  | _ => trivial

theorem results_items (c : Context) (fs : Forest) :
    results c fs = (items fs).map (run c) := by
  rw [← results_pack, pack_items]

inductive Valid (c : Context) : Tree → Prop where
  | sig {k} : k ∈ c.keys → Valid c (.sig k)
  | start {n l} : c.lower = some l → n ≤ l → Valid c (.start n)
  | expire {n u} : c.upper = some u → u ≤ n → Valid c (.expire n)
  | every {xs} : (∀ x ∈ items xs, Valid c x) → Valid c (.every xs)
  | one {xs x} : x ∈ items xs → Valid c x → Valid c (.one xs)
  | threshold {m xs} (ys : List Tree) :
      ys.length = m → ys.Sublist (items xs) → (∀ y ∈ ys, Valid c y) → Valid c (.threshold m xs)

variable {c : Context} {n : Nat}

theorem start_rule : Valid c (.start n) ↔ ∃ l, c.lower = some l ∧ n ≤ l := by
  constructor
  · intro h
    cases h with | start bound ok => exact ⟨_,bound,ok⟩
  · rintro ⟨_,bound,ok⟩
    exact .start bound ok

theorem expire_rule : Valid c (.expire n) ↔ ∃ u, c.upper = some u ∧ u ≤ n := by
  constructor
  · intro h
    cases h with | expire bound ok => exact ⟨_,bound,ok⟩
  · rintro ⟨_,bound,ok⟩
    exact .expire bound ok

variable {k m : Nat} {xs : Forest}

theorem sig_iff : Valid c (.sig k) ↔ k ∈ c.keys := by
  constructor
  · intro h
    cases h with | sig key => exact key
  · exact .sig

theorem every_iff : Valid c (.every xs) ↔ ∀ x ∈ items xs, Valid c x := by
  constructor
  · intro h
    cases h with | every all => exact all
  · exact .every

theorem one_iff : Valid c (.one xs) ↔ ∃ x ∈ items xs, Valid c x := by
  constructor
  · intro h
    cases h with | one mem ok => exact ⟨_, mem, ok⟩
  · rintro ⟨_, mem, ok⟩
    exact .one mem ok

theorem threshold_rule : Valid c (.threshold m xs) ↔
    ∃ ys : List Tree, ys.length = m ∧ ys.Sublist (items xs) ∧ ∀ y ∈ ys, Valid c y := by
  constructor
  · intro h
    cases h with | threshold ys len sub ok => exact ⟨ys, len, sub, ok⟩
  · rintro ⟨ys, len, sub, ok⟩
    exact .threshold ys len sub ok

theorem count_iff {xs : List Tree} (p : Tree → Bool) :
    m ≤ (xs.filter p).length ↔
      ∃ ys : List Tree, ys.length = m ∧ ys.Sublist xs ∧ ∀ y ∈ ys, p y = true := by
  constructor
  · intro enough
    have sub := List.take_sublist m (xs.filter p)
    refine ⟨_, (List.length_take.trans (Nat.min_eq_left enough)),
      sub.trans List.filter_sublist, ?_⟩
    exact fun _ mem => (List.mem_filter.mp (sub.subset mem)).2
  · rintro ⟨ys, rfl, sub, ok⟩
    have le := (sub.filter p).length_le
    rwa [List.filter_eq_self.mpr ok] at le


theorem tree_iff (c : Context) (t : Tree) : run c t = true ↔ Valid c t := by
  induction t using Tree.rec
      (motive_2 := fun xs => ∀ x ∈ items xs, run c x = true ↔ Valid c x) with
  | sig k => rw [run, NativeChildren.signedBy, sig_iff, List.contains_iff_mem]
  | start n => rw [run, start_rule, TimeLeaves.start_iff]
  | expire n => rw [run, expire_rule, TimeLeaves.expire_iff]
  | every xs ih =>
    rw [run, results_items, NativeChildren.every_eq, every_iff, List.all_map, List.all_eq_true]
    exact forall_congr' fun x => forall_congr' fun mem => ih x mem
  | one xs ih =>
    rw [run, results_items, NativeChildren.one_eq, one_iff, List.any_map, List.any_eq_true]
    exact exists_congr fun x => and_congr_right (ih x)
  | threshold m xs ih =>
    rw [run, results_items, NativeChildren.threshold_eq, threshold_rule, decide_eq_true_eq,
      List.filter_map, List.length_map, count_iff]
    exact exists_congr fun ys => and_congr_right fun _ => and_congr_right fun sub =>
      forall_congr' fun y => forall_congr' fun mem => ih y (sub.subset mem)
  | nil _ mem => cases mem
  | cons x xs hx ih y mem =>
    rw [items] at mem
    rcases List.mem_cons.mp mem with rfl | rest
    · exact hx
    · exact ih y rest

theorem threshold_cap (over : (items xs).length < m) :
    run c (.threshold m xs) = false := by
  apply Bool.eq_false_iff.mpr
  rw [ne_eq, tree_iff, threshold_rule]
  rintro ⟨ys, rfl, sub, _⟩
  exact Nat.not_le_of_lt over sub.length_le

theorem threshold_zero (c : Context) (xs : Forest) :
    run c (.threshold 0 xs) = true := by
  simp [run, NativeChildren.threshold_eq]

theorem threshold_duplicate (c : Context) (t : Tree) :
    run c (.threshold 2 (pack [t,t])) = run c t := by
  rw [run, results_pack, NativeChildren.threshold_eq]
  cases h : run c t <;> simp [h]

variable {d : Context} {t : Tree}

theorem valid_stronger (h : Stronger c d) (pass : Valid c t) : Valid d t := by
  induction pass with
  | sig mem => exact .sig (h.1 _ mem)
  | start present ok =>
    obtain ⟨_, bound, le⟩ := h.2.1 _ present
    exact .start bound (Nat.le_trans ok le)
  | expire present ok =>
    obtain ⟨_, bound, le⟩ := h.2.2 _ present
    exact .expire bound (Nat.le_trans le ok)
  | every _ ih => exact .every ih
  | one mem _ ih => exact .one mem ih
  | threshold ys len sub _ ih => exact .threshold ys len sub ih

theorem run_stronger (h : Stronger c d) (pass : run c t = true) : run d t = true :=
  (tree_iff d t).mpr (valid_stronger h ((tree_iff c t).mp pass))

end NativeTree
