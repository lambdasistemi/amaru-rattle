import CardanoFees
import AmaruCollateral

namespace AmaruFees
open NodeSpec.Fees

/-- Mirror the branch after minimum-fee calculation, before the fee callback. -/
def validate (minimum paid : Nat) (active keys present balanced : Bool)
    (inputs : Nat) (returned declared : Option Nat) (percent : Nat) : Option Nat :=
  if minimum ≤ paid then
    if active then AmaruCollateral.assess keys present balanced inputs returned declared paid percent
    else some 0
  else none

/-- Counts refer to entries. A present Amaru redeemer set must have an entry.
    The return and full value balance are supplied by the resolved context. -/
def projected {V : Type} [DecidableEq V] (ops : Operations V) (r : Resolved V) (m : Nat) :=
  validate m r.fee (r.redeemerCount != 0) (r.keyLocks.all id) (r.collateralCount != 0)
    (decide (r.inputs = ops.add r.outputs (ops.inject (charge ops r))))
    (ops.coin r.inputs) (some (ops.coin r.outputs)) r.declared r.percent

theorem validate_iff {V : Type} [DecidableEq V] (ops : Operations V) (r : Resolved V) (m c : Nat) :
    projected ops r m = some c ↔
      check ops r m = true ∧ c = (if r.redeemerCount = 0 then 0 else charge ops r) := by
  by_cases h : r.redeemerCount = 0
  · rw [empty_iff ops r m h, ite_eq_left h]
    simp [projected, validate, h, eq_comm (a := c)]
  rw [ite_eq_right h, check_iff]
  simp only [projected, validate, bne_iff_ne, ite_eq_left h]
  by_cases fee : m ≤ r.fee
  · rw [ite_eq_left fee, AmaruCollateral.assess_iff]
    simp only [conditions, fee, true_and, imp_iff_right h, List.all_eq_true, id_eq, bne_iff_ne,
      decide_eq_true_eq, balanced]
    constructor
    · rintro ⟨keys, enough, value, bound, net⟩
      have eq : c = charge ops r := net.2.1
      subst c
      exact ⟨⟨enough, keys, value, bound, net⟩, rfl⟩
    · rintro ⟨⟨enough, keys, value, bound, net⟩, rfl⟩
      exact ⟨keys, enough, value, bound, net⟩
  · simp [fee, conditions]

end AmaruFees
