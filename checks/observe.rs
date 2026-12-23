// Scalar adapters for the extracted functions. No CBOR or ledger state.
type Slot = u64;
type Network = bool;
struct ProtocolParameters {
    max_transaction_size: u32,
}
enum PhaseOneError {
    TooLarge {
        provided: u64,
        maximum: u64,
    },
    InvalidNetwork {
        expected: Network,
        provided: Network,
    },
}
mod kernel {
    include!("kernel.rs");
}
use kernel::ValidityInterval;
enum InvalidValidityInterval {
    OutsideValidityInterval {
        slot: Slot,
        validity_interval: ValidityInterval,
    },
}
include!("interval.rs");
include!("guards.rs");

mod pure {
    include!("pure.rs");
}

#[derive(Debug, PartialEq, Eq)]
enum Outcome {
    Continue,
    Network(Network, Network),
    Size(u64, u64),
    Interval(Slot, Option<Slot>, Option<Slot>),
}

mod accounts;
mod pools;
mod proposal_adapter;
mod witness;
mod outputs;
mod resources;
mod input_domain;
mod ledger_adapter;
mod collateral;
mod fees_adapter;
fn main() {
    observe_time();
    observe_native();
    observe_mixed();
    witness::observe();
    outputs::observe();
    resources::observe();
    input_domain::observe();
    input_domain::funding();
    ledger_adapter::observe();
    proposal_adapter::observe();
    pools::observe();
    accounts::observe();
    collateral::observe();
    fees_adapter::observe_fees();
    let slots = [0, 1, 2, 42, 43, u64::MAX - 1, u64::MAX];
    let bounds = [None]
        .into_iter()
        .chain(slots.map(Some))
        .collect::<Vec<_>>();
    for expected in [false, true] {
        for provided in [None, Some(false), Some(true)] {
            for (bytes, maximum) in [
                (0, 0),
                (1, 0),
                (16383, 16384),
                (16384, 16384),
                (16385, 16384),
                (u32::MAX as u64, u32::MAX),
                (u64::MAX, u32::MAX),
            ] {
                let pp = ProtocolParameters {
                    max_transaction_size: maximum,
                };
                for slot in slots {
                    for &lo in &bounds {
                        for &hi in &bounds {
                            let interval = ValidityInterval::new(lo, hi);
                            let original = match fail_on_network_mismatch(provided, expected)
                                .and_then(|_| fail_on_tx_size_too_large(bytes, &pp))
                            {
                                Err(PhaseOneError::InvalidNetwork { expected, provided }) => {
                                    Outcome::Network(expected, provided)
                                }
                                Err(PhaseOneError::TooLarge { provided, maximum }) => {
                                    Outcome::Size(provided, maximum)
                                }
                                Ok(()) => match execute(interval, slot) {
                                    Ok(()) => Outcome::Continue,
                                    Err(InvalidValidityInterval::OutsideValidityInterval {
                                        slot: at,
                                        validity_interval: iv,
                                    }) => Outcome::Interval(at, iv.lower_bound(), iv.upper_bound()),
                                },
                            };
                            // The proposed Rust core and the Rattle library share function bodies.
                            let proposed = match pure::preflight(
                                expected, provided, bytes, maximum, slot, lo, hi,
                            ) {
                                0 => Outcome::Continue,
                                1 => Outcome::Network(
                                    expected,
                                    provided.expect("missing network on rejection"),
                                ),
                                2 => Outcome::Size(bytes, u64::from(maximum)),
                                3 => Outcome::Interval(slot, lo, hi),
                                other => panic!("unknown result {other}"),
                            };
                            assert_eq!(original, proposed);
                            let result = match original {
                                Outcome::Network(..) => "network",
                                Outcome::Size(..) => "size",
                                Outcome::Interval(..) => "interval",
                                Outcome::Continue => "accepted",
                            };
                            let tag = |v: Option<u64>| v.map_or("-".to_owned(), |x| x.to_string());
                            let p = provided.map_or("-".to_owned(), |x| x.to_string());
                            println!(
                                "{expected} {p} {bytes} {maximum} {slot} {} {} {result}",
                                tag(lo),
                                tag(hi)
                            );
                        }
                    }
                }
            }
        }
    }
}

// ValidityInterval already uses u64 slots here. Expose the same conversion
// the two match arms call on an Amaru Slot.
trait AsSlot {
    fn as_u64(&self) -> u64;
}
impl AsSlot for Slot {
    fn as_u64(&self) -> u64 {
        *self
    }
}
enum Leaf {
    InvalidBefore(u64),
    InvalidAfter(u64),
}
impl Leaf {
    fn eval(&self, validity_interval: ValidityInterval) -> bool {
        include!("leaves.rs")
    }
}

fn observe_time() {
    let locks = [0, 1, 2, 42, u64::MAX - 1, u64::MAX];
    let bounds = || std::iter::once(None).chain(locks.map(Some));
    let tag = |v: Option<u64>| v.map_or("-".to_owned(), |x| x.to_string());
    for lock in locks {
        for lo in bounds() {
            for hi in bounds() {
                let interval = ValidityInterval::new(lo, hi);
                let start = Leaf::InvalidBefore(lock).eval(interval);
                let expire = Leaf::InvalidAfter(lock).eval(interval);
                assert_eq!(start, pure::starts(lo, lock), "start {lock} {lo:?} {hi:?}");
                assert_eq!(
                    expire,
                    pure::expires(hi, lock),
                    "expire {lock} {lo:?} {hi:?}"
                );
                println!("start {lock} {} {} {start}", tag(lo), tag(hi));
                println!("expire {lock} {} {} {expire}", tag(lo), tag(hi));
            }
        }
    }
}

#[derive(Clone)]
enum Native {
    VerificationKey(u64),
    All(Vec<Native>),
    Any(Vec<Native>),
    AtLeast(i64, Vec<Native>),
    InvalidBefore(u64),
    InvalidAfter(u64),
}

// This counter is outside the unmodified match. The direct children in
// observe_native are leaves, so one call per visited child plus the root.
thread_local! {
    static VISITS: std::cell::Cell<usize> = const { std::cell::Cell::new(0) };
}

impl Native {
    fn eval(&self, verification_key_hashes: &std::collections::BTreeSet<u64>,
            validity_interval: ValidityInterval) -> bool {
        VISITS.with(|calls| calls.set(calls.get() + 1));
        include!("native_eval.rs")
    }
}

fn observe_native() {
    use Native::*;
    let keys = std::collections::BTreeSet::from([1u64]);
    let eval = |s: Native| s.eval(&keys, ValidityInterval::new(None, None));
    for len in 0..7 {
        for mask in 0u64..(1u64 << len) {
            let scripts: Vec<_> = (0..len).map(|i| VerificationKey((mask >> i) & 1)).collect();
            let children: Vec<_> = scripts.iter().map(|s| eval(s.clone())).collect();
            let all = All(scripts.clone());
            let any = Any(scripts.clone());
            let every = eval(all.clone());
            let one = eval(any.clone());
            let count = children.iter().filter(|&&b| b).count();
            assert_eq!(count, pure::successes(&children));
            assert_eq!(every, pure::every(&children));
            assert_eq!(one, pure::any_child(&children));
            for n in [i64::MIN, -1, 0, 1, 2, 3, 4, 5, 6, 7, i64::MAX] {
                let t = AtLeast(n, scripts.clone());
                VISITS.with(|calls| calls.set(0));
                let threshold = eval(t.clone());
                let examined = VISITS.with(|calls| calls.get()) - 1;
                assert_eq!(examined, pure::examined(n.max(0) as u64, &children));
                let nested = eval(AtLeast(2, vec![all.clone(), any.clone(), t]));
                assert_eq!(threshold, pure::at_least(n.max(0) as u64, &children));
                assert_eq!(nested, pure::at_least(2, &[every, one, threshold]));
                println!("native {len} {mask} {n} {count} {every} {one} {threshold} {nested} {examined}");
            }
        }
    }
}

fn observe_mixed() {
    use Native::*;
    for mask in 0u64..4 {
        let keys = (0u64..2).filter(|k| mask & (1 << k) != 0).collect();
        for lo in 0u64..4 {
            for hi in 0u64..4 {
                let interval = ValidityInterval::new((lo != 0).then_some(8 + lo), (hi != 0).then_some(18 + hi));
                let eval = |t: &Native| t.eval(&keys, interval.clone());
                let left = Any(vec![VerificationKey(0), InvalidBefore(10)]);
                let right = All(vec![VerificationKey(1), InvalidAfter(20)]);
                for m in 0..6 {
                    let inner = AtLeast(m, vec![left.clone(), right.clone(), left.clone()]);
                    for n in 0..6 {
                        let outer = AtLeast(n, vec![right.clone(), inner.clone(), left.clone(), inner.clone()]);
                        let observe = |t: &Native| {
                            VISITS.with(|calls| calls.set(0));
                            let passes = eval(t);
                            (passes, VISITS.with(|calls| calls.get()))
                        };
                        let (a, ac) = observe(&left);
                        let (b, bc) = observe(&right);
                        let (x, xc) = observe(&inner);
                        let (y, yc) = observe(&outer);
                        println!("mixed {mask} {lo} {hi} {m} {n} {a} {b} {x} {y} {ac} {bc} {xc} {yc}");
                    }
                }
            }
        }
    }
}
