// Expose the two independent size measurements to the original validator.
use super::pure;
struct ProtocolParameters {
    lovelace_per_utxo_byte: u64,
    max_value_size: u32,
}
struct MemoizedTransactionOutput {
    original: usize,
    coin: u64,
    value: usize,
}
impl MemoizedTransactionOutput {
    fn original_size(&self) -> usize { self.original }
    fn lovelace(&self) -> u64 { self.coin }
}
mod cbor {
    pub fn count_bytes(size: &usize) -> usize { *size }
}
enum InvalidOutput {
    TooSmall { minimum_value: u64, given_value: u64 },
    ValueTooLarge { maximum_size: usize, given_size: usize },
}
include!("output_body.rs");

pub fn observe() {
    for bytes in [0u32, 1, 23, 24, 160, 161, 5000, u32::MAX] {
        for price in [0u64, 1, 4310, u32::MAX as u64, u64::MAX / 160, u64::MAX] {
            let Some(min) = (160 + bytes as u64).checked_mul(price) else { continue };
            assert_eq!(pure::output_minimum(bytes, price), min as u128);
            for (i, coin) in [0, min.saturating_sub(1), min, u64::MAX].into_iter().enumerate() {
                for size in [0u32, 1, 23, 24, 4999, 5000, 5001, u32::MAX] {
                    for limit in [0u32, 23, 5000, u32::MAX] {
                        let pp = ProtocolParameters { lovelace_per_utxo_byte: price, max_value_size: limit };
                        let out = MemoizedTransactionOutput {
                            original: bytes as usize, coin, value: size as usize,
                        };
                        let code = match execute(&pp, &out) {
                            Ok(()) => 0,
                            Err(InvalidOutput::TooSmall { minimum_value, given_value }) => {
                                assert_eq!((minimum_value, given_value), (min, coin));
                                1
                            }
                            Err(InvalidOutput::ValueTooLarge { maximum_size, given_size }) => {
                                assert_eq!((maximum_size, given_size), (limit as usize, size as usize));
                                2
                            }
                        };
                        assert_eq!(pure::output_code(bytes, price, coin, size, limit), code);
                        println!("output {bytes} {price} {i} {coin} {size} {limit} {min} {code}");
                    }
                }
            }
        }
    }
}
