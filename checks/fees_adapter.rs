// Reuse the resolved-coin adapter and original collateral function inside this module.
include!("collateral.rs");
include!("size_fee.rs");

struct WitnessSet { redeemer: Option<()>, required: u64 }
// Isolate the caller's branch from the calculation of the complete minimum.
fn minimum_fee(_: u64, w: &WitnessSet, _: u64, _: &ProtocolParameters) -> u64 { w.required }
trait BalanceSlice { fn produce_lovelace(&mut self, n: Lovelace); }
impl BalanceSlice for Vec<u64> {
    fn produce_lovelace(&mut self, n: u64) { self.push(n); }
}
enum InvalidFees {
    FeeTooSmall { provided: Lovelace, minimum: Lovelace },
    Collateral(InvalidCollateral),
}
impl From<InvalidCollateral> for InvalidFees {
    fn from(err: InvalidCollateral) -> Self { Self::Collateral(err) }
}
include!("fee_body.rs");

pub fn observe_fees() {
    let points = [0, 1, 2, 3, 5, u64::MAX];
    let optional = [None, Some(0), Some(1), Some(2), Some(3), Some(5), Some(u64::MAX)];
    for bytes in points {
        for slope in points {
            for fixed in points {
                let computed = super::pure::size_fee(bytes, slope, fixed);
                // Only invoke the original u64 expression in its exact arithmetic domain.
                let Some(exact) = slope.checked_mul(bytes).and_then(|x| x.checked_add(fixed)) else {
                    continue;
                };
                assert_eq!(size_fee(bytes, slope, fixed), exact);
                assert_eq!(computed, u128::from(exact));
                for paid in points {
                    let ok = super::pure::pays_size_fee(bytes, slope, fixed, paid);
                    assert_eq!(ok, exact <= paid);
                    println!("linear {bytes} {slope} {fixed} {paid} {exact} {ok}");
                }
            }
        }
    }
    let pp = ProtocolParameters { collateral_percentage: 150 };
    for required in [0, 2, u64::MAX] {
        for paid in points {
            for flags in 0u8..16 {
                let keys = flags & 1 != 0;
                let present = flags & 2 != 0;
                let assets = flags & 4 != 0;
                let active = flags & 8 != 0;
                let w = WitnessSet { redeemer: active.then_some(()), required };
                for inputs in [0, 5, u64::MAX] {
                    for r in optional {
                        for d in optional {
                            let out = r.map(|value| MemoizedTransactionOutput { value });
                            let resolved = ResolvedCollateral {
                                value: Balance { coin: inputs.into(), unmatched: !assets },
                                provided: usize::from(present),
                                locked_at_script: (!keys).then_some(()),
                            };
                            let mut callbacks = vec![];
                            let original = validate(&mut callbacks, DeclaredFees {
                                fees: paid, collateral: resolved, collateral_return: out.as_ref(),
                                declared_collateral: d, tx_size: 0, witness_set: &w,
                                ref_scripts_size: 0, protocol_parameters: &pp,
                            });
                            let result = super::pure::fees(required, paid, active, keys, present,
                                                           assets, inputs, r, d, 150);
                            match original {
                                Ok(c) => {
                                    assert_eq!(callbacks, [paid]);
                                    assert_eq!(result, Some(c));
                                }
                                Err(e) => {
                                    assert!(callbacks.is_empty());
                                    assert!(result.is_none());
                                    match e {
                                        InvalidFees::FeeTooSmall { provided, minimum } =>
                                            assert_eq!((provided, minimum, paid < required), (paid, required, true)),
                                        InvalidFees::Collateral(_) => assert!(paid >= required && active),
                                    }
                                }
                            }
                            println!("fees {required} {paid} {flags} {inputs} {} {} {}",
                                     total(r), total(d), total(result));
                        }
                    }
                }
            }
        }
    }
}
