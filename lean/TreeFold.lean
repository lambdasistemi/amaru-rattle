import NativeTree

/- A traversal parameterized by exactly the six already verified scalar operations.
   All argument lists retain child order, including repeated positions. -/
namespace TreeFold
open NativeTree (Tree Forest)
open NodeSpec.Timelock (Context)

structure Decisions where
  signed : Bool → Bool
  starts : Option Nat → Nat → Bool
  expires : Option Nat → Nat → Bool
  every : List Bool → Bool
  one : List Bool → Bool
  atLeast : Nat → List Bool → Bool

mutual
  def visit (f : Decisions) (c : Context) : Tree → Bool
    | .sig k => f.signed (c.keys.contains k)
    | .start n => f.starts c.lower n
    | .expire n => f.expires c.upper n
    | .every xs => f.every (gather f c xs)
    | .one xs => f.one (gather f c xs)
    | .threshold m xs => f.atLeast m (gather f c xs)
  def gather (f : Decisions) (c : Context) : Forest → List Bool
    | .nil => []
    | .cons t ts => visit f c t :: gather f c ts
end

theorem visit_eq (f : Decisions)
    (key : ∀ b, f.signed b = NativeChildren.signedBy b)
    (start : ∀ l n, f.starts l n = TimeLeaves.start l n)
    (expire : ∀ u n, f.expires u n = TimeLeaves.expire u n)
    (all : ∀ bs, f.every bs = NativeChildren.every bs)
    (any : ∀ bs, f.one bs = NativeChildren.one bs)
    (enough : ∀ m bs, f.atLeast m bs = NativeChildren.atLeast m bs)
    (c : Context) (t : Tree) :
    visit f c t = NativeTree.run c t := by
  induction t using Tree.rec
      (motive_2 := fun xs => gather f c xs = NativeTree.results c xs) with
  | sig k => exact key (c.keys.contains k)
  | start n => exact start c.lower n
  | expire n => exact expire c.upper n
  | every xs ih => rw [visit, NativeTree.run, ih, all]
  | one xs ih => rw [visit, NativeTree.run, ih, any]
  | threshold m xs ih => rw [visit, NativeTree.run, ih, enough]
  | nil => rfl
  | cons x xs hx ih => rw [gather, NativeTree.results, hx, ih]

end TreeFold
