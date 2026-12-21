/- Scalar projection of the two leaf cases. The full script type remains in Lean. -/
namespace TimeLeaves

def start (lower : Option Nat) (n : Nat) := lower.any (n ≤ ·)
def expire (upper : Option Nat) (n : Nat) := upper.any (· ≤ n)

theorem start_iff (lower : Option Nat) (n : Nat) :
    start lower n = true ↔ ∃ l, lower = some l ∧ n ≤ l := by
  cases lower <;> simp [start]

theorem expire_iff (upper : Option Nat) (n : Nat) :
    expire upper n = true ↔ ∃ u, upper = some u ∧ u ≤ n := by
  cases upper <;> simp [expire]

end TimeLeaves
