// Feed the original resolver two possible input labels, one coin per UTxO.
// Scripts and witness effects are outside this projection.
use super::pure;
use std::collections::BTreeSet as Set;
type TransactionInput = u64;
const PROTOCOL_VERSION_11: u64 = 11;
struct ProtocolParameters {
    protocol_version: u64,
    max_collateral_inputs: u64,
    max_ref_script_size_per_tx: u32,
}
enum InvalidInputs {
    EmptyInputSet,
    UnknownInput(u64),
    NonDisjointRefInputs { intersection: Vec<u64> },
    TooManyCollateralInputs { provided: usize, allowed: usize },
    RefScriptSizeTooBig { provided: u64, allowed: u64 },
}
struct Balance(u64);
impl Balance { fn empty() -> Self { Self(0) } }
impl std::ops::AddAssign<&u64> for Balance {
    fn add_assign(&mut self, value: &u64) { self.0 += value; }
}
struct Script;
impl Script {
    fn script_hash(&self) -> u64 { unreachable!() }
    fn len(&self) -> u64 { unreachable!() }
}
#[derive(Clone)]
enum MemoizedDatum { Hash(Box<u64>), None, Inline(u64) }
struct Byron { root: u64 }
struct Shelley;
impl Shelley {
    fn payment(&self) -> &Self { self }
    fn is_script(&self) -> bool { false }
    fn as_hash(&self) -> u64 { 0 }
}
enum Address { Byron(Byron), Shelley(Shelley) }
struct Output { address: Address, datum: MemoizedDatum, script: Option<Script>, value: u64 }
enum RedeemerTag { Spend }
struct RequiredScript { hash: u64, purpose: RedeemerTag, index: u32, datum: MemoizedDatum }
trait UtxoSlice { fn lookup(&self, input: &u64) -> Option<&Output>; }
trait BalanceSlice { fn consume_value(&mut self, _: &u64) {} }
trait WitnessSlice {
    fn allow_supplemental_datum(&mut self, _: u64) { unreachable!() }
    fn acknowledge_script(&mut self, _: u64, _: u64) { unreachable!() }
    fn require_bootstrap_witness(&mut self, _: u64) { unreachable!() }
    fn require_script_witness(&mut self, _: RequiredScript) { unreachable!() }
    fn require_verification_key_witness(&mut self, _: u64) {}
}
impl UtxoSlice for Set<u64> {
    fn lookup(&self, input: &u64) -> Option<&Output> {
        static COIN: Output = Output {
            address: Address::Shelley(Shelley), datum: MemoizedDatum::None, script: None, value: 1,
        };
        self.contains(input).then_some(&COIN)
    }
}
impl BalanceSlice for Set<u64> {}
impl WitnessSlice for Set<u64> {}
include!("resolver.rs");

fn keys(mask: u64) -> Vec<u64> {
    (0..2).filter(|i| mask & (1 << i) != 0).collect()
}

pub fn observe() {
    for s in 0..4 {
        for r in 0..4 {
            for c in 0..4 {
                for u in 0..4 {
                    for k in 0..3 {
                        let spend: Set<u64> = keys(s).into_iter().collect();
                        let refs = keys(r);
                        let collateral = keys(c);
                        let context: Set<u64> = keys(u).into_iter().collect();
                        let params = ProtocolParameters { protocol_version: PROTOCOL_VERSION_11,
                            max_collateral_inputs: k, max_ref_script_size_per_tx: 0 };
                        let references = (!refs.is_empty()).then_some(refs.as_slice());
                        let domain: Vec<_> = spend.iter().chain(&refs).chain(&collateral)
                            .map(|x| context.contains(x)).collect();
                        let expected = pure::input_guard(s != 0, &domain, collateral.len() as u64, k);
                        for resolve in [when_valid::<Set<u64>>, when_invalid::<Set<u64>>] {
                            let result = resolve(&mut context.clone(), spend.clone(), references,
                                                 collateral.clone(), &params);
                            assert_eq!(result.is_ok(), expected);
                            match result {
                                Ok(v) => {
                                    assert_eq!(v.spent, keys(s));
                                    assert_eq!(v.collateral_inputs, collateral);
                                    assert_eq!(v.collateral.provided, collateral.len());
                                    assert_eq!(v.collateral.value.0, collateral.len() as u64);
                                    assert!(v.collateral.locked_at_script.is_none());
                                    assert_eq!(v.ref_scripts_size, 0);
                                }
                                Err(InvalidInputs::EmptyInputSet) => assert_eq!(s, 0),
                                Err(InvalidInputs::UnknownInput(x)) => {
                                    assert!(!context.contains(&x));
                                    assert!(spend.contains(&x) || refs.contains(&x) || collateral.contains(&x));
                                }
                                Err(InvalidInputs::TooManyCollateralInputs { provided, allowed }) =>
                                    assert_eq!((provided, allowed), (collateral.len(), k as usize)),
                                _ => panic!("unexpected failure on key-only inputs at protocol version 11"),
                            }
                        }
                        println!("inputs {s} {r} {c} {u} {k} {expected}");
                    }
                }
            }
        }
    }

    // Exercise the new combination separately from the original resolver.
    for i in [false, true] {
        for f in [None, Some(0), Some(u64::MAX)] {
            for c in [0, 1, 2, 3, 255] {
                for t in [false, true] {
                    for r in [false, true] {
                        for o in [false, true] {
                            let ok = pure::resolved(i, f, c, t, r, o);
                            let tag = f.map_or("-".to_owned(), |x| x.to_string());
                            println!("resolved {i} {tag} {c} {t} {r} {o} {ok}");
                        }
                    }
                }
            }
        }
    }
}
