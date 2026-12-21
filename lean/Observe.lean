import UTXOLinks
import ResourceLinks
import PreflightLinks
import OutputChecks
import WitnessLinks
import NativeLinks
import AmaruFees
import AmaruCollateral
import CardanoStake
import TimeLeaves
import AmaruInterval
open NodeSpec.AmaruInterval

open NodeSpec.Stake

private def observeStake (amounts : List Nat) : IO Unit := do
  for view in [:6] do
    for p in amounts do
      for stored in amounts do
        for rewards in amounts do
          let current : Option Account := match view with
            | 0 | 2 => none
            | 3 => some ⟨stored, 0, none⟩
            | 4 => some ⟨stored, 0, some .abstain⟩
            | 5 => some ⟨stored, rewards, some .noConfidence⟩
            | _ => some ⟨stored, rewards, some .abstain⟩
          for d in amounts do
            let row := s!"{view} {p} {stored} {rewards} {d}"
            let created := fun n => match edit p current (.register n) with
              | none => "-"
              | some (some ⟨value, 0, none⟩) => toString value
              | _ => "invalid-state"
            IO.println s!"register {row} {created d}"
            if d == 0 then IO.println s!"legacy {row} {created p}"
            let removed := match edit p current (.retire d) with
              | some none => "true"
              | none => "false"
              | _ => "invalid-state"
            IO.println s!"retire {row} {removed}"
            for nc in [false, true] do
              let v : Vote := if nc then .noConfidence else .abstain
              let selected := fun action deposit balance => match edit p current action with
                | none => "-"
                | some (some ⟨x, y, some chosen⟩) =>
                  if x == deposit && y == balance then
                    match chosen with
                    | .abstain => "false"
                    | .noConfidence => "true"
                  else "invalid-state"
                | _ => "invalid-state"
              if d == 0 then
                let balance := if view == 3 || view == 4 then 0 else rewards
                IO.println s!"delegate {row} {nc} {selected (.delegate v) stored balance}"
              IO.println s!"join {row} {nc} {selected (.joinVote d v) p 0}"

private def observeCollateral : IO Unit := do
  let points : List Nat := [0, 1, 2, 3, 5, 18446744073709551615]
  let optional := none :: points.map some
  let showCoin := fun (n : Option Nat) => (n.map toString).getD "-"
  for (fee, rate) in [(0, 0), (1, 1), (2, 150), (3, 150), (1, 100),
                      (18446744073709551615, 100), (18446744073709551615, 65535)] do
    let minimum := NodeSpec.Collateral.minimumCharge fee rate
    for flags in [:8] do
      for inputs in points do
        for r in optional do
          for d in optional do
            let result := AmaruCollateral.assess (flags.testBit 0) (flags.testBit 1) (flags.testBit 2)
              inputs r d fee rate
            IO.println s!"collateral {fee} {rate} {flags} {inputs} {showCoin r} {showCoin d} {minimum} {showCoin result}"

private def observeFees : IO Unit := do
  let points : List Nat := [0, 1, 2, 3, 5, 18446744073709551615]
  let optional := none :: points.map some
  let showCoin := fun (n : Option Nat) => (n.map toString).getD "-"
  for bytes in points do
    for slope in points do
      for fixed in points do
        let amount := NodeSpec.Fees.linearMinimum slope fixed bytes
        if amount ≤ 18446744073709551615 then
          for paid in points do
            IO.println s!"linear {bytes} {slope} {fixed} {paid} {amount} {decide (amount ≤ paid)}"
  for required in [0, 2, 18446744073709551615] do
    for paid in points do
      for flags in [:16] do
        for inputs in [0, 5, 18446744073709551615] do
          for r in optional do
            for d in optional do
              let result := AmaruFees.validate required paid (flags.testBit 3) (flags.testBit 0)
                (flags.testBit 1) (flags.testBit 2) inputs r d 150
              IO.println s!"fees {required} {paid} {flags} {inputs} {showCoin r} {showCoin d} {showCoin result}"

open NodeSpec.Timelock in
private def observeNative : IO Unit := do
  let c : Context := ⟨[1], none, none⟩
  let v := eval c
  let ns : List Int := [-9223372036854775808, -1, 0, 1, 2, 3, 4, 5, 6, 7, 9223372036854775807]
  for len in [:7] do
    for mask in [:2^len] do
      let xs := (List.range len).map fun i => Script.sig (if mask.testBit i then 1 else 0)
      let count := ((xs.map v).filter id).length
      let a := Script.every xs
      let b := Script.one xs
      for n in ns do
        let t := Script.threshold n.toNat xs
        let tree := Script.threshold 2 [a, b, t]
        unless NativeLinks.run c tree == v tree do throw (IO.userError "composition differs")
        IO.println s!"native {len} {mask} {n} {count} {v a} {v b} {v t} {v tree}"

open NodeSpec.Timelock in
private def observeWitnesses : IO Unit := do
  let c : Context := ⟨[1], none, none⟩
  let labels := fun (bits : Nat) => (List.range 3).filter bits.testBit
  for n in [:8] do
    for r in [:8] do
      for w in [:8] do
        for p in [:8] do
          for phase in [0, 2] do
            let need := labels n
            let refs := labels r
            let direct := labels w
            let scripts : Witnesses := ((labels (w ||| r)).filter fun k => !phase.testBit k).map
              fun k => (k, Script.sig (if p.testBit k then 1 else 0))
            let result := WitnessLinks.inspect c need refs direct scripts
            let bad := !scripts.all fun s => !need.contains s.1 || eval c s.2
            let cover := WitnessLinks.inspect c need refs direct []
            unless (result == 0) == checkScripts c need refs direct scripts do
              throw (IO.userError "script selection differs")
            IO.println s!"witness {n} {r} {w} {p} {phase} {bad} {cover} {result}"

private def observeOutputs : IO Unit := do
  let max32 := 4294967295
  let max64 := 18446744073709551615
  for bytes in [0, 1, 23, 24, 160, 161, 5000, max32] do
    for price in [0, 1, 4310, max32, max64 / 160, max64] do
      let min := NodeSpec.MinCoin.minimum bytes price
      if min ≤ max64 then
        for coin in [0, min - 1, min, max64], i in [:4] do
          for size in [0, 1, 23, 24, 4999, 5000, 5001, max32] do
            for limit in [0, 23, 5000, max32] do
              let code := OutputChecks.code bytes price coin size limit
              let o : NodeSpec.Outputs.Output := ⟨bytes, size, coin⟩
              let ok := NodeSpec.Outputs.check price limit o
              unless (code == 0) == ok && OutputChecks.batch price limit [] (some o) == ok do
                throw (IO.userError "output decision differs")
              IO.println s!"output {bytes} {price} {i} {coin} {size} {limit} {min} {code}"

private def observeResources (amounts : List Nat) : IO Unit := do
  let optional := none :: amounts.map some
  let tag := fun (n : Option Nat) => (n.map toString).getD "-"
  for amount in amounts do
    for d in optional do
      for donation in optional do
        let ok := NodeSpec.Treasury.check amount d
        unless ok == ResourceLinks.treasury amount d do throw (IO.userError "treasury differs")
        IO.println s!"treasury {amount} {tag d} {tag donation} {ok}"
  let limits : List (Nat × Nat) := [(0, 0), (1, 0), (0, 1), (1, 1), (204799, 204800),
    (204800, 204800), (204801, 204800), (4294967295, 4294967295), (18446744073709551615, 4294967295)]
  for (b, r) in limits do
    for (m, l) in limits do
      for (s, k) in limits do
        let refs := NodeSpec.Resources.refOK b r
        let units := NodeSpec.Resources.unitsOK (m, s) (l, k)
        let ok := NodeSpec.Resources.check b r (m, s) (l, k)
        unless ok == ResourceLinks.resources b r m l s k do throw (IO.userError "resources differ")
        IO.println s!"resources {b} {r} {m} {l} {s} {k} {refs} {units} {ok}"

private def keys (mask : Nat) : List Nat :=
  [0, 1].filter (fun i => mask.testBit i)

private def observeDomain : IO Unit := do
  for s in [:4] do
    for r in [:4] do
      for c in [:4] do
        for u in [:4] do
          for k in [:3] do
            let ok := NodeSpec.Inputs.check (keys s) (keys r) (keys c) (keys u) k
            let ds := (keys s ++ keys r ++ keys c).map (keys u).contains
            unless ok == ResolvedInputs.guard (s != 0) ds (keys c).length k do
              throw (IO.userError "input domain differs")
            IO.println s!"inputs {s} {r} {c} {u} {k} {ok}"
  let bools := [false, true]
  for i in bools do
    for f in [none, some 0, some 18446744073709551615] do
      let tag := (f.map toString).getD "-"
      for c in [0, 1, 2, 3, 255] do
        for t in bools do
          for r in bools do
            for o in bools do
              let ok := ResolvedInputs.resolved i f c t r o
              IO.println s!"resolved {i} {tag} {c} {t} {r} {o} {ok}"

def main : IO Unit := do
  let locks : List Nat := [0, 1, 2, 42, 18446744073709551614, 18446744073709551615]
  let endpoints := none :: locks.map some
  let tag := fun (n : Option Nat) => (n.map toString).getD "-"
  for n in locks do
    for lo in endpoints do
      for hi in endpoints do
        IO.println s!"start {n} {tag lo} {tag hi} {TimeLeaves.start lo n}"
        IO.println s!"expire {n} {tag lo} {tag hi} {TimeLeaves.expire hi n}"
  observeNative
  observeWitnesses
  observeOutputs
  observeResources locks
  observeDomain
  observeStake locks
  observeCollateral
  observeFees
  let slots : List Nat := [0, 1, 2, 42, 43, 18446744073709551614, 18446744073709551615]
  let bounds := none :: slots.map some
  for expected in [false, true] do
    for provided in [none, some false, some true] do
      for (bytes, maximum) in [(0, 0), (1, 0), (16383, 16384), (16384, 16384),
          (16385, 16384), (4294967295, 4294967295), (18446744073709551615, 4294967295)] do
        for slot in slots do
          for lo in bounds do
            for hi in bounds do
              let result := match preflight expected provided bytes maximum slot lo hi with
                | .network => "network"
                | .size => "size"
                | .interval => "interval"
                | .accepted => "accepted"
              let ok := NodeSpec.Preflight.check slot lo hi bytes maximum
                (PreflightLinks.network expected) (provided.map PreflightLinks.network)
              unless ok == (result == "accepted") do throw (IO.userError "preflight decision differs")
              IO.println s!"{expected} {(provided.map toString).getD "-"} {bytes} {maximum} {slot} {tag lo} {tag hi} {result}"
