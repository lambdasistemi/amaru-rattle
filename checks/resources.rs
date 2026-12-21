// Inputs are the resolved script-byte count and total execution units.
// The observers retain the original limit checks and rejection payloads.
use super::pure;
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
struct Units { mem: u64, steps: u64 }
struct ProtocolParameters {
    max_ref_script_size_per_tx: u32,
    max_tx_ex_units: Units,
}
struct WitnessSet(Units);
impl WitnessSet {
    fn total_ex_units(&self) -> Units { self.0 }
}
enum InvalidScripts { TooManyExUnits { provided: Units, max: Units } }
include!("units.rs");

type TransactionInput = u64;
type Set<T> = Vec<T>;
pub(crate) trait UtxoSlice { fn total(&self) -> u64; }
pub(crate) trait WitnessSlice {}
pub(crate) trait BalanceSlice { fn produce_lovelace(&mut self, n: u64); }
impl UtxoSlice for u64 { fn total(&self) -> u64 { *self } }
impl WitnessSlice for u64 {}
impl BalanceSlice for u64 {
    fn produce_lovelace(&mut self, _: u64) { panic!("unexpected callback") }
}
struct ResolvedInputs { ref_scripts_size: u64 }
impl ResolvedInputs {
    fn new<C: UtxoSlice>(c: &mut C, _: Set<u64>, _: Option<&[u64]>, _: Vec<u64>,
                          _: &ProtocolParameters) -> Result<Self, InvalidInputs> {
        Ok(Self { ref_scripts_size: c.total() })
    }
}
enum InvalidInputs { RefScriptSizeTooBig { provided: u64, allowed: u64 } }
include!("ref_limit.rs");

type Lovelace = u64;
pub(crate) trait PotsSliceMut {
    fn treasury(&self) -> u64;
    fn add_donation(&mut self, n: u64);
}
struct Pots { expected: u64, balance: Vec<u64>, donations: Vec<u64> }
impl PotsSliceMut for Pots {
    fn treasury(&self) -> u64 { self.expected }
    fn add_donation(&mut self, n: u64) { self.donations.push(n); }
}
impl BalanceSlice for Pots {
    fn produce_lovelace(&mut self, n: u64) { self.balance.push(n); }
}
enum InvalidTreasury { ValueMismatch { provided: u64, expected: u64 } }
mod treasury {
    use super::*;
    include!("treasury_body.rs");
}

pub fn observe() {
    let optional = [None, Some(0), Some(1), Some(2), Some(42), Some(u64::MAX - 1), Some(u64::MAX)];
    let tag = |v: Option<u64>| v.map_or("-".to_owned(), |x| x.to_string());
    for amount in optional.into_iter().flatten() {
        for d in optional {
            for donation in optional {
                let fresh = || Pots { expected: amount, balance: vec![], donations: vec![] };
                let mut valid = fresh();
                let pass = match treasury::when_valid(&mut valid, d, donation) {
                    Ok(()) => true,
                    Err(InvalidTreasury::ValueMismatch { provided, expected }) => {
                        assert_eq!((Some(provided), expected), (d, amount));
                        false
                    }
                };
                assert_eq!(pass, pure::treasury(amount, d));
                let events: Vec<_> = donation.into_iter().collect();
                let credited: Vec<_> = donation.filter(|_| pass).into_iter().collect();
                assert_eq!(valid.balance, credited);
                assert_eq!(valid.donations, credited);
                let mut invalid = fresh();
                treasury::when_invalid(&mut invalid, donation);
                assert_eq!(invalid.balance, events);
                assert!(invalid.donations.is_empty());
                println!("treasury {amount} {} {} {pass}", tag(d), tag(donation));
            }
        }
    }

    let limits = [(0u64, 0u64), (1, 0), (0, 1), (1, 1), (204799, 204800), (204800, 204800),
                  (204801, 204800), (4294967295, 4294967295), (u64::MAX, 4294967295)];
    for (b, r) in limits {
        for (m, l) in limits {
            for (s, k) in limits {
                let required = Units { mem: m, steps: s };
                let allowed_units = Units { mem: l, steps: k };
                let pp = ProtocolParameters { max_ref_script_size_per_tx: r.try_into().unwrap(),
                                              max_tx_ex_units: allowed_units };
                let mut total = b;
                let refs = match when_valid(&mut total, vec![], None, vec![], &pp) {
                    Ok(found) => { assert_eq!(found.ref_scripts_size, b); true }
                    Err(InvalidInputs::RefScriptSizeTooBig { provided, allowed }) => {
                        assert_eq!((provided, allowed), (b, r)); false
                    }
                };
                let units = match fail_on_too_many_ex_units(&WitnessSet(required), &pp) {
                    Ok(()) => true,
                    Err(InvalidScripts::TooManyExUnits { provided, max }) => {
                        assert_eq!((provided, max), (required, allowed_units)); false
                    }
                };
                assert_eq!(refs, pure::resources(b, r, 0, 0, 0, 0));
                assert_eq!(units, pure::resources(0, 0, m, l, s, k));
                let ok = refs && units;
                assert_eq!(ok, pure::resources(b, r, m, l, s, k));
                println!("resources {b} {r} {m} {l} {s} {k} {refs} {units} {ok}");
            }
        }
    }
}
