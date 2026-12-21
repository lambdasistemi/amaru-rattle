import CardanoCollateral

namespace AmaruCollateral
open NodeSpec.Collateral

/-- Coin is resolved before this predicate. Keys, input presence and asset
    balance are separate facts supplied by the context. -/
def assess (keys present assets : Bool) (inputs : Nat) (returned declared : Option Nat)
    (fee rate : Nat) : Option Nat :=
  let c := netCharge inputs returned
  let ok := keys && present && assets && decide (returned.getD 0 ≤ inputs) &&
    decide (fee * rate ≤ c * 100) && declared.all (· == c)
  if ok then some c else none

theorem assess_iff (keys present assets : Bool) (inputs : Nat) (returned declared : Option Nat)
    (fee rate c : Nat) :
    assess keys present assets inputs returned declared fee rate = some c ↔
      keys = true ∧ present = true ∧ assets = true ∧
        minimumCharge fee rate ≤ c ∧ validCharge inputs returned declared c := by
  rw [minimum_iff]
  simp only [assess, validCharge, Bool.and_eq_true, decide_eq_true_eq]
  cases declared <;> simp [and_assoc, beq_iff_eq, eq_comm (a := c)]
  · intro _ _ _
    constructor
    · rintro ⟨le, bound, rfl⟩
      exact ⟨bound, le, rfl⟩
    · rintro ⟨bound, le, rfl⟩
      exact ⟨le, bound, rfl⟩
  · intro _ _ _
    constructor
    · rintro ⟨le, bound, same, rfl⟩
      exact ⟨bound, le, rfl, same⟩
    · rintro ⟨bound, le, rfl, same⟩
      exact ⟨le, bound, same, rfl⟩

end AmaruCollateral
