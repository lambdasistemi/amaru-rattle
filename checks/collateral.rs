// Adapt already resolved input facts to the pinned validate_collateral body.
// For u64 coin amounts and a u16 percentage, signed i128 holds the complete
// subtraction, products, rounding adjustment and division.
type Lovelace = u64;
#[derive(Clone, Copy, PartialEq, PartialOrd)]
struct IBig(i128);
impl IBig { const ZERO: Self = Self(0); }
impl From<u64> for IBig { fn from(n: u64) -> Self { Self(i128::from(n)) } }
impl TryFrom<&IBig> for u64 {
    type Error = std::num::TryFromIntError;
    fn try_from(n: &IBig) -> Result<u64, Self::Error> { u64::try_from(n.0) }
}
impl std::ops::Mul<u16> for IBig {
    type Output = Self;
    fn mul(self, n: u16) -> Self { Self(self.0 * i128::from(n)) }
}
impl std::ops::Add<u16> for IBig {
    type Output = Self;
    fn add(self, n: u16) -> Self { Self(self.0 + i128::from(n)) }
}
impl std::ops::Div<u16> for IBig {
    type Output = Self;
    fn div(self, n: u16) -> Self { Self(self.0 / i128::from(n)) }
}

struct ProtocolParameters { collateral_percentage: u16 }
struct MemoizedTransactionOutput { value: u64 }
struct Balance { coin: IBig, unmatched: bool }
impl Balance {
    fn coin(&self) -> &IBig { &self.coin }
    fn has_assets(&self) -> bool { self.unmatched }
}
impl std::ops::SubAssign<&u64> for Balance {
    fn sub_assign(&mut self, n: &u64) { self.coin.0 -= i128::from(*n); }
}
struct ResolvedCollateral {
    value: Balance,
    provided: usize,
    locked_at_script: Option<()>,
}
enum InvalidCollateral {
    LockedAtScriptAddress(()),
    NoCollateral,
    ValueNotConserved(Balance),
    InsufficientBalance { effective: Lovelace, required: IBig },
    DeclaredCollateralMismatch { effective: Lovelace, declared: Lovelace },
}
include!("validate_collateral.rs");

fn total(n: Option<u64>) -> String { n.map_or("-".to_owned(), |x| x.to_string()) }

pub fn observe() {
    let points = [0, 1, 2, 3, 5, u64::MAX];
    let optional = [None, Some(0), Some(1), Some(2), Some(3), Some(5), Some(u64::MAX)];
    for (fee, rate) in [(0, 0), (1, 1), (2, 150), (3, 150), (1, 100),
                        (u64::MAX, 100), (u64::MAX, u16::MAX)] {
        let pp = ProtocolParameters { collateral_percentage: rate };
        let minimum = super::pure::minimum(fee, rate);
        for flags in 0u8..8 {
            let keys = flags & 1 != 0;
            let present = flags & 2 != 0;
            let assets = flags & 4 != 0;
            for inputs in points {
                for returned in optional {
                    for declared in optional {
                        let resolved = ResolvedCollateral {
                            value: Balance { coin: inputs.into(), unmatched: !assets },
                            provided: usize::from(present),
                            locked_at_script: (!keys).then_some(()),
                        };
                        let out = returned.map(|value| MemoizedTransactionOutput { value });
                        let original = validate_collateral(resolved, out.as_ref(), declared, fee, &pp);
                        let translated = super::pure::collateral(keys, present, assets, inputs, returned,
                                                                  declared, fee, rate);
                        let net = inputs.checked_sub(returned.unwrap_or(0));
                        match original {
                            Ok(charge) => assert_eq!(translated, Some(charge)),
                            Err(reason) => {
                                assert_eq!(translated, None);
                                if let InvalidCollateral::InsufficientBalance { effective, required } = reason {
                                    assert_eq!(net, Some(effective));
                                    assert_eq!(u128::try_from(required.0).unwrap(), minimum);
                                }
                            }
                        }
                        println!("collateral {fee} {rate} {flags} {inputs} {} {} {minimum} {}",
                                 total(returned), total(declared), total(translated));
                    }
                }
            }
        }
    }
}
