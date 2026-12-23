#!/usr/bin/env bash
# Require proof refusals at the changed functions in disposable copies.
set -euo pipefail
toolchain=$(realpath "${1:?pass the Rattle checkout}")
cd "$(dirname "$0")/.."
tmp=$(mktemp -d "$PWD/rattle/control.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
cp -R rattle/{BUILD.bazel,src,specs,proofs} "$tmp/"

reject() {
  local name=$1
  if checks/prove.sh "$toolchain" "//${tmp##*/}:preflight" > "$tmp/control.log" 2>&1; then
    echo "Unexpected proof of $name" >&2
    exit 1
  fi
  grep -E "goal .*$name|$name-returns" "$tmp/control.log" || { tail -30 "$tmp/control.log"; exit 1; }
}
sed -i 's/slot < h/slot <= h/g' "$tmp/src/lib.rt"
grep -q 'slot <= h' "$tmp/src/lib.rt"
reject includes
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/lock <= l/lock < l/' "$tmp/src/lib.rt"
grep -q 'lock < l' "$tmp/src/lib.rt"
reject starts
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/deposit != price/deposit < price/' "$tmp/src/lib.rt"
grep -q 'deposit < price' "$tmp/src/lib.rt"
reject register
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/rewards == 0/rewards < 2/' "$tmp/src/lib.rt"
grep -q 'rewards < 2' "$tmp/src/lib.rt"
reject retire
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/delegate(true, no_confidence)/delegate(true, !no_confidence)/' "$tmp/src/lib.rt"
grep -q 'delegate(true, !no_confidence)' "$tmp/src/lib.rt"
reject join
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/+ 99) \/ 100/+ 98) \/ 100/' "$tmp/src/lib.rt"
grep -Fq '+ 98) / 100' "$tmp/src/lib.rt"
reject minimum
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/inputs < refund/inputs <= refund/' "$tmp/src/lib.rt"
grep -Fq 'inputs <= refund' "$tmp/src/lib.rt"
reject collateral
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/+ (fixed as u128)/+ (slope as u128)/' "$tmp/src/lib.rt"
grep -Fq '+ (slope as u128)' "$tmp/src/lib.rt"
reject size
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/paid < minimum/paid <= minimum/' "$tmp/src/lib.rt"
grep -Fq 'paid <= minimum' "$tmp/src/lib.rt"
reject fees
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i '/^pub fn successes(/,/^}/s/if passed {/if !passed {/' "$tmp/src/lib.rt"
grep -Fq 'if !passed {' "$tmp/src/lib.rt"
reject successes
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/required <= successes/required < successes/' "$tmp/src/lib.rt"
grep -Fq 'required < successes' "$tmp/src/lib.rt"
reject at_least
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/needed && !referenced/needed || !referenced/' "$tmp/src/lib.rt"
grep -Fq 'needed || !referenced' "$tmp/src/lib.rt"
reject allowed
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/!needed || passed/needed || passed/' "$tmp/src/lib.rt"
grep -Fq '    needed || passed' "$tmp/src/lib.rt"
reject native_ok
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/160u128 + bytes/161u128 + bytes/' "$tmp/src/lib.rt"
grep -Fq '161u128 + bytes' "$tmp/src/lib.rt"
reject output_minimum
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/size > limit/size >= limit/' "$tmp/src/lib.rt"
grep -Fq 'size >= limit' "$tmp/src/lib.rt"
reject output_code
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/bytes <= max_bytes/bytes < max_bytes/' "$tmp/src/lib.rt"
grep -Fq 'bytes < max_bytes' "$tmp/src/lib.rt"
reject resources
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/steps <= max_steps/memory <= max_memory/' "$tmp/src/lib.rt"
grep -Fq 'memory <= max_memory && memory <= max_memory' "$tmp/src/lib.rt"
reject resources
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/distinct <= limit/distinct < limit/' "$tmp/src/lib.rt"
grep -Fq 'distinct < limit' "$tmp/src/lib.rt"
reject input_guard
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/resources_ok && outputs/resources_ok \&\& true/' "$tmp/src/lib.rt"
grep -Fq 'resources_ok && true' "$tmp/src/lib.rt"
reject resolved
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/every(withdrawals)/every(addresses)/' "$tmp/src/lib.rt"
grep -Fq 'every(addresses) && every(addresses)' "$tmp/src/lib.rt"
reject ledger_ready
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/if !declared { return 2; }/if !declared \&\& cert_ok { return 2; }/' "$tmp/src/lib.rt"
grep -Fq 'if !declared && cert_ok' "$tmp/src/lib.rt"
reject post_path
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i '/^pub fn update_entry(/,/^}/s/Some(x) => Some(x)/Some(_) => generated/' "$tmp/src/lib.rt"
grep -Fq 'Some(_) => generated' "$tmp/src/lib.rt"
reject update_entry
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i 's/update_entry(old, collateral, returned)/update_entry(old, spent, returned)/' "$tmp/src/lib.rt"
grep -Fq 'update_entry(old, spent, returned)' "$tmp/src/lib.rt"
reject post_entry
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i '/^pub fn balance(/,/^}/s/^    total$/    0/' "$tmp/src/lib.rt"
grep -q '^    0$' "$tmp/src/lib.rt"
reject balance
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i '/^pub fn close_fresh(/,/^}/s/0, refund)/0, price)/' "$tmp/src/lib.rt"
grep -q 'retire(register(present, price, deposit), 0, price)' "$tmp/src/lib.rt"
reject close_fresh
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i '/^pub fn pool_charge(/,/^}/s/if local { return 0; }/if local { return price; }/' "$tmp/src/lib.rt"
grep -q 'if local { return price; }' "$tmp/src/lib.rt"
reject pool_charge
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i '/^pub fn pool_holding(/,/^}/s/Some(amount) => amount,/Some(amount) => price,/' "$tmp/src/lib.rt"
grep -q 'Some(amount) => price,' "$tmp/src/lib.rt"
reject pool_holding
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i '/^pub fn proposal_charge(/,/^}/s/(price as u128) \*/(price as u128) +/' "$tmp/src/lib.rt"
grep -q '(price as u128) + (count as u128)' "$tmp/src/lib.rt"
reject proposal_charge
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i '/^pub fn pool_step(/,/^}/s/if !ordinary { return prior; }/if !ordinary { return None; }/' "$tmp/src/lib.rt"
grep -q 'if !ordinary { return None; }' "$tmp/src/lib.rt"
reject pool_step

cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i '/^pub fn examined(/,/^}/s/return 0;/return 1;/' "$tmp/src/lib.rt"
grep -Fq 'return 1;' "$tmp/src/lib.rt"
reject examined
cp rattle/src/lib.rt "$tmp/src/lib.rt"
sed -i '/^pub fn examined(/,/^}/s/if passed {/if !passed {/' "$tmp/src/lib.rt"
grep -Fq 'if !passed {' "$tmp/src/lib.rt"
reject examined
