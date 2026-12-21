import CardanoResources
import CardanoTreasury

namespace ResourceLinks
open NodeSpec

def resources (bytes maxBytes mem maxMem steps maxSteps : Nat) : Bool :=
  Nat.ble bytes maxBytes && (Nat.ble mem maxMem && Nat.ble steps maxSteps)

theorem resources_iff (bytes maxBytes mem maxMem steps maxSteps : Nat) :
    resources bytes maxBytes mem maxMem steps maxSteps = true ↔
      Resources.check bytes maxBytes (mem, steps) (maxMem, maxSteps) = true := by
  simp only [resources, Bool.and_eq_true, Nat.ble_eq, Resources.check_iff]

def treasury (expected : Nat) (declared : Option Nat) : Bool :=
  declared.all (fun n => Nat.beq n expected)

theorem treasury_iff (expected : Nat) (declared : Option Nat) :
    treasury expected declared = true ↔ Treasury.check expected declared = true := by
  rw [Treasury.check_iff]
  cases declared <;> simp [treasury, Nat.beq_eq]

end ResourceLinks
