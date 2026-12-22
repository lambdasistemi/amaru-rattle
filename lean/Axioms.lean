import BookTotals
import BatchLinks
import ProposalDeposits
import PoolDeposits
import CardanoAccounting
import StakeSequence
import SequenceLinks
import CardanoSequence
import CardanoConservation
import FundingLinks
import AlignedLinks
import TransitionLinks
import LedgerLinks
import UTXOLinks
import ResourceLinks
import PreflightLinks
import OutputChecks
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
#print axioms NodeSpec.MinCoin.tight
#print axioms NodeSpec.MinCoin.below
#print axioms NodeSpec.Outputs.checkAll_iff
#print axioms OutputChecks.output_iff
#print axioms OutputChecks.insufficient_iff
#print axioms OutputChecks.too_large_iff
#print axioms OutputChecks.batch_iff
#print axioms OutputChecks.all_outputs_iff
#print axioms PreflightLinks.code_zero_iff
#print axioms NodeSpec.Treasury.check_iff
#print axioms NodeSpec.Treasury.omitted
#print axioms NodeSpec.Treasury.zero_iff
#print axioms NodeSpec.Resources.refOK_iff
#print axioms NodeSpec.Resources.unitsOK_iff
#print axioms NodeSpec.Resources.check_iff
#print axioms NodeSpec.Resources.at_limit
#print axioms NodeSpec.Resources.relax
#print axioms ResourceLinks.treasury_iff
#print axioms ResourceLinks.resources_iff
#print axioms ResolvedInputs.guard_iff
#print axioms ResolvedInputs.resolved_iff
#print axioms UTXOLinks.inputs_iff
#print axioms UTXOLinks.fee_iff
#print axioms UTXOLinks.run_iff
#print axioms UTXOLinks.conditions_iff
#print axioms NodeSpec.Inputs.distinctCount_eq
#print axioms NodeSpec.Inputs.distinctCount_congr
#print axioms NodeSpec.Inputs.check_iff
#print axioms NodeSpec.UTXO.check_iff
#print axioms LedgerDecision.ordinary_iff
#print axioms LedgerDecision.collateral_iff
#print axioms LedgerDecision.refusal_iff
#print axioms LedgerLinks.address_iff
#print axioms LedgerLinks.addresses_iff
#print axioms LedgerLinks.ready_iff
#print axioms LedgerLinks.select_eq
#print axioms LedgerLinks.post_iff
#print axioms NodeSpec.Addresses.valid_iff
#print axioms NodeSpec.Addresses.check_iff
#print axioms NodeSpec.Addresses.combined_iff
#print axioms NodeSpec.Value.upper_mapped
#print axioms NodeSpec.Value.failed_conversion
#print axioms NodeSpec.Value.check_iff
#print axioms NodeSpec.Value.all_iff
#print axioms NodeSpec.Scripts.step_iff
#print axioms NodeSpec.Scripts.unique
#print axioms TransitionLinks.update_eq
#print axioms TransitionLinks.lookup_eq
#print axioms TransitionLinks.transition_eq
#print axioms TransitionLinks.resolved_eq
#print axioms TransitionLinks.resolved_lookup
#print axioms NodeSpec.Map.entry_iff
#print axioms NodeSpec.Map.preserved
#print axioms NodeSpec.Map.removed
#print axioms NodeSpec.Map.absent
#print axioms NodeSpec.Map.none_iff
#print axioms NodeSpec.Map.step_iff
#print axioms NodeSpec.Map.target
#print axioms NodeSpec.Map.deterministic
#print axioms NodeSpec.Transition.step_iff
#print axioms NodeSpec.Transition.deterministic
#print axioms NodeSpec.Resolution.found_iff
#print axioms NodeSpec.Resolution.step_iff
#print axioms NodeSpec.Resolution.agrees
#print axioms AlignedLinks.state_eq
#print axioms AlignedLinks.lookup_eq
#print axioms NodeSpec.Aligned.generated_iff
#print axioms NodeSpec.Aligned.returned_iff
#print axioms NodeSpec.Aligned.ordinary_at
#print axioms NodeSpec.Aligned.return_alignment
#print axioms NodeSpec.Aligned.withdrawal_at
#print axioms NodeSpec.Aligned.totals
#print axioms NodeSpec.Aligned.step_iff
#print axioms FundingLinks.coin_balance
#print axioms FundingLinks.spending_total
#print axioms FundingLinks.collateral_total
#print axioms FundingLinks.key_locks
#print axioms FundingLinks.lookup_eq
#print axioms NodeSpec.Inputs.distinctKeys
#print axioms NodeSpec.Funding.entries_iff
#print axioms NodeSpec.Funding.distinct
#print axioms NodeSpec.Funding.balance_eq
#print axioms NodeSpec.Funding.locks_iff
#print axioms NodeSpec.Funding.totals
#print axioms NodeSpec.Funding.step_iff
#print axioms NodeSpec.Deposits.accounting
#print axioms NodeSpec.Deposits.step_iff
#print axioms NodeSpec.Deposits.committed
#print axioms NodeSpec.Sequence.append
#print axioms NodeSpec.Sequence.split_iff
#print axioms NodeSpec.Sequence.resolves
#print axioms NodeSpec.Funding.reorder
#print axioms NodeSpec.Conservation.generated_balance
#print axioms NodeSpec.Conservation.return_balance
#print axioms NodeSpec.Conservation.update
#print axioms NodeSpec.Conservation.covered
#print axioms NodeSpec.Conservation.ordinary
#print axioms NodeSpec.Conservation.collateral
#print axioms NodeSpec.Conservation.Laws.commute
#print axioms NodeSpec.Conservation.Laws.plus
#print axioms NodeSpec.Conservation.Laws.inject
#print axioms NodeSpec.Conservation.Represents.oldKeys
#print axioms NodeSpec.Conservation.Represents.newKeys
#print axioms NodeSpec.Conservation.Represents.fresh
#print axioms SequenceLinks.lookup_after
#print axioms SequenceLinks.stops
#print axioms NodeSpec.Accounting.fee_step
#print axioms NodeSpec.Accounting.fees
#print axioms NodeSpec.Accounting.rejected
#print axioms NodeSpec.Accounting.conserved
#print axioms StakeSequence.close_iff
#print axioms StakeSequence.later_price
#print axioms StakeSequence.charge_refund
#print axioms StakeSequence.settled
#print axioms NodeSpec.Conservation.branches
#print axioms NodeSpec.DepositUpdate.certs_append
#print axioms NodeSpec.DepositUpdate.proposal_at
#print axioms NodeSpec.DepositUpdate.pool_at
#print axioms NodeSpec.DepositUpdate.pool_certs
#print axioms NodeSpec.DepositUpdate.pool_update
#print axioms NodeSpec.DepositUpdate.pool_retained
#print axioms NodeSpec.DepositUpdate.remove_add
#print axioms NodeSpec.DepositUpdate.step_iff
#print axioms NodeSpec.DepositUpdate.committed
#print axioms PoolDeposits.delta
#print axioms PoolDeposits.repeated
#print axioms PoolDeposits.selected
#print axioms PoolDeposits.charged
#print axioms PoolDeposits.after_step
#print axioms NodeSpec.DepositUpdate.pool_charge
#print axioms NodeSpec.DepositUpdate.proposal_update
#print axioms ProposalDeposits.candidate
#print axioms ProposalDeposits.unchanged
#print axioms ProposalDeposits.applied
#print axioms NodeSpec.Batch.length
#print axioms NodeSpec.Batch.withdrawals
#print axioms NodeSpec.Batch.pool_fold
#print axioms NodeSpec.Batch.next_book
#print axioms NodeSpec.Batch.prepared
#print axioms NodeSpec.Batch.append
#print axioms NodeSpec.Batch.final_book
#print axioms NodeSpec.Batch.pool_at
#print axioms NodeSpec.Batch.fees
#print axioms NodeSpec.Batch.rejected
#print axioms NodeSpec.Batch.conserved
#print axioms BatchLinks.one
#print axioms BatchLinks.cell
#print axioms BatchLinks.earliest
#print axioms BatchLinks.final_cell
#print axioms BatchLinks.receipt_sum
#print axioms BatchLinks.sequence_charges
#print axioms BatchLinks.batch_charges
#print axioms NodeSpec.DepositTotal.member
#print axioms NodeSpec.DepositTotal.unique
#print axioms NodeSpec.DepositTotal.invariant
#print axioms NodeSpec.DepositTotal.cert_frame
#print axioms NodeSpec.DepositTotal.unchanged
#print axioms NodeSpec.DepositTotal.candidate
#print axioms NodeSpec.DepositTotal.sufficient
#print axioms NodeSpec.DepositTotal.fold
#print axioms NodeSpec.DepositTotal.after_prefix
#print axioms NodeSpec.DepositTotal.exact_totals
#print axioms NodeSpec.DepositTotal.same_step
#print axioms NodeSpec.DepositTotal.same_run
#print axioms NodeSpec.DepositTotal.run_invariant
#print axioms BookTotals.fold
#print axioms BookTotals.selected
#print axioms BookTotals.covered
