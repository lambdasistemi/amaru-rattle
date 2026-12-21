import NativeChildren

namespace LedgerDecision

def address (expected actual : Nat) (attrs : Option Nat) : Bool :=
  match attrs with
  | none => Nat.beq actual expected
  | some size => Nat.beq actual expected && Nat.ble size 64

def ready (prior : Bool) (addresses withdrawals : List Bool) (balanced : Bool) (mint : Nat) :=
  prior && (NativeChildren.every addresses &&
    (NativeChildren.every withdrawals && (balanced && Nat.beq mint 0)))

def path (ready evaluated declared cert : Bool) : Nat :=
  if ready then
    if evaluated then (if declared then (if cert then 1 else 0) else 0)
    else (if declared then 0 else 2)
  else 0

theorem ordinary_iff (ok ev tag cert : Bool) :
    path ok ev tag cert = 1 ↔ ok = true ∧ ev = true ∧ tag = true ∧ cert = true := by
  cases ok <;> cases ev <;> cases tag <;> cases cert <;> decide

theorem collateral_iff (ok ev tag cert : Bool) :
    path ok ev tag cert = 2 ↔ ok = true ∧ ev = false ∧ tag = false := by
  cases ok <;> cases ev <;> cases tag <;> cases cert <;> decide

theorem refusal_iff (ok ev tag cert : Bool) :
    path ok ev tag cert = 0 ↔ ok = false ∨ ev ≠ tag ∨ (tag = true ∧ cert = false) := by
  cases ok <;> cases ev <;> cases tag <;> cases cert <;> decide

end LedgerDecision
