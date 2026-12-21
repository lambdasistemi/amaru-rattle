import TimeLeaves
import AmaruInterval
open NodeSpec.AmaruInterval

def main : IO Unit := do
  let locks : List Nat := [0, 1, 2, 42, 18446744073709551614, 18446744073709551615]
  let endpoints := none :: locks.map some
  let tag := fun (n : Option Nat) => (n.map toString).getD "-"
  for n in locks do
    for lo in endpoints do
      for hi in endpoints do
        IO.println s!"start {n} {tag lo} {tag hi} {TimeLeaves.start lo n}"
        IO.println s!"expire {n} {tag lo} {tag hi} {TimeLeaves.expire hi n}"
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
              IO.println s!"{expected} {(provided.map toString).getD "-"} {bytes} {maximum} {slot} {tag lo} {tag hi} {result}"
