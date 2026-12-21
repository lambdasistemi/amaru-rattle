import NativeChildren
import TimeLinks

namespace NativeLinks
open NodeSpec.Timelock

/-- Compose the scalar decisions. Each occurrence supplies one child result. -/
def run (c : Context) : Script → Bool
  | .sig k => NativeChildren.signedBy (c.keys.contains k)
  | .start n => TimeLeaves.start c.lower n
  | .expire n => TimeLeaves.expire c.upper n
  | .every xs => NativeChildren.every (xs.map (run c))
  | .one xs => NativeChildren.one (xs.map (run c))
  | .threshold m xs => NativeChildren.atLeast m (xs.map (run c))

theorem run_eval (c : Context) (t : Script) : run c t = eval c t := by
  induction t using Script.rec
      (motive_2 := fun xs => xs.map (run c) = xs.map (eval c)) with
  | sig k => rw [run, NativeChildren.signedBy, eval]
  | start n => rw [run, start_eval]
  | expire n => rw [run, expire_eval]
  | every xs ih => rw [run, ih, NativeChildren.every_eq, eval]
  | one xs ih => rw [run, ih, NativeChildren.one_eq, eval]
  | threshold m xs ih => rw [run, ih, NativeChildren.threshold_eq, eval]
  | nil => rfl
  | cons x xs ihx ihxs => rw [List.map_cons, List.map_cons, ihx, ihxs]

theorem run_valid (c : Context) (t : Script) : run c t = true ↔ Valid c t := by
  rw [run_eval, eval_iff]

theorem run_stronger {c d : Context} {t : Script} (h : Stronger c d) (pass : run c t = true) :
    run d t = true :=
  (run_valid d t).mpr (valid_stronger h ((run_valid c t).mp pass))

end NativeLinks
