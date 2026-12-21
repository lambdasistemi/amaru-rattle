import CardanoInterval

/- Port of ValidityInterval::includes and phase_one::validity_interval::execute
   in pragma-org/amaru at the revision in pins/amaru.json.
   Slot order embeds into Nat. Inputs are already decoded. -/
namespace NodeSpec.AmaruInterval
open Payment

def includes (slot : Nat) : Option Nat → Option Nat → Bool
  | none, none => true
  | none, some hi => decide (slot < hi)
  | some lo, none => decide (slot ≥ lo)
  | some lo, some hi => decide (slot ≥ lo) && decide (slot < hi)

inductive Result where
  | ok
  | outside (slot : Nat) (lo hi : Option Nat)

def execute (slot : Nat) (lo hi : Option Nat) : Result :=
  if !includes slot lo hi then .outside slot lo hi else .ok

theorem includes_eq (slot : Nat) (lo hi : Option Nat) :
    includes slot lo hi = validAt slot lo hi := by
  cases lo <;> cases hi <;> simp [includes, validAt, ge_iff_le]

theorem accepts_iff (slot : Nat) (lo hi : Option Nat) :
    execute slot lo hi = .ok ↔ InInterval slot lo hi := by
  simp [execute, includes_eq, ← interval_iff]

theorem refusal_iff (slot : Nat) (lo hi : Option Nat) :
    execute slot lo hi = .outside slot lo hi ↔ ¬InInterval slot lo hi := by
  simp [execute, includes_eq, ← interval_iff]

/-- false is Testnet and true is Mainnet. The tag is optional on the body. -/
inductive Preflight where
  | network | size | interval | accepted

def preflight (expected : Bool) (provided : Option Bool) (bytes maximum slot : Nat)
    (lo hi : Option Nat) : Preflight :=
  if provided.any (· != expected) then .network
  else if bytes > maximum then .size
  else match execute slot lo hi with
    | .ok => .accepted
    | .outside .. => .interval

theorem preflight_iff (expected : Bool) (provided : Option Bool) (bytes maximum slot : Nat)
    (lo hi : Option Nat) :
    preflight expected provided bytes maximum slot lo hi = .accepted ↔
      (provided = none ∨ provided = some expected) ∧ bytes ≤ maximum ∧ InInterval slot lo hi := by
  cases provided <;> simp [preflight, execute, includes_eq, ← interval_iff]
  all_goals by_cases size : maximum < bytes <;> cases h : validAt slot lo hi <;> simp [size, ← Nat.not_lt]
  all_goals split <;> simp

/-- Rattle's observable outcome codes. The order here is intentional. -/
def code : Preflight → Nat
  | .accepted => 0
  | .network => 1
  | .size => 2
  | .interval => 3

theorem first_error (expected : Bool) (provided : Option Bool) (bytes maximum slot : Nat)
    (lo hi : Option Nat) :
    code (preflight expected provided bytes maximum slot lo hi) =
      if provided.all (· == expected) then
        if bytes ≤ maximum then
          if validAt slot lo hi then 0 else 3
        else 2
      else 1 := by
  cases provided <;> cases expected
  all_goals try rename_i p; cases p
  all_goals by_cases size : maximum < bytes <;> cases h : validAt slot lo hi <;>
    simp [preflight, execute, includes_eq, h, ← Nat.not_lt, size, code]

end NodeSpec.AmaruInterval
