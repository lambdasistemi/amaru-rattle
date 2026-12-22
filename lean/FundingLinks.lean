import CardanoFunding
import AlignedLinks
import NativeChildren

namespace FundingLinks
open NodeSpec
variable {V O D : Type}

/-- Contract on a list of lovelace components, before machine-width restrictions. -/
def total : List Nat → Nat
  | [] => 0
  | x :: xs => x + total xs

def amounts (ops : Fees.Operations V) (value : O → V) (rows : List (Nat × O)) :=
  rows.map fun r => ops.coin (value r.2)

theorem coin_balance (ops : Fees.Operations V) (value : O → V)
    (zero : ops.coin (ops.inject 0) = 0)
    (plus : ∀ a b, ops.coin (ops.add a b) = ops.coin a + ops.coin b)
    (rows : List (Nat × O)) :
    total (amounts ops value rows) = ops.coin (Funding.balance ops value rows) := by
  induction rows with
  | nil => exact zero.symm
  | cons x xs ih =>
    change ops.coin (value x.2) + total (amounts ops value xs) =
      ops.coin (ops.add (value x.2) (Funding.balance ops value xs))
    rw [plus, ih]

theorem spending_total (ops : Fees.Operations V) (value : O → V) (key : O → Bool)
    (zero : ops.coin (ops.inject 0) = 0)
    (plus : ∀ a b, ops.coin (ops.add a b) = ops.coin a + ops.coin b)
    (pre : Transition.State O D) (p : Transition.Projection V O D) :
    total (amounts ops value (Funding.entries pre.utxo p.resolved.spending)) =
      ops.coin (Funding.project ops value key pre p).flows.spent :=
  coin_balance ops value zero plus _

theorem collateral_total (ops : Fees.Operations V) (value : O → V) (key : O → Bool)
    (zero : ops.coin (ops.inject 0) = 0)
    (plus : ∀ a b, ops.coin (ops.add a b) = ops.coin a + ops.coin b)
    (pre : Transition.State O D) (p : Transition.Projection V O D) :
    total (amounts ops value (Funding.entries pre.utxo p.resolved.collateral)) =
      ops.coin (Funding.project ops value key pre p).resolved.feeInputs.inputs :=
  coin_balance ops value zero plus _

theorem key_locks (ops : Fees.Operations V) (value : O → V) (key : O → Bool)
    (pre : Transition.State O D) (p : Transition.Projection V O D) :
    NativeChildren.every (Funding.project ops value key pre p).resolved.feeInputs.keyLocks = true ↔
      ∀ k ∈ p.resolved.collateral, ∀ o, pre.utxo k = some o → key o = true := by
  rw [NativeChildren.every_eq, List.all_eq_true]
  exact Funding.locks_iff ops value key pre p

theorem lookup_eq [DecidableEq V] (ops : Fees.Operations V) (value : O → V) (key : O → Bool)
    (pre : Transition.State O D) (p : Transition.Projection V O D) (b : Aligned.Bundle V O)
    (expected : Bool) (provided : Option Bool)
    (he : p.resolved.expected = PreflightLinks.network expected)
    (hp : p.resolved.network = provided.map PreflightLinks.network) (label : O → Nat) (k : Nat) :
    MapDecision.lookup
      (AlignedLinks.path ops pre (Funding.project ops value key pre p) b expected provided)
      ((pre.utxo k).map label) (p.resolved.spending.contains k) (p.resolved.collateral.contains k)
      ((Aligned.generated b.key b.ordinary k).map label) ((Aligned.returned b k).map label) =
      (Funding.step ops value key pre p b).map (fun post => (post.utxo k).map label) :=
  AlignedLinks.lookup_eq ops pre (Funding.project ops value key pre p) b expected provided he hp label k

end FundingLinks
