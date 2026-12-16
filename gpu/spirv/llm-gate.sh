#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Build shim. All case selection, execution and verdicts live in kit.om.
set -eu
case "$0" in
  */run-intel-uxl-kit.sh|run-intel-uxl-kit.sh)
    cd "$(dirname "$0")"
    sha256sum --quiet -c SHA256SUMS.txt
    ;;
  *) cd "$(dirname "$0")/../.." ;;
esac
mode=${1:---omega}
if [ "$#" -gt 0 ]; then shift; fi
case "$mode" in
  --omega) test "$#" = 0 ;;
  --preflight|--xe-probe) ;;
  *) echo "Unknown mode. This host build supports --omega, --preflight and --xe-probe." >&2; exit 1 ;;
esac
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
case "$mode" in
  --preflight)
    { if [ -n "$target" ]; then echo "$target"; fi; cat gpu/spirv/preflight.om; } > "$work/unit.om"
    "$compiler" < "$work/unit.om" > "$work/preflight"
    chmod 755 "$work/preflight"
    timeout 25 "$work/preflight" "$@"
    exit $?
    ;;
  --xe-probe)
    { if [ -n "$target" ]; then echo "$target"; fi; cat gpu/intel/xe/encode.om gpu/intel/xe/launch.om; } > "$work/unit.om"
    "$compiler" < "$work/unit.om" > "$work/launch"
    chmod 755 "$work/launch"
    timeout 25 "$work/launch" probe "$@"
    exit $?
    ;;
esac
for unit in llm_emit llm_conform llm_run verify isa batch launch sync preflight kit; do
  case "$unit" in
    launch|isa|batch) set -- gpu/intel/xe/encode.om "gpu/intel/xe/$unit.om" ;;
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
