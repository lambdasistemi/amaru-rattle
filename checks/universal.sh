#!/usr/bin/env bash
# Check the actual Rattle library, the Lean translation and their common contract.
set -euo pipefail
umask 077
amaru=$(realpath "${1:?pass the Amaru source directory}")
out=$(realpath -m "${2:?pass a fresh output directory}")
toolchain=$(realpath "${3:?pass the Rattle checkout with rattle/build/rattle installed}")
cd "$(dirname "$0")/.."
mkdir -p "$out"
[[ -z $(ls -A "$out") ]] || { echo "Output must be empty" >&2; exit 1; }
for tool in antt antt-core jq bazel lean-to-antt; do command -v "$tool" >/dev/null; done

# Freeze the exact Rattle postconditions used in the composition. Review changes
# to their arguments or result representation before updating this binding.
echo '232433ae013da46e1ea47c5c28c349070b027aea0ed15b5d71529692a9c48588  rattle/src/lib.rt' | sha256sum -c -
sha256sum rattle/{BUILD.bazel,MODULE.bazel,src/lib.rt,specs/Lib.antt,proofs/Lib.antt,proofs/Invariants.antt} \
    Bridge.antt lean/*.lean lake*.toml lean-toolchain flake.{nix,lock} pins/* checks/*.{sh,py,rt,rs,txt} > "$out/sources.sha256"
(cd "$CARDANO_LEAN" && sha256sum lean/{CardanoInterval,CardanoTimelock,CardanoStake,CardanoCollateral,CardanoFees,CardanoWitnesses,CardanoMinCoin,CardanoOutputs,CardanoPreflight,CardanoTreasury,CardanoResources,CardanoInputs,CardanoUTXO,CardanoAddresses,CardanoValue,CardanoScripts,CardanoMap,CardanoTransition,CardanoResolution,CardanoAligned,CardanoFunding,CardanoDeposits,CardanoSequence,CardanoConservation}.lean) > "$out/model.sha256"
checks/prove.sh "$toolchain" 2>&1 | tee "$out/rattle.log"
checks/check.sh "$amaru" "$out/export" "$toolchain" 2>&1 | tee "$out/translation.log"

# Reuse the translator's actual modules, standard library and native extension.
# Each invocation starts with a new private cache, then rechecks its contents.
mkdir -p "$out/bridge/src"
jq '.name = "ledger"' "$out/export/top/antt-project.json" > "$out/bridge/antt-project.json"
test "$(jq -r '.mounts.ml' "$out/bridge/antt-project.json")" = "$out/export/tree"
printf 'pub mod Contract\npub mod Proof\n' > "$out/bridge/src/Lib.antt"
cp rattle/specs/Lib.antt "$out/bridge/src/Contract.antt"
cp Bridge.antt "$out/bridge/src/Proof.antt"
ANTT_CACHE_DIR="$out/cache" antt check -j 6 "$out/bridge/src" 2>&1 | tee "$out/bridge.log"
claims=(ledger.Proof.{preflight-agrees,interval-agrees,includes-iff,start-agrees,expire-agrees,register-agrees,retire-agrees,delegate-agrees,join-vote-agrees}
        ledger.Proof.{minimum-agrees,covered-agrees,covered-iff,collateral-agrees}
        ml.CardanoCollateral.{minimum_iff,minimum_tight,charge_iff} ml.AmaruCollateral.assess_iff
        ledger.Proof.{size-fee-agrees,pays-size-fee-iff,fees-agree}
        ml.CardanoFees.{NodeSpec-Fees-check_iff,empty_iff,nonempty_iff,linear_iff} ml.AmaruFees.validate_iff
        ledger.Proof.{successes-agree,signature-agrees,every-agrees,any-agrees,at-least-agrees}
        ml.NativeChildren.{successes-eq,every-eq,one-eq,threshold_eq}
        ledger.Proof.{native-ok-agrees,available-agrees,allowed-agrees,witness-agrees}
        ml.WitnessChecks.{first_iff,invalid_iff,missing_iff,extra_iff}
        ledger.Proof.{output-minimum-agrees,output-code-agrees,preflight-conway-iff}
        ml.PreflightLinks.code-zero_iff ml.CardanoPreflight.{Preflight-check_iff,Preflight-size_ok_iff,Preflight-network_ok_iff}
        ml.CardanoMinCoin.{coin_iff,tight,below,zero-price,minimum-size_mono,minimum-price_mono,NodeSpec-MinCoin-check_iff}
        ml.CardanoOutputs.{NodeSpec-Outputs-check_iff,check_all_iff}
        ml.OutputChecks.{output_iff,insufficient_iff,too_large_iff,batch_iff,all-outputs_iff}
        ledger.Proof.{treasury-agrees,resources-agree}
        ml.ResourceLinks.{treasury_iff,resources_iff}
        ml.CardanoResources.{ref_ok_iff,units_ok_iff,NodeSpec-Resources-check_iff,relax,at_limit}
        ml.CardanoTreasury.{NodeSpec-Treasury-check_iff,zero_iff,omitted}
        ledger.Proof.{input-guard-agrees,resolved-agrees}
        ml.ResolvedInputs.{guard_iff,resolved_iff}
        ml.UTXOLinks.{inputs_iff,fee_iff,run_iff,conditions_iff}
        ml.CardanoInputs.{distinct_count-eq,distinct_count_congr,NodeSpec-Inputs-check_iff}
        ml.CardanoUTXO.NodeSpec-UTXO-check_iff
        ledger.Proof.{address-agrees,ready-agrees,post-path-agrees}
        ml.LedgerDecision.{ordinary_iff,collateral_iff,LedgerDecision-refusal_iff}
        ml.LedgerLinks.{address_iff,addresses_iff,ready_iff,select-eq,post_iff}
        ml.CardanoAddresses.{valid_iff,NodeSpec-Addresses-check_iff,combined_iff}
        ml.CardanoValue.{upper_mapped,failed_conversion,NodeSpec-Value-check_iff,all_iff}
        ml.CardanoScripts.{NodeSpec-Scripts-step_iff,NodeSpec-Scripts-unique}
        ledger.Proof.{update-entry-agrees,post-entry-agrees}
        ml.TransitionLinks.{update-eq,TransitionLinks-lookup-eq,transition_eq,resolved-eq,resolved-lookup}
        ml.CardanoMap.{entry_iff,preserved,removed,absent,none_iff,NodeSpec-Map-step_iff,NodeSpec-Map-target,NodeSpec-Map-deterministic}
        ml.CardanoTransition.{NodeSpec-Transition-step_iff,NodeSpec-Transition-deterministic}
        ml.CardanoResolution.{found_iff,NodeSpec-Resolution-step_iff,agrees}
        ledger.Proof.{post-state-agrees,aligned-lookup-agrees}
        ml.AlignedLinks.{state_eq,AlignedLinks-lookup-eq}
        ml.CardanoAligned.{generated_iff,returned_iff,ordinary_at,return_alignment,withdrawal_at,NodeSpec-Aligned-totals,NodeSpec-Aligned-step_iff}
        ledger.Proof.{balance-agrees,spending-agrees,collateral-inputs-agree}
        ml.FundingLinks.{coin-balance,spending_total,collateral_total,key_locks,FundingLinks-lookup-eq}
        ml.CardanoInputs.distinct_keys
        ml.CardanoFunding.{entries_iff,distinct,balance-eq,locks_iff,NodeSpec-Funding-totals,NodeSpec-Funding-step_iff}
        ml.CardanoFunding.reorder
        ml.CardanoDeposits.{accounting,NodeSpec-Deposits-step_iff,committed}
        ml.CardanoSequence.{append,split_iff,resolves}
        ml.CardanoConservation.{generated-balance,return_balance,NodeSpec-Conservation-update,covered,NodeSpec-Conservation-ordinary,NodeSpec-Conservation-collateral}
        ml.SequenceLinks.{lookup_after,stops}
        ledger.Proof.prefix-lookup-agrees
        ml.TimeLeaves.{start_iff,expire_iff}
        ml.CardanoStake.{register_iff,retire_iff,edit-price,delegate_iff,join_vote_iff})
show=()
for name in "${claims[@]}"; do show+=(--show "$name"); done
antt-core --kernel both -j 6 --allow-native-ext nat \
    --allow-axioms Prim.Axiom.ac,Prim.Axiom.lem,ml.Base.Choice.eps \
    "${show[@]}" "$out/cache" > "$out/kernels.log" 2>&1 || {
    tail -20 "$out/kernels.log"; exit 1;
}
# The export as a whole contains choice. Check dependencies per theorem.
for kernel in new proved; do grep -Fxq "kernel: $kernel" "$out/kernels.log"; done
for claim in "${claims[@]}"; do
    theorem=${claim##*.}
    awk -v name="\"$claim\"" '
        $1 == name && $2 == ":" { print; getline; print; found++ }
        END { if (found != 1) exit 1 }
    ' "$out/kernels.log" > "$out/$theorem.txt"
    grep -Eq '^-- it rests on .*; axioms: (none|"Prim.Axiom.lem")$' "$out/$theorem.txt"
    echo "$theorem"
    tail -1 "$out/$theorem.txt"
done
cmp rattle/specs/Lib.antt "$out/bridge/src/Contract.antt"
cmp Bridge.antt "$out/bridge/src/Proof.antt"
sha256sum --quiet -c "$out/sources.sha256"

# A coherent error can satisfy both the program and its own contract.
# Change the size rejection to 4 on both sides. Require a successful Rattle
# verification and a specific mismatch against the unchanged Lean theorem.
control=$(mktemp -d "$PWD/rattle/control.XXXXXXXX")
trap 'rm -r "$control"' EXIT
cp -R rattle/{BUILD.bazel,src,specs,proofs} "$control/"
sed -i '/^pub fn preflight(/,/^}/s/return 2;/return 4;/' "$control/src/lib.rt"
sed -i '/cond (leb bytes maximum)/s/) 0 3) 2)/) 0 3) 4)/' "$control/specs/Lib.antt"
grep -q 'return 4;' "$control/src/lib.rt"
checks/prove.sh "$toolchain" "//${control##*/}:preflight" > "$out/control-build.log" 2>&1 || {
    tail -20 "$out/control-build.log"; exit 1;
}
cp -R "$out/bridge" "$out/control"
cp "$control/specs/Lib.antt" "$out/control/src/Contract.antt"
status=0
ANTT_CACHE_DIR="$out/control-cache" antt check -j 6 "$out/control/src" \
    > "$out/control.log" 2>&1 || status=$?
test "$status" = 1
# shellcheck disable=SC2016 # Literal backticks in AnTT diagnostics.
grep -F 'TypeMismatch: in `preflight-agrees`' "$out/control.log" | grep -F '`4` (expected) and the other has `2` (found)'
# Now change the missing endpoint case in both the code and the contract.
cp rattle/src/lib.rt "$control/src/lib.rt"
cp rattle/specs/Lib.antt "$control/specs/Lib.antt"
sed -i '/^pub fn expires(/,/^}/s/None => false/None => true/' "$control/src/lib.rt"
sed -i 's/^expires None _ = false$/expires None _ = true/' "$control/specs/Lib.antt"
grep -q 'None => true' "$control/src/lib.rt"
grep -q '^expires None _ = true$' "$control/specs/Lib.antt"
checks/prove.sh "$toolchain" "//${control##*/}:preflight" > "$out/expiry-build.log" 2>&1 || {
    tail -20 "$out/expiry-build.log"; exit 1;
}
cp "$control/specs/Lib.antt" "$out/control/src/Contract.antt"
status=0
ANTT_CACHE_DIR="$out/expiry-cache" antt check -j 6 "$out/control/src" \
    > "$out/expiry-control.log" 2>&1 || status=$?
test "$status" = 1
# shellcheck disable=SC2016 # Literal backticks in AnTT diagnostics.
grep -F 'TypeMismatch: in `expire-agrees`' "$out/expiry-control.log" | grep -F 'Path Bool true false'
# A change to both removal code and contract must still fail against Lean.
cp rattle/src/lib.rt "$control/src/lib.rt"
cp rattle/specs/Lib.antt "$control/specs/Lib.antt"
sed -i '/^pub fn retire(/,/^}/s/None => false/None => true/' "$control/src/lib.rt"
sed -i 's/^retire None _ _ = false$/retire None _ _ = true/' "$control/specs/Lib.antt"
grep -q '^retire None _ _ = true$' "$control/specs/Lib.antt"
checks/prove.sh "$toolchain" "//${control##*/}:preflight" > "$out/retire-build.log" 2>&1 || {
    tail -20 "$out/retire-build.log"; exit 1;
}
cp "$control/specs/Lib.antt" "$out/control/src/Contract.antt"
status=0
ANTT_CACHE_DIR="$out/retire-cache" antt check -j 6 "$out/control/src" \
    > "$out/retire-control.log" 2>&1 || status=$?
test "$status" = 1
# shellcheck disable=SC2016 # Literal backticks in AnTT diagnostics.
grep -F 'TypeMismatch: in `retire-agrees`' "$out/retire-control.log"
# An absent credential must stay rejected even if the contract and implementation agree.
cp rattle/src/lib.rt "$control/src/lib.rt"
cp rattle/specs/Lib.antt "$control/specs/Lib.antt"
sed -i '/^pub fn delegate(/,/^}/s/else { None }/else { Some(no_confidence) }/' "$control/src/lib.rt"
sed -i 's/^delegate false _ = None$/delegate false v = Some v/' "$control/specs/Lib.antt"
grep -q 'else { Some(no_confidence) }' "$control/src/lib.rt"
grep -q '^delegate false v = Some v$' "$control/specs/Lib.antt"
checks/prove.sh "$toolchain" "//${control##*/}:preflight" > "$out/delegate-build.log" 2>&1 || {
    tail -20 "$out/delegate-build.log"; exit 1;
}
cp "$control/specs/Lib.antt" "$out/control/src/Contract.antt"
status=0
ANTT_CACHE_DIR="$out/delegate-cache" antt check -j 6 "$out/control/src" \
    > "$out/delegate-control.log" 2>&1 || status=$?
test "$status" = 1
# shellcheck disable=SC2016 # Literal backticks in AnTT diagnostics.
grep -F 'TypeMismatch: in `delegate-agrees`' "$out/delegate-control.log"
# Omit the token-balance guard in both the code and contract.
cp rattle/src/lib.rt "$control/src/lib.rt"
cp rattle/specs/Lib.antt "$control/specs/Lib.antt"
sed -i 's/!keys || !present || !assets/!keys || !present/' "$control/src/lib.rt"
sed -i 's/(k && p) && a/(k \&\& p) \&\& true/' "$control/specs/Lib.antt"
grep -Fq 'if !keys || !present {' "$control/src/lib.rt"
grep -Fq '(k && p) && true' "$control/specs/Lib.antt"
checks/prove.sh "$toolchain" "//${control##*/}:preflight" > "$out/assets-build.log" 2>&1 || {
    tail -20 "$out/assets-build.log"; exit 1;
}
cp "$control/specs/Lib.antt" "$out/control/src/Contract.antt"
status=0
ANTT_CACHE_DIR="$out/assets-cache" antt check -j 6 "$out/control/src" \
    > "$out/assets-control.log" 2>&1 || status=$?
test "$status" = 1
# shellcheck disable=SC2016 # Literal backticks in AnTT diagnostics.
grep -F 'TypeMismatch: in `collateral-agrees`' "$out/assets-control.log"
# The inactive branch returns zero even if a collateral amount was supplied.
cp rattle/src/lib.rt "$control/src/lib.rt"
cp rattle/specs/Lib.antt "$control/specs/Lib.antt"
sed -i '/^pub fn fees(/,/^}/s/return Some(0);/return Some(1);/' "$control/src/lib.rt"
sed -i '/^fees required/,/^    cond/s/(Some 0)/(Some 1)/' "$control/specs/Lib.antt"
grep -Fq 'return Some(1);' "$control/src/lib.rt"
grep -Fq 'paid q) (Some 1)' "$control/specs/Lib.antt"
checks/prove.sh "$toolchain" "//${control##*/}:preflight" > "$out/fees-build.log" 2>&1 || {
    tail -20 "$out/fees-build.log"; exit 1;
}
cp "$control/specs/Lib.antt" "$out/control/src/Contract.antt"
status=0
ANTT_CACHE_DIR="$out/fees-cache" antt check -j 6 "$out/control/src" \
    > "$out/fees-control.log" 2>&1 || status=$?
test "$status" = 1
# shellcheck disable=SC2016 # Literal backticks in AnTT diagnostics.
grep -F 'TypeMismatch: in `fees-agree`' "$out/fees-control.log"

cp rattle/src/lib.rt "$control/src/lib.rt"
cp rattle/specs/Lib.antt "$control/specs/Lib.antt"
sed -i 's/^    member$/    !member/' "$control/src/lib.rt"
sed -i 's/^signed_by member = member$/signed_by member = not member/' "$control/specs/Lib.antt"
grep -Fq '!member' "$control/src/lib.rt"
grep -Fq 'not member' "$control/specs/Lib.antt"
checks/prove.sh "$toolchain" "//${control##*/}:preflight" > "$out/member-build.log" 2>&1 || {
    tail -20 "$out/member-build.log"; exit 1;
}
cp "$control/specs/Lib.antt" "$out/control/src/Contract.antt"
status=0
ANTT_CACHE_DIR="$out/member-cache" antt check -j 6 "$out/control/src" \
    > "$out/member-control.log" 2>&1 || status=$?
test "$status" = 1
# shellcheck disable=SC2016 # Literal backticks in AnTT diagnostics.
grep -F 'TypeMismatch: in `signature-agrees`' "$out/member-control.log"

cp rattle/src/lib.rt "$control/src/lib.rt"
cp rattle/specs/Lib.antt "$control/specs/Lib.antt"
sed -i 's/if !every(valid) { 1 }/if !every(provided) { 2 }/;s/else if !every(provided) { 2 }/else if !every(valid) { 1 }/' "$control/src/lib.rt"
sed -i 's/cond (every v) (cond (every a) (cond (every w) 0 3) 2) 1/cond (every a) (cond (every v) (cond (every w) 0 3) 1) 2/' "$control/specs/Lib.antt"
grep -Fq 'else if !every(valid)' "$control/src/lib.rt"
grep -Fq 'cond (every a) (cond (every v)' "$control/specs/Lib.antt"
checks/prove.sh "$toolchain" "//${control##*/}:preflight" > "$out/order-build.log" 2>&1 || {
    tail -20 "$out/order-build.log"; exit 1;
}
cp "$control/specs/Lib.antt" "$out/control/src/Contract.antt"
status=0
ANTT_CACHE_DIR="$out/order-cache" antt check -j 6 "$out/control/src" \
    > "$out/order-control.log" 2>&1 || status=$?
test "$status" = 1
# shellcheck disable=SC2016 # Literal backticks in AnTT diagnostics.
grep -F 'TypeMismatch: in `witness-agrees`' "$out/order-control.log"

cp rattle/src/lib.rt "$control/src/lib.rt"
cp rattle/specs/Lib.antt "$control/specs/Lib.antt"
sed -i 's/if (coin as u128) < output_minimum(bytes, price) { 1 }/if size > limit { 2 }/;s/else if size > limit { 2 }/else if (coin as u128) < output_minimum(bytes, price) { 1 }/' "$control/src/lib.rt"
sed -i 's/cond (leb (output_minimum bytes price) coin) (cond (leb size limit) 0 2) 1/cond (leb size limit) (cond (leb (output_minimum bytes price) coin) 0 1) 2/' "$control/specs/Lib.antt"
grep -Fq 'else if (coin as u128)' "$control/src/lib.rt"
grep -Fq 'cond (leb size limit) (cond' "$control/specs/Lib.antt"
checks/prove.sh "$toolchain" "//${control##*/}:preflight" > "$out/value-build.log" 2>&1 || {
    tail -20 "$out/value-build.log"; exit 1;
}
cp "$control/specs/Lib.antt" "$out/control/src/Contract.antt"
status=0
ANTT_CACHE_DIR="$out/value-cache" antt check -j 6 "$out/control/src" \
    > "$out/value-control.log" 2>&1 || status=$?
test "$status" = 1
# shellcheck disable=SC2016 # Literal backticks in AnTT diagnostics.
grep -F 'TypeMismatch: in `output-code-agrees`' "$out/value-control.log"

cp rattle/src/lib.rt "$control/src/lib.rt"
cp rattle/specs/Lib.antt "$control/specs/Lib.antt"
sed -i '/^pub fn treasury(/,/^}/s/None => true/None => false/' "$control/src/lib.rt"
sed -i 's/^treasury expected None = true/treasury expected None = false/' "$control/specs/Lib.antt"
sed -n '/^pub fn treasury(/,/^}/p' "$control/src/lib.rt" | grep -Fq 'None => false'
grep -Fq 'treasury expected None = false' "$control/specs/Lib.antt"
checks/prove.sh "$toolchain" "//${control##*/}:preflight" > "$out/treasury-build.log" 2>&1 || {
    tail -20 "$out/treasury-build.log"; exit 1;
}
cp "$control/specs/Lib.antt" "$out/control/src/Contract.antt"
status=0
ANTT_CACHE_DIR="$out/treasury-cache" antt check -j 6 "$out/control/src" \
    > "$out/treasury-control.log" 2>&1 || status=$?
test "$status" = 1
# shellcheck disable=SC2016 # Literal backticks in AnTT diagnostics.
grep -F 'TypeMismatch: in `treasury-agrees`' "$out/treasury-control.log"
cp rattle/src/lib.rt "$control/src/lib.rt"
cp rattle/specs/Lib.antt "$control/specs/Lib.antt"
sed -i '/^pub fn resolved(/,/^}/s/None => false/None => true/' "$control/src/lib.rt"
sed -i '/^resolved inputs None/s/= false/= true/' "$control/specs/Lib.antt"
sed -n '/^pub fn resolved(/,/^}/p' "$control/src/lib.rt" | grep -Fq 'None => true'
grep -Fq 'resolved inputs None flight t r outputs = true' "$control/specs/Lib.antt"
checks/prove.sh "$toolchain" "//${control##*/}:preflight" > "$out/resolved-build.log" 2>&1 || {
    tail -20 "$out/resolved-build.log"; exit 1;
}
cp "$control/specs/Lib.antt" "$out/control/src/Contract.antt"
status=0
ANTT_CACHE_DIR="$out/resolved-cache" antt check -j 6 "$out/control/src" \
    > "$out/resolved-control.log" 2>&1 || status=$?
test "$status" = 1
# shellcheck disable=SC2016 # Literal backticks in AnTT diagnostics.
grep -F 'TypeMismatch: in `resolved-agrees`' "$out/resolved-control.log"
cp rattle/src/lib.rt "$control/src/lib.rt"
cp rattle/specs/Lib.antt "$control/specs/Lib.antt"
sed -i 's/mint_coin == 0/mint_coin == mint_coin/' "$control/src/lib.rt"
sed -i '/^ledger_ready /s/eqb m 0/eqb m m/' "$control/specs/Lib.antt"
grep -Fq 'mint_coin == mint_coin' "$control/src/lib.rt"
grep -Fq 'b && eqb m m' "$control/specs/Lib.antt"
checks/prove.sh "$toolchain" "//${control##*/}:preflight" > "$out/ready-build.log" 2>&1 || {
    tail -20 "$out/ready-build.log"; exit 1;
}
cp "$control/specs/Lib.antt" "$out/control/src/Contract.antt"
status=0
ANTT_CACHE_DIR="$out/ready-cache" antt check -j 6 "$out/control/src" \
    > "$out/ready-control.log" 2>&1 || status=$?
test "$status" = 1
# shellcheck disable=SC2016 # Literal backticks in AnTT diagnostics.
grep -F 'TypeMismatch: in `ready-agrees`' "$out/ready-control.log"
cp rattle/src/lib.rt "$control/src/lib.rt"
cp rattle/specs/Lib.antt "$control/specs/Lib.antt"
sed -i '/^pub fn post_entry(/,/^}/s/^    None$/    Some(None)/' "$control/src/lib.rt"
sed -i '/^post_entry path /,$s/returned)) None)/returned)) (Some None))/' "$control/specs/Lib.antt"
grep -Fxq '    Some(None)' "$control/src/lib.rt"
grep -Fq 'returned)) (Some None))' "$control/specs/Lib.antt"
checks/prove.sh "$toolchain" "//${control##*/}:preflight" > "$out/entry-build.log" 2>&1 || {
    tail -20 "$out/entry-build.log"; exit 1;
}
cp "$control/specs/Lib.antt" "$out/control/src/Contract.antt"
status=0
ANTT_CACHE_DIR="$out/entry-cache" antt check -j 6 "$out/control/src" \
    > "$out/entry-control.log" 2>&1 || status=$?
test "$status" = 1
# shellcheck disable=SC2016 # Literal backticks in AnTT diagnostics.
grep -F 'TypeMismatch: in `post-entry-agrees`' "$out/entry-control.log"
echo 'Thirteen coordinated changes failed at the expected bridge statements.'

# Hold the contracts fixed and change only a single argument of each state claim.
cp rattle/specs/Lib.antt "$out/control/src/Contract.antt"
reject_claim() {
    local claim=$1 change=$2 status=0
    sed "$change" Bridge.antt > "$out/control/src/Proof.antt"
    test "$(diff -U0 Bridge.antt "$out/control/src/Proof.antt" | grep -c '^+[^+]' || true)" = 1
    ANTT_CACHE_DIR="$out/$claim-cache" antt check -j 6 "$out/control/src" \
        > "$out/$claim-control.log" 2>&1 || status=$?
    test "$status" = 1
    grep -F "TypeMismatch: in \`$claim\`" "$out/$claim-control.log"
}
reject_claim post-state-agrees '/^pub post-state-agrees :/,/^post-state-agrees U /s/pre e ev tag cert)/pre e ev tag false)/'
reject_claim aligned-lookup-agrees '/^pub aligned-lookup-agrees :/,/^aligned-lookup-agrees V /s/member-key p.resolved.spending k/member-key p.resolved.collateral k/'
reject_claim spending-agrees '/^pub spending-agrees :/,/^spending-agrees V /s/p.resolved.spending/p.resolved.collateral/'
reject_claim collateral-inputs-agree '/^pub collateral-inputs-agree :/,/^collateral-inputs-agree V /s/p.resolved.collateral/p.resolved.spending/'
reject_claim prefix-lookup-agrees '/^pub prefix-lookup-agrees :/,/^prefix-lookup-agrees V /s/mark (mid.utxo k)/mark (pre.utxo k)/'
