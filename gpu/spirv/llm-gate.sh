#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Build shim. All case selection, execution and verdicts live in kit.om.
set -eu
cd "$(dirname "$0")/../.."
case "${OMEGA_KIT_TARGET:-$(uname -m)}" in
  aarch64|arm64) compiler=seed/out/omc; pin=df7fc6588cb997b19993179271e9563af0fbc75ca4e87d600138fd0c57a0e26b; target= ;;
  x86_64|amd64) compiler=seed/out/omc-x86_64; pin=0ce91b81b85fd00dd83a6286f4274d47f7bd0ad8e05a95c4927e49a1cb7d6429; target='target x86linux' ;;
  *) exit 2 ;;
esac
compiler=${OMC:-$compiler}
printf '%s  %s\n' "$pin" "$compiler" | sha256sum -c -
mkdir -p build
work=$(mktemp -d build/intel-kit.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
for unit in llm_emit llm_conform llm_run verify launch sync kit; do
  case "$unit" in
    launch) set -- gpu/intel/xe/encode.om gpu/intel/xe/launch.om ;;
    sync) set -- gpu/intel/xe/tests/sync.om ;;
    kit) set -- seed/build/common.om gpu/spirv/kit.om ;;
    *) set -- "gpu/spirv/$unit.om" ;;
  esac
  { if [ -n "$target" ]; then echo "$target"; fi; cat "$@"; } > "$work/unit.om"
  "$compiler" < "$work/unit.om" > "$work/$unit"
  "$compiler" < "$work/unit.om" > "$work/rebuilt"
  cmp "$work/$unit" "$work/rebuilt"
  chmod 755 "$work/$unit"
done
timeout 600 "$work/kit" "$work"
