// The network function is original Rust. The balance block below uses
// the supplied zero observation, with no attempt to recompute the balance.
use super::pure;
#[derive(Clone, Copy, PartialEq, Debug)]
struct Network(u64);
struct MemoizedTransactionOutput { address: Network }
impl Network { fn network(&self) -> Network { *self } }
enum InvalidOutput { WrongNetwork { expected: Network, actual: Network } }
include!("address_body.rs");

struct Context(bool);
struct Balance(bool);
impl Context { fn balance(&mut self) -> Balance { Balance(self.0) } }
impl Balance { fn is_zero(&self) -> bool { self.0 } }
enum PhaseOneError { ValueNotPreserved(Balance) }
include!("balance_body.rs");

pub fn observe() {
    for expected in [0, 1] {
        for actual in [0, 1] {
            let output = MemoizedTransactionOutput { address: Network(actual) };
            let network = match validate_network(&output, Network(expected)) {
                Ok(()) => true,
                Err(InvalidOutput::WrongNetwork { expected: e, actual: a }) => {
                    assert_eq!((e.0, a.0), (expected, actual));
                    false
                }
            };
            assert_eq!(network, pure::address_ok(expected, actual, None));
            for attrs in [None, Some(0), Some(63), Some(64), Some(65), Some(u64::MAX)] {
                let ok = pure::address_ok(expected, actual, attrs);
                let tag = attrs.map_or("-".to_owned(), |x| x.to_string());
                println!("address {expected} {actual} {tag} {ok}");
            }
        }
    }
    for p in [false, true] {
        for a in 0..4 {
            for w in 0..4 {
                for b in [false, true] {
                    let balanced = match validate_balance(&mut Context(b)) {
                        Ok(()) => true,
                        Err(PhaseOneError::ValueNotPreserved(v)) => {
                            assert!(!v.0);
                            false
                        }
                    };
                    assert_eq!(balanced, b);
                    for m in [0, 1, u64::MAX] {
                        let ok = pure::ledger_ready(p, &[a & 1 != 0, a & 2 != 0],
                            &[w & 1 != 0, w & 2 != 0], balanced, m);
                        println!("ready {p} {a} {w} {b} {m} {ok}");
                    }
                }
            }
        }
        for e in [false, true] {
            for t in [false, true] {
                for c in [false, true] {
                    let path = pure::post_path(p, e, t, c);
                    println!("path {p} {e} {t} {c} {path}");
                }
            }
        }
    }
    // Only the post-state adapter is sampled here.
    let values = [None, Some(0u64), Some(1), Some(u64::MAX)];
    let show = |v: Option<u64>| v.map_or("-".to_owned(), |x| x.to_string());
    for path in [0, 1, 2, 3, 255] {
        for old in values {
            for s in [false, true] {
                for c in [false, true] {
                    for o in values {
                        for r in values {
                            let next = pure::post_entry(path, old, s, c, o, r);
                            let took_step = next.is_some();
                            let cell = next.flatten();
                            println!("lookup {path} {} {s} {c} {} {} {took_step} {}",
                                     show(old), show(o), show(r), show(cell));
                        }
                    }
                }
            }
        }
    }
}
