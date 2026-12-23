import NativeChildren

namespace NativePrefix

/-- Count the original positions inspected, including all intervening failures. -/
def examined : Nat → List Bool → Nat
  | _, [] => 0
  | m, b :: bs => bif m == 0 then 0 else
      1 + examined (bif b then m - 1 else m) bs

def hits (bs : List Bool) := (bs.filter id).length

theorem empty_quota (bs : List Bool) : examined 0 bs = 0 := by
  cases bs <;> rfl

theorem skip_failure (m : Nat) (bs : List Bool) :
    examined (m+1) (false :: bs) = (examined (m+1) bs).succ := by
  change 1 + examined (m+1) bs = _
  rw [Nat.one_add]

theorem take_success (m : Nat) (bs : List Bool) :
    examined (m+1) (true :: bs) = (examined m bs).succ := by
  change 1 + examined m bs = _
  rw [Nat.one_add]

theorem bounded (m : Nat) (bs : List Bool) : examined m bs ≤ bs.length := by
  induction bs generalizing m with
  | nil => exact Nat.le_refl _
  | cons b bs ih =>
    cases m with
    | zero => rw [empty_quota]; exact Nat.zero_le _
    | succ m =>
      cases b
      · rw [skip_failure]; exact Nat.succ_le_succ (ih _)
      · rw [take_success]; exact Nat.succ_le_succ (ih _)

theorem hit_limit (m : Nat) (bs : List Bool) :
    hits (bs.take (examined m bs)) = min m (hits bs) := by
  induction bs generalizing m with
  | nil => simp [examined, hits]
  | cons b bs ih =>
    cases m with
    | zero => simp [hits, empty_quota]
    | succ m =>
      cases b
      · simpa [hits, skip_failure] using ih (m+1)
      · simpa [hits, take_success, Nat.succ_min_succ] using congrArg Nat.succ (ih m)

theorem first_sufficient (m k : Nat) (bs : List Bool) :
    m ≤ hits (bs.take k) ↔ m ≤ hits bs ∧ examined m bs ≤ k := by
  induction bs generalizing m k with
  | nil => simp [examined]
  | cons b bs ih =>
    cases m with
    | zero => simp [empty_quota]
    | succ m =>
      cases k with
      | zero => cases b <;> simp [hits, skip_failure, take_success]
      | succ k =>
        cases b
        · simpa [hits, skip_failure] using ih (m+1) k
        · simpa [hits, take_success] using ih m k

theorem exhausted (m : Nat) (bs : List Bool) (short : hits bs < m) :
    examined m bs = bs.length := by
  induction bs generalizing m with
  | nil => rfl
  | cons b bs ih =>
    cases m with
    | zero => exact False.elim (Nat.not_lt_zero _ short)
    | succ m =>
      cases b
      · simp [skip_failure, ih (m+1) (by simpa [hits] using short)]
      · simp [take_success, ih m (by simpa [hits] using short)]

/-- Boolean returned by the Rust filter/take/count expression after clamping. -/
def accepted (m : Nat) (bs : List Bool) : Bool := decide (((bs.filter id).take m).length = m)

theorem decision (m : Nat) (bs : List Bool) :
    NativeChildren.atLeast m bs = accepted m bs := by
  apply Bool.eq_iff_iff.mpr
  rw [NativeChildren.threshold_eq, accepted, decide_eq_true_eq, decide_eq_true_eq, List.length_take]
  exact ⟨Nat.min_eq_left, fun h => h ▸ Nat.min_le_right m _⟩

theorem suffix_irrelevant (m : Nat) (bs tail : List Bool) (enough : m ≤ hits bs) :
    examined m (bs ++ tail) = examined m bs ∧
    accepted m (bs ++ tail) = accepted m bs := by
  have monotone : m ≤ hits (bs ++ tail) := by
    simp only [hits, List.filter_append, List.length_append]
    exact Nat.le_trans enough (Nat.le_add_right _ _)
  have cut (k : Nat) (h : k ≤ bs.length) :
      examined m (bs ++ tail) ≤ k ↔ examined m bs ≤ k := by
    have eq := List.take_append_of_le_length (l₁ := bs) (l₂ := tail) h
    have same := congrArg (fun xs => m ≤ hits xs) eq
    simpa only [first_sufficient, monotone, enough, true_and] using Iff.of_eq same
  have small := (cut _ (bounded m bs)).mpr (Nat.le_refl _)
  constructor
  · exact Nat.le_antisymm small
      ((cut _ (Nat.le_trans small (bounded m bs))).mp (Nat.le_refl _))
  · rw [← decision, ← decision, NativeChildren.threshold_eq, NativeChildren.threshold_eq]
    exact (decide_eq_true monotone).trans (decide_eq_true enough).symm

/-- For an i64 argument on the 64-bit target the nonnegative cast loses no bits. -/
theorem signed_cast (n : Int) (upper : n ≤ 9223372036854775807) :
    (max n 0).toNat % 18446744073709551616 = n.toNat := by
  rw [Nat.mod_eq_of_lt (by omega)]
  omega

end NativePrefix
