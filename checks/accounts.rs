// Scalar context for the original certificate arms and account methods.
// Model the compact collections with BTreeMap/BTreeSet, and one credential.
use std::collections::{BTreeMap, BTreeSet};
use std::marker::PhantomData;
include!("binding.rs");

#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
enum Credential { KeyHash(u8), ScriptHash(u8) }
const KEY: Credential = Credential::KeyHash(0);
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
enum DRep { Key(u8), Script(u8), #[default] Abstain, NoConfidence }
type CertificatePointer = u8;
const POINTER: CertificatePointer = 3;
#[derive(Clone, Debug, PartialEq, Eq)]
struct AccountState {
    deposit: u64,
    rewards: u64,
    pool: Option<u8>,
    drep: Option<(DRep, CertificatePointer)>,
}
struct Parameters { stake_credential_deposit: u64 }
enum Certificate {
    StakeRegistration(Credential),
    Reg(Credential, u64),
    UnReg(Credential, u64),
    VoteDeleg(Credential, DRep),
    VoteRegDeleg(Credential, DRep, u64),
}

mod volatile {
    use super::*;
    pub struct Bind<L, R, V> {
        pub left: Resettable<L>,
        pub right: Resettable<R>,
        pub value: Option<V>,
    }
    use std::collections::btree_map::Entry;
    pub struct Diff<K: Ord, L, R, V> {
        pub registered: BTreeMap<K, Bind<L, R, V>>,
        pub unregistered: BTreeSet<K>,
    }
    impl<K: Ord, L, R, V> Default for Diff<K, L, R, V> {
        fn default() -> Self {
            Self { registered: BTreeMap::new(), unregistered: BTreeSet::new() }
        }
    }
    pub enum BindError<K> { AlreadyUnregistered(K) }
    pub enum RegisterError<K> { AlreadyRegistered(K) }
    include!("diff_methods.rs");
}

#[derive(Default)]
struct State {
    accounts: volatile::Diff<Credential, u8, (DRep, CertificatePointer), u64>,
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
enum DelegateError<K, D> { UnknownSource(K), UnknownTarget(D) }
impl From<volatile::BindError<Credential>> for DelegateError<Credential, DRep> {
    fn from(_: volatile::BindError<Credential>) -> Self {
        panic!("inconsistent fixture: binding rejected a present key")
    }
}
impl From<DelegateError<Credential, DRep>> for InvalidCertificates {
    fn from(e: DelegateError<Credential, DRep>) -> Self {
        match e {
            DelegateError::UnknownSource(_) => Self::Unknown,
            DelegateError::UnknownTarget(_) => panic!("unexpected credential target"),
        }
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
trait DRepsSlice {
    fn lookup(&self, credential: &Credential) -> Option<()>;
}
impl DRepsSlice for DefaultValidationContext {
    fn lookup(&self, _: &Credential) -> Option<()> {
        panic!("special vote requires no credential lookup")
    }
}
trait AccountsSlice {
    fn lookup(&self, credential: &Credential) -> Option<AccountState>;
}
trait AccountsSliceMut {
    fn delegate_vote(&mut self, credential: Credential, drep: DRep, pointer: CertificatePointer)
        -> Result<(), DelegateError<Credential, DRep>>;
    fn register(&mut self, credential: Credential, state: AccountState)
        -> Result<(), RegisterError<AccountState, Credential>>;
    fn unregister(&mut self, credential: Credential)
        -> Result<AccountState, UnregisterError<AccountState, Credential>>;
}
include!("stake_methods.rs");

fn apply(context: &mut DefaultValidationContext, protocol_parameters: &Parameters, cert: Certificate)
    -> Result<(), InvalidCertificates> {
    execute_one(context, (), protocol_parameters, (), POINTER, cert)
}

// Network and era history are passed through untouched in these branches.
fn execute_one(context: &mut DefaultValidationContext, network: (), protocol_parameters: &Parameters,
               era_history: (), pointer: CertificatePointer, cert: Certificate)
    -> Result<(), InvalidCertificates> {
    include!("stake_arms.rs")
}

fn fixture(view: u8, deposit: u64, rewards: u64) -> DefaultValidationContext {
    let mut ctx = DefaultValidationContext::default();
    let base = AccountState { deposit, rewards, pool: Some(1), drep: Some((DRep::Abstain, 1)) };
    if view != 0 && view != 3 { ctx.accounts.insert(KEY, base); }
    match view {
        0 | 1 => {}
        2 => ctx.state.accounts.unregister(KEY),
        3 => assert!(ctx.state.accounts.register(KEY, deposit, None, None).is_ok()),
        4 => { ctx.state.withdrawals.insert(KEY); }
        5 => {
            ctx.state.accounts.registered.insert(KEY, volatile::Bind {
                left: Resettable::Unchanged, right: Resettable::Set((DRep::NoConfidence, 2)), value: None,
            });
        }
        _ => unreachable!(),
    }
    ctx
}

pub fn observe() {
    let amounts = [0, 1, 2, 42, u64::MAX - 1, u64::MAX];
    for live in [false, true] {
        for p in amounts {
            for d in amounts {
                for q in amounts {
                    for r in amounts {
                        let mut ctx = fixture(u8::from(live), 42, 0);
                        let params = |price| Parameters { stake_credential_deposit: price };
                        let accepted = apply(&mut ctx, &params(p), Certificate::Reg(KEY, d)).is_ok()
                            && apply(&mut ctx, &params(q), Certificate::UnReg(KEY, r)).is_ok();
                        if accepted {
                            assert_eq!(AccountsSlice::lookup(&ctx, &KEY), None);
                            assert_eq!(ctx.produced, [d]);
                            assert_eq!(ctx.consumed, [r]);
                        }
                        assert_eq!(super::pure::close_fresh(live, p, d, r), accepted);
                        println!("close {live} {p} {d} {q} {r} {accepted}");
                    }
                }
            }
        }
    }
    for view in 0..6 {
        for p in amounts {
            let params = Parameters { stake_credential_deposit: p };
            for stored in amounts {
                for rewards in amounts {
                    for d in amounts {
                        let initial = AccountsSlice::lookup(&fixture(view, stored, rewards), &KEY);
                        let tag = format!("{view} {p} {stored} {rewards} {d}");
                        for legacy in [false, true] {
                            if legacy && d != 0 { continue; }
                            let (name, cert, paid) = if legacy {
                                ("legacy", Certificate::StakeRegistration(KEY), p)
                            } else {
                                ("register", Certificate::Reg(KEY, d), d)
                            };
                            let mut ctx = fixture(view, stored, rewards);
                            let result = apply(&mut ctx, &params, cert);
                            let deposit = super::pure::register(initial.is_some(), p, paid);
                            assert_eq!(result.is_ok(), deposit.is_some(), "{name} {tag}");
                            if let Some(value) = deposit {
                                assert_eq!(AccountsSlice::lookup(&ctx, &KEY), Some(AccountState {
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
                        let result = apply(&mut ctx, &params, Certificate::UnReg(KEY, d));
                        let recorded = initial.as_ref().map(|x| x.deposit);
                        let balance = initial.as_ref().map_or(0, |x| x.rewards);
                        let removed = super::pure::retire(recorded, balance, d);
                        assert_eq!(result.is_ok(), removed, "retire {tag}");
                        if removed {
                            assert_eq!(AccountsSlice::lookup(&ctx, &KEY), None);
                            assert_eq!(ctx.consumed, [d]);
                            assert!(ctx.produced.is_empty());
                        }
                        println!("retire {tag} {removed}");
                        for nc in [false, true] {
                            let target = if nc { DRep::NoConfidence } else { DRep::Abstain };
                            for join in [false, true] {
                                if !join && d != 0 { continue; }
                                let present = initial.is_some();
                                let (rule, cert, vote) = if join {
                                    ("join", Certificate::VoteRegDeleg(KEY, target, d),
                                     super::pure::join_vote(present, p, d, nc))
                                } else {
                                    ("delegate", Certificate::VoteDeleg(KEY, target),
                                     super::pure::delegate(present, nc))
                                };
                                let mut ctx = fixture(view, stored, rewards);
                                let result = apply(&mut ctx, &params, cert);
                                assert_eq!(result.is_ok(), vote.is_some(), "{rule} {tag} {nc}");
                                if let Some(selected) = vote {
                                    assert_eq!(selected, nc);
                                    let mut expected = if join {
                                        assert_eq!(ctx.produced, [p]);
                                        AccountState { deposit: p, rewards: 0, pool: None, drep: None }
                                    } else {
                                        assert!(ctx.produced.is_empty());
                                        initial.clone().expect("delegation needs a registered key")
                                    };
                                    expected.drep = Some((target, POINTER));
                                    assert_eq!(AccountsSlice::lookup(&ctx, &KEY), Some(expected));
                                    assert!(ctx.consumed.is_empty());
                                }
                                let value = vote.map_or("-".to_owned(), |v| v.to_string());
                                println!("{rule} {tag} {nc} {value}");
                            }
                        }
                    }
                }
            }
        }
    }
}
