import CardanoDepositTotal
import FundingLinks

namespace BookTotals
open NodeSpec NodeSpec.DepositUpdate

theorem fold (xs : List Nat) : FundingLinks.total xs = xs.foldr Nat.add 0 := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    rw [FundingLinks.total, List.foldr_cons, ih]
    rfl

theorem selected (keys : List Purpose) (book : Book) :
    FundingLinks.total (DepositTotal.amounts keys book) = DepositTotal.total keys book :=
  fold _

theorem covered (a b : List Purpose) (book : Book)
    (left : DepositTotal.Covers a book) (right : DepositTotal.Covers b book) :
    FundingLinks.total (DepositTotal.amounts a book) = DepositTotal.total b book :=
  (selected a book).trans (DepositTotal.invariant left right)

end BookTotals
