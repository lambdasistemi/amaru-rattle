import NativeChildren

namespace ResolvedInputs

def guard (present : Bool) (domain : List Bool) (distinct limit : Nat) : Bool :=
  present && (NativeChildren.every domain && Nat.ble distinct limit)

theorem guard_iff (present : Bool) (domain : List Bool) (distinct limit : Nat) :
    guard present domain distinct limit = true ↔
      present = true ∧ (∀ b ∈ domain, b = true) ∧ distinct ≤ limit := by
  simp only [guard, NativeChildren.every_eq, Bool.and_eq_true, List.all_eq_true, id_eq, Nat.ble_eq]

def resolved (inputs : Bool) (fee : Option Nat) (flight : Nat)
    (treasury resources outputs : Bool) : Bool :=
  match fee with
  | none => false
  | some _ => inputs && (Nat.beq flight 0 && (treasury && (resources && outputs)))

theorem resolved_iff (inputs : Bool) (fee : Option Nat) (flight : Nat)
    (treasury resources outputs : Bool) :
    resolved inputs fee flight treasury resources outputs = true ↔
      inputs = true ∧ fee.isSome = true ∧ flight = 0 ∧ treasury = true ∧
        resources = true ∧ outputs = true := by
  cases fee <;> simp [resolved, Nat.beq_eq]

end ResolvedInputs
