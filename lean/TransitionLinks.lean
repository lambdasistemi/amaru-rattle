import CardanoResolution
import LedgerLinks
import MapDecision

namespace TransitionLinks
open NodeSpec
variable {V O D : Type}

theorem update_eq (label : O → Nat) (old : Map.Lookup Nat O)
    (spent : Nat → Bool) (generated : Map.Lookup Nat O) (k : Nat) :
    MapDecision.update ((old k).map label) (spent k) ((generated k).map label) =
      (Map.update old spent generated k).map label := by
  cases s : spent k <;> cases o : old k <;> simp [MapDecision.update, Map.update, s, o]

theorem lookup_eq (label : O → Nat) (pre : Transition.State O D) (c : Map.Changes Nat O D)
    (k path : Nat) :
    MapDecision.lookup path ((pre.utxo k).map label) (c.spending k) (c.collateral k)
      ((c.outs k).map label) ((c.collateralOuts k).map label) =
      (LedgerLinks.select pre (Map.effects pre.utxo c) path).map
        (fun post => (post.utxo k).map label) := by
  by_cases a : path = 1
  · subst path
    exact congrArg some (update_eq label pre.utxo c.spending c.outs k)
  by_cases b : path = 2
  · subst path
    exact congrArg some (update_eq label pre.utxo c.collateral c.collateralOuts k)
  simp [MapDecision.lookup, Nat.beq_eq, LedgerLinks.select, a, b]

variable [DecidableEq V]

def path (ops : Fees.Operations V) (p : Transition.Projection V O D)
    (expected : Bool) (provided : Option Bool) :=
  LedgerDecision.path (LedgerLinks.run ops p.resolved expected provided p.ordinary
    p.collateralReturn p.withdrawals p.flows) p.evaluated p.declared p.certOK

theorem transition_eq (ops : Fees.Operations V) (pre : Transition.State O D)
    (p : Transition.Projection V O D) (expected : Bool) (provided : Option Bool)
    (he : p.resolved.expected = PreflightLinks.network expected)
    (hp : p.resolved.network = provided.map PreflightLinks.network) :
    LedgerLinks.select pre (Map.effects pre.utxo (Transition.changes ops p))
      (path ops p expected provided) = Transition.step ops pre p := by
  rw [path, LedgerLinks.select_eq]
  have h := Bool.eq_iff_iff.mpr (LedgerLinks.ready_iff ops p.resolved expected provided he hp
    p.ordinary p.collateralReturn p.withdrawals p.flows)
  rw [h]
  rfl

theorem resolved_eq (ops : Fees.Operations V) (pre : Transition.State O D)
    (p : Transition.Projection V O D) (expected : Bool) (provided : Option Bool)
    (he : p.resolved.expected = PreflightLinks.network expected)
    (hp : p.resolved.network = provided.map PreflightLinks.network) :
    let q := Resolution.resolve pre p
    LedgerLinks.select pre (Map.effects pre.utxo (Transition.changes ops q))
      (path ops q expected provided) = Resolution.step ops pre p :=
  transition_eq ops pre (Resolution.resolve pre p) expected provided he hp

theorem resolved_lookup (ops : Fees.Operations V) (pre : Transition.State O D)
    (p : Transition.Projection V O D) (expected : Bool) (provided : Option Bool)
    (he : p.resolved.expected = PreflightLinks.network expected)
    (hp : p.resolved.network = provided.map PreflightLinks.network) (label : O → Nat) (k : Nat) :
    let q := Resolution.resolve pre p
    MapDecision.lookup (path ops q expected provided) ((pre.utxo k).map label)
      (p.resolved.spending.contains k) (p.resolved.collateral.contains k)
      ((p.outs k).map label) ((p.collateralOuts k).map label) =
      (Resolution.step ops pre p).map (fun post => (post.utxo k).map label) := by
  rw [← resolved_eq ops pre p expected provided he hp]
  exact lookup_eq label pre (Transition.changes ops (Resolution.resolve pre p)) k _

end TransitionLinks
