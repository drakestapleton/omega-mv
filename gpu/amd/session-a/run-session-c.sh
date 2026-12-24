#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# run-session-c.sh: Unattended MI300X (gfx942) Session C runner.
#   C0: Bundle SHA256SUMS verification
#   C1: Machine facts & single KFD node pin
#   C2: Persistent-kernel grid barrier vs AQL dispatch barrier (warm + 576 MiB cold, 100 MHz s_memrealtime)
#   C3: Pure-Omega emit-plan-x86 (omega, omega-vram, cap=286, coding24), causal ablation,
#       plan3a / plan3c / plan3v / cap=286 throughput sweep, and plan3t nanosecond phase telemetry
#   C4: Optional diagnostic-only same-pod ROCm PyTorch H2H (90 s time-boxed, outside Omega path)
#   C5: Seal amd-session-c-results.tar.gz + SHA256SUMS
set -eu

DRY=0
if [ "${1:-}" = "--dry" ]; then
  DRY=1
elif [ "$#" -gt 0 ]; then
  echo "usage: sh run-session-c.sh [--dry]" >&2
  exit 2
fi

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
OUT="$HERE/results-c"
# Never delete an earlier run (AGENTS.md: never overwrite failed experiments or old receipts).
# Its results, sealed archive and digest move to prior-runs/<UTC>-<pid>/ before this run starts.
PRIOR=""
if [ -e "$OUT" ] || [ -e "$HERE/amd-session-c-results.tar.gz" ] || [ -e "$HERE/amd-session-c-results.tar.gz.sha256" ]; then
  PRIOR="$HERE/prior-runs/session-c-$(date -u +%Y%m%dT%H%M%SZ)-$$"
  mkdir -p "$HERE/prior-runs"
  mkdir "$PRIOR"
  for f in "$OUT" "$HERE/amd-session-c-results.tar.gz" "$HERE/amd-session-c-results.tar.gz.sha256"; do
    if [ -e "$f" ]; then mv "$f" "$PRIOR/"; fi
  done
  echo "PRIOR_RUN_KEPT=$PRIOR" >&2
fi
mkdir "$OUT"

if [ "$DRY" -eq 1 ]; then
  ARCH=$(uname -m)
  if [ "$ARCH" = "x86_64" ]; then
    run_x86() { "$@"; }
    QEMU=""
  else
    QEMU=$(command -v qemu-x86_64 || true)
    if [ -z "$QEMU" ]; then
      echo "SESSION-C-DRY NOT_RUN: qemu-x86_64 not found on $ARCH" >&2
      exit 3
    fi
    run_x86() { "$QEMU" "$@"; }
  fi
else
  run_x86() { "$@"; }
  QEMU=""
fi

echo "=== Stage C0: Verify bundle SHA256SUMS ===" | tee "$OUT/summary.log"
if [ -n "$PRIOR" ]; then echo "PRIOR_RUN_KEPT=$PRIOR" | tee -a "$OUT/summary.log"; fi
(cd "$HERE" && sha256sum -c --quiet SHA256SUMS)
echo "STAGE_C0_SHA256SUMS=PASS" | tee -a "$OUT/summary.log"

echo "=== Stage C1: Machine facts & single KFD node pin ===" | tee -a "$OUT/summary.log"
{
  echo "utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "uname=$(uname -a)"
  echo "dry=$DRY"
  if command -v amd-smi >/dev/null 2>&1; then
    amd-smi version || true
    amd-smi list || true
  fi
} > "$OUT/machine-facts.txt" 2>&1

PIN_NODE="${OMEGA_KFD_NODE:-}"
if [ "$DRY" -eq 1 ]; then
  PIN_NODE="${PIN_NODE:-2}"
  echo "STAGE_C1_DISCOVER=DRY_PIN_NODE_$PIN_NODE" | tee -a "$OUT/summary.log"
elif [ -z "$PIN_NODE" ]; then
  if [ -e /dev/kfd ]; then
    set +e
    env -i "$HERE/bin/launch-e2-x86" discover > "$OUT/discover.stdout" 2> "$OUT/discover.stderr"
    drc=$?
    set -e
    if [ "$drc" -ne 0 ]; then
      echo "STAGE_C1_DISCOVER=FAIL rc=$drc" | tee -a "$OUT/summary.log"
      exit 1
    fi
    PIN_NODE=$(sed -n 's/.*OMEGA topology selected node=\([0-9][0-9]*\).*/\1/p' "$OUT/discover.stdout" | head -n 1)
    echo "STAGE_C1_DISCOVER=PASS node=$PIN_NODE" | tee -a "$OUT/summary.log"
  else
    echo "STAGE_C1_DISCOVER=BLOCKED_HARDWARE no /dev/kfd" | tee -a "$OUT/summary.log"
    PIN_NODE=2
  fi
else
  echo "STAGE_C1_DISCOVER=OPERATOR_PIN node=$PIN_NODE" | tee -a "$OUT/summary.log"
fi

echo "=== Stage C2: Persistent grid barrier vs AQL dispatch barrier ===" | tee -a "$OUT/summary.log"
for obj in nop_barrier barrier_persist_agent barrier_persist_agent_nt barrier_persist_sys flush576; do
  run_x86 "$HERE/bin/targets" load AMDGPU_HSACO "$HERE/hsaco/barrier/$obj.hsaco" gfx942 >> "$OUT/barrier-hsaco-load.stdout" 2>&1
done
echo "STAGE_C2_HSACO_LOAD=PASS count=5" | tee -a "$OUT/summary.log"

mkdir -p "$OUT/barrier-work"
if [ "$DRY" -eq 1 ]; then
  set +e
  env -i ${QEMU:+"$QEMU"} "$HERE/bin/live-barrier-x86" "$HERE/bin/launch-e2-x86" "$HERE/hsaco/barrier" "$OUT/barrier-work" > "$OUT/lb-unset.stdout" 2> "$OUT/lb-unset.stderr"
  rc_u=$?
  env -i OMEGA_KFD_NODE="$PIN_NODE" ${QEMU:+"$QEMU"} "$HERE/bin/live-barrier-x86" "$HERE/bin/launch-e2-x86" "$HERE/hsaco/barrier" "$OUT/barrier-work" > "$OUT/lb-nokfd.stdout" 2> "$OUT/lb-nokfd.stderr"
  rc_k=$?
  set -e
  [ "$rc_u" -eq 66 ] || { echo "FAIL live-barrier unset rc=$rc_u want=66" | tee -a "$OUT/summary.log"; exit 1; }
  [ "$rc_k" -eq 3 ]  || { echo "FAIL live-barrier nokfd rc=$rc_k want=3"  | tee -a "$OUT/summary.log"; exit 1; }
  echo "STAGE_C2_BARRIER=DRY_CONTROLS_PASS" | tee -a "$OUT/summary.log"
elif [ -e /dev/kfd ]; then
  set +e
  env -i OMEGA_KFD_NODE="$PIN_NODE" "$HERE/bin/live-barrier-x86" "$HERE/bin/launch-e2-x86" "$HERE/hsaco/barrier" "$OUT/barrier-work" \
    > "$OUT/live-barrier.stdout" 2> "$OUT/live-barrier.stderr"
  brc=$?
  set -e
  if [ -f "$OUT/barrier-work/run.stdout" ]; then
    cp "$OUT/barrier-work/run.stdout" "$OUT/aql-1000-dispatch.stdout"
  fi
  rm -rf "$OUT/barrier-work"
  if [ "$brc" -eq 0 ]; then
    echo "STAGE_C2_BARRIER=HARDWARE_PASS" | tee -a "$OUT/summary.log"
  else
    echo "STAGE_C2_BARRIER=FAIL rc=$brc" | tee -a "$OUT/summary.log"
  fi
else
  echo "STAGE_C2_BARRIER=BLOCKED_HARDWARE" | tee -a "$OUT/summary.log"
fi

echo "=== Stage C3: 27B coding24, causal ablation, plan3v/3a/3c/cap286, and plan3t ns telemetry ===" | tee -a "$OUT/summary.log"
if [ "$DRY" -eq 0 ] && [ -e /dev/kfd ] && [ -n "${AMDSERVE_WEIGHTS:-}" ] && [ -d "${AMDSERVE_WEIGHTS:-}" ]; then
  LH_PROMPT="248045,846,198,7734,264,11346,8627,883,279,3712,314,324,21204,19154,11,494,13437,2942,310,3242,13,248046,198,248045,74455,198,248068,271,248069,271"
  LH_GOLDEN="OMEGA_PLAN ids=[2,2732,3986,303,279,11908,25,357,10776,314,436,21204,19154,271,2381,92325,11,279,9117,682,978,2107,21265,725,11848,25882,321,1141,1379,39888,31126,13,1946,20239,279,4118,10685,757,13255,7718,11,53653,69090,1091,11,321,30787,66725,11,66509,599,38589,383,799,314,279,1379,25438,13976,303,3611,3712,25,279,324,55965,13,13065,777,1056,4145,38409,314,9506,11,324,21204,19154,3875,264,18677,4368,314,28069,18204,11,41052,43136,11,321,3611,53113,13,10643,3712,369,264,58170,310,279,50032,12229,310,48827,279,9496,11,39577,494,13437,25250,383,82884,310,25924,11,26606,7143,3106,258,1943,13,271,13962,561,35725,67139,25,6438,321,31860,271,760,7059,314,48559,17199,440,3000,369,430,2235,430,500,2492,3144,4924,13,5546,1518,279,4496,328,75,55965,1,23533,11,13437,82517,1429,5629,57902,321,19820,25250,310,1804,5902,66148,1052,13,733,63490,725,348,64071,51458,11961,279,11482,369,31511,539,279,328,10479,314,279,2274,5734,565,5212,1288,21861,421,49577,25250,998,264,3750,32306,1605,11944,303,279,220,23,337,9018,75887,13,271,10883,11,279,1379,10919,321,28689,25530,324,55965,369,279,2972,3248,240424,314,54248,93868,5617,303,14437,2094,220,17,23,15,75887,2261,279,387,951,273,1667,291,64588,13,43718,383,279,12552,314,84552,428]"
  C24_PROMPT="248045,846,198,7734,264,351,709,421,4523,279,7875,314,1330,52883,13,248046,198,248045,74455,198,248068,271,248069,271"
  C24_GOLDEN="OMEGA_PLAN ids=[71093,66,198,390,1866,1494,264,11,514,292,8,313,198,262,460,318,64,835,292,8,907,264,535,292]"

  # Emit all 5 plans in pure Omega (standalone Pure Omega/safetensors)
  emit_one() {
    lbl=$1; pfile=$2; cap=$3; ngen=$4; mode=$5; pcsv=$6
    t0=$(date +%s%N)
    env -i "$HERE/bin/emit-plan-x86" "$AMDSERVE_WEIGHTS" "$pfile" "$cap" "$ngen" "$mode" "$pcsv" \
      > "$OUT/emit-$lbl.stdout" 2> "$OUT/emit-$lbl.stderr"
    t1=$(date +%s%N)
    ms=$(( (t1 - t0) / 1000000 ))
    psha=$(sha256sum "$pfile" | awk '{print $1}')
    psz=$(wc -c < "$pfile" | tr -d ' ')
    echo "STAGE_C3_EMIT_$lbl=PASS ms=$ms bytes=$psz sha256=$psha" | tee -a "$OUT/summary.log"
  }

  emit_one omega    "$OUT/real2.plan"        131072 256 omega      "$LH_PROMPT"
  emit_one vram     "$OUT/real2-vram.plan"   131072 256 omega-vram "$LH_PROMPT"
  emit_one cap286   "$OUT/real2-cap286.plan"    286 256 omega      "$LH_PROMPT"
  emit_one c24      "$OUT/c24.plan"              48  24 omega      "$C24_PROMPT"
  emit_one c24ctrl  "$OUT/c24-ctrl.plan"         48  24 controls   "$C24_PROMPT"

  KERNELS="argmax_final argmax_part attn256_gate attn256_merge_step attn256_part_step attn256_prep_step bf16gemv2 embed5120_step fp8gemv_b128f gdnconv4_step gdnparams gdnqknorm gdnrmsgate gdnstate_step mlpsilu residual5120 rmsnorm5120 step_advance"
  run_arm() {
    arm_mode=$1; plan_file=$2; kdir=$3; out_base=$4
    set -- "$arm_mode" "$plan_file"
    for k in $KERNELS; do
      set -- "$@" "$kdir/$k.hsaco"
    done
    for sf in $(LC_ALL=C ls "$AMDSERVE_WEIGHTS"/*.safetensors | grep -v '/mtp\.safetensors$' | LC_ALL=C sort); do
      set -- "$@" "$sf"
    done
    set -- "$@" 10000000000
    env -i OMEGA_KFD_NODE="$PIN_NODE" "$HERE/bin/launch-e2-x86" "$@" \
      > "$out_base.stdout" 2> "$out_base.stderr"
  }

  # coding24 + coding24-control
  run_arm plan3 "$OUT/c24.plan"      "$HERE/hsaco/e2" "$OUT/coding24-e2"
  run_arm plan3 "$OUT/c24-ctrl.plan" "$HERE/hsaco/e2" "$OUT/coding24-e2-ctrl"
  c24_got=$(grep '^OMEGA_PLAN ids=' "$OUT/coding24-e2.stdout" | tail -n 1)
  c24_ctl=$(grep '^OMEGA_PLAN ids=' "$OUT/coding24-e2-ctrl.stdout" | tail -n 1)
  [ "$c24_got" = "$C24_GOLDEN" ] || { echo "STAGE_C3_CODING24=FAIL" | tee -a "$OUT/summary.log"; exit 1; }
  [ -n "$c24_ctl" ] && [ "$c24_ctl" != "$C24_GOLDEN" ] || { echo "STAGE_C3_CODING24_CTL=FAIL" | tee -a "$OUT/summary.log"; exit 1; }
  echo "STAGE_C3_CODING24=PASS tokens=24 control=CAUGHT" | tee -a "$OUT/summary.log"

  # Warmup + full causal ablation + faster candidate modes + plan3t telemetry
  run_arm plan3 "$OUT/real2.plan" "$HERE/hsaco/e2" "$OUT/arm-warmup"
  for spec in \
    "base-plan:plan:$OUT/real2.plan:$HERE/hsaco/base" \
    "e2-plan:plan:$OUT/real2.plan:$HERE/hsaco/e2" \
    "e2-planscope:planscope:$OUT/real2.plan:$HERE/hsaco/e2" \
    "e2-planstage:planstage:$OUT/real2.plan:$HERE/hsaco/e2" \
    "e2-plan2:plan2:$OUT/real2.plan:$HERE/hsaco/e2" \
    "e2-plan3:plan3:$OUT/real2.plan:$HERE/hsaco/e2" \
    "e2-plan3a:plan3a:$OUT/real2.plan:$HERE/hsaco/e2" \
    "e2-plan3c:plan3c:$OUT/real2.plan:$HERE/hsaco/e2" \
    "e2-plan3v:plan3v:$OUT/real2-vram.plan:$HERE/hsaco/e2" \
    "e2-plan3-cap286:plan3:$OUT/real2-cap286.plan:$HERE/hsaco/e2" \
    "e2-plan3t:plan3t:$OUT/real2.plan:$HERE/hsaco/e2"
  do
    lbl=$(printf '%s' "$spec" | cut -d: -f1)
    md=$(printf '%s' "$spec" | cut -d: -f2)
    pf=$(printf '%s' "$spec" | cut -d: -f3)
    kd=$(printf '%s' "$spec" | cut -d: -f4)
    set +e
    run_arm "$md" "$pf" "$kd" "$OUT/arm-$lbl"
    arc=$?
    set -e
    if [ "$arc" -ne 0 ]; then
      echo "STAGE_C3_ARM_$lbl=FAIL rc=$arc" | tee -a "$OUT/summary.log"
    else
      got_ids=$(grep '^OMEGA_PLAN ids=' "$OUT/arm-$lbl.stdout" | tail -n 1)
      if [ "$got_ids" = "$LH_GOLDEN" ]; then
        echo "STAGE_C3_ARM_$lbl=PASS golden=256/256" | tee -a "$OUT/summary.log"
      else
        echo "STAGE_C3_ARM_$lbl=FAIL golden=MISMATCH" | tee -a "$OUT/summary.log"
      fi
    fi
  done

  rm -f "$OUT/real2.plan" "$OUT/real2-vram.plan" "$OUT/real2-cap286.plan" "$OUT/c24.plan" "$OUT/c24-ctrl.plan"
  echo "STAGE_C3_ABLATION=COMPLETE" | tee -a "$OUT/summary.log"
else
  echo "STAGE_C3_ABLATION=NOT_RUN reason=dry_or_weights_unset" | tee -a "$OUT/summary.log"
fi

echo "=== Stage C4: Optional diagnostic ROCm PyTorch H2H (90 s time-boxed) ===" | tee -a "$OUT/summary.log"
if [ "$DRY" -eq 0 ] && [ -e /dev/kfd ] && [ -n "${AMDSERVE_WEIGHTS:-}" ] && [ -d "${AMDSERVE_WEIGHTS:-}" ]; then
  if command -v python3 >/dev/null 2>&1 && python3 -c "import torch, transformers" >/dev/null 2>&1; then
    set +e
    timeout 90 python3 - "$AMDSERVE_WEIGHTS" > "$OUT/rocm-h2h.stdout" 2> "$OUT/rocm-h2h.stderr" <<'PY'
import sys, time, torch
from transformers import AutoModelForCausalLM
wdir = sys.argv[1]
print(f"torch={torch.__version__} hip={getattr(torch.version, 'hip', None)} device={torch.cuda.get_device_name(0)}", flush=True)
t_load0 = time.perf_counter()
model = AutoModelForCausalLM.from_pretrained(wdir, dtype="auto", device_map="cuda")
model.eval()
print(f"load_s={time.perf_counter() - t_load0:.3f}", flush=True)
prompt = [248045,846,198,7734,264,11346,8627,883,279,3712,314,324,21204,19154,11,494,13437,2942,310,3242,13,248046,198,248045,74455,198,248068,271,248069,271]
inp = torch.tensor([prompt], dtype=torch.long, device="cuda")
with torch.inference_mode():
    # 1 warmup (16 tokens) + 1 timed 256-token greedy run
    _ = model.generate(inp, max_new_tokens=16, do_sample=False, use_cache=True)
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    out = model.generate(inp, max_new_tokens=256, do_sample=False, use_cache=True)
    torch.cuda.synchronize()
    dt = time.perf_counter() - t0
gen = out[0, len(prompt):].tolist()
print(f"rocm_256_total_s={dt:.4f} ms_per_tok={dt*1000.0/len(gen):.3f} tok_per_s={len(gen)/dt:.3f} n_gen={len(gen)}", flush=True)
print("ROCM_IDS=" + ",".join(map(str, gen)), flush=True)
PY
    hrc=$?
    set -e
    if [ "$hrc" -eq 0 ]; then
      echo "STAGE_C4_ROCM_H2H=PASS" | tee -a "$OUT/summary.log"
    else
      echo "STAGE_C4_ROCM_H2H=NOT_RUN rc=$hrc" | tee -a "$OUT/summary.log"
    fi
  else
    echo "STAGE_C4_ROCM_H2H=NOT_RUN reason=no_torch_or_transformers" | tee -a "$OUT/summary.log"
  fi
else
  echo "STAGE_C4_ROCM_H2H=NOT_RUN dry=$DRY" | tee -a "$OUT/summary.log"
fi

if [ -f "$HERE/MANIFEST.txt" ]; then
  cp "$HERE/MANIFEST.txt" "$OUT/bundle-MANIFEST.txt"
else
  echo "STAGE_PROVENANCE=FAIL bundle MANIFEST.txt missing" | tee -a "$OUT/summary.log"
fi
echo "=== Stage C5: Seal results tarball & SHA256SUMS ===" | tee -a "$OUT/summary.log"
(cd "$OUT" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | sed 's|^\./||' | xargs sha256sum > SHA256SUMS)
tar -czf "$HERE/amd-session-c-results.tar.gz" -C "$HERE" results-c
res_sha=$(sha256sum "$HERE/amd-session-c-results.tar.gz" | awk '{print $1}')
# summary.log is already sealed above, so the digest goes to a sidecar and the console only.
echo "$res_sha  amd-session-c-results.tar.gz" > "$HERE/amd-session-c-results.tar.gz.sha256"
if [ "$DRY" -eq 1 ]; then
  echo "SESSION-C-DRY PASS results=$HERE/amd-session-c-results.tar.gz sha256=$res_sha hardware=NOT_RUN"
else
  echo "SESSION-C COMPLETE results=$HERE/amd-session-c-results.tar.gz sha256=$res_sha"
fi
