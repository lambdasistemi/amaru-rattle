import NativeVisits

/- Denotation of the small iterator fragment used by NativeScriptTree::eval.
   A list describes potential child results. Only reports consumed by the
   Rust iterator contribute to the cost, even when a denotation is evaluated
   strictly. The cost unit is entry to the match, including its root. -/
namespace NativeRust

open NativeVisits (Report)

mutual
  inductive Script where
    | key : Nat → Script
    | invalidBefore : Nat → Script
    | invalidAfter : Nat → Script
    | all : Children → Script
    | any : Children → Script
    | atLeast : Int → Children → Script
  inductive Children where
    | nil : Children
    | cons : Script → Children → Children
end

def leaf (b : Bool) : Report := ⟨b, 1⟩
def parent (r : Report) : Report := ⟨r.pass, 1 + r.calls⟩

def allOf : List Report → Report
  | [] => ⟨true, 0⟩
  | r :: rs =>
    bif r.pass then
      let tail := allOf rs
      ⟨tail.pass, r.calls + tail.calls⟩
    else ⟨false, r.calls⟩

def anyOf : List Report → Report
  | [] => ⟨false, 0⟩
  | r :: rs =>
    bif r.pass then ⟨true, r.calls⟩
    else
      let tail := anyOf rs
      ⟨tail.pass, r.calls + tail.calls⟩

structure Pulled where
  count : Nat
  calls : Nat

/-- Count the successes pulled by filter(p).take(n), charging failures too. -/
def pull : Nat → List Report → Pulled
  | 0, _ => ⟨0, 0⟩
  | _+1, [] => ⟨0, 0⟩
  | n+1, r :: rs =>
    bif r.pass then
      let tail := pull n rs
      ⟨tail.count + 1, r.calls + tail.calls⟩
    else
      let tail := pull (n+1) rs
      ⟨tail.count, r.calls + tail.calls⟩

end NativeRust
