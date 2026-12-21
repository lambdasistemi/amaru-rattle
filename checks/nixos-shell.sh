#!/bin/sh
# Bazel's generated actions invoke bash by name even with an empty environment.
export PATH="/run/current-system/sw/bin:${PATH:-}"
exec /run/current-system/sw/bin/bash "$@"
