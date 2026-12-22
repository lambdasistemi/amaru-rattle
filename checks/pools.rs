// Certificate registration and balance observers. Only the existence bit
// of a staged registration is needed by subsequent calls.
use std::collections::{BTreeMap, BTreeSet};

type PoolId = u8;
struct PoolParams {
    id: PoolId,
    reward_account: Reward,
    metadata: Option<Metadata>,
    cost: u64,
}
struct Reward;
impl Reward { fn network(&self) -> u8 { 0 } }
struct Metadata { content_hash: Vec<u8> }
struct ProtocolParameters { stake_pool_deposit: u64, min_pool_cost: u64 }
enum Certificate { PoolRegistration(Box<PoolParams>) }
#[derive(Debug)]
enum InvalidCertificates {
    PoolWrongNetwork { expected: u8, actual: u8 },
    PoolMetadataHashTooBig { pool: PoolId, max: usize, got: usize },
    PoolCostTooLow { provided: u64, minimum: u64 },
}
#[derive(Default)]
struct Pools { registered: BTreeMap<PoolId, ()> }
#[derive(Default)]
struct State { pools: Pools }
#[derive(Default)]
struct DefaultValidationContext {
    pools: BTreeSet<PoolId>,
    state: State,
    charged: Vec<u64>,
}
trait PoolsSlice { fn exists(&self, pool: PoolId) -> bool; }
include!("pool_context.rs");
trait PoolsSliceMut {
    fn register(&mut self, params: PoolParams, pointer: u8, deposit: u64);
}
impl PoolsSliceMut for DefaultValidationContext {
    fn register(&mut self, params: PoolParams, _: u8, _: u64) {
        self.state.pools.registered.insert(params.id, ());
    }
}
impl DefaultValidationContext {
    fn produce_lovelace(&mut self, x: u64) { self.charged.push(x); }
}
fn certificate() -> Certificate {
    Certificate::PoolRegistration(Box::new(PoolParams {
        id: 7, reward_account: Reward, metadata: None, cost: 1,
    }))
}
fn apply(context: &mut DefaultValidationContext, protocol_parameters: &ProtocolParameters,
         certificate: Certificate) -> Result<(), InvalidCertificates> {
    let network = 0;
    let pointer = 1;
    include!("pool_action.rs")
}
fn count(context: &mut DefaultValidationContext, protocol_parameters: &ProtocolParameters,
         local_pools_slice: &mut BTreeSet<PoolId>, certificate: Certificate) -> i64 {
    use Certificate::*;
    include!("pool_count.rs")
}

pub fn observe() {
    // Run two settlement projections. Tags are 0 untouched, 1 collateral
    // with registration, 2 ordinary without one, 3 ordinary with one.
    for prior in [None, Some(0u64), Some(42)] {
        for p in [0u64, 5, 9] {
            for q in [0u64, 5, 9] {
                for a in 0..4 {
                    for b in 0..4 {
                        let mut ctx = DefaultValidationContext::default();
                        if prior.is_some() { ctx.pools.insert(7); }
                        let mut held = prior;
                        let mut states = [None; 2];
                        for (index, (tag, price)) in [(a, p), (b, q)].into_iter().enumerate() {
                            let ordinary = tag >= 2;
                            let registered = tag % 2 == 1;
                            let params = ProtocolParameters { stake_pool_deposit: price, min_pool_cost: 1 };
                            if registered {
                                if ordinary {
                                    apply(&mut ctx, &params, certificate()).unwrap();
                                } else {
                                    let expected = if ctx.exists(7) { 0 } else { price };
                                    assert_eq!(count(&mut ctx, &params, &mut BTreeSet::new(), certificate()),
                                               expected as i64);
                                }
                            }
                            held = super::pure::pool_step(held, ordinary, registered, price);
                            assert!(ctx.charged.len() <= 1);
                            assert_eq!(held, prior.or(ctx.charged.first().copied()));
                            assert_eq!(held.is_some(), ctx.exists(7));
                            states[index] = held;
                        }
                        let show = |n: Option<u64>| n.map_or("-".to_owned(), |v| v.to_string());
                        println!("poolsteps {} {p} {q} {a} {b} {} {}", show(prior), show(states[0]), show(states[1]));
                    }
                }
            }
        }
    }
    // Views: absent, persistent, staged in the block, first seen locally.
    for view in 0..4 {
        for old in [0, 1, 2, 42, u64::MAX - 1, u64::MAX] {
            for price in [0, 1, 2, 42, 500_000_000, i64::MAX as u64] {
                let mut live = DefaultValidationContext::default();
                if view == 1 { live.pools.insert(7); }
                if view == 2 { live.state.pools.registered.insert(7, ()); }
                let params = ProtocolParameters { stake_pool_deposit: price, min_pool_cost: 1 };
                let mut local = BTreeSet::new();
                if view == 3 { local.insert(7); }
                let known = live.exists(7);
                let before = match view { 0 => None, 3 => Some(price), _ => Some(old) };
                let charge = super::pure::pool_charge(known, local.contains(&7), price);
                let held = super::pure::pool_holding(before, price);
                let first = count(&mut live, &params, &mut local, certificate());
                assert_eq!(u64::try_from(first).unwrap(), charge);
                assert_eq!(count(&mut live, &params, &mut local, certificate()), 0);
                assert_eq!(before.unwrap_or(0).checked_add(charge), Some(held));
                // The executing context already includes any earlier local registration.
                if view == 3 { live.state.pools.registered.insert(7, ()); }
                apply(&mut live, &params, certificate()).unwrap();
                assert!(live.exists(7));
                assert!(!live.exists(8));
                apply(&mut live, &params, certificate()).unwrap();
                let expected = if before.is_none() { vec![price] } else { vec![] };
                assert_eq!(live.charged, expected);
                println!("pool {view} {old} {price} {charge} {held}");
            }
        }
    }
}
