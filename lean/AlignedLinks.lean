import CardanoAligned
import TransitionLinks

namespace AlignedLinks
open NodeSpec
variable {V O D : Type} [DecidableEq V]

def path (ops : Fees.Operations V) (pre : Transition.State O D)
    (p : Transition.Projection V O D) (b : Aligned.Bundle V O)
    (expected : Bool) (provided : Option Bool) :=
  TransitionLinks.path ops (Resolution.resolve pre (Aligned.project ops p b)) expected provided

theorem state_eq (ops : Fees.Operations V) (pre : Transition.State O D)
    (p : Transition.Projection V O D) (b : Aligned.Bundle V O)
    (expected : Bool) (provided : Option Bool)
    (he : p.resolved.expected = PreflightLinks.network expected)
    (hp : p.resolved.network = provided.map PreflightLinks.network) :
    let q := Resolution.resolve pre (Aligned.project ops p b)
    LedgerLinks.select pre (Map.effects pre.utxo (Transition.changes ops q))
      (path ops pre p b expected provided) = Aligned.step ops pre p b :=
  TransitionLinks.resolved_eq ops pre (Aligned.project ops p b) expected provided he hp

theorem lookup_eq (ops : Fees.Operations V) (pre : Transition.State O D)
    (p : Transition.Projection V O D) (b : Aligned.Bundle V O)
    (expected : Bool) (provided : Option Bool)
    (he : p.resolved.expected = PreflightLinks.network expected)
    (hp : p.resolved.network = provided.map PreflightLinks.network) (label : O → Nat) (k : Nat) :
    MapDecision.lookup (path ops pre p b expected provided) ((pre.utxo k).map label)
      (p.resolved.spending.contains k) (p.resolved.collateral.contains k)
      ((Aligned.generated b.key b.ordinary k).map label) ((Aligned.returned b k).map label) =
      (Aligned.step ops pre p b).map (fun post => (post.utxo k).map label) :=
  TransitionLinks.resolved_lookup ops pre (Aligned.project ops p b) expected provided he hp label k

end AlignedLinks
