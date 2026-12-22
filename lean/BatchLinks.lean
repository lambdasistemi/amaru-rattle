import FundingLinks
import CardanoBatch
import PoolDeposits

namespace BatchLinks
open NodeSpec NodeSpec.DepositUpdate

def poolStep (prior : Option Nat) (ordinary registered : Bool) (price : Nat) : Option Nat :=
  if ordinary && registered then some (PoolDeposits.holding prior price) else prior

variable {V O : Type}

def contains (j : Nat) (x : Batch.Item V O) := decide (.regPool j ∈ x.body.certs)

theorem one (old : Book) (j : Nat) (x : Batch.Item V O) :
    poolStep (old (.pool j)) x.projection.declared (contains j x) x.prices.pool =
      Batch.advance old x (.pool j) := by
  cases h : x.projection.declared <;> by_cases reg : Certificate.regPool j ∈ x.body.certs <;>
    simp [poolStep, contains, h, reg, Batch.advance, Batch.proposed, pool_update]
  cases old (.pool j) <;> rfl

/-- Iterate just one observed cell, without constructing the whole book. -/
def follow (j : Nat) (old : Option Nat) (xs : List (Batch.Item V O)) :=
  xs.foldl (fun prior x =>
    poolStep prior x.projection.declared (contains j x) x.prices.pool) old

theorem cell (old : Book) (j : Nat) (xs : List (Batch.Item V O)) :
    follow j (old (.pool j)) xs = xs.foldl Batch.advance old (.pool j) := by
  induction xs generalizing old with
  | nil => rfl
  | cons x xs ih =>
    rw [follow, List.foldl_cons, one]
    exact ih _

theorem earliest (old : Book) (j : Nat) (xs : List (Batch.Item V O)) :
    follow j (old (.pool j)) xs = (old (.pool j)).or (Batch.firstPool j xs) :=
  (cell old j xs).trans (Batch.pool_fold j old xs)

theorem final_cell [DecidableEq V] (ops : Fees.Operations V) (value : O → V) (key : O → Bool)
    (total : Book → Nat) (j : Nat) (pre post : Transition.State O Book) (xs : List (Batch.Item V O))
    (ok : Batch.run ops value key total pre xs = some post) :
    follow j (pre.deposits (.pool j)) xs = post.deposits (.pool j) := by
  rw [Batch.final_book ops value key total ok, cell]

theorem receipt_sum (fees : List Nat) : FundingLinks.total fees = fees.sum := by
  induction fees with
  | nil => rfl
  | cons x xs ih => simp only [FundingLinks.total, List.sum_cons, ih]

variable [DecidableEq V] (ops : Fees.Operations V) (value : O → V) (key : O → Bool)

/-- Every accepted receipt counts the increase, even when the opening pot is nonzero. -/
theorem sequence_charges {D : Type} (total : D → Nat) (pre post : Transition.State O D)
    (xs : List (Sequence.Item V O D)) (fees : List Nat)
    (ok : Sequence.run ops value key total pre xs = some post)
    (paid : Accounting.receipt ops value key total pre xs = some fees) :
    FundingLinks.total fees = post.fees - pre.fees := by
  obtain ⟨amounts, h, _, eq⟩ := Accounting.fees ops value key total ok
  rw [paid] at h
  cases h
  rw [receipt_sum, eq, Nat.add_sub_cancel_left]

theorem batch_charges (total : Book → Nat) (pre post : Transition.State O Book)
    (xs : List (Batch.Item V O)) (fees : List Nat)
    (ok : Batch.run ops value key total pre xs = some post)
    (paid : Batch.receipt ops value key total pre xs = some fees) :
    FundingLinks.total fees = post.fees - pre.fees := by
  rw [Batch.prepared] at ok
  exact sequence_charges ops value key total pre post _ fees ok paid

end BatchLinks
