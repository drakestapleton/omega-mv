#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/nvidia/hopper/session-h2/run-session-h2.sh: Hopper SM90 (H100/H200) Qwen3.8-27B-FP8 Session H2 runner.
# Modes: --dry | --ktest-only | (default full Session H2 live run)
set -eu

MODE="full"
if [ "${1:-}" = "--dry" ]; then
  MODE="dry"
elif [ "${1:-}" = "--ktest-only" ]; then
  MODE="ktest"
elif [ "$#" -gt 0 ]; then
  echo "usage: sh run-session-h2.sh [--dry|--ktest-only]" >&2
  exit 2
fi

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
OUT="$HERE/results-h2"
rm -rf "$OUT"
mkdir -p "$OUT"

if [ "$MODE" = "dry" ] && [ "$(uname -m)" != "x86_64" ]; then
  QEMU=$(command -v qemu-x86_64 || true)
  if [ -z "$QEMU" ]; then
    echo "SESSION-H2-DRY NOT_RUN: qemu-x86_64 not found on $(uname -m)" >&2
    exit 3
  fi
  run_x86() { "$QEMU" "$@"; }
else
  run_x86() { "$@"; }
fi

echo "=== Stage H2-0: Bundle Checksums & Binary Validation ===" | tee "$OUT/summary.log"
(cd "$HERE" && sha256sum -c --quiet SHA256SUMS)
echo "STAGE_H2_0_SHA256SUMS=PASS" | tee -a "$OUT/summary.log"

if [ "$MODE" = "dry" ]; then
  run_x86 "$HERE/bin/launch-nv-x86" --dry > "$OUT/launch-dry.stdout" 2>&1
  grep -q "LAUNCH_NV_DRY=PASS kernels=43 bytes=214144" "$OUT/launch-dry.stdout"
  if run_x86 "$HERE/bin/emit-plan-x86" >/dev/null 2>&1; then
    echo "STAGE_H2_0_EMIT_NEG=FAIL" | tee -a "$OUT/summary.log"
    exit 1
  fi
  printf 'BAD_PLAN_0000' > "$OUT/bad.plan"
  printf 'DUMMY' > "$OUT/dummy.shard"
  set +e
  run_x86 "$HERE/bin/launch-nv-x86" plan "$OUT/bad.plan" "$OUT/dummy.shard" > "$OUT/neg-bad-plan.stdout" 2>&1
  brc=$?
  set -e
  rm -f "$OUT/bad.plan" "$OUT/dummy.shard"
  test "$brc" -eq 64
  run_x86 "$HERE/bin/omega-serve-nv" --dry-http-test > "$OUT/serve-dry.stdout" 2>&1
  grep -q "OMEGA_SERVE_NV_DRY_TEST PASS" "$OUT/serve-dry.stdout"
  echo "SESSION_H2_DRY_GATE=PASS" | tee -a "$OUT/summary.log"
  exit 0
fi

XID_BEFORE=0
if command -v dmesg >/dev/null 2>&1; then
  dmesg 2>/dev/null > "$OUT/dmesg-before.txt" || true
  XID_BEFORE=$(grep -c 'NVRM: Xid' "$OUT/dmesg-before.txt" || true)
fi

{
  echo "utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "uname=$(uname -a)"
  if command -v nvidia-smi >/dev/null 2>&1; then
    nvidia-smi -q -d MEMORY,TEMPERATURE,POWER,CLOCK 2>/dev/null | head -n 80 || true
  fi
  lspci -d 10de: -vvv 2>/dev/null | head -n 40 || true
  cat /proc/driver/nvidia/version 2>/dev/null || true
} > "$OUT/env.txt" 2>&1

echo "=== Stage H2-0b: 43-Kernel SM90 Live VRAM Unit Gate + HBM BW ===" | tee -a "$OUT/summary.log"
set +e
"$HERE/bin/launch-nv-x86" --kernel-test > "$OUT/ktest.stdout" 2> "$OUT/ktest.stderr"
ktrc=$?
set -e
cat "$OUT/ktest.stdout" | tee -a "$OUT/summary.log"
KTEST_OK=1
if [ "$ktrc" -ne 0 ] || ! grep -q '^KTEST_SUMMARY=PASS passed=43/43$' "$OUT/ktest.stdout"; then
  echo "STAGE_H2_KTEST=FAIL rc=$ktrc" | tee -a "$OUT/summary.log"
  cat "$OUT/ktest.stderr" | tee -a "$OUT/summary.log" || true
  KTEST_OK=0
else
  echo "STAGE_H2_KTEST=PASS passed=43/43" | tee -a "$OUT/summary.log"
fi

if [ "$MODE" = "ktest" ] || [ "$KTEST_OK" -eq 0 ]; then
  XID_AFTER=0
  if command -v dmesg >/dev/null 2>&1; then
    dmesg 2>/dev/null > "$OUT/dmesg-after.txt" || true
    XID_AFTER=$(grep -c 'NVRM: Xid' "$OUT/dmesg-after.txt" || true)
  fi
  XID_DELTA=$((XID_AFTER - XID_BEFORE))
  echo "XID_DELTA=$XID_DELTA xid_before=$XID_BEFORE xid_after=$XID_AFTER" | tee -a "$OUT/summary.log"
  (cd "$OUT" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | sed 's|^\./||' | xargs sha256sum > SHA256SUMS)
  tar -czf "/tmp/omega-results.tar.gz" -C "$HERE" results-h2
  if [ "$KTEST_OK" -eq 0 ] || [ "$XID_DELTA" -ne 0 ]; then
    echo "SESSION_H2_KTEST_ONLY=FAIL" | tee -a "$OUT/summary.log"
    exit 1
  fi
  echo "SESSION_H2_KTEST_ONLY=PASS" | tee -a "$OUT/summary.log"
  exit 0
fi

echo "=== Stage H2-1: HF Qwen/Qwen3.8-27B-FP8 Weights Acquire & SHA-256 Seal ===" | tee -a "$OUT/summary.log"
HF_REV="017b9c7af6b5689d5dd426a76e0bc077eb5ca20a"
HF_BASE="https://huggingface.co/Qwen/Qwen3.8-27B-FP8/resolve/$HF_REV"
WEIGHTS_DIR="${OMEGA_WEIGHTS_DIR:-/tmp/qwen38-27b-fp8}"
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
echo "STAGE_H2_1_WEIGHTS=PASS rev=$HF_REV shards=$(echo "$SHARD_LIST" | wc -w | tr -d ' ')" | tee -a "$OUT/summary.log"

echo "=== Stage H2-2: Qwen3.8-27B-FP8 Inference (c24, r1..r3 30/256, 128k, p256, neg) ===" | tee -a "$OUT/summary.log"
LH_PROMPT="248045,846,198,7734,264,11346,8627,883,279,3712,314,324,21204,19154,11,494,13437,2942,310,3242,13,248046,198,248045,74455,198,248068,271,248069,271"
LH_PREFIX29="OMEGA_PLAN ids=[2,2732,3986,303,279,11908,25,357,10776,314,436,21204,19154,271,2381,92325,11,279,9117,682,978,2107,21265,725,11848,25882,321,1141,1379,"
C24_PROMPT="248045,846,198,7734,264,351,709,421,4523,279,7875,314,1330,52883,13,248046,198,248045,74455,198,248068,271,248069,271"
C24_GOLDEN="OMEGA_PLAN ids=[71093,66,198,390,1866,1494,264,11,514,292,8,313,198,262,460,318,64,835,292,8,907,264,535,292]"
P256="$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,248045,846,198,7734,264,11346,8627,883,279,3712,314,324,21204,19154,248068,271"

emit_one() {
  lbl=$1; pfile=$2; cap=$3; ngen=$4; pmode=$5; pcsv=$6
  env -i "$HERE/bin/emit-plan-x86" "$WEIGHTS_DIR" "$pfile" "$cap" "$ngen" "$pmode" "$pcsv" \
    > "$OUT/emit-$lbl.stdout" 2> "$OUT/emit-$lbl.stderr"
  psz=$(wc -c < "$pfile" | tr -d ' ')
  echo "STAGE_H2_EMIT_$lbl=PASS mode=$pmode bytes=$psz" | tee -a "$OUT/summary.log"
}

emit_one v1-c24  "$OUT/v1-c24.plan"  64     24  omega    "$C24_PROMPT"
emit_one e4-c24  "$OUT/e4-c24.plan"  64     24  omega-e4 "$C24_PROMPT"
emit_one e4-286  "$OUT/e4-286.plan"  286    256 omega-e4 "$LH_PROMPT"
emit_one e4-128k "$OUT/e4-128k.plan" 131072 256 omega-e4 "$LH_PROMPT"
emit_one e4-p256 "$OUT/e4-p256.plan" 512    16  omega-e4 "$P256"

SHARDS=$(for sf in $SHARD_LIST; do printf ' %s' "$WEIGHTS_DIR/$sf"; done)
ARM_FAILED=0
GOLDEN_MISMATCH=0

run_arm() {
  lbl=$1; pfile=$2; golden=$3
  set +e
  # shellcheck disable=SC2086
  env -i "$HERE/bin/launch-nv-x86" plan "$pfile" $SHARDS 120000000000 \
    > "$OUT/arm-$lbl.stdout" 2> "$OUT/arm-$lbl.stderr"
  rc=$?
  set -e
  if [ "$rc" -ne 0 ]; then
    echo "STAGE_H2_ARM_$lbl=FAIL rc=$rc" | tee -a "$OUT/summary.log"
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
  echo "STAGE_H2_ARM_$lbl=$verdict golden=$match $stats" | tee -a "$OUT/summary.log"
}

run_arm v1-c24  "$OUT/v1-c24.plan"  "$C24_GOLDEN"
run_arm e4-c24  "$OUT/e4-c24.plan"  "$C24_GOLDEN"
for r in 1 2 3; do
  run_arm "e4-r$r" "$OUT/e4-286.plan" "PREFIX29"
done
run_arm e4-128k "$OUT/e4-128k.plan" "PREFIX29"
run_arm e4-p256 "$OUT/e4-p256.plan" ""

if cmp -s "$OUT/ids-e4-r1.txt" "$OUT/ids-e4-r2.txt" && cmp -s "$OUT/ids-e4-r1.txt" "$OUT/ids-e4-r3.txt" && cmp -s "$OUT/ids-e4-r1.txt" "$OUT/ids-e4-128k.txt"; then
  echo "STAGE_H2_DETERMINISM=EXACT_256" | tee -a "$OUT/summary.log"
else
  echo "STAGE_H2_DETERMINISM=MISMATCH" | tee -a "$OUT/summary.log"
  GOLDEN_MISMATCH=$((GOLDEN_MISMATCH + 1))
fi

cp "$OUT/e4-c24.plan" "$OUT/bad-plan.tmp"
printf '\377' | dd of="$OUT/bad-plan.tmp" bs=1 seek=0 count=1 conv=notrunc status=none
set +e
# shellcheck disable=SC2086
env -i "$HERE/bin/launch-nv-x86" plan "$OUT/bad-plan.tmp" $SHARDS 120000000000 > "$OUT/neg-bad-plan.stdout" 2>&1
nrc=$?
set -e
rm -f "$OUT/bad-plan.tmp" "$OUT"/*.plan
if [ "$nrc" -ne 64 ]; then
  echo "STAGE_H2_NEG_BAD_PLAN=FAIL rc=$nrc" | tee -a "$OUT/summary.log"
  ARM_FAILED=$((ARM_FAILED + 1))
else
  echo "STAGE_H2_NEG_BAD_PLAN=PASS rc=$nrc" | tee -a "$OUT/summary.log"
fi

echo "=== Stage H2-3: Live Pure-OM omega-serve-nv OpenAI HTTP/SSE & 503 Gate ===" | tee -a "$OUT/summary.log"
"$HERE/bin/omega-serve-nv" --port 18099 --model-dir "$WEIGHTS_DIR" --bin-dir "$HERE/bin" \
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
    echo "STAGE_H2_HTTP_503=FAIL code=$HTTP_BUSY_CODE" | tee -a "$OUT/summary.log"
    ARM_FAILED=$((ARM_FAILED + 1))
  else
    echo "STAGE_H2_SERVE_LIVE=PASS health=200 models=200 json_c24=EXACT sse=DONE overload_503=503" | tee -a "$OUT/summary.log"
  fi
else
  echo "STAGE_H2_SERVE_LIVE=FAIL timeout" | tee -a "$OUT/summary.log"
  tail -n 30 "$OUT/omega-serve-live.log" | tee -a "$OUT/summary.log" || true
  ARM_FAILED=$((ARM_FAILED + 1))
fi
kill -TERM "$SRV_PID" 2>/dev/null || true
wait "$SRV_PID" 2>/dev/null || true
trap - EXIT

echo "=== Stage H2-4: Bounded Fair vLLM NVIDIA H2H (cap 480s) ===" | tee -a "$OUT/summary.log"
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
  echo "STAGE_H2_4_VLLM=NOT_RUN reason=vllm_not_preinstalled_on_image" | tee -a "$OUT/summary.log"
else
  echo "STAGE_H2_4_VLLM=NOT_RUN reason=timeout_or_error" | tee -a "$OUT/summary.log"
fi

echo "=== Stage H2-5: Post-run XID Delta & Seal ===" | tee -a "$OUT/summary.log"
XID_AFTER=0
if command -v dmesg >/dev/null 2>&1; then
  dmesg 2>/dev/null > "$OUT/dmesg-after.txt" || true
  XID_AFTER=$(grep -c 'NVRM: Xid' "$OUT/dmesg-after.txt" || true)
fi
XID_DELTA=$((XID_AFTER - XID_BEFORE))
echo "STAGE_H2_5_XID_DELTA=$XID_DELTA xid_before=$XID_BEFORE xid_after=$XID_AFTER" | tee -a "$OUT/summary.log"

(cd "$OUT" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | sed 's|^\./||' | xargs sha256sum > SHA256SUMS)
tar -czf "/tmp/omega-results.tar.gz" -C "$HERE" results-h2
cp -f "/tmp/omega-results.tar.gz" "$HERE/hopper-session-h2-results.tar.gz"
sha256sum "/tmp/omega-results.tar.gz" > "$HERE/hopper-session-h2-results.tar.gz.sha256"

if [ "$ARM_FAILED" -ne 0 ] || [ "$GOLDEN_MISMATCH" -ne 0 ] || [ "$XID_DELTA" -ne 0 ]; then
  echo "SESSION_H2_SUMMARY=FAIL arm_failed=$ARM_FAILED golden_mismatch=$GOLDEN_MISMATCH xid_delta=$XID_DELTA" | tee -a "$OUT/summary.log"
  exit 1
fi
echo "SESSION_H2_SUMMARY=PASS golden_mismatch=0 xid_delta=0" | tee -a "$OUT/summary.log"
