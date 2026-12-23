import FromWitness
import RustLinks

namespace FailureSet

open FromWitness
open NativeRust (Script)
open NodeSpec.Timelock (Context)
open RustLinks (fits asTree)

/-- Only the thresholds actually selected need to have an i64 representation. -/
def Sized (p : ProvidedAt) (need : List Nat) : Prop :=
  ∀ k ∈ need, ∀ t, p k = some (.native t) → fits t

def project (p : ProvidedAt) (need : List Nat) : NativeTree.Witnesses :=
  (requiredNatives p need).map (fun w => (w.1, asTree w.2))

theorem selected_iff (p : ProvidedAt) (need : List Nat) (k : Nat) (t : Script) :
    (k, t) ∈ requiredNatives p need ↔ k ∈ need ∧ p k = some (.native t) := by
  rw [requiredNatives, List.mem_filterMap]
  constructor
  · rintro ⟨j, hj, hjt⟩
    unfold selectNative at hjt
    split at hjt
    · simp only [Option.some.injEq, Prod.mk.injEq] at hjt
      obtain ⟨rfl,rfl⟩ := hjt
      exact ⟨hj, by assumption⟩
    all_goals contradiction
  · rintro ⟨hk, h⟩
    exact ⟨k, hk, by simp [selectNative, h]⟩

theorem rejected_iff (c : Context) (p : ProvidedAt) (need : List Nat)
    (ok : Sized p need) (k : Nat) :
    k ∈ failing c (requiredNatives p need) ↔
      k ∈ need ∧ ∃ t, p k = some (.native t) ∧ ¬NativeTree.Valid c (asTree t) := by
  rw [failing, List.mem_filterMap]
  constructor
  · rintro ⟨⟨j,t⟩, hw, hf⟩
    obtain ⟨hj, h⟩ := (selected_iff p need j t).mp hw
    simp only [failedKey] at hf
    cases hb : (FromRust.eval c t).pass
    · simp [hb] at hf
      subst j
      exact ⟨hj,t,h,fun ht => Bool.false_ne_true
        (hb.symm.trans ((RustLinks.passes_iff c t (ok _ hj t h)).mpr ht))⟩
    · simp [hb] at hf
  · rintro ⟨hk,t,h,hv⟩
    refine ⟨(k,t), (selected_iff p need k t).mpr ⟨hk,h⟩, ?_⟩
    have hf := mt (RustLinks.passes_iff c t (ok _ hk t h)).mp hv
    simp [failedKey, Bool.eq_false_iff.mpr hf]

theorem outcome (c : Context) (p : ProvidedAt) (need : List Nat) :
    checkRequired c p need = none ↔ failing c (requiredNatives p need) = [] := by
  unfold checkRequired
  cases h : requiredNatives p need with
  | nil => simp [failing]
  | cons w ws =>
    cases h' : failing c (w :: ws) <;> simp [h']

theorem payload (c : Context) (p : ProvidedAt) (need : List Nat) (bad : List Nat) :
    checkRequired c p need = some bad ↔
      failing c (requiredNatives p need) = bad ∧ bad ≠ [] := by
  unfold checkRequired
  cases h : requiredNatives p need with
  | nil => cases bad <;> simp [failing]
  | cons w ws =>
    cases h' : failing c (w :: ws) <;> cases bad <;> simp [h']

theorem native_success (c : Context) (p : ProvidedAt) (need : List Nat) (ok : Sized p need) :
    checkRequired c p need = none ↔ NativeTree.NativeValid c need (project p need) := by
  rw [outcome]
  constructor
  · intro empty w hw _
    obtain ⟨⟨k,t⟩, ht, rfl⟩ := List.mem_map.mp hw
    obtain ⟨hk,h⟩ := (selected_iff p need k t).mp ht
    apply (RustLinks.passes_iff c t (ok k hk t h)).mp
    cases hb : (FromRust.eval c t).pass with
    | true => rfl
    | false =>
      have mem : k ∈ failing c (requiredNatives p need) :=
        List.mem_filterMap.mpr ⟨(k,t), ht, by simp [failedKey, hb]⟩
      rw [empty] at mem
      contradiction
  · intro valid
    cases hbad : failing c (requiredNatives p need) with
    | nil => rfl
    | cons k ks =>
      have hk : k ∈ failing c (requiredNatives p need) := by rw [hbad]; exact .head _
      exfalso
      obtain ⟨hn,t,h,hv⟩ := (rejected_iff c p need ok k).mp hk
      exact hv (valid (k,asTree t) (List.mem_map.mpr
        ⟨(k,t), (selected_iff p need k t).mpr ⟨hn,h⟩, rfl⟩) hn)


theorem payload_iff (c : Context) (p : ProvidedAt) (need : List Nat)
    (ok : Sized p need) (bad : List Nat) (err : checkRequired c p need = some bad) (k : Nat) :
    k ∈ bad ↔ k ∈ need ∧ ∃ t, p k = some (.native t) ∧ ¬NativeTree.Valid c (asTree t) := by
  rw [← ((payload c p need bad).mp err).1, rejected_iff c p need ok k]

open WitnessChecks

def diagnose (c : Context) (p : ProvidedAt) (need refs supplied : List Nat) :=
  match checkRequired c p need with
  | some _ => 1
  | none => first []
      (need.map fun k => available (refs.contains k) (supplied.contains k))
      (supplied.map fun k => allowed (need.contains k) (refs.contains k))

theorem all_native (c : Context) (need : List Nat) (ws : NativeTree.Witnesses) :
    NativeChildren.every (ws.map fun w => nativeOK (need.contains w.1) (NativeTree.run c w.2)) =
      true ↔ NativeTree.NativeValid c need ws := by
  simp only [NativeChildren.every_eq, List.all_map, List.all_eq_true, Function.comp_def,
    id_eq, nativeOK, Bool.or_eq_true, Bool.not_eq_true', Bool.eq_false_iff,
    ne_eq, List.contains_iff_mem, NativeTree.tree_iff, NativeTree.NativeValid]
  constructor
  · exact fun f w hw h => (f w hw).resolve_left (fun hn => hn h)
  · intro valid w hw
    by_cases h : w.1 ∈ need
    · exact .inr (valid w hw h)
    · exact .inl h

theorem diagnostic_eq (c : Context) (p : ProvidedAt) (need refs supplied : List Nat)
    (ok : Sized p need) :
    diagnose c p need refs supplied = NativeTree.inspect c need refs supplied (project p need) := by
  have eq := (native_success c p need ok).trans (all_native c need (project p need)).symm
  unfold diagnose NativeTree.inspect first
  cases h : checkRequired c p need with
  | none => rw [ite_eq_left (eq.mp h)]; rfl
  | some bad => rw [ite_eq_right (mt eq.mpr (by rw [h]; intro absurd; contradiction))]

theorem coverage_iff (c : Context) (p : ProvidedAt) (need refs supplied : List Nat)
    (ok : Sized p need) :
    diagnose c p need refs supplied = 0 ↔
      checkRequired c p need = none ∧ NodeSpec.Timelock.Coverage need refs supplied := by
  rw [diagnostic_eq c p need refs supplied ok, NativeTree.inspect_valid,
    native_success c p need ok]

end FailureSet
