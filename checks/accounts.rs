// Scalar context for the original certificate arms and account methods.
// Model the compact collections with BTreeMap/BTreeSet, and one credential.
use std::collections::{BTreeMap, BTreeSet};
use std::marker::PhantomData;
include!("binding.rs");

type Credential = u8;
#[derive(Clone, Debug, PartialEq, Eq)]
struct AccountState {
    deposit: u64,
    rewards: u64,
    pool: Option<u8>,
    drep: Option<u8>,
}
struct Parameters { stake_credential_deposit: u64 }
enum Certificate {
    StakeRegistration(Credential),
    Reg(Credential, u64),
    UnReg(Credential, u64),
}

mod volatile {
    use super::*;
    pub struct Bind<L, R, V> {
        pub left: Resettable<L>,
        pub right: Resettable<R>,
        pub value: Option<V>,
    }
    #[derive(Default)]
    pub struct Diff<K: Ord, L, R, V> {
        pub registered: BTreeMap<K, Bind<L, R, V>>,
        pub unregistered: BTreeSet<K>,
    }
    pub enum RegisterError<K> { AlreadyRegistered(K) }
    include!("diff_methods.rs");
}

#[derive(Default)]
struct State {
    accounts: volatile::Diff<Credential, u8, u8, u64>,
    withdrawals: BTreeSet<Credential>,
}
#[derive(Default)]
struct DefaultValidationContext {
    accounts: BTreeMap<Credential, AccountState>,
    state: State,
    produced: Vec<u64>,
    consumed: Vec<u64>,
}
impl DefaultValidationContext {
    fn produce_lovelace(&mut self, n: u64) { self.produced.push(n); }
    fn consume_lovelace(&mut self, n: u64) { self.consumed.push(n); }
}

enum RegisterError<A, K> { AlreadyRegistered(PhantomData<A>, K) }
enum UnregisterError<A, K> { Unknown(PhantomData<A>, K) }
impl From<volatile::RegisterError<Credential>> for RegisterError<AccountState, Credential> {
    fn from(_: volatile::RegisterError<Credential>) -> Self {
        panic!("inconsistent fixture: account diff rejected a fresh key")
    }
}
enum InvalidCertificates {
    IncorrectStakeDeposit { provided: u64, expected: u64 },
    StakeCredentialHasRewards { credential: Credential, rewards: u64 },
    AlreadyRegistered,
    Unknown,
}
impl From<RegisterError<AccountState, Credential>> for InvalidCertificates {
    fn from(_: RegisterError<AccountState, Credential>) -> Self { Self::AlreadyRegistered }
}
impl From<UnregisterError<AccountState, Credential>> for InvalidCertificates {
    fn from(_: UnregisterError<AccountState, Credential>) -> Self { Self::Unknown }
}
trait AccountsSlice {
    fn lookup(&self, credential: &Credential) -> Option<AccountState>;
}
trait AccountsSliceMut {
    fn register(&mut self, credential: Credential, state: AccountState)
        -> Result<(), RegisterError<AccountState, Credential>>;
    fn unregister(&mut self, credential: Credential)
        -> Result<AccountState, UnregisterError<AccountState, Credential>>;
}
include!("stake_methods.rs");

fn apply(context: &mut DefaultValidationContext, protocol_parameters: &Parameters, cert: Certificate)
    -> Result<(), InvalidCertificates> {
    include!("stake_arms.rs")
}

fn fixture(view: u8, deposit: u64, rewards: u64) -> DefaultValidationContext {
    let mut ctx = DefaultValidationContext::default();
    let base = AccountState { deposit, rewards, pool: Some(1), drep: Some(1) };
    if view != 0 && view != 3 { ctx.accounts.insert(0, base); }
    match view {
        0 | 1 => {}
        2 => ctx.state.accounts.unregister(0),
        3 => assert!(ctx.state.accounts.register(0, deposit, None, None).is_ok()),
        4 => { ctx.state.withdrawals.insert(0); }
        5 => {
            ctx.state.accounts.registered.insert(0, volatile::Bind {
                left: Resettable::Unchanged, right: Resettable::Set(2), value: None,
            });
        }
        _ => unreachable!(),
    }
    ctx
}

pub fn observe() {
    let amounts = [0, 1, 2, 42, u64::MAX - 1, u64::MAX];
    for view in 0..6 {
        for p in amounts {
            let params = Parameters { stake_credential_deposit: p };
            for stored in amounts {
                for rewards in amounts {
                    for d in amounts {
                        let initial = fixture(view, stored, rewards).lookup(&0);
                        let tag = format!("{view} {p} {stored} {rewards} {d}");
                        for legacy in [false, true] {
                            if legacy && d != 0 { continue; }
                            let (name, cert, paid) = if legacy {
                                ("legacy", Certificate::StakeRegistration(0), p)
                            } else {
                                ("register", Certificate::Reg(0, d), d)
                            };
                            let mut ctx = fixture(view, stored, rewards);
                            let result = apply(&mut ctx, &params, cert);
                            let deposit = super::pure::register(initial.is_some(), p, paid);
                            assert_eq!(result.is_ok(), deposit.is_some(), "{name} {tag}");
                            if let Some(value) = deposit {
                                assert_eq!(ctx.lookup(&0), Some(AccountState {
                                    deposit: value, rewards: 0, pool: None, drep: None,
                                }));
                                assert_eq!(ctx.produced, [value]);
                                assert!(ctx.consumed.is_empty());
                            }
                            let value = deposit.map_or("-".to_owned(), |x| x.to_string());
                            println!("{name} {tag} {value}");
                        }
                        // A rejected arm can have already mutated its context. Always discard it.
                        let mut ctx = fixture(view, stored, rewards);
                        let result = apply(&mut ctx, &params, Certificate::UnReg(0, d));
                        let recorded = initial.as_ref().map(|x| x.deposit);
                        let balance = initial.as_ref().map_or(0, |x| x.rewards);
                        let removed = super::pure::retire(recorded, balance, d);
                        assert_eq!(result.is_ok(), removed, "retire {tag}");
                        if removed {
                            assert_eq!(ctx.lookup(&0), None);
                            assert_eq!(ctx.consumed, [d]);
                            assert!(ctx.produced.is_empty());
                        }
                        println!("retire {tag} {removed}");
                    }
                }
            }
        }
    }
}
