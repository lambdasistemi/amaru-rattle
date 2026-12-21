import AmaruInterval
import CardanoPreflight

namespace PreflightLinks

open NodeSpec.AmaruInterval

def network (b : Bool) : Nat := if b then 1 else 0

theorem code_zero_iff (expected : Bool) (provided : Option Bool)
    (bytes maximum slot : Nat) (lo hi : Option Nat) :
    code (preflight expected provided bytes maximum slot lo hi) = 0 ↔
      NodeSpec.Preflight.check slot lo hi bytes maximum (network expected) (provided.map network) = true := by
  have zero (r : NodeSpec.AmaruInterval.Preflight) : code r = 0 ↔ r = .accepted := by
    cases r <;> simp [code]
  rw [zero, preflight_iff, NodeSpec.Preflight.check_iff]
  cases expected <;> rcases provided with _ | (_ | _) <;>
    simp [network, and_comm, and_left_comm, and_assoc]

end PreflightLinks
