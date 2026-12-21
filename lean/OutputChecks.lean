import CardanoOutputs
import NativeChildren

namespace OutputChecks
open NodeSpec NodeSpec.Outputs

/-- Diagnostic codes follow the order of inherent_value::execute. -/
def code (bytes price coin size limit : Nat) : Nat :=
  if Nat.ble (MinCoin.minimum bytes price) coin then
    if Nat.ble size limit then 0 else 2
  else 1

def accept (price limit : Nat) (o : Output) : Bool :=
  code o.bytes price o.coin o.valueSize limit == 0

theorem output_iff (price limit : Nat) (o : Output) :
    accept price limit o = true ↔ check price limit o = true := by
  rw [check_iff]
  simp only [accept, code, beq_iff_eq, Nat.ble_eq, Meets]
  split <;> (try split) <;> simp_all [← Nat.not_le]

theorem insufficient_iff (bytes price coin size limit : Nat) :
    code bytes price coin size limit = 1 ↔ coin < MinCoin.minimum bytes price := by
  simp only [code, Nat.ble_eq]
  split <;> (try split) <;> simp_all [← Nat.not_le]

theorem too_large_iff (bytes price coin size limit : Nat) :
    code bytes price coin size limit = 2 ↔
      MinCoin.minimum bytes price ≤ coin ∧ limit < size := by
  simp only [code, Nat.ble_eq]
  split <;> (try split) <;> simp_all [← Nat.not_le]

def batch (price limit : Nat) (outs : List Output) (ret : Option Output) :=
  NativeChildren.every ((outs ++ ret.toList).map (accept price limit))

theorem batch_iff (price limit : Nat) (outs : List Output) (ret : Option Output) :
    batch price limit outs ret = true ↔ checkAll price limit outs ret = true := by
  simp only [batch, NativeChildren.every_eq, checkAll, List.all_map, List.all_eq_true,
    Function.comp_def, id_eq, output_iff]

theorem all_outputs_iff (price limit : Nat) (outs : List Output) (ret : Option Output) :
    batch price limit outs ret = true ↔
      (∀ o ∈ outs, Meets price limit o) ∧ (∀ o, ret = some o → Meets price limit o) :=
  (batch_iff price limit outs ret).trans (checkAll_iff price limit outs ret)

end OutputChecks
