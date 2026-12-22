import CardanoStake
import CardanoDeposits

namespace StakeSequence
open NodeSpec NodeSpec.Stake

/-- A rejected first edit stops the sequence. -/
def finish (q r : Nat) : Option (Option Account) → Option (Option Account)
  | none => none
  | some a => edit q a (.retire r)

def close (a : Option Account) (p d q r : Nat) :=
  finish q r (edit p a (.register d))

theorem close_iff (a : Option Account) (p d q r : Nat) (x : Option Account) :
    close a p d q r = some x ↔ a = none ∧ d = p ∧ r = p ∧ x = none := by
  unfold close
  cases h : edit p a (.register d) with
  | none =>
    simp only [finish, reduceCtorEq, false_iff]
    rintro ⟨eq, paid, _, _⟩
    have ok := (register_iff (p := p) (a := a) (d := d) (x := some ⟨p, 0, none⟩)).mpr
      ⟨eq, paid, rfl⟩
    rw [h] at ok
    contradiction
  | some b =>
    obtain ⟨rfl, rfl, rfl⟩ := register_iff.mp h
    simp [finish, retire_iff]

theorem later_price (a : Option Account) (p d q r s : Nat) :
    close a p d q r = close a p d s r := by
  unfold close
  cases edit p a (.register d) with
  | none => rfl
  | some b => exact edit_price s

/-- The other credentials do not change between these two edits. -/
def pot (other : Nat) : Option Account → Nat
  | none => other
  | some a => other + a.deposit

theorem charge_refund (other : Nat) (a b c : Option Account) (p d q r : Nat)
    (created : edit p a (.register d) = some b)
    (removed : edit q b (.retire r) = some c) :
    pot other b - pot other a = d ∧ pot other b - pot other c = r ∧
    d = r ∧ pot other a = pot other c := by
  obtain ⟨rfl, rfl, rfl⟩ := register_iff.mp created
  obtain ⟨old, h, _, eq, rfl⟩ := retire_iff.mp removed
  cases h
  simp [eq, pot]

theorem settled {V O : Type} [DecidableEq V] (ops : Fees.Operations V) (value : O → V)
    (key : O → Bool) (other : Nat) (pre mid post : Transition.State O (Option Account))
    (first last : Transition.Projection V O (Option Account)) (x y : Aligned.Bundle V O)
    (p d q r : Nat) (created : edit p pre.deposits (.register d) = some first.updated)
    (removed : edit q mid.deposits (.retire r) = some last.updated)
    (start : Deposits.step ops value key (pot other) pre first x = some mid)
    (stop : Deposits.step ops value key (pot other) mid last y = some post)
    (ordinary : first.declared = true ∧ last.declared = true) :
    close pre.deposits p d q r = some post.deposits ∧
    pot other mid.deposits - pot other pre.deposits = d ∧
    pot other mid.deposits - pot other post.deposits = r ∧
    d = r ∧ pot other pre.deposits = pot other post.deposits := by
  have a := Deposits.committed ops value key _ start
  have b := Deposits.committed ops value key _ stop
  rw [ordinary.1, ite_eq_left rfl] at a
  rw [ordinary.2, ite_eq_left rfl] at b
  rw [← a] at created
  rw [← b] at removed
  refine ⟨?_, charge_refund other _ _ _ p d q r created removed⟩
  rw [close, created, finish, removed]

end StakeSequence
