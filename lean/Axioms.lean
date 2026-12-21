import WitnessLinks
import NativeLinks
import AmaruFees
import AmaruCollateral
import CardanoStake
import TimeLinks
import TimeLeaves
import AmaruInterval
#print axioms NodeSpec.AmaruInterval.includes_eq
#print axioms NodeSpec.AmaruInterval.accepts_iff
#print axioms NodeSpec.AmaruInterval.refusal_iff
#print axioms NodeSpec.AmaruInterval.preflight_iff
#print axioms NodeSpec.AmaruInterval.first_error
#print axioms TimeLeaves.start_iff
#print axioms TimeLeaves.expire_iff
#print axioms NodeSpec.Payment.interval_iff
#print axioms NodeSpec.Timelock.start_iff
#print axioms NodeSpec.Timelock.expire_iff
#print axioms start_eval
#print axioms expire_eval
#print axioms start_valid
#print axioms expire_valid
#print axioms NodeSpec.Stake.register_iff
#print axioms NodeSpec.Stake.retire_iff
#print axioms NodeSpec.Stake.edit_price
#print axioms NodeSpec.Stake.delegate_iff
#print axioms NodeSpec.Stake.join_vote_iff
#print axioms NodeSpec.Collateral.minimum_iff
#print axioms NodeSpec.Collateral.minimum_tight
#print axioms NodeSpec.Collateral.charge_iff
#print axioms AmaruCollateral.assess_iff
#print axioms NodeSpec.Fees.check_iff
#print axioms NodeSpec.Fees.empty_iff
#print axioms NodeSpec.Fees.nonempty_iff
#print axioms NodeSpec.Fees.linear_iff
#print axioms AmaruFees.validate_iff
#print axioms NativeChildren.successes_eq
#print axioms NativeChildren.every_eq
#print axioms NativeChildren.one_eq
#print axioms NativeChildren.threshold_eq
#print axioms NativeLinks.run_eval
#print axioms NativeLinks.run_valid
#print axioms NativeLinks.run_stronger
#print axioms WitnessChecks.first_iff
#print axioms WitnessChecks.invalid_iff
#print axioms WitnessChecks.missing_iff
#print axioms WitnessChecks.extra_iff
#print axioms WitnessLinks.inspect_iff
#print axioms WitnessLinks.inspect_valid
#print axioms WitnessLinks.direct_iff
