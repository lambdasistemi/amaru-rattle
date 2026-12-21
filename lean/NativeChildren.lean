namespace NativeChildren

def successes : List Bool → Nat
  | [] => 0
  | b :: bs => (if b then 1 else 0) + successes bs

def signedBy (member : Bool) := member
def every (bs : List Bool) := Nat.beq (successes bs) bs.length
def one (bs : List Bool) := Nat.ble 1 (successes bs)
def atLeast (m : Nat) (bs : List Bool) := Nat.ble m (successes bs)

theorem successes_eq (bs : List Bool) : successes bs = (bs.filter id).length := by
  induction bs with
  | nil => rfl
  | cons b bs ih => cases b <;> simp [successes, ih, Nat.add_comm]

theorem every_eq (bs : List Bool) : every bs = bs.all id := by
  apply Bool.eq_iff_iff.mpr
  rw [every, Nat.beq_eq, successes_eq, List.all_eq_true, List.length_filter_eq_length_iff]

theorem one_eq (bs : List Bool) : one bs = bs.any id := by
  apply Bool.eq_iff_iff.mpr
  rw [one, Nat.ble_eq, successes_eq, List.any_eq_true]
  simp [Nat.succ_le_iff, List.length_pos_iff_exists_mem, List.mem_filter]

theorem threshold_eq (m : Nat) (bs : List Bool) :
    atLeast m bs = decide (m ≤ (bs.filter id).length) := by
  apply Bool.eq_iff_iff.mpr
  rw [atLeast, Nat.ble_eq, successes_eq, decide_eq_true_eq]

end NativeChildren
