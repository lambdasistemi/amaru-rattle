import CardanoDepositUpdate

namespace ProposalDeposits
open NodeSpec NodeSpec.DepositUpdate

def increase (old next : Book) (tx count : Nat) :=
  ((List.range count).map fun i =>
    (next (.proposal tx i)).getD 0 - (old (.proposal tx i)).getD 0).sum

theorem candidate (pp : Prices) (body : Body) (old : Book) :
    pp.proposal * body.proposalCount =
      increase old (update pp body old) body.txId body.proposalCount := by
  suffices ∀ n ≤ body.proposalCount, pp.proposal * n =
      increase old (update pp body old) body.txId n from this _ (Nat.le_refl _)
  intro n
  induction n with
  | zero => simp [increase]
  | succ n ih =>
    intro h
    have prev := ih (Nat.le_of_succ_le h)
    unfold increase at prev ⊢
    rw [Nat.mul_succ, List.range_succ, List.map_append, List.sum_append, prev]
    have atIndex := proposal_update pp body old body.txId n
    rw [ite_eq_left ⟨rfl, h⟩] at atIndex
    simp [atIndex]

theorem unchanged (old : Book) (tx count : Nat) : increase old old tx count = 0 := by
  induction count with
  | zero => rfl
  | succ n ih =>
    unfold increase at ih ⊢
    rw [List.range_succ, List.map_append, List.sum_append, ih]
    simp

theorem applied {V O : Type} [DecidableEq V] (ops : Fees.Operations V) (value : O → V)
    (key : O → Bool) (total : Book → Nat) (pp : Prices) (body : Body)
    {pre post : Transition.State O Book} {p : Transition.Projection V O Book} {b : Aligned.Bundle V O}
    (ok : step ops value key total pp body pre p b = some post) :
    increase pre.deposits post.deposits body.txId body.proposalCount =
      if p.declared then pp.proposal * body.proposalCount else 0 := by
  have commit : post.deposits = if p.declared then
      update pp body pre.deposits else pre.deposits := by
    funext k
    rw [committed ops value key total pp body ok]
    cases p.declared <;> rfl
  rw [commit]
  split
  · exact (candidate ..).symm
  · exact unchanged ..

end ProposalDeposits
