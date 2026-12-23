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
echo 'f79203278efcd8432e872dc9e663df0f15317f89eac38b79a75e9e8432354997  rattle/src/lib.rt' | sha256sum -c -
# Canonicalize manifest paths even if the shell expands globs in a different locale.
sha256sum rattle/{BUILD.bazel,MODULE.bazel,src/lib.rt,specs/Lib.antt,proofs/Lib.antt,proofs/Invariants.antt} \
    Bridge.antt lean/*.lean lake*.toml lean-toolchain flake.{nix,lock} pins/* checks/*.{sh,py,rt,rs,txt} |
    LC_ALL=C sort -k2 > "$out/sources.sha256"
LC_ALL=C sort -c -u -k2 "$out/sources.sha256"
(cd "$CARDANO_LEAN" && sha256sum lean/{AddressGuard,Bounds,CapitalGuard,CardanoAccounting,CardanoAddresses,CardanoAligned,CardanoBatch,CardanoCollateral,CardanoConservation,CardanoDepositTotal,CardanoDepositUpdate,CardanoDeposits,CardanoFees,CardanoFunding,CardanoInputs,CardanoInterval,CardanoMap,CardanoMinCoin,CardanoOutputs,CardanoPreflight,CardanoResolution,CardanoResources,CardanoScripts,CardanoSequence,CardanoStake,CardanoTimelock,CardanoTransition,CardanoTreasury,CardanoUTXO,CardanoValue,CardanoWitnesses,Collateral,CombinedGuard,Correspondence,DepositGuard,FeeGuard,FundingGuard,GeneratedGuard,InputsGuard,MapGuard,MinCoinGuard,Native,OutputGuard,PreflightGuard,ResourceGuard,ScriptsGuard,StakeGuards,TreasuryGuard,ValueGuard,WitnessGuard}.lean pins/conway.json checks/axioms.txt) > "$out/model.sha256"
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
python3 checks/claims.py --names > "$out/claims"
mapfile -t claims < "$out/claims"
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
python3 checks/claims.py "$out"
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
reject_claim close-fresh-agrees '/^pub close-fresh-agrees :/,/^close-fresh-agrees a /s/close-edit (encode a) p d q r/close-edit (encode a) p d q q/'
reject_claim pool-update-agrees '/^pub pool-update-agrees :/,/^pool-update-agrees pp /s/pp.pool)/pp.key)/'
reject_claim proposal-charge-agrees '/^pub proposal-charge-agrees :/,/^proposal-charge-agrees pp /s/proposal_charge pp.proposal/proposal_charge pp.pool/'
reject_claim batch-update-agrees '/^pub batch-update-agrees :/,/^batch-update-agrees V /s/x.projection.declared/true/'
reject_claim sequence-receipt-agrees '/^pub sequence-receipt-agrees :/,/^sequence-receipt-agrees V /s/Nat-sub post.fees pre.fees/post.fees/'
reject_claim batch-receipt-agrees '/^pub batch-receipt-agrees :/,/^batch-receipt-agrees V /s/Nat-sub post.fees pre.fees/Nat-sub pre.fees post.fees/'
reject_claim deposit-total-agrees '/^pub deposit-total-agrees :/,/^deposit-total-agrees a /s/book-total b book/book-total List-nil-con book/'
reject_claim tree-agrees '/^    (λ bs\. every (outcomes bs))$/s/every/any_child/'
reject_claim tree-valid-iff '/^pub tree-valid-iff :/,/^tree-valid-iff c /s/≡ true/≡ false/'
reject_claim inspection-agrees '/^rattle-checks = /s/native_ok available allowed/native_ok allowed available/'
reject_claim inspection-valid-iff '/^pub inspection-valid-iff :/,/^inspection-valid-iff c /s/Coverage need refs supplied/Coverage need supplied refs/'
reject_claim conway-interval-iff '/^pub conway-interval-iff :/,/^conway-interval-iff s /s/ConwayInterval s (encode l) (encode h)/ConwayInterval s (encode h) (encode l)/'
reject_claim conway-tree-agrees '/^pub conway-tree-agrees :/,/^conway-tree-agrees c /s/≡ conway-eval c t/≡ true/'
reject_claim conway-witness-iff '/^pub conway-witness-iff :/,/^conway-witness-iff c /s/(keys-in need) (keys-in refs)/(keys-in refs) (keys-in need)/'
reject_claim filter-take-agrees '/^pub filter-take-agrees :/,/^filter-take-agrees m /s/at_least m bs/at_least (suc m) bs/'
reject_claim examined-agrees '/^pub examined-agrees :/,/^examined-agrees m \[\]/s/examined m bs ≡/length bs ≡/'
reject_claim short-agrees '/^pub short-agrees :/,/^short-agrees c t/s/(scan-tree c t)\.pass ≡/true ≡/'
reject_claim visit-cost-agrees '/^pub visit-cost-agrees :/,/^visit-cost-agrees c xs w n/s/prefix_cost c xs (examined n (outcomes (flags w (forest-results c xs))))/prefix_cost c xs (suc (examined n (outcomes (flags w (forest-results c xs)))))/'
reject_claim source-agrees '/^pub source-agrees :/,/^source-agrees c /s/(source-eval c t)\.pass ≡/true ≡/'
reject_claim source-valid-iff '/^pub source-valid-iff :/,/^source-valid-iff c /s/≡ true/≡ false/'
reject_claim source-visits '/^pub source-visits :/,/^source-visits c /s/≡ (scan-tree c (as_tree t))\.calls/≡ suc (scan-tree c (as_tree t)).calls/'
reject_claim required-agrees '/^pub required-agrees :/,/^required-agrees c /s/diagnose c p need refs supplied ≡/diagnose c p need supplied refs ≡/'
reject_claim required-iff '/^pub required-iff :/,/^required-iff c /s/check_required c p need/check_required c p refs/'
reject_claim response-agrees '/^pub response-agrees :/,/^response-agrees c /s/(check_sources c p need refs supplied).code/0/'
reject_claim merged-agrees '/^pub merged-agrees :/,/^merged-agrees c /s/validate_sources c need known direct/validate_sources c need direct known/'
reject_claim merged-iff '/^pub merged-iff :/,/^merged-iff c /s/(witnessed_keys direct)/(witnessed_keys known)/'
