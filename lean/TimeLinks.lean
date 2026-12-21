import TimeLeaves
import CardanoTimelock
open NodeSpec.Timelock

theorem start_eval (c : Context) (n : Nat) :
    TimeLeaves.start c.lower n = eval c (.start n) := by
  simp [eval, TimeLeaves.start]

theorem expire_eval (c : Context) (n : Nat) :
    TimeLeaves.expire c.upper n = eval c (.expire n) := by
  simp [eval, TimeLeaves.expire]

theorem start_valid (c : Context) (n : Nat) :
    TimeLeaves.start c.lower n = true ↔ Valid c (.start n) :=
  (TimeLeaves.start_iff _ _).trans start_iff.symm

theorem expire_valid (c : Context) (n : Nat) :
    TimeLeaves.expire c.upper n = true ↔ Valid c (.expire n) :=
  (TimeLeaves.expire_iff _ _).trans expire_iff.symm
