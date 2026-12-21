#!/usr/bin/env bash
# Use the actual library target, including theorem and typing checks.
set -euo pipefail
toolchain=$(realpath "${1:?pass the Rattle checkout with rattle/build/rattle installed}")
cd "$(dirname "$0")/../rattle"
compiler=$toolchain/rattle/build/rattle
echo "d1f3a4fe775e090cf5aea9930d5a35e694679372661772f3e90e0321d9f6937f  $compiler" | sha256sum --check
startup=()
if [[ -n ${BAZEL_ROOT:-} ]]; then startup+=("--output_user_root=$BAZEL_ROOT"); fi
options=()
if [[ ! -x /bin/bash && -x /run/current-system/sw/bin/bash ]]; then
  options+=("--shell_executable=$PWD/../checks/nixos-shell.sh" --action_env=PATH --host_action_env=PATH)
fi
bazel "${startup[@]}" --host_jvm_args=-XX:ActiveProcessorCount=8 build "${options[@]}" \
  --override_module=rattle="$toolchain/rattle" --jobs=8 --symlink_prefix=/ --lockfile_mode=off "${2:-//:preflight}"
