import Correspondence

/- The translator selects whole modules and their transitive dependencies.
   Name the roots here so the unsupported nested Script type is never a root.
   Each type and proof below comes from the same unaltered upstream declaration.
   The inventory checks the original exported proof, not this selector. -/
namespace ConwayExports

theorem select_interval : type_of% (@Conway.interval) := @Conway.interval
theorem select_registration : type_of% (@Conway.registration) := @Conway.registration
theorem select_registration_image : type_of% (@Conway.registration_image) := @Conway.registration_image
theorem select_explicit_agreement : type_of% (@Conway.explicit_agreement) := @Conway.explicit_agreement
theorem select_retirement : type_of% (@Conway.retirement) := @Conway.retirement
theorem select_delegation : type_of% (@Conway.delegation) := @Conway.delegation
theorem select_collateral : type_of% (@Conway.collateral) := @Conway.collateral
theorem select_settlement : type_of% (@Conway.settlement) := @Conway.settlement
theorem select_fees : type_of% (@Conway.fees) := @Conway.fees
theorem select_linearFee : type_of% (@Conway.linearFee) := @Conway.linearFee
theorem select_minCoin : type_of% (@Conway.minCoin) := @Conway.minCoin
theorem select_outputSize : type_of% (@Conway.outputSize) := @Conway.outputSize
theorem select_preflight : type_of% (@Conway.preflight) := @Conway.preflight
theorem select_treasury : type_of% (@Conway.treasury) := @Conway.treasury
theorem select_inputs : type_of% (@Conway.inputs) := @Conway.inputs
theorem select_resources : type_of% (@Conway.resources) := @Conway.resources
theorem select_combined : type_of% (@Conway.combined) := @Conway.combined
theorem select_addresses : type_of% (@Conway.addresses) := @Conway.addresses
theorem select_value : type_of% (@Conway.value) := @Conway.value
theorem select_scripts : type_of% (@Conway.scripts) := @Conway.scripts
theorem select_entry : type_of% (@Conway.entry) := @Conway.entry
theorem select_generated : type_of% (@Conway.generated) := @Conway.generated
theorem select_funding : type_of% (@Conway.funding) := @Conway.funding
theorem select_capital : type_of% (@Conway.capital) := @Conway.capital
theorem select_deposit : type_of% (@Conway.deposit) := @Conway.deposit

-- These field accessors expose obligations on the caller.
theorem select_commute : type_of% (@NodeSpec.Conservation.Laws.commute) := @NodeSpec.Conservation.Laws.commute
theorem select_plus : type_of% (@NodeSpec.Conservation.Laws.plus) := @NodeSpec.Conservation.Laws.plus
theorem select_inject : type_of% (@NodeSpec.Conservation.Laws.inject) := @NodeSpec.Conservation.Laws.inject
theorem select_oldKeys : type_of% (@NodeSpec.Conservation.Represents.oldKeys) := @NodeSpec.Conservation.Represents.oldKeys
theorem select_newKeys : type_of% (@NodeSpec.Conservation.Represents.newKeys) := @NodeSpec.Conservation.Represents.newKeys
theorem select_fresh : type_of% (@NodeSpec.Conservation.Represents.fresh) := @NodeSpec.Conservation.Represents.fresh

end ConwayExports
