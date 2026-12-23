#!/usr/bin/env bash
# Assemble a fresh Lake project with the upstream modules fixed by flake.lock.
set -euo pipefail
dst=${1:?pass a fresh project directory}
mkdir -p "$dst/model"
cp -R lean lakefile.toml lean-toolchain lake-manifest.json "$dst/"
cmp lean-toolchain "$CARDANO_LEAN/lean-toolchain"
cp "$CARDANO_LEAN"/lean/{AddressGuard,Bounds,CapitalGuard,CardanoAccounting,CardanoAddresses,CardanoAligned,CardanoBatch,CardanoCollateral,CardanoConservation,CardanoDepositTotal,CardanoDepositUpdate,CardanoDeposits,CardanoFees,CardanoFunding,CardanoInputs,CardanoInterval,CardanoMap,CardanoMinCoin,CardanoOutputs,CardanoPreflight,CardanoResolution,CardanoResources,CardanoScripts,CardanoSequence,CardanoStake,CardanoTimelock,CardanoTransition,CardanoTreasury,CardanoUTXO,CardanoValue,CardanoWitnesses,Collateral,CombinedGuard,Correspondence,DepositGuard,FeeGuard,FundingGuard,GeneratedGuard,InputsGuard,MapGuard,MinCoinGuard,Native,OutputGuard,PreflightGuard,ResourceGuard,ScriptsGuard,StakeGuards,TreasuryGuard,ValueGuard,WitnessGuard}.lean "$dst/model/"
cd "$dst"
lake build
lake env lean -DwarningAsError=true lean/Axioms.lean > axioms.txt
