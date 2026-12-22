#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/amd/session-e/run-session-e.sh: Self-contained MI300X/MI325X Session E runner
# (E4 5/6/8-wave kernels + pure-OM OpenAI server + vLLM ROCm H2H + RAS/XID delta).
set -eu

ARM_FAILED=0
GOLDEN_MISMATCH=0
DRY=0

if [ "${1:-}" = "--dry" ]; then
  DRY=1
elif [ "$#" -gt 0 ]; then
  echo "usage: sh run-session-e.sh [--dry]" >&2
  exit 2
fi

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
OUT="$HERE/results-e"
rm -rf "$OUT"
mkdir -p "$OUT"

if [ "$DRY" -eq 1 ]; then
  ARCH=$(uname -m)
  if [ "$ARCH" = "x86_64" ]; then
    run_x86() { "$@"; }
  else
    QEMU=$(command -v qemu-x86_64 || true)
    if [ -z "$QEMU" ]; then
      echo "SESSION-E-DRY NOT_RUN: qemu-x86_64 not found on $ARCH" >&2
      exit 3
    fi
    run_x86() { "$QEMU" "$@"; }
  fi
else
  run_x86() { "$@"; }
fi

echo "=== Stage E0: Bundle Checksums, x86 Qual, & 35 E4 HSACO Load Check ===" | tee "$OUT/summary.log"
(cd "$HERE" && sha256sum -c --quiet SHA256SUMS)
echo "STAGE_E0_SHA256SUMS=PASS" | tee -a "$OUT/summary.log"

set +e
run_x86 "$HERE/bin/x86linux_qual" > "$OUT/x86linux-qual.stdout" 2>&1
xrc=$?
set -e
if [ "$DRY" -eq 1 ] && [ "$xrc" -eq 3 ] && grep -q 'checks=12 traps=4/4' "$OUT/x86linux-qual.stdout"; then
  echo "STAGE_E0_X86LINUX_QUAL=EMULATED_SELFTEST_PASS" | tee -a "$OUT/summary.log"
elif [ "$xrc" -eq 0 ]; then
  echo "STAGE_E0_X86LINUX_QUAL=PASS" | tee -a "$OUT/summary.log"
else
  echo "STAGE_E0_X86LINUX_QUAL=FAIL rc=$xrc" | tee -a "$OUT/summary.log"
  exit 1
fi

E4_CODES="addnorm5120_e3 argmax_final argmax_part attn256_causal_prefill attn256_gate attn256_gate_batch attn256_merge_step attn256_part_step attn256_prep_batch attn256_prep_step bf16gemm_e3 bf16gemv_e3 embed5120_batch embed5120_step fp8gemm_b128f_e3 fp8gemm_mfma64_e3 fp8gemv_b128f_e3 fp8gemv_gate_up_silu gdnconv4_prefill gdnconv4_qknorm_step gdnparams_batch gdnqknorm_batch gdnrmsgate gdnrmsgate_batch gdnstate_prefill gdnstate_step_e3 mlpsilu_batch pos_set rmsnorm5120 step_advance bf16gemv_k5120_e4 fp8gemv_b128f_k17408_e4 fp8gemv_b128f_k5120_e4 fp8gemv_b128f_k6144_e4 fp8gemv_gate_up_silu_k5120_e4"
E3F_CODES="addnorm5120_e3 argmax_final argmax_part attn256_causal_prefill attn256_gate attn256_gate_batch attn256_merge_step attn256_part_step attn256_prep_batch attn256_prep_step bf16gemm_e3 bf16gemv_e3 embed5120_batch embed5120_step fp8gemm_b128f_e3 fp8gemm_mfma64_e3 fp8gemv_b128f_e3 fp8gemv_gate_up_silu gdnconv4_prefill gdnconv4_qknorm_step gdnparams_batch gdnqknorm_batch gdnrmsgate gdnrmsgate_batch gdnstate_prefill gdnstate_step_e3 mlpsilu_batch pos_set rmsnorm5120 step_advance"

HSACO_CNT=0
for obj in $E4_CODES; do
  run_x86 "$HERE/bin/targets" load AMDGPU_HSACO "$HERE/hsaco/e4/$obj.hsaco" gfx942 >> "$OUT/e4-hsaco-load.stdout" 2>&1
  HSACO_CNT=$((HSACO_CNT + 1))
done
cp "$HERE/hsaco/e4/fp8gemv_b128f_k5120_e4.hsaco" "$OUT/bad-hsaco.tmp"
printf '\377' | dd of="$OUT/bad-hsaco.tmp" bs=1 seek=0 count=1 conv=notrunc status=none
if run_x86 "$HERE/bin/targets" load AMDGPU_HSACO "$OUT/bad-hsaco.tmp" gfx942 >/dev/null 2>&1; then
  echo "STAGE_E0_HSACO_NEG_CONTROL=FAIL" | tee -a "$OUT/summary.log"
  exit 1
fi
rm -f "$OUT/bad-hsaco.tmp"
echo "STAGE_E0_E4_HSACO_LOAD=PASS count=$HSACO_CNT neg_control=caught" | tee -a "$OUT/summary.log"

if [ "$DRY" -eq 1 ]; then
  if run_x86 "$HERE/bin/emit-plan-x86" >/dev/null 2>&1; then
    echo "STAGE_E0_EMIT_CLI_NEG=FAIL" | tee -a "$OUT/summary.log"
    exit 1
  fi
  echo "STAGE_E0_EMIT_CLI_NEG=PASS" | tee -a "$OUT/summary.log"
  run_x86 "$HERE/bin/omega-serve-amd" --dry-http-test > "$OUT/omega-serve-dry.stdout" 2>&1
  grep -q "OMEGA_SERVE_AMD_DRY_TEST PASS" "$OUT/omega-serve-dry.stdout"
  echo "STAGE_E0_SERVE_DRY_TEST=PASS" | tee -a "$OUT/summary.log"
  echo "SESSION_E_DRY_GATE=PASS hsacos=$HSACO_CNT" | tee -a "$OUT/summary.log"
  exit 0
fi

RAS_BEFORE=0
if command -v dmesg >/dev/null 2>&1; then
  dmesg 2>/dev/null | grep -iE 'amdgpu.*(uncorrectable|ecc.*error|gpu reset|ring.*timeout|vm_fault|hardware error|fatal)' > "$OUT/dmesg-before.txt" || true
  RAS_BEFORE=$(wc -l < "$OUT/dmesg-before.txt" | tr -d ' ')
fi
{
  echo "utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "uname=$(uname -a)"
  if command -v amd-smi >/dev/null 2>&1; then
    amd-smi version || true
    amd-smi static || amd-smi list || true
  elif command -v rocm-smi >/dev/null 2>&1; then
    rocm-smi --showproductname --showid --showmeminfo vram || true
  fi
  cat /sys/class/kfd/kfd/topology/nodes/*/name /sys/class/kfd/kfd/topology/nodes/*/properties 2>/dev/null | head -n 60 || true
} > "$OUT/machine-facts.txt" 2>&1

run_x86 "$HERE/bin/non_nvidia_qual" > "$OUT/non-nvidia-qual.stdout" 2>&1 || true

PIN_NODE="${OMEGA_KFD_NODE:-}"
if [ -z "$PIN_NODE" ]; then
  env -i "$HERE/bin/launch-e2-x86" discover > "$OUT/discover.stdout" 2> "$OUT/discover.stderr"
  PIN_NODE=$(sed -n 's/.*OMEGA topology selected node=\([0-9][0-9]*\).*/\1/p' "$OUT/discover.stdout" | head -n 1)
fi
if [ -z "$PIN_NODE" ]; then
  echo "STAGE_E0_PIN_NODE=FAIL empty" | tee -a "$OUT/summary.log"
  exit 1
fi
echo "STAGE_E0_PIN_NODE=$PIN_NODE ras_before=$RAS_BEFORE" | tee -a "$OUT/summary.log"

echo "=== Stage E1: Download Qwen/Qwen3.8-27B-FP8 (rev 017b9c7af6b5689d5dd426a76e0bc077eb5ca20a) ===" | tee -a "$OUT/summary.log"
WEIGHTS_DIR="${AMDSERVE_WEIGHTS:-/tmp/weights}"
HF_REV="017b9c7af6b5689d5dd426a76e0bc077eb5ca20a"
HF_BASE="https://huggingface.co/Qwen/Qwen3.8-27B-FP8/resolve/$HF_REV"
mkdir -p "$WEIGHTS_DIR"

for meta in config.json tokenizer.json model.safetensors.index.json; do
  if [ ! -s "$WEIGHTS_DIR/$meta" ]; then
    curl -fsSL --retry 4 "$HF_BASE/$meta" -o "$WEIGHTS_DIR/$meta.tmp"
    mv -f "$WEIGHTS_DIR/$meta.tmp" "$WEIGHTS_DIR/$meta"
  fi
done

SHARD_LIST=$(grep -o '"[^"]*\.safetensors"' "$WEIGHTS_DIR/model.safetensors.index.json" | tr -d '"' | grep -v 'mtp\.safetensors' | LC_ALL=C sort -u)
MISSING_SHARDS=""
for sf in $SHARD_LIST; do
  if [ ! -s "$WEIGHTS_DIR/$sf" ]; then
    MISSING_SHARDS="$MISSING_SHARDS $sf"
  fi
done
if [ -n "$MISSING_SHARDS" ]; then
  printf '%s\n' $MISSING_SHARDS | xargs -n 1 -P 6 sh -c '
    sf=$1
    curl -fsSL --retry 4 "'"$HF_BASE"'/$sf" -o "'"$WEIGHTS_DIR"'/$sf.tmp" && mv -f "'"$WEIGHTS_DIR"'/$sf.tmp" "'"$WEIGHTS_DIR"'/$sf"
  ' _
fi
(cd "$WEIGHTS_DIR" && sha256sum config.json tokenizer.json model.safetensors.index.json $SHARD_LIST > "$OUT/weights-sha256.txt")
echo "STAGE_E1_WEIGHTS=PASS rev=$HF_REV shards=$(echo "$SHARD_LIST" | wc -w | tr -d ' ')" | tee -a "$OUT/summary.log"

echo "=== Stage E2: 3x Interleaved E3 vs E4 Decode, Coding24, Prefill256 & Negative Controls ===" | tee -a "$OUT/summary.log"
LH_PROMPT="248045,846,198,7734,264,11346,8627,883,279,3712,314,324,21204,19154,11,494,13437,2942,310,3242,13,248046,198,248045,74455,198,248068,271,248069,271"
LH_PREFIX29="OMEGA_PLAN ids=[2,2732,3986,303,279,11908,25,357,10776,314,436,21204,19154,271,2381,92325,11,279,9117,682,978,2107,21265,725,11848,25882,321,1141,1379,"
C24_PROMPT="248045,846,198,7734,264,351,709,421,4523,279,7875,314,1330,52883,13,248046,198,248045,74455,198,248068,271,248069,271"
C24_GOLDEN="OMEGA_PLAN ids=[71093,66,198,390,1866,1494,264,11,514,292,8,313,198,262,460,318,64,835,292,8,907,264,535,292]"
P256="$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,248045,846,198,7734,264,11346,8627,883,279,3712,314,324,21204,19154,248068,271"

emit_one() {
  lbl=$1; pfile=$2; cap=$3; ngen=$4; mode=$5; pcsv=$6
  env -i "$HERE/bin/emit-plan-x86" "$WEIGHTS_DIR" "$pfile" "$cap" "$ngen" "$mode" "$pcsv" \
    > "$OUT/emit-$lbl.stdout" 2> "$OUT/emit-$lbl.stderr"
  psz=$(wc -c < "$pfile" | tr -d ' ')
  echo "STAGE_E2_EMIT_$lbl=PASS bytes=$psz" | tee -a "$OUT/summary.log"
}

emit_one e3-286  "$OUT/e3-286.plan"  286    256 omega-e3 "$LH_PROMPT"
emit_one e4-286  "$OUT/e4-286.plan"  286    256 omega-e4 "$LH_PROMPT"
emit_one e4-128k "$OUT/e4-128k.plan" 131072 256 omega-e4 "$LH_PROMPT"
emit_one e4-c24  "$OUT/e4-c24.plan"  64     24  omega-e4 "$C24_PROMPT"
emit_one e4-p256 "$OUT/e4-p256.plan" 512    16  omega-e4 "$P256"

SHARDS=$(for sf in $SHARD_LIST; do printf ' %s' "$WEIGHTS_DIR/$sf"; done)

run_arm() {
  lbl=$1; mode=$2; pfile=$3; kdir=$4; codes=$5; golden=$6
  args=""
  for c in $codes; do args="$args $kdir/$c.hsaco"; done
  set +e
  # shellcheck disable=SC2086
  env -i OMEGA_KFD_NODE="$PIN_NODE" "$HERE/bin/launch-e2-x86" "$mode" "$pfile" $args $SHARDS 120000000000 \
    > "$OUT/arm-$lbl.stdout" 2> "$OUT/arm-$lbl.stderr"
  rc=$?
  set -e
  if [ "$rc" -ne 0 ]; then
    echo "STAGE_E2_ARM_$lbl=FAIL rc=$rc" | tee -a "$OUT/summary.log"
    tail -n 20 "$OUT/arm-$lbl.stdout" "$OUT/arm-$lbl.stderr" | tee -a "$OUT/summary.log"
    ARM_FAILED=$((ARM_FAILED + 1))
    return 0
  fi
  match="SKIP"
  ids_line=$(grep '^OMEGA_PLAN ids=' "$OUT/arm-$lbl.stdout" | tail -n 1 || true)
  printf '%s\n' "$ids_line" > "$OUT/ids-$lbl.txt"
  if [ "$golden" = "PREFIX29" ]; then
    case "$ids_line" in
      "$LH_PREFIX29"*) match="PREFIX29_EXACT" ;;
      *) match="MISMATCH"; GOLDEN_MISMATCH=$((GOLDEN_MISMATCH + 1)); echo "  GOT=$ids_line" | tee -a "$OUT/summary.log" ;;
    esac
  elif [ -n "$golden" ]; then
    if [ "$ids_line" = "$golden" ]; then
      match="EXACT"
    else
      match="MISMATCH"
      GOLDEN_MISMATCH=$((GOLDEN_MISMATCH + 1))
      echo "  GOT=$ids_line" | tee -a "$OUT/summary.log"
    fi
  fi
  stats=$(awk '
    /^OMEGA_PREFILL / { for (i=1; i<=NF; i++) if ($i ~ /^us=/) p_us = substr($i, 4) + 0 }
    /^OMEGA_STEP /    { for (i=1; i<=NF; i++) if ($i ~ /^us=/) { d_us += substr($i, 4) + 0; d_n += 1 } }
    END {
      if (d_n > 0) { ms = (d_us / d_n) / 1000.0; tps = 1000.0 / ms; printf "prefill_ms=%.3f decode_ms=%.3f decode_tps=%.3f dec_steps=%d", p_us/1000.0, ms, tps, d_n }
      else { printf "prefill_ms=%.3f dec_steps=0", p_us/1000.0 }
    }
  ' "$OUT/arm-$lbl.stdout")
  verdict=PASS
  if [ "$match" = "MISMATCH" ]; then verdict=FAIL; fi
  echo "STAGE_E2_ARM_$lbl=$verdict golden=$match $stats" | tee -a "$OUT/summary.log"
}

run_arm warmup-e4 plan4 "$OUT/e4-286.plan"  "$HERE/hsaco/e4" "$E4_CODES"  "PREFIX29"
for r in 1 2 3; do
  run_arm "e3-r$r" plan4 "$OUT/e3-286.plan" "$HERE/hsaco/e3" "$E3F_CODES" "PREFIX29"
  run_arm "e4-r$r" plan4 "$OUT/e4-286.plan" "$HERE/hsaco/e4" "$E4_CODES"  "PREFIX29"
done
run_arm e4-128k    plan4 "$OUT/e4-128k.plan" "$HERE/hsaco/e4" "$E4_CODES"  "PREFIX29"
run_arm e4-c24     plan4 "$OUT/e4-c24.plan"  "$HERE/hsaco/e4" "$E4_CODES"  "$C24_GOLDEN"
run_arm e4-p256    plan4 "$OUT/e4-p256.plan" "$HERE/hsaco/e4" "$E4_CODES"  ""

# Strict determinism checks across runs (256/256 bit-identical)
if cmp -s "$OUT/ids-e3-r1.txt" "$OUT/ids-e3-r2.txt" && cmp -s "$OUT/ids-e3-r1.txt" "$OUT/ids-e3-r3.txt"; then
  echo "STAGE_E2_DETERMINISM_E3=EXACT_256" | tee -a "$OUT/summary.log"
else
  echo "STAGE_E2_DETERMINISM_E3=MISMATCH" | tee -a "$OUT/summary.log"
  GOLDEN_MISMATCH=$((GOLDEN_MISMATCH + 1))
fi
if cmp -s "$OUT/ids-warmup-e4.txt" "$OUT/ids-e4-r1.txt" && cmp -s "$OUT/ids-e4-r1.txt" "$OUT/ids-e4-r2.txt" && cmp -s "$OUT/ids-e4-r1.txt" "$OUT/ids-e4-r3.txt" && cmp -s "$OUT/ids-e4-r1.txt" "$OUT/ids-e4-128k.txt"; then
  echo "STAGE_E2_DETERMINISM_E4=EXACT_256" | tee -a "$OUT/summary.log"
else
  echo "STAGE_E2_DETERMINISM_E4=MISMATCH" | tee -a "$OUT/summary.log"
  GOLDEN_MISMATCH=$((GOLDEN_MISMATCH + 1))
fi

# Negative control: mutated plan byte must be refused cleanly by launch-e2-x86 preflight
cp "$OUT/e4-c24.plan" "$OUT/bad-plan.tmp"
printf '\377' | dd of="$OUT/bad-plan.tmp" bs=1 seek=0 count=1 conv=notrunc status=none
args_e4=""
for c in $E4_CODES; do args_e4="$args_e4 $HERE/hsaco/e4/$c.hsaco"; done
set +e
# shellcheck disable=SC2086
env -i OMEGA_KFD_NODE="$PIN_NODE" "$HERE/bin/launch-e2-x86" plan4 "$OUT/bad-plan.tmp" $args_e4 $SHARDS 120000000000 > "$OUT/neg-bad-plan.stdout" 2>&1
nrc=$?
set -e
rm -f "$OUT/bad-plan.tmp" "$OUT"/*.plan
if [ "$nrc" -eq 0 ]; then
  echo "STAGE_E2_NEG_BAD_PLAN=FAIL" | tee -a "$OUT/summary.log"
  ARM_FAILED=$((ARM_FAILED + 1))
else
  echo "STAGE_E2_NEG_BAD_PLAN=PASS rc=$nrc" | tee -a "$OUT/summary.log"
fi

echo "=== Stage E3: Live Pure-OM omega-serve-amd OpenAI HTTP/SSE & 503 Gate ===" | tee -a "$OUT/summary.log"
"$HERE/bin/omega-serve-amd" --port 18099 --model-dir "$WEIGHTS_DIR" --bin-dir "$HERE/bin" \
  --hsaco-dir "$HERE/hsaco/e4" --mode omega-e4 --node "$PIN_NODE" \
  > "$OUT/omega-serve-live.log" 2>&1 &
SRV_PID=$!
trap 'kill -TERM "$SRV_PID" 2>/dev/null || true' EXIT

SRV_READY=0
for w in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
  if curl -fsS "http://127.0.0.1:18099/health" > "$OUT/srv-health.json" 2>/dev/null; then
    SRV_READY=1
    break
  fi
  sleep 1
done

if [ "$SRV_READY" -eq 1 ]; then
  curl -fsS "http://127.0.0.1:18099/v1/models" > "$OUT/srv-models.json"
  C24_REQ="{\"prompt_ids\":[$C24_PROMPT],\"max_tokens\":24,\"stream\":false}"
  C24_SSE="{\"prompt_ids\":[$C24_PROMPT],\"max_tokens\":24,\"stream\":true}"
  curl -fsS -H "Content-Type: application/json" -d "$C24_REQ" "http://127.0.0.1:18099/v1/chat/completions" > "$OUT/srv-c24.json"
  curl -fsS -N -H "Content-Type: application/json" -d "$C24_SSE" "http://127.0.0.1:18099/v1/chat/completions" > "$OUT/srv-c24.sse"
  HTTP_BUSY_CODE=$(curl -s -o "$OUT/srv-503.json" -w '%{http_code}' -H "Content-Type: application/json" -d "{\"prompt_ids\":[248045,846],\"max_tokens\":4,\"simulate_busy\":true}" "http://127.0.0.1:18099/v1/chat/completions")
  grep -q '71093,66,198,390,1866,1494,264,11,514,292,8,313,198,262,460,318,64,835,292,8,907,264,535,292' "$OUT/srv-c24.json"
  grep -q 'data: \[DONE\]' "$OUT/srv-c24.sse"
  if [ "$HTTP_BUSY_CODE" != "503" ]; then
    echo "STAGE_E3_HTTP_503=FAIL code=$HTTP_BUSY_CODE" | tee -a "$OUT/summary.log"
    ARM_FAILED=$((ARM_FAILED + 1))
  else
    echo "STAGE_E3_SERVE_LIVE=PASS health=200 models=200 json_c24=EXACT sse=DONE overload_503=503" | tee -a "$OUT/summary.log"
  fi
else
  echo "STAGE_E3_SERVE_LIVE=FAIL timeout" | tee -a "$OUT/summary.log"
  tail -n 30 "$OUT/omega-serve-live.log" | tee -a "$OUT/summary.log" || true
  ARM_FAILED=$((ARM_FAILED + 1))
fi
kill -TERM "$SRV_PID" 2>/dev/null || true
wait "$SRV_PID" 2>/dev/null || true
trap - EXIT

echo "=== Stage E4: Bounded Fair vLLM ROCm H2H (cap 480s) ===" | tee -a "$OUT/summary.log"
VLLM_PY=""
for pycand in $(command -v python3 || true) $(find /opt /usr/local /root /home -maxdepth 4 -type f -name 'python3*' 2>/dev/null || true); do
  if [ -n "$pycand" ] && [ -x "$pycand" ] && "$pycand" -c "import vllm" >/dev/null 2>&1; then
    VLLM_PY="$pycand"
    break
  fi
done
if [ -n "$VLLM_PY" ] && timeout 480s "$VLLM_PY" - "$WEIGHTS_DIR" "$LH_PROMPT" "$C24_PROMPT" > "$OUT/vllm-h2h.stdout" 2> "$OUT/vllm-h2h.stderr" <<'PYEOF'
import sys, time, vllm
wdir = sys.argv[1]
lh_ids = [int(x) for x in sys.argv[2].split(',')]
c24_ids = [int(x) for x in sys.argv[3].split(',')]
print(f"VLLM_VERSION={getattr(vllm, '__version__', 'unknown')}")
t0 = time.perf_counter()
llm = vllm.LLM(model=wdir, quantization="fp8", dtype="bfloat16", max_model_len=4096, enforce_eager=False, tensor_parallel_size=1)
load_s = time.perf_counter() - t0
def run_bench(name, pids, max_tok):
    sp = vllm.SamplingParams(temperature=0.0, max_tokens=max_tok, ignore_eos=True)
    ts = time.perf_counter()
    res = llm.generate([{"prompt_token_ids": pids}], sampling_params=sp, use_tqdm=False)
    dt = time.perf_counter() - ts
    out_ids = list(res[0].outputs[0].token_ids)
    tps = len(out_ids) / dt if dt > 0 else 0.0
    print(f"VLLM_BENCH name={name} elapsed_s={dt:.4f} gen={len(out_ids)} tok_per_s={tps:.3f} ids=[{','.join(map(str, out_ids[:32]))}]")
run_bench("warmup", c24_ids, 24)
run_bench("c24", c24_ids, 24)
run_bench("lh256_r1", lh_ids, 256)
run_bench("lh256_r2", lh_ids, 256)
print(f"VLLM_STATUS=PASS load_s={load_s:.2f}")
PYEOF
then
  cat "$OUT/vllm-h2h.stdout" | tee -a "$OUT/summary.log"
elif [ -z "$VLLM_PY" ]; then
  echo "STAGE_E4_VLLM=NOT_RUN reason=vllm_not_preinstalled_on_image" | tee -a "$OUT/summary.log"
else
  echo "STAGE_E4_VLLM=NOT_RUN reason=timeout_or_error" | tee -a "$OUT/summary.log"
fi

echo "=== Stage E5: Post-run RAS/XID Delta & Seal ===" | tee -a "$OUT/summary.log"
RAS_AFTER=0
if command -v dmesg >/dev/null 2>&1; then
  dmesg 2>/dev/null | grep -iE 'amdgpu.*(uncorrectable|ecc.*error|gpu reset|ring.*timeout|vm_fault|hardware error|fatal)' > "$OUT/dmesg-after.txt" || true
  RAS_AFTER=$(wc -l < "$OUT/dmesg-after.txt" | tr -d ' ')
fi
AMD_RAS_DELTA=$((RAS_AFTER - RAS_BEFORE))
echo "STAGE_E5_RAS_DELTA=$AMD_RAS_DELTA ras_before=$RAS_BEFORE ras_after=$RAS_AFTER" | tee -a "$OUT/summary.log"

(cd "$OUT" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | sed 's|^\./||' | xargs sha256sum > SHA256SUMS)
tar -czf "/tmp/omega-results.tar.gz" -C "$HERE" results-e
cp -f "/tmp/omega-results.tar.gz" "$HERE/amd-session-e-results.tar.gz"
sha256sum "/tmp/omega-results.tar.gz" > "$HERE/amd-session-e-results.tar.gz.sha256"

if [ "$ARM_FAILED" -ne 0 ] || [ "$GOLDEN_MISMATCH" -ne 0 ] || [ "$AMD_RAS_DELTA" -ne 0 ]; then
  echo "SESSION_E_SUMMARY=FAIL arm_failed=$ARM_FAILED golden_mismatch=$GOLDEN_MISMATCH ras_delta=$AMD_RAS_DELTA" | tee -a "$OUT/summary.log"
  exit 1
fi
echo "SESSION_E_SUMMARY=PASS golden_mismatch=0 ras_delta=0" | tee -a "$OUT/summary.log"
