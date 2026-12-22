import CardanoDepositUpdate

namespace PoolDeposits
open NodeSpec NodeSpec.DepositUpdate

def charge (known staged : Bool) (price : Nat) : Nat :=
  if known then 0 else if staged then 0 else price

def holding (prior : Option Nat) (price : Nat) : Nat := prior.getD price

/-- Staging a first registration makes the same deposit visible to the next one. -/
theorem delta (prior : Option Nat) (staged : Bool) (price : Nat) :
    let before := if staged then prior.or (some price) else prior
    before.getD 0 + charge prior.isSome staged price = holding prior price := by
  cases prior <;> cases staged <;> simp [holding, charge]

theorem repeated (pp : Prices) (j : Nat) (old : Option Nat) :
    some (holding old pp.pool) = certs pp (.pool j) [.regPool j, .regPool j] old := by
  rw [pool_at]
  cases old <;> rfl

theorem selected (pp : Prices) (body : Body) (old : Book) (j : Nat)
    (registered : .regPool j ∈ body.certs) :
    some (holding (old (.pool j)) pp.pool) = update pp body old (.pool j) := by
  rw [pool_update, ite_eq_left registered]
  cases old (.pool j) <;> rfl

theorem charged (pp : Prices) (body : Body) (old : Book) (j : Nat)
    (registered : .regPool j ∈ body.certs) :
    (old (.pool j)).getD 0 + charge (old (.pool j)).isSome false pp.pool =
      (update pp body old (.pool j)).getD 0 := by
  rw [← selected pp body old j registered]
  exact delta _ false _

theorem after_step {V O : Type} [DecidableEq V] (ops : Fees.Operations V) (value : O → V)
    (key : O → Bool) (total : Book → Nat) (pp : Prices) (body : Body)
    {pre post : Transition.State O Book} {p : Transition.Projection V O Book} {b : Aligned.Bundle V O}
    (ok : step ops value key total pp body pre p b = some post)
    (j : Nat) (registered : .regPool j ∈ body.certs) :
    post.deposits (.pool j) =
      if p.declared then some (holding (pre.deposits (.pool j)) pp.pool) else pre.deposits (.pool j) := by
  rw [committed ops value key total pp body ok, selected pp body pre.deposits j registered]
  rfl

end PoolDeposits
