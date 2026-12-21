import CardanoUTXO
import AmaruFees
import PreflightLinks
import OutputChecks
import ResourceLinks
import ResolvedInputs

namespace UTXOLinks
open NodeSpec NodeSpec.AmaruInterval
variable {V : Type}

def inputs (r : UTXO.Resolved V) :=
  ResolvedInputs.guard (!r.spending.isEmpty)
    ((r.spending ++ r.references ++ r.collateral).map r.resolved.contains)
    (Inputs.distinctCount r.collateral) r.maxCollateral

theorem inputs_iff (r : UTXO.Resolved V) :
    inputs r = true ↔
      Inputs.check r.spending r.references r.collateral r.resolved r.maxCollateral = true := by
  simp only [inputs, ResolvedInputs.guard, NativeChildren.every_eq, Inputs.check,
    Bool.and_eq_true, List.all_map, Function.comp_def, id_eq, Nat.ble_eq, decide_eq_true_eq,
    and_assoc]

variable [DecidableEq V]

theorem fee_iff (ops : Fees.Operations V) (r : UTXO.Resolved V) :
    (AmaruFees.projected ops r.feeInputs r.minimumFee).isSome = true ↔
      Fees.check ops r.feeInputs r.minimumFee = true := by
  rw [Option.isSome_iff_exists]
  simp [AmaruFees.validate_iff]

def run (ops : Fees.Operations V) (r : UTXO.Resolved V)
    (expected : Bool) (provided : Option Bool) :=
  ResolvedInputs.resolved (inputs r) (AmaruFees.projected ops r.feeInputs r.minimumFee)
    (code (preflight expected provided r.txsize r.maxTxSize r.slot r.lo r.hi))
    (ResourceLinks.treasury r.localAmount r.treasury)
    (ResourceLinks.resources r.bytes r.maxBytes r.used.1 r.limit.1 r.used.2 r.limit.2)
    (OutputChecks.batch r.price r.maxValSize r.ordinary r.collateralReturn)

theorem run_iff (ops : Fees.Operations V) (r : UTXO.Resolved V)
    (expected : Bool) (provided : Option Bool)
    (he : r.expected = PreflightLinks.network expected)
    (hp : r.network = provided.map PreflightLinks.network) :
    run ops r expected provided = true ↔ UTXO.check ops r = true := by
  rw [run, ResolvedInputs.resolved_iff, inputs_iff, fee_iff, PreflightLinks.code_zero_iff,
    ResourceLinks.treasury_iff, ResourceLinks.resources_iff, OutputChecks.batch_iff,
    UTXO.check, he, hp]
  simp only [Bool.and_eq_true, and_assoc]

theorem conditions_iff (ops : Fees.Operations V) (r : UTXO.Resolved V)
    (expected : Bool) (provided : Option Bool)
    (he : r.expected = PreflightLinks.network expected)
    (hp : r.network = provided.map PreflightLinks.network) :
    run ops r expected provided = true ↔ UTXO.Conditions ops r :=
  (run_iff ops r expected provided he hp).trans (UTXO.check_iff ops r)

end UTXOLinks
