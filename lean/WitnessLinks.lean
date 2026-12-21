import CardanoWitnesses
import WitnessChecks
import NativeLinks

namespace WitnessLinks
open NodeSpec.Timelock WitnessChecks

def inspect (c : Context) (need refs supplied : List Nat) (scripts : Witnesses) :=
  first
    (scripts.map (fun w => nativeOK (need.contains w.1) (NativeLinks.run c w.2)))
    (need.map (fun k => available (refs.contains k) (supplied.contains k)))
    (supplied.map (fun k => allowed (need.contains k) (refs.contains k)))

theorem inspect_iff (c : Context) (need refs supplied : List Nat) (scripts : Witnesses) :
    inspect c need refs supplied scripts = 0 ↔ checkScripts c need refs supplied scripts = true := by
  simp only [inspect, first_iff, checkScripts, Bool.and_eq_true, List.all_map, Function.comp_def,
    id_eq, nativeOK, available, allowed, NativeLinks.run_eval, and_assoc]

theorem inspect_valid (c : Context) (need refs supplied : List Nat) (scripts : Witnesses) :
    inspect c need refs supplied scripts = 0 ↔
      NativeValid c need scripts ∧ Coverage need refs supplied :=
  (inspect_iff c need refs supplied scripts).trans (checkScripts_iff c need refs supplied scripts)

theorem direct_iff (c : Context) (need : List Nat) (ws : Witnesses) :
    inspect c need [] (ws.map Prod.fst) ws = 0 ↔ authorize c need ws = true :=
  (inspect_iff c need [] (ws.map Prod.fst) ws).trans (authorize_specialization c need ws).symm

end WitnessLinks
