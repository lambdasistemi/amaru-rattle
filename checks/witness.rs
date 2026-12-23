// The scalar labels preserve equality and ordering. The observer supplies
// decoded scripts and the key set, then runs the pinned selection and checks.
use super::{pure, ValidityInterval};
use std::collections::{BTreeMap, BTreeSet};

type Hash<const L: usize> = u64;
const SCRIPT: usize = 28;
type NativeScript = super::Native;
type WitnessSet = BTreeMap<u64, ProvidedScript<'static>>;

#[derive(Clone, Copy)]
enum ProvidedScript<'a> {
    Native(&'a NativeScript),
    PlutusV1,
    PlutusV2,
    PlutusV3,
}
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
struct RequiredScript { hash: u64 }
enum InvalidScripts {
    MissingRequiredScripts(BTreeSet<u64>),
    ExtraneousScriptWitnesses(BTreeSet<u64>),
    ScriptWitnessNotValidatingUTXOW(BTreeSet<u64>),
}
trait WitnessSlice {
    fn known_scripts(&self) -> impl Iterator<Item = (u64, ProvidedScript<'static>)>;
}
impl WitnessSlice for WitnessSet {
    fn known_scripts(&self) -> impl Iterator<Item = (u64, ProvidedScript<'static>)> {
        self.iter().map(|(h, s)| (*h, *s))
    }
}
fn collect_witness_scripts(w: &WitnessSet) -> WitnessSet { w.clone() }
fn collect_verification_key_hashes(_: &WitnessSet) -> BTreeSet<u64> { BTreeSet::from([1]) }
include!("resolve.rs");
include!("native_check.rs");

fn labels(bits: u64) -> impl Iterator<Item = u64> {
    (0..3).filter(move |k| bits & (1 << k) != 0)
}
fn script_map(mask: u64, pass: u64, phase2: u64) -> WitnessSet {
    const YES: NativeScript = NativeScript::VerificationKey(1);
    const NO: NativeScript = NativeScript::VerificationKey(0);
    labels(mask).map(|k| {
        let v = if phase2 & (1 << k) != 0 {
            match k {
                0 => ProvidedScript::PlutusV1,
                1 => ProvidedScript::PlutusV3,
                _ => ProvidedScript::PlutusV2,
            }
        } else if pass & (1 << k) != 0 {
            ProvidedScript::Native(&YES)
        } else {
            ProvidedScript::Native(&NO)
        };
        (k, v)
    }).collect()
}

fn run(n: u64, r: u64, w: u64, p: u64, phase: u64) {
    let needs: BTreeSet<_> = labels(n).map(|hash| RequiredScript { hash }).collect();
    let required = needs.iter().map(|s| &s.hash).collect();
    let mut references = script_map(r, p, phase);
    let direct = script_map(w, p, phase);
    let (provided, witnessed, referenced) =
        collect_provided_scripts(&mut references, &required, &direct);
    let set = |bits| labels(bits).collect::<BTreeSet<_>>();
    assert_eq!(provided.keys().copied().collect::<BTreeSet<_>>(), set(w | (n & r)));
    assert_eq!(witnessed, set(w));
    assert_eq!(referenced, set(n & r));
    let native = execute(&provided, &required, &direct, ValidityInterval::new(None, None));
    // Separately observe coverage even when validation would stop at native.
    let coverage = fail_on_script_symmetric_differences(needs, &provided, &witnessed, &referenced);
    let mask = |xs: BTreeSet<u64>| xs.into_iter().fold(0u64, |bits, k| bits | (1 << k));
    let (rejected, invalid) = match native {
        Err(InvalidScripts::ScriptWitnessNotValidatingUTXOW(xs)) => {
            assert_eq!(xs, set(n & (w | r) & !phase & !p));
            (true, mask(xs))
        }
        Ok(()) => (false, 0),
        _ => panic!("unexpected native error"),
    };
    let (code, coverage_keys) = match coverage {
        Err(InvalidScripts::MissingRequiredScripts(xs)) => {
            assert_eq!(xs, set(n & !(w | r)));
            (2, mask(xs))
        }
        Err(InvalidScripts::ExtraneousScriptWitnesses(xs)) => {
            assert_eq!(xs, set(w & (!n | r)));
            (3, mask(xs))
        }
        Ok(resolved) => {
            assert_eq!(resolved.into_iter().map(|(s, _)| s.hash).collect::<BTreeSet<_>>(), set(n));
            (0, 0)
        }
        _ => panic!("unexpected coverage error"),
    };
    let result = if rejected { 1 } else { code };
    let has = |mask: u64, k: u64| mask & (1 << k) != 0;
    let valid: Vec<_> = labels((w | r) & !phase)
        .map(|k| pure::native_ok(has(n, k), has(p, k))).collect();
    let available: Vec<_> = labels(n).map(|k| pure::available(has(r, k), has(w, k))).collect();
    let allowed: Vec<_> = labels(w).map(|k| pure::allowed(has(n, k), has(r, k))).collect();
    assert_eq!(pure::witness_error(&valid, &available, &allowed), result);
    let payload = if rejected { invalid } else { coverage_keys };
    println!("witness {n} {r} {w} {p} {phase} {rejected} {code} {result} {invalid} {coverage_keys} {payload}");
}
// Deliberately different scalar values at one label make the source
// preference observable. These are adapter tests, not hashed witnesses.
fn check_preference() {
    for k in 0..3 {
        for pass in [0, 1 << k] {
            let bit = 1 << k;
            let direct = script_map(bit, bit ^ pass, 0);
            for needed in [false, true] {
                let mut known = script_map(bit, pass, 0);
                let hashes = if needed { BTreeSet::from([&k]) } else { BTreeSet::new() };
                let (provided, witnessed, refs) =
                    collect_provided_scripts(&mut known, &hashes, &direct);
                assert_eq!(witnessed, BTreeSet::from([k]));
                assert_eq!(refs.contains(&k), needed);
                let ProvidedScript::Native(script) = provided[&k] else { panic!("expected native") };
                assert_eq!(script.eval(&BTreeSet::from([1]), ValidityInterval::new(None, None)),
                           if needed { pass != 0 } else { pass == 0 });
            }
        }
    }
}

pub fn observe() {
    check_preference();
    for n in 0..8 {
        for r in 0..8 {
            for w in 0..8 {
                for p in 0..8 {
                    for phase in 0..8 {
                        run(n, r, w, p, phase);
                    }
                }
            }
        }
    }
}
