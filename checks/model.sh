#!/usr/bin/env bash
# Assemble a fresh Lake project with the upstream modules fixed by flake.lock.
set -euo pipefail
dst=${1:?pass a fresh project directory}
mkdir -p "$dst/model"
cp -R lean lakefile.toml lean-toolchain lake-manifest.json "$dst/"
cmp lean-toolchain "$CARDANO_LEAN/lean-toolchain"
cp "$CARDANO_LEAN"/lean/{CardanoInterval,CardanoTimelock,CardanoStake,CardanoCollateral,CardanoFees,CardanoWitnesses,CardanoMinCoin,CardanoOutputs,CardanoPreflight,CardanoTreasury,CardanoResources,CardanoInputs,CardanoUTXO,CardanoAddresses,CardanoValue,CardanoScripts,CardanoMap,CardanoTransition,CardanoResolution,CardanoAligned,CardanoFunding,CardanoDeposits,CardanoSequence,CardanoConservation,CardanoAccounting,CardanoDepositUpdate,CardanoBatch,CardanoDepositTotal}.lean "$dst/model/"
cd "$dst"
lake build
lake env lean -DwarningAsError=true lean/Axioms.lean > axioms.txt
