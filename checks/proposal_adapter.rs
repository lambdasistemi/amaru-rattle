// The pinned proposal balance path receives a vector of opaque proposals.
struct Proposal(usize);
struct ProtocolParameters { gov_action_deposit: u64 }
trait BalanceSlice { fn produce_lovelace(&mut self, amount: u64); }
trait WitnessSlice { fn observe(&mut self, index: usize); }
fn require_witness<C: WitnessSlice>(context: &mut C, index: usize, proposal: &Proposal) {
    assert_eq!(index, proposal.0);
    context.observe(index);
}
#[derive(Default)]
struct Context { charges: Vec<u64>, indices: Vec<usize> }
impl BalanceSlice for Context {
    fn produce_lovelace(&mut self, amount: u64) { self.charges.push(amount); }
}
impl WitnessSlice for Context {
    fn observe(&mut self, index: usize) { self.indices.push(index); }
}
include!("proposal_body.rs");

pub fn observe() {
    for price in [0u64, 1, 2, 42, 100_000_000_000, u64::MAX] {
        for n in [0u64, 1, 2, 3, 7, 23, 24, 64] {
            let Some(due) = price.checked_mul(n) else { continue; };
            for supplied in [false, true] {
                if !supplied && n != 0 { continue; }
                let params = ProtocolParameters { gov_action_deposit: price };
                let rows = supplied.then(|| (0..n as usize).map(Proposal).collect());
                let mut ctx = Context::default();
                when_invalid(&mut ctx, &params, rows);
                assert_eq!(ctx.charges, [due]);
                assert_eq!(ctx.indices, (0..n as usize).collect::<Vec<_>>());
                assert_eq!(super::pure::proposal_charge(price, n), u128::from(due));
                println!("proposals {price} {n} {supplied} {due}");
            }
        }
    }
    println!("wideproposals {}", super::pure::proposal_charge(u64::MAX, u64::MAX));
}
