import CardanoSequence
import FundingLinks

namespace SequenceLinks
open NodeSpec
variable {V O D : Type} [DecidableEq V]
variable (ops : Fees.Operations V) (value : O → V) (key : O → Bool) (total : D → Nat)

def path (mid : Transition.State O D) (p : Transition.Projection V O D) (b : Aligned.Bundle V O)
    (expected : Bool) (provided : Option Bool) :=
  AlignedLinks.path ops mid (Funding.project ops value key mid
    (Deposits.project total mid p)) b expected provided

def extend (pre : Transition.State O D) (xs : List (Sequence.Item V O D))
    (p : Transition.Projection V O D) (b : Aligned.Bundle V O) :=
  Sequence.run ops value key total pre (xs ++ [⟨p, b⟩])

theorem lookup_after (pre mid : Transition.State O D) (xs : List (Sequence.Item V O D))
    (prefixOk : Sequence.run ops value key total pre xs = some mid)
    (p : Transition.Projection V O D) (b : Aligned.Bundle V O)
    (expected : Bool) (provided : Option Bool)
    (he : p.resolved.expected = PreflightLinks.network expected)
    (hp : p.resolved.network = provided.map PreflightLinks.network) (label : O → Nat) (k : Nat) :
    MapDecision.lookup (path ops value key total mid p b expected provided)
      ((mid.utxo k).map label) (p.resolved.spending.contains k) (p.resolved.collateral.contains k)
      ((Aligned.generated b.key b.ordinary k).map label) ((Aligned.returned b k).map label) =
      (extend ops value key total pre xs p b).map (fun post => (post.utxo k).map label) := by
  rw [extend, Sequence.append, prefixOk]
  have one : Sequence.run ops value key total mid [⟨p, b⟩] =
      Deposits.step ops value key total mid p b := by
    rw [Sequence.run]
    cases Deposits.step ops value key total mid p b <;> rfl
  rw [Option.bind_some, one]
  exact FundingLinks.lookup_eq ops value key mid (Deposits.project total mid p) b
    expected provided he hp label k

theorem stops (pre : Transition.State O D) (xs : List (Sequence.Item V O D))
    (refused : Sequence.run ops value key total pre xs = none)
    (p : Transition.Projection V O D) (b : Aligned.Bundle V O) :
    extend ops value key total pre xs p b = none := by
  rw [extend, Sequence.append, refused]
  rfl

end SequenceLinks
