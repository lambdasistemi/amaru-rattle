import RustLinks
import ResolveSources
import NativeVisits
import TreeCorrespondence
import WitnessFold
import BatchLinks
import ProposalDeposits
import PoolDeposits
import StakeSequence
import FundingLinks
import TransitionLinks
import LedgerLinks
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
  for price in [0, 1, 2, 42, 100000000000, 18446744073709551615] do
    for n in [0, 1, 2, 3, 7, 23, 24, 64] do
      if price * n ≤ 18446744073709551615 then
        let pp : NodeSpec.DepositUpdate.Prices := ⟨7, 13, price⟩
        let body : NodeSpec.DepositUpdate.Body := ⟨4, n, [.regPool 4]⟩
        let old : NodeSpec.DepositUpdate.Book := fun _ => none
        let updated := NodeSpec.DepositUpdate.update pp body old
        let due := ProposalDeposits.increase old updated 4 n
        for supplied in [false, true] do
          if supplied || n == 0 then IO.println s!"proposals {price} {n} {supplied} {due}"
  IO.println s!"wideproposals {18446744073709551615 * 18446744073709551615}"
  for prior in [none, some 0, some 42] do
    for p in [0, 5, 9] do
      for q in [0, 5, 9] do
        for a in [:4] do
          for b in [:4] do
            let showOpt := fun (x : Option Nat) => (x.map toString).getD "-"
            let next := fun (old : Option Nat) (tag price : Nat) =>
              let book : NodeSpec.DepositUpdate.Book := fun _ => old
              let certs := if tag % 2 == 1 then [NodeSpec.DepositUpdate.Certificate.regPool 7] else []
              if tag >= 2 then
                NodeSpec.DepositUpdate.update ⟨0, price, 0⟩ ⟨4, 0, certs⟩ book (.pool 7)
              else old
            let first := next prior a p
            let last := next first b q
            IO.println s!"poolsteps {showOpt prior} {p} {q} {a} {b} {showOpt first} {showOpt last}"
  for view in [:4] do
    for old in amounts do
      for price in [0, 1, 2, 42, 500000000, 9223372036854775807] do
        let prior := match view with
          | 0 => none
          | 3 => some price
          | _ => some old
        let pp : NodeSpec.DepositUpdate.Prices := ⟨0, price, 0⟩
        let held := NodeSpec.DepositUpdate.certs pp (.pool 7) [.regPool 7, .regPool 7] prior
        let some held := held | throw <| IO.userError "missing pool deposit"
        let due := PoolDeposits.charge (view == 1 || view == 2) (view == 3) price
        unless prior.getD 0 + due == held do throw <| IO.userError "incorrect pool charge"
        IO.println s!"pool {view} {old} {price} {due} {held}"
  for live in [false, true] do
    let a : Option Account := if live then some ⟨42, 0, some .abstain⟩ else none
    for p in amounts do
      for d in amounts do
        for q in amounts do
          for r in amounts do
            let ok := match StakeSequence.close a p d q r with
              | some none => true
              | none => false
              | _ => panic! "retirement left an account"
            IO.println s!"close {live} {p} {d} {q} {r} {ok}"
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
      let raw := (List.range len).foldr (fun i rest =>
        NativeRust.Children.cons (.key (if mask.testBit i then 1 else 0)) rest) .nil
      let count := ((xs.map v).filter id).length
      let a := Script.every xs
      let b := Script.one xs
      for n in ns do
        let t := Script.threshold n.toNat xs
        let tree := Script.threshold 2 [a, b, t]
        unless NativeLinks.run c tree == v tree do throw (IO.userError "composition differs")
        let examined := NativePrefix.examined n.toNat (xs.map v)
        let result := FromRust.eval c (.atLeast n raw)
        let nested := FromRust.eval c (.atLeast 2
          (.cons (.all raw) (.cons (.any raw) (.cons (.atLeast n raw) .nil))))
        unless result.pass == v t && result.calls == examined + 1 &&
            nested.pass == v tree &&
            nested.calls == (NativeVisits.scan c (TreeCorrespondence.encode tree)).calls do
          throw (IO.userError "signed source evaluation differs")
        unless NativePrefix.accepted n.toNat (xs.map v) == v t do
          throw (IO.userError "threshold differs")
        IO.println s!"native {len} {mask} {n} {count} {v a} {v b} {v t} {v tree} {examined}"


open NodeSpec.Timelock in
private def observeMixed : IO Unit := do
  let ops : TreeFold.Decisions := ⟨NativeChildren.signedBy, TimeLeaves.start, TimeLeaves.expire,
    NativeChildren.every, NativeChildren.one, NativeChildren.atLeast⟩
  for mask in [:4] do
    for lo in [:4] do
      for hi in [:4] do
        let c : Context := ⟨[0,1].filter mask.testBit,
          if lo == 0 then none else some (8 + lo),
          if hi == 0 then none else some (18 + hi)⟩
        let left := Script.one [.sig 0, .start 10]
        let right := Script.every [.sig 1, .expire 20]
        let a := NativeRust.Script.any (.cons (.key 0) (.cons (.invalidBefore 10) .nil))
        let b := NativeRust.Script.all (.cons (.key 1) (.cons (.invalidAfter 20) .nil))
        for m in [:6] do
          let inner := Script.threshold m [left, right, left]
          for n in [:6] do
            let outer := Script.threshold n [right, inner, left, inner]
            let x := NativeRust.Script.atLeast m (.cons a (.cons b (.cons a .nil)))
            let y := NativeRust.Script.atLeast n (.cons b (.cons x (.cons a (.cons x .nil))))
            for t in [left, right, inner, outer], raw in [a, b, x, y] do
              let r := FromRust.eval c raw
              let u := TreeCorrespondence.encode t
              unless TreeFold.visit ops c u == eval c t && NativeTree.run c u == eval c t &&
                  (NativeVisits.scan c u).pass == eval c t && r.pass == eval c t &&
                  r.calls == (NativeVisits.scan c u).calls do
                throw (IO.userError "mixed traversal differs")
            let cost := fun t => (NativeVisits.scan c (TreeCorrespondence.encode t)).calls
            IO.println s!"mixed {mask} {lo} {hi} {m} {n} {eval c left} {eval c right} {eval c inner} {eval c outer} {cost left} {cost right} {cost inner} {cost outer}"

open NodeSpec.Timelock in
private def observeWitnesses : IO Unit := do
  let c : Context := ⟨[1], none, none⟩
  let labels := fun (bits : Nat) => (List.range 3).filter bits.testBit
  for n in [:8] do
    for r in [:8] do
      for w in [:8] do
        for p in [:8] do
          for phase in [:8] do
            let need := labels n
            let refs := labels r
            let direct := labels w
            let scripts : Witnesses := ((labels (w ||| r)).filter fun k => !phase.testBit k).map
              fun k => (k, Script.sig (if p.testBit k then 1 else 0))
            let result := WitnessLinks.inspect c need refs direct scripts
            let ws := TreeCorrespondence.witnesses scripts
            unless NativeTree.inspect c need refs direct ws == result &&
                NativeTree.checkScripts c need refs direct ws == checkScripts c need refs direct scripts &&
                NativeTree.authorize c need ws == authorize c need scripts do
              throw (IO.userError "tree witnesses differ")
            let bad := !scripts.all fun s => !need.contains s.1 || eval c s.2
            let cover := WitnessLinks.inspect c need refs direct []
            unless (result == 0) == checkScripts c need refs direct scripts do
              throw (IO.userError "script selection differs")
            let provided := fun (k : Nat) =>
              if phase.testBit k then
                if k == 0 then FromWitness.Provided.plutusV1
                else if k == 1 then .plutusV3 else .plutusV2
              else .native (.key (if p.testBit k then 1 else 0))
            let entries := fun (ks : List Nat) => ks.map fun k => (k, provided k)
            let known := entries refs
            let supplied := entries direct
            let lookup := FromCoverage.mergeSources need known supplied
            let referenced := FromCoverage.referencedKeys need known
            let native := FromWitness.checkRequired c lookup need
            let coverage := FromCoverage.symmetric lookup need referenced direct
            let combined := FromCoverage.validateSources c need known supplied
            let bits := fun (ks : List Nat) => ks.foldl (fun m k => m ||| (1 <<< k)) 0
            unless native.isSome == bad && coverage.code == cover && combined.code == result do
              throw (IO.userError "generated witness diagnosis differs")
            IO.println s!"witness {n} {r} {w} {p} {phase} {bad} {cover} {result} {bits (native.getD [])} {bits coverage.keys} {bits combined.keys}"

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

private def observeFunding : IO Unit := do
  let ops : NodeSpec.Fees.Operations Nat := ⟨id, id, Nat.add⟩
  let maxCoin := 18446744073709551615
  let pairs := [(0, 0), (3, 7), (7, 3), (4, 4), (0, maxCoin), (maxCoin, 0),
    (9223372036854775807, 9223372036854775808)]
  for s in [1:4] do
    for r in [:4] do
      for c in [:4] do
        for scripts in [:4] do
          for (a, b) in pairs do
            let old := fun i : Nat =>
              if i < 2 then some (if i == 0 then a else b, !scripts.testBit i) else none
            let rows := fun m => NodeSpec.Funding.entries old (keys m)
            let sum := fun m => NodeSpec.Funding.balance ops Prod.fst (rows m)
            let locks := (rows c).map (fun x => x.2.2)
            let check := fun m => FundingLinks.total (FundingLinks.amounts ops Prod.fst (rows m))
            unless sum s == check s && sum c == check c && locks.all id == NativeChildren.every locks do
              throw (IO.userError "funding differs")
            IO.println s!"funding {s} {r} {c} {scripts} {a} {b} {sum s} {sum c} {locks.all id}"
  IO.println s!"wide {FundingLinks.total [maxCoin, maxCoin]}"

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

private def observeLedger : IO Unit := do
  for e in [0, 1] do
    for n in [0, 1] do
      for a in [none, some 0, some 63, some 64, some 65, some 18446744073709551615] do
        let tag := (a.map toString).getD "-"
        let ok := NodeSpec.Addresses.valid e ⟨n, a⟩
        unless ok == LedgerDecision.address e n a do throw (IO.userError "address differs")
        IO.println s!"address {e} {n} {tag} {ok}"
  let bools := [false, true]
  for p in bools do
    for a in [:4] do
      for w in [:4] do
        for b in bools do
          for m in [0, 1, 18446744073709551615] do
            let flags := fun (x : Nat) => [x.testBit 0, x.testBit 1]
            let ok := LedgerDecision.ready p (flags a) (flags w) b m
            IO.println s!"ready {p} {a} {w} {b} {m} {ok}"
    for e in bools do
      for t in bools do
        for c in bools do
          let path := LedgerDecision.path p e t c
          let pre : NodeSpec.Scripts.State Nat Nat := ⟨0, 10, 7, 4⟩
          let effects : NodeSpec.Scripts.Effects Nat Nat := ⟨1, 2, 9, 3, 5, 6⟩
          let post := if p then NodeSpec.Scripts.step pre effects e t c else none
          let target := if path == 1 then some ⟨1, 13, 9, 10⟩
            else if path == 2 then some ⟨2, 15, 7, 4⟩ else (none : Option (NodeSpec.Scripts.State Nat Nat))
          unless post == target do throw (IO.userError "post-state differs")
          IO.println s!"path {p} {e} {t} {c} {path}"

private def observeLookup : IO Unit := do
  let entries : List (Option Nat) := [none, some 0, some 1, some 18446744073709551615]
  let cell := fun (v : Option Nat) => (v.map toString).getD "-"
  for path in [0, 1, 2, 3, 255] do
    for old in entries do
      for s in [false, true] do
        for c in [false, true] do
          for o in entries do
            for r in entries do
              let result := MapDecision.lookup path old s c o r
              let pre : NodeSpec.Transition.State Nat Nat := ⟨fun _ => old, 0, 0, 0⟩
              let changes : NodeSpec.Map.Changes Nat Nat Nat :=
                ⟨fun _ => s, fun _ => c, fun _ => o, fun _ => r, 0, 0, 0, 0⟩
              let target := LedgerLinks.select pre (NodeSpec.Map.effects pre.utxo changes) path
              unless result == target.map (fun post => post.utxo 0) do
                throw (IO.userError "post-state lookup differs")
              IO.println s!"lookup {path} {cell old} {s} {c} {cell o} {cell r} {result.isSome} {cell result.join}"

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
  observeMixed
  observeWitnesses
  observeOutputs
  observeResources locks
  observeDomain
  observeFunding
  observeLedger
  observeLookup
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
