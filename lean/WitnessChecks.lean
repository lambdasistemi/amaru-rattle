import NativeChildren

namespace WitnessChecks

def nativeOK (needed passed : Bool) : Bool := !needed || passed
def available (referenced witnessed : Bool) : Bool := referenced || witnessed
def allowed (needed referenced : Bool) : Bool := needed && !referenced

/-- Diagnostic order in the extracted validator, after resolving script sources. -/
def first (v a w : List Bool) : Nat :=
  if NativeChildren.every v then
    if NativeChildren.every a then
      if NativeChildren.every w then 0 else 3
    else 2
  else 1

theorem first_iff (v a w : List Bool) :
    first v a w = 0 ↔ v.all id = true ∧ a.all id = true ∧ w.all id = true := by
  simp only [first, NativeChildren.every_eq]
  cases v.all id <;> cases a.all id <;> cases w.all id <;> decide

theorem invalid_iff (v a w : List Bool) : first v a w = 1 ↔ v.all id = false := by
  simp only [first, NativeChildren.every_eq]
  cases v.all id <;> cases a.all id <;> cases w.all id <;> decide

theorem missing_iff (v a w : List Bool) :
    first v a w = 2 ↔ v.all id = true ∧ a.all id = false := by
  simp only [first, NativeChildren.every_eq]
  cases v.all id <;> cases a.all id <;> cases w.all id <;> decide

theorem extra_iff (v a w : List Bool) :
    first v a w = 3 ↔ v.all id = true ∧ a.all id = true ∧ w.all id = false := by
  simp only [first, NativeChildren.every_eq]
  cases v.all id <;> cases a.all id <;> cases w.all id <;> decide

end WitnessChecks
