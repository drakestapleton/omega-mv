#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# run-session-a.sh: Single-pass, unattended MI300X (gfx942) Session A qualification runner.
# Usage:
#   sh run-session-a.sh           # live run on x86-64 MI300X Linux host
#   sh run-session-a.sh --dry     # dry-run verification on AArch64 host via qemu-x86_64
# Optional env for Stage 5 (full-model E2 vs baseline):
#   OMEGA_KFD_NODE=<N>            # skip discover and pin directly to KFD topology node N
#   AMDSERVE_WEIGHTS=<dir>        # directory holding Qwen3.8-27B-FP8 safetensors shards
#   AMDSERVE_PLAN=<path>          # OMPLAN01 plan file (e.g., real2.plan)
#   AMDSERVE_CONTROL_PLAN=<path>  # altered-weights negative-control plan file
set -eu

DRY=0
if [ "${1:-}" = "--dry" ]; then
  DRY=1
elif [ "$#" -gt 0 ]; then
  echo "usage: sh run-session-a.sh [--dry]" >&2
  exit 2
fi

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
OUT="$HERE/results"
rm -rf "$OUT" "$HERE/amd-session-a-results.tar.gz"
mkdir -p "$OUT"

if [ "$DRY" -eq 1 ]; then
  ARCH=$(uname -m)
  if [ "$ARCH" = "x86_64" ]; then
    run_x86() { "$@"; }
  else
    QEMU=$(command -v qemu-x86_64 || true)
    if [ -z "$QEMU" ]; then
      echo "SESSION-A-DRY NOT_RUN: qemu-x86_64 not found on $ARCH" >&2
      exit 3
    fi
    run_x86() { "$QEMU" "$@"; }
  fi
else
  run_x86() { "$@"; }
fi

echo "=== Stage 0: Verify bundle SHA256SUMS ===" | tee "$OUT/summary.log"
(cd "$HERE" && sha256sum -c --quiet SHA256SUMS)
echo "STAGE0_SHA256SUMS=PASS" | tee -a "$OUT/summary.log"

echo "=== Stage 1: Machine facts & single KFD node pin ===" | tee -a "$OUT/summary.log"
{
  echo "utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "uname=$(uname -a)"
  echo "dry=$DRY"
  df -h "$HERE" || true
  if command -v amd-smi >/dev/null 2>&1; then
    amd-smi version || true
    amd-smi list || true
  fi
  if command -v rocminfo >/dev/null 2>&1; then
    rocminfo | head -n 60 || true
  fi
} > "$OUT/machine-facts.txt" 2>&1

PIN_NODE="${OMEGA_KFD_NODE:-}"
if [ "$DRY" -eq 1 ]; then
  PIN_NODE="${PIN_NODE:-2}"
  echo "STAGE1_DISCOVER=DRY_PIN_NODE_$PIN_NODE" | tee -a "$OUT/summary.log"
elif [ -z "$PIN_NODE" ]; then
  if [ -e /dev/kfd ]; then
    set +e
    env -i "$HERE/bin/launch-e2-x86" discover > "$OUT/discover.stdout" 2> "$OUT/discover.stderr"
    drc=$?
    set -e
    if [ "$drc" -ne 0 ]; then
      echo "STAGE1_DISCOVER=FAIL rc=$drc (set OMEGA_KFD_NODE=<N> explicitly)" | tee -a "$OUT/summary.log"
      exit 1
    fi
    PIN_NODE=$(sed -n 's/.*OMEGA topology selected node=\([0-9][0-9]*\).*/\1/p' "$OUT/discover.stdout" | head -n 1)
    if [ -z "$PIN_NODE" ]; then
      echo "STAGE1_DISCOVER=FAIL could not parse node from discover.stdout" | tee -a "$OUT/summary.log"
      exit 1
    fi
    echo "STAGE1_DISCOVER=PASS node=$PIN_NODE" | tee -a "$OUT/summary.log"
  else
    echo "STAGE1_DISCOVER=BLOCKED_HARDWARE no /dev/kfd" | tee -a "$OUT/summary.log"
    PIN_NODE=2
  fi
else
  echo "STAGE1_DISCOVER=OPERATOR_PIN node=$PIN_NODE" | tee -a "$OUT/summary.log"
fi

echo "=== Stage 2: x86-64 CPU qual, PCI discovery, and HSACO validation ===" | tee -a "$OUT/summary.log"
if [ "$DRY" -eq 1 ]; then
  set +e
  run_x86 "$HERE/bin/x86linux_qual" > "$OUT/x86linux_qual_default.stdout" 2>&1
  qrc=$?
  set -e
  if [ "$qrc" -ne 3 ]; then
    echo "FAIL x86linux_qual dry default expected exit 3 got $qrc" | tee -a "$OUT/summary.log"
    exit 1
  fi
  run_x86 "$HERE/bin/x86linux_qual" --allow-emulated-selftest > "$OUT/x86linux_qual_selftest.stdout" 2>&1
  grep -q "VERDICT=EMULATED_SELFTEST_PASS" "$OUT/x86linux_qual_selftest.stdout"
  echo "STAGE2_X86LINUX_QUAL=EMULATED_SELFTEST_PASS" | tee -a "$OUT/summary.log"
else
  run_x86 "$HERE/bin/x86linux_qual" > "$OUT/x86linux_qual.stdout" 2>&1
  grep -q "EXEC_CLASS=PHYSICAL_X86_64" "$OUT/x86linux_qual.stdout"
  grep -q "VERDICT=PASS" "$OUT/x86linux_qual.stdout"
  echo "STAGE2_X86LINUX_QUAL=PHYSICAL_X86_64_PASS" | tee -a "$OUT/summary.log"
fi

set +e
run_x86 "$HERE/bin/non_nvidia_qual" > "$OUT/non_nvidia_qual.stdout" 2>&1
nrc=$?
set -e
echo "STAGE2_NON_NVIDIA_QUAL_RC=$nrc" | tee -a "$OUT/summary.log"

for obj in hsaco/vadd.hsaco hsaco/fp8gemv_stream.hsaco hsaco/e2/rmsnorm5120.hsaco hsaco/e2/gdnstate_step.hsaco hsaco/e2/fp8gemv_b128f.hsaco; do
  run_x86 "$HERE/bin/targets" load AMDGPU_HSACO "$HERE/$obj" gfx942 >> "$OUT/targets-load.stdout" 2>&1
done
echo "STAGE2_HSACO_LOAD=PASS count=5" | tee -a "$OUT/summary.log"

echo "=== Stage 3: DRA-523 pin-to-node safety controls & vadd smoke ===" | tee -a "$OUT/summary.log"
expect_ctl() {
  label=$1; want_rc=$2; want_msg=$3; shift 3
  set +e
  out=$("$@" 2>&1)
  rc=$?
  set -e
  printf '%s\n' "$out" > "$OUT/ctl-$label.stdout"
  if [ "$rc" -ne "$want_rc" ] || ! printf '%s' "$out" | grep -Fq "$want_msg"; then
    echo "FAIL ctl $label rc=$rc want=$want_rc" | tee -a "$OUT/summary.log"
    exit 1
  fi
  echo "CTL $label PASS rc=$rc" | tee -a "$OUT/summary.log"
}

expect_ctl "node-unset" 66 "OMEGA refuse topology field=node-unset" \
  env -i run_dummy=0 sh -c 'unset run_dummy; exec "$@"' _ $( [ "$DRY" -eq 1 ] && [ "$(uname -m)" != "x86_64" ] && printf '%s' "$QEMU" ) "$HERE/bin/launch-e2-x86" vadd "$HERE/hsaco/vadd.hsaco" vadd 10000000000

if [ "$DRY" -eq 1 ] && [ "$(uname -m)" != "x86_64" ]; then
  expect_ctl "node-bad"   66 "OMEGA refuse topology field=node-value" env -i OMEGA_KFD_NODE=abc "$QEMU" "$HERE/bin/launch-e2-x86" vadd "$HERE/hsaco/vadd.hsaco" vadd 10000000000
  expect_ctl "node-empty" 66 "OMEGA refuse topology field=node-value" env -i OMEGA_KFD_NODE="" "$QEMU" "$HERE/bin/launch-e2-x86" vadd "$HERE/hsaco/vadd.hsaco" vadd 10000000000
  expect_ctl "vadd-dry"   77 "OMEGA device=absent errno=2" env -i OMEGA_KFD_NODE="$PIN_NODE" "$QEMU" "$HERE/bin/launch-e2-x86" vadd "$HERE/hsaco/vadd.hsaco" vadd 10000000000
  echo "STAGE3_VADD=DRY_ABSENT_KFD_PASS" | tee -a "$OUT/summary.log"
else
  expect_ctl "node-bad"   66 "OMEGA refuse topology field=node-value" env -i OMEGA_KFD_NODE=abc "$HERE/bin/launch-e2-x86" vadd "$HERE/hsaco/vadd.hsaco" vadd 10000000000
  expect_ctl "node-empty" 66 "OMEGA refuse topology field=node-value" env -i OMEGA_KFD_NODE="" "$HERE/bin/launch-e2-x86" vadd "$HERE/hsaco/vadd.hsaco" vadd 10000000000
  if [ -e /dev/kfd ] && [ "$DRY" -eq 0 ]; then
    expect_ctl "vadd-live" 0 "OMEGA vadd=PASS count=256" env -i OMEGA_KFD_NODE="$PIN_NODE" "$HERE/bin/launch-e2-x86" vadd "$HERE/hsaco/vadd.hsaco" vadd 10000000000
    echo "STAGE3_VADD=HARDWARE_PASS node=$PIN_NODE" | tee -a "$OUT/summary.log"
  else
    expect_ctl "vadd-absent" 77 "OMEGA device=absent errno=2" env -i OMEGA_KFD_NODE="$PIN_NODE" "$HERE/bin/launch-e2-x86" vadd "$HERE/hsaco/vadd.hsaco" vadd 10000000000
    echo "STAGE3_VADD=BLOCKED_HARDWARE" | tee -a "$OUT/summary.log"
  fi
fi

echo "=== Stage 4: fp8gemv_stream CPU ref & MI300X hipBLASLt benchmark ===" | tee -a "$OUT/summary.log"
run_x86 "$HERE/bin/fp8gemv_check" > "$OUT/fp8gemv_check.stdout" 2>&1
grep -q "fp8gemv check pass" "$OUT/fp8gemv_check.stdout"
echo "STAGE4_FP8GEMV_CPU_REF=PASS" | tee -a "$OUT/summary.log"

if [ "$DRY" -eq 0 ] && [ -e /dev/kfd ]; then
  HIPCC=$(command -v hipcc || true)
  if [ -z "$HIPCC" ] && [ -x /opt/rocm/bin/hipcc ]; then
    HIPCC=/opt/rocm/bin/hipcc
  fi
  if [ -n "$HIPCC" ]; then
    g++ -O2 -std=c++17 -ffp-contract=off -o "$OUT/plain_ref_test" "$HERE/fp8gemv/plain_ref_test.cpp"
    "$OUT/plain_ref_test" > "$OUT/plain_ref_test.stdout" 2>&1
    if "$HIPCC" -O2 -std=c++17 -ffp-contract=off -o "$OUT/time_fp8gemv" "$HERE/fp8gemv/time_fp8gemv.cpp" -lhipblaslt > "$OUT/hipcc.log" 2>&1; then
      "$OUT/time_fp8gemv" "$HERE/hsaco/fp8gemv_stream.hsaco" > "$OUT/fp8gemv_bench.stdout" 2> "$OUT/fp8gemv_bench.stderr"
      echo "STAGE4_FP8GEMV_GPU=PASS" | tee -a "$OUT/summary.log"
    else
      echo "STAGE4_FP8GEMV_GPU=BLOCKED_TOOLCHAIN hipcc_link_failed" | tee -a "$OUT/summary.log"
    fi
  else
    echo "STAGE4_FP8GEMV_GPU=BLOCKED_TOOLCHAIN no_hipcc" | tee -a "$OUT/summary.log"
  fi
else
  echo "STAGE4_FP8GEMV_GPU=NOT_RUN dry=$DRY" | tee -a "$OUT/summary.log"
fi

echo "=== Stage 5: Optional E2 vs Baseline full-model interleaved run ===" | tee -a "$OUT/summary.log"
if [ "$DRY" -eq 0 ] && [ -e /dev/kfd ] && [ -n "${AMDSERVE_PLAN:-}" ] && [ -n "${AMDSERVE_WEIGHTS:-}" ]; then
  if [ ! -f "$AMDSERVE_PLAN" ]; then
    echo "STAGE5_E2=FAIL missing AMDSERVE_PLAN=$AMDSERVE_PLAN" | tee -a "$OUT/summary.log"
    exit 1
  fi
  # Interleaved 3x E2 (plan3 + hsaco/e2) vs Baseline (plan + hsaco/base), positive 10 s wait timeout
  for rep in 1 2 3; do
    env -i OMEGA_KFD_NODE="$PIN_NODE" "$HERE/bin/launch-e2-x86" plan3 "$AMDSERVE_PLAN" "$HERE/hsaco/e2" "$AMDSERVE_WEIGHTS" 10000000000 \
      > "$OUT/e2-plan3-rep$rep.stdout" 2> "$OUT/e2-plan3-rep$rep.stderr"
    env -i "$HERE/bin/launch-base-x86" plan "$AMDSERVE_PLAN" "$HERE/hsaco/base" "$AMDSERVE_WEIGHTS" 10000000000 \
      > "$OUT/base-plan-rep$rep.stdout" 2> "$OUT/base-plan-rep$rep.stderr"
  done
  if [ -n "${AMDSERVE_CONTROL_PLAN:-}" ] && [ -f "$AMDSERVE_CONTROL_PLAN" ]; then
    env -i OMEGA_KFD_NODE="$PIN_NODE" "$HERE/bin/launch-e2-x86" plan3 "$AMDSERVE_CONTROL_PLAN" "$HERE/hsaco/e2" "$AMDSERVE_WEIGHTS" 10000000000 \
      > "$OUT/e2-plan3-control.stdout" 2> "$OUT/e2-plan3-control.stderr"
  fi
  echo "STAGE5_E2_INTERLEAVED=PASS reps=3" | tee -a "$OUT/summary.log"
else
  echo "STAGE5_E2_INTERLEAVED=NOT_RUN reason=dry_or_plan_unset" | tee -a "$OUT/summary.log"
fi

echo "=== Stage 6: Seal results tarball & SHA256SUMS ===" | tee -a "$OUT/summary.log"
rm -f "$OUT/plain_ref_test" "$OUT/time_fp8gemv"
(cd "$OUT" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | sed 's|^\./||' | xargs sha256sum > SHA256SUMS)
tar -czf "$HERE/amd-session-a-results.tar.gz" -C "$HERE" results
res_sha=$(sha256sum "$HERE/amd-session-a-results.tar.gz" | awk '{print $1}')
if [ "$DRY" -eq 1 ]; then
  echo "SESSION-A-DRY PASS results=$HERE/amd-session-a-results.tar.gz sha256=$res_sha hardware=NOT_RUN" | tee -a "$OUT/summary.log"
else
  echo "SESSION-A COMPLETE results=$HERE/amd-session-a-results.tar.gz sha256=$res_sha" | tee -a "$OUT/summary.log"
fi
