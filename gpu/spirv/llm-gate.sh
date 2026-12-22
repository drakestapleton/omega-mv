#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Build shim. Test cases, OpenCL calls and verdicts live in the seeded Omega units.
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
  --opencl) test "$#" = 3 || { test "$#" = 4 && test "$4" = --sweep; } || exit 1 ;;
  --opencl-controls) test "$#" = 3 && test "$1" = pocl-exercise || exit 1 ;;
  --preflight|--xe-probe) ;;
  *) echo "Use --omega, --opencl PROFILE PLATFORM DEVICE [--sweep], --opencl-controls pocl-exercise PLATFORM DEVICE, --preflight or --xe-probe." >&2; exit 1 ;;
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
build_omega_unit() {
  unit=$1
  shift
  { if [ -n "$target" ]; then echo "$target"; fi; cat "$@"; } > "$work/unit.om"
  "$compiler" < "$work/unit.om" > "$work/$unit"
  "$compiler" < "$work/unit.om" > "$work/rebuilt"
  cmp "$work/$unit" "$work/rebuilt"
  chmod 755 "$work/$unit"
}
for unit in llm_emit llm_conform llm_run verify icd_link; do
  build_omega_unit "$unit" "gpu/spirv/$unit.om"
done
build_omega_unit kit seed/build/common.om gpu/spirv/kit.om
# Only the import slot may be first. Remove the second om2 directive.
sed '1d' seed/build/common.om > "$work/common.om"
entry=gpu/spirv/opencl_main.om
if [ "$mode" = --opencl-controls ]; then entry=gpu/spirv/tests/icd_live.om; fi
build_omega_unit opencl.raw gpu/spirv/icd_slot.om "$work/common.om" gpu/spirv/opencl.om "$entry"
"$work/icd_link" < "$work/opencl.raw" > "$work/opencl"
"$work/icd_link" < "$work/rebuilt" > "$work/linked-again"
cmp "$work/opencl" "$work/linked-again"
chmod 755 "$work/opencl"
linked_digest=$(sha256sum "$work/opencl")
echo "linked_opencl_sha256=${linked_digest%% *}"
timeout -k 10 600 "$work/kit" "$work" prepare
if [ "$mode" != --omega ]; then
  timeout -k 10 1800 "$work/opencl" "$work" "$@"
  exit $?
fi
# Host checks never execute a linked binary or load the vendor runtime.
build_omega_unit opencl_test seed/build/common.om gpu/spirv/opencl.om gpu/spirv/tests/icd_mock.om gpu/spirv/tests/opencl_test.om
if ! timeout -k 10 120 "$work/opencl_test" "$work" > "$work/controls.log" 2>&1; then
  cat "$work/controls.log" >&2
  exit 1
fi
tail -1 "$work/controls.log"
for unit in isa batch launch; do
  build_omega_unit "$unit" gpu/intel/xe/encode.om "gpu/intel/xe/$unit.om"
done
build_omega_unit sync gpu/intel/xe/tests/sync.om
build_omega_unit preflight gpu/spirv/preflight.om
timeout -k 10 600 "$work/kit" "$work"
