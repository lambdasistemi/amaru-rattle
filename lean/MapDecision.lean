namespace MapDecision

def update (old : Option Nat) (spent : Bool) (generated : Option Nat) :=
  match old with
  | none => generated
  | some x => if spent then generated else some x

def lookup (path : Nat) (old : Option Nat) (spent collateral : Bool)
    (outputs returned : Option Nat) : Option (Option Nat) :=
  if Nat.beq path 1 then some (update old spent outputs)
  else if Nat.beq path 2 then some (update old collateral returned)
  else none

end MapDecision
