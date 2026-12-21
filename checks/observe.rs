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
mod collateral;
mod fees_adapter;
fn main() {
    observe_time();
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
