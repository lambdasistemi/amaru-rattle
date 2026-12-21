import UTXOLinks
import CardanoScripts
import CardanoValue
import LedgerDecision

namespace LedgerLinks
open NodeSpec
variable {V U D : Type}

theorem address_iff (e : Nat) (a : Addresses.Address) :
    LedgerDecision.address e a.network a.bootstrapAttrs = true ↔ Addresses.valid e a = true := by
  obtain ⟨net, attrs⟩ := a
  cases attrs <;> simp [LedgerDecision.address, Addresses.valid, Nat.beq_eq, Nat.ble_eq]

def onAddresses (e : Nat) (ordinary : List Addresses.Address) (ret : Option Addresses.Address) :=
  (ordinary ++ ret.toList).map (fun a => LedgerDecision.address e a.network a.bootstrapAttrs)

def onWithdrawals (e : Nat) (ws : List Nat) := ws.map (fun n => Nat.beq n e)

theorem addresses_iff (e : Nat) (ordinary : List Addresses.Address)
    (ret : Option Addresses.Address) (ws : List Nat) :
    (NativeChildren.every (onAddresses e ordinary ret) = true ∧
     NativeChildren.every (onWithdrawals e ws) = true) ↔
      Addresses.check e ordinary ret ws = true := by
  simp only [NativeChildren.every_eq, onAddresses, onWithdrawals, List.all_map, List.all_eq_true,
    Function.comp_def, id_eq, address_iff, Addresses.check, Bool.and_eq_true, Nat.beq_eq, beq_iff_eq]

def run [DecidableEq V] (ops : Fees.Operations V) (r : UTXO.Resolved V)
    (expected : Bool) (provided : Option Bool)
    (ordinary : List Addresses.Address) (ret : Option Addresses.Address)
    (ws : List Nat) (f : Value.Flows V) :=
  LedgerDecision.ready (UTXOLinks.run ops r expected provided)
    (onAddresses r.expected ordinary ret) (onWithdrawals r.expected ws)
    (decide (Value.consumed ops f = Value.produced ops r.fee f)) (ops.coin f.mint)

theorem ready_iff [DecidableEq V] (ops : Fees.Operations V) (r : UTXO.Resolved V)
    (expected : Bool) (provided : Option Bool)
    (he : r.expected = PreflightLinks.network expected)
    (hp : r.network = provided.map PreflightLinks.network)
    (ordinary : List Addresses.Address) (ret : Option Addresses.Address)
    (ws : List Nat) (f : Value.Flows V) :
    run ops r expected provided ordinary ret ws f = true ↔ Value.all ops r ordinary ret ws f = true := by
  simp only [run, LedgerDecision.ready, Bool.and_eq_true, UTXOLinks.run_iff ops r expected provided he hp,
    Value.all, Addresses.combined, ← addresses_iff, Value.check_iff, decide_eq_true_eq,
    Nat.beq_eq, and_assoc]

def select (pre : Scripts.State U D) (e : Scripts.Effects U D) (path : Nat) :=
  if path = 1 then some (Scripts.ordinary pre e)
  else if path = 2 then some (Scripts.collateral pre e)
  else none

theorem select_eq (pre : Scripts.State U D) (e : Scripts.Effects U D) (ok ev tag cert : Bool) :
    select pre e (LedgerDecision.path ok ev tag cert) =
      if ok then Scripts.step pre e ev tag cert else none := by
  cases ok <;> cases ev <;> cases tag <;> cases cert <;> rfl

theorem post_iff [DecidableEq V] (ops : Fees.Operations V) (r : UTXO.Resolved V)
    (expected : Bool) (provided : Option Bool)
    (he : r.expected = PreflightLinks.network expected)
    (hp : r.network = provided.map PreflightLinks.network)
    (ordinary : List Addresses.Address) (ret : Option Addresses.Address)
    (ws : List Nat) (f : Value.Flows V)
    (pre post : Scripts.State U D) (e : Scripts.Effects U D) (ev tag cert : Bool) :
    select pre e (LedgerDecision.path (run ops r expected provided ordinary ret ws f) ev tag cert) =
      some post ↔
      Value.all ops r ordinary ret ws f = true ∧ Scripts.step pre e ev tag cert = some post := by
  rw [select_eq, ← ready_iff ops r expected provided he hp]
  cases run ops r expected provided ordinary ret ws f <;> simp

end LedgerLinks
