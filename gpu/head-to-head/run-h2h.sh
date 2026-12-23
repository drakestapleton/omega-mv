#!/usr/bin/env bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/h2h/run-h2h.sh: Fair same-box cloud H2H benchmark harness:
#   Pure Seeded OM-2 (omega-e4) vs vLLM vs SGLang on AMD MI325X & NVIDIA H200/H100.
# Usage: bash run-h2h.sh --arch amd|nv --engines vllm|sglang|both [--dry]
set -euo pipefail

# A rejected arm must survive cleanup and the final hardware checks.
h2h_streams_ok() {
  local rc=0
  grep -E '^STAGE_H2H_(VLLM|SGLANG)=FAIL ' "$OUT/summary.log" >/dev/null || rc=$?
  test "$rc" -eq 1
}

# Helper: measure HTTP SSE streaming latency using bash EPOCHREALTIME and Pure-OM-2 sse_validate
# $1=engine $2=arm $3=url $4=payload $5=ngen
bench_sse() {
  local eng=$1 arm=$2 url=$3 payload=$4 ngen=$5
  local sse_out="$OUT/${eng}-${arm}.sse"
  local hdr_out="$OUT/${eng}-${arm}.hdr"
  local err_out="$OUT/${eng}-${arm}.err"
  local ts_out="$OUT/${eng}-${arm}.ts"
  local curl_bin="${H2H_CURL_BIN:-curl}"
  local here_dir="${HERE:-$(CDPATH= cd -- "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
  local validator="${H2H_SSE_VALIDATOR:-$here_dir/bin/sse-validate-x86}"
  if [ ! -x "$validator" ]; then
    echo "H2H_${eng^^} arm=$arm status=FAIL timing_scope=http_sse_client reason=missing_validator curl_rc=0 http_code=0 tokens=0 chunks=0" | tee -a "$OUT/summary.log"
    return 1
  fi
  local t0=$EPOCHREALTIME t_end="" data_idx=0 curl_rc=0 curl_pid=""
  : > "$sse_out"
  : > "$hdr_out"
  : > "$err_out"
  : > "$ts_out"
  while IFS= read -r line || [ -n "$line" ]; do
    printf '%s\n' "$line" >> "$sse_out"
    local line_cr=${line%$'\r'}
    case "$line_cr" in
      data:*)
        local payload_trim=${line_cr#data:}
        payload_trim=${payload_trim#"${payload_trim%%[![:space:]]*}"}
        payload_trim=${payload_trim%"${payload_trim##*[![:space:]]}"}
        if [ "$payload_trim" != "[DONE]" ]; then
          data_idx=$((data_idx + 1))
          printf '%d %s\n' "$data_idx" "$EPOCHREALTIME" >> "$ts_out"
        fi
        ;;
    esac
  done < <("$curl_bin" -sS -N --max-time 240 -D "$hdr_out" -H "Content-Type: application/json" -d "$payload" "$url" 2>"$err_out")
  curl_pid=$!
  if [ -n "$curl_pid" ]; then
    set +e
    wait "$curl_pid"
    curl_rc=$?
    set -e
  fi
  t_end=$EPOCHREALTIME

  local val_line="" val_rc=0
  set +e
  val_line=$("$validator" "$eng" "$ngen" "$curl_rc" "$hdr_out" "$sse_out" 2>>"$err_out")
  val_rc=$?
  set -e

  local val_reason="validator_error" val_http="0" val_tok="0" val_ev="0" val_ft="0" val_lt="0" val_fe="0"
  for kv in $val_line; do
    case "$kv" in
      reason=*) val_reason=${kv#reason=} ;;
      http_code=*) val_http=${kv#http_code=} ;;
      tokens=*) val_tok=${kv#tokens=} ;;
      events=*) val_ev=${kv#events=} ;;
      first_tok_event=*) val_ft=${kv#first_tok_event=} ;;
      last_tok_event=*) val_lt=${kv#last_tok_event=} ;;
      final_event=*) val_fe=${kv#final_event=} ;;
    esac
  done

  if [ "$val_rc" -ne 0 ] || [ "${val_line#SSE_VALID=PASS }" = "$val_line" ]; then
    echo "H2H_${eng^^} arm=$arm status=FAIL timing_scope=http_sse_client reason=$val_reason curl_rc=$curl_rc http_code=$val_http tokens=$val_tok chunks=$val_ev" | tee -a "$OUT/summary.log"
    return 1
  fi

  local t_first="" t_last_tok=""
  t_first=$(awk -v idx="$val_ft" '$1 == idx { print $2; exit }' "$ts_out")
  t_last_tok=$(awk -v idx="$val_lt" '$1 == idx { print $2; exit }' "$ts_out")
  if [ -z "$t_first" ] || [ -z "$t_last_tok" ]; then
    echo "H2H_${eng^^} arm=$arm status=FAIL timing_scope=http_sse_client reason=missing_timestamp curl_rc=$curl_rc http_code=$val_http tokens=$val_tok chunks=$val_ev" | tee -a "$OUT/summary.log"
    return 1
  fi

  local metrics
  metrics=$(awk -v t0="$t0" -v tf="$t_first" -v tl="$t_last_tok" -v te="$t_end" -v n="$ngen" 'BEGIN {
    ttft_ms = (tf - t0) * 1000.0;
    tot_ms = (te - t0) * 1000.0;
    dec_tot = (tl - tf) * 1000.0;
    if (n > 1) {
      steps = n - 1;
      dec_ms = (dec_tot > 0) ? (dec_tot / steps) : 0.001;
      dec_tps = (dec_ms > 0) ? (1000.0 / dec_ms) : 0.0;
    } else {
      dec_ms = 0.0;
      dec_tps = 0.0;
    }
    e2e_tps = (tot_ms > 0) ? (n * 1000.0 / tot_ms) : 0.0;
    printf "ttft_ms=%.3f decode_ms=%.3f decode_tps=%.3f e2e_tps=%.3f total_ms=%.3f", ttft_ms, dec_ms, dec_tps, e2e_tps, tot_ms;
  }')
  echo "H2H_${eng^^} arm=$arm status=PASS timing_scope=http_sse_client $metrics tokens=$val_tok chunks=$val_ev final_event=$val_fe http_code=$val_http" | tee -a "$OUT/summary.log"
}

if [ "${H2H_LIB_ONLY:-0}" = "1" ]; then
  return 0 2>/dev/null || exit 0
fi

ARCH=""
ENGINES="both"
DRY=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    --arch) ARCH="$2"; shift 2 ;;
    --engines) ENGINES="$2"; shift 2 ;;
    --dry) DRY=1; shift ;;
    *) echo "usage: bash run-h2h.sh --arch amd|nv --engines vllm|sglang|both [--dry]" >&2; exit 2 ;;
  esac
done

if [ "$ARCH" != "amd" ] && [ "$ARCH" != "nv" ]; then
  echo "ERR: --arch must be amd or nv" >&2
  exit 2
fi

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
OUT="$HERE/results-h2h"
rm -rf "$OUT"
mkdir -p "$OUT"

if [ "$DRY" -eq 1 ] && [ "$(uname -m)" != "x86_64" ]; then
  QEMU=$(command -v qemu-x86_64 || true)
  if [ -z "$QEMU" ]; then
    echo "H2H_DRY NOT_RUN: qemu-x86_64 not found on $(uname -m)" >&2
    exit 3
  fi
  run_x86() { "$QEMU" "$@"; }
else
  run_x86() { "$@"; }
fi

echo "=== Stage H2H-0: Bundle Checksums & Dry Validation (arch=$ARCH engines=$ENGINES) ===" | tee "$OUT/summary.log"
(cd "$HERE" && sha256sum -c --quiet SHA256SUMS)
echo "STAGE_H2H_0_SHA256SUMS=PASS" | tee -a "$OUT/summary.log"

if [ "$DRY" -eq 1 ]; then
  if [ "$ARCH" = "nv" ]; then
    run_x86 "$HERE/bin/launch-nv-x86" --dry > "$OUT/dry.stdout" 2>&1
    grep -q "LAUNCH_NV_DRY=PASS kernels=47 bytes=245888" "$OUT/dry.stdout"
  else
    set +e
    run_x86 "$HERE/bin/x86linux_qual" > "$OUT/dry.stdout" 2>&1
    xrc=$?
    set -e
    if [ "$xrc" -eq 3 ] && grep -q 'checks=12 traps=4/4' "$OUT/dry.stdout"; then
      echo "STAGE_H2H_0_X86_QUAL=EMULATED_SELFTEST_PASS" | tee -a "$OUT/summary.log"
    elif [ "$xrc" -eq 0 ]; then
      echo "STAGE_H2H_0_X86_QUAL=PASS" | tee -a "$OUT/summary.log"
    else
      exit 1
    fi
  fi
  echo "H2H_DRY_GATE=PASS arch=$ARCH engines=$ENGINES" | tee -a "$OUT/summary.log"
  exit 0
fi

XID_BEFORE=0
RAS_BEFORE=0
if command -v dmesg >/dev/null 2>&1; then
  dmesg 2>/dev/null > "$OUT/dmesg-before.txt" || true
  XID_BEFORE=$(grep -c 'NVRM: Xid' "$OUT/dmesg-before.txt" || true)
  if [ "$ARCH" = "amd" ]; then
    grep -iE 'amdgpu.*(uncorrectable|ecc.*error|gpu reset|ring.*timeout|vm_fault|hardware error|fatal)' "$OUT/dmesg-before.txt" > "$OUT/amd-ras-before.txt" || true
    RAS_BEFORE=$(wc -l < "$OUT/amd-ras-before.txt" | tr -d ' ')
  fi
fi

{
  echo "utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "arch=$ARCH engines=$ENGINES"
  echo "uname=$(uname -a)"
  if [ "$ARCH" = "nv" ]; then
    nvidia-smi -q -d MEMORY,TEMPERATURE,POWER,CLOCK 2>/dev/null | head -n 60 || true
    cat /proc/driver/nvidia/version 2>/dev/null || true
  else
    rocm-smi --showproductname --showmeminfo vram --showtemp 2>/dev/null || true
    cat /opt/rocm/.info/version 2>/dev/null || true
  fi
  if command -v docker >/dev/null 2>&1; then
    echo "--- docker images ---"
    docker images 2>/dev/null || true
  fi
} > "$OUT/env.txt" 2>&1

echo "=== Stage H2H-1: Acquire Pinned Qwen/Qwen3.8-27B-FP8 Weights ===" | tee -a "$OUT/summary.log"
HF_REV="017b9c7af6b5689d5dd426a76e0bc077eb5ca20a"
HF_BASE="https://huggingface.co/Qwen/Qwen3.8-27B-FP8/resolve/$HF_REV"
WEIGHTS_DIR="${OMEGA_WEIGHTS_DIR:-/tmp/qwen38-27b-fp8}"
mkdir -p "$WEIGHTS_DIR"

for meta in config.json tokenizer.json tokenizer_config.json generation_config.json preprocessor_config.json video_preprocessor_config.json chat_template.jinja vocab.json merges.txt model.safetensors.index.json; do
  if [ ! -s "$WEIGHTS_DIR/$meta" ]; then
    curl -fsSL --retry 4 "$HF_BASE/$meta" -o "$WEIGHTS_DIR/$meta.tmp" 2>/dev/null && mv -f "$WEIGHTS_DIR/$meta.tmp" "$WEIGHTS_DIR/$meta" || rm -f "$WEIGHTS_DIR/$meta.tmp"
  fi
done
test -s "$WEIGHTS_DIR/config.json"
test -s "$WEIGHTS_DIR/model.safetensors.index.json"

ALL_SHARDS=$(grep -o '"[^"]*\.safetensors"' "$WEIGHTS_DIR/model.safetensors.index.json" | tr -d '"' | LC_ALL=C sort -u)
SHARD_LIST=$(printf '%s\n' $ALL_SHARDS | grep -v 'mtp\.safetensors' || true)
MISSING_SHARDS=""
for sf in $ALL_SHARDS; do
  if [ ! -s "$WEIGHTS_DIR/$sf" ]; then
    MISSING_SHARDS="$MISSING_SHARDS $sf"
  fi
done
if [ -n "$MISSING_SHARDS" ]; then
  printf '%s\n' $MISSING_SHARDS | xargs -n 1 -P 8 sh -c '
    sf=$1
    curl -fsSL --retry 4 "'"$HF_BASE"'/$sf" -o "'"$WEIGHTS_DIR"'/$sf.tmp" && mv -f "'"$WEIGHTS_DIR"'/$sf.tmp" "'"$WEIGHTS_DIR"'/$sf"
  ' _
fi
(cd "$WEIGHTS_DIR" && sha256sum config.json tokenizer.json model.safetensors.index.json $ALL_SHARDS > "$OUT/weights-sha256.txt")
echo "STAGE_H2H_1_WEIGHTS=PASS rev=$HF_REV shards=$(echo "$ALL_SHARDS" | wc -w | tr -d ' ') om_shards=$(echo "$SHARD_LIST" | wc -w | tr -d ' ')" | tee -a "$OUT/summary.log"

# Shared identical prompts across all 3 engines
LH_PROMPT="248045,846,198,7734,264,11346,8627,883,279,3712,314,324,21204,19154,11,494,13437,2942,310,3242,13,248046,198,248045,74455,198,248068,271,248069,271"
LH_PREFIX29="OMEGA_PLAN ids=[2,2732,3986,303,279,11908,25,357,10776,314,436,21204,19154,271,2381,92325,11,279,9117,682,978,2107,21265,725,11848,25882,321,1141,1379,"
C24_PROMPT="248045,846,198,7734,264,351,709,421,4523,279,7875,314,1330,52883,13,248046,198,248045,74455,198,248068,271,248069,271"
C24_GOLDEN="OMEGA_PLAN ids=[71093,66,198,390,1866,1494,264,11,514,292,8,313,198,262,460,318,64,835,292,8,907,264,535,292]"
P256="$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,248045,846,198,7734,264,11346,8627,883,279,3712,314,324,21204,19154,248068,271"

echo "=== Stage H2H-2: Pure Seeded OM-2 (omega-e4) Reference Run ===" | tee -a "$OUT/summary.log"
SHARDS=$(for sf in $SHARD_LIST; do printf ' %s' "$WEIGHTS_DIR/$sf"; done)

emit_om() {
  local lbl=$1 pfile=$2 cap=$3 ngen=$4 pcsv=$5
  env -i "$HERE/bin/emit-plan-x86" "$WEIGHTS_DIR" "$pfile" "$cap" "$ngen" omega-e4 "$pcsv" \
    > "$OUT/emit-$lbl.stdout" 2> "$OUT/emit-$lbl.stderr"
}

emit_om c24  "$OUT/e4-c24.plan"  64  24  "$C24_PROMPT"
emit_om lh   "$OUT/e4-lh.plan"   286 256 "$LH_PROMPT"
emit_om p256 "$OUT/e4-p256.plan" 512 16  "$P256"

if [ "$ARCH" = "amd" ]; then
  PIN_NODE="${OMEGA_KFD_NODE:-}"
  if [ -z "$PIN_NODE" ]; then
    env -i "$HERE/bin/launch-e2-x86" discover > "$OUT/discover.stdout" 2> "$OUT/discover.stderr"
    PIN_NODE=$(sed -n 's/.*OMEGA topology selected node=\([0-9][0-9]*\).*/\1/p' "$OUT/discover.stdout" | head -n 1)
  fi
  test -n "$PIN_NODE"
  echo "STAGE_H2H_PIN_NODE=$PIN_NODE" | tee -a "$OUT/summary.log"
  E4_CODES="addnorm5120_e3 argmax_final argmax_part attn256_causal_prefill attn256_gate attn256_gate_batch attn256_merge_step attn256_part_step attn256_prep_batch attn256_prep_step bf16gemm_e3 bf16gemv_e3 embed5120_batch embed5120_step fp8gemm_b128f_e3 fp8gemm_mfma64_e3 fp8gemv_b128f_e3 fp8gemv_gate_up_silu gdnconv4_prefill gdnconv4_qknorm_step gdnparams_batch gdnqknorm_batch gdnrmsgate gdnrmsgate_batch gdnstate_prefill gdnstate_step_e3 mlpsilu_batch pos_set rmsnorm5120 step_advance bf16gemv_k5120_e4 fp8gemv_b128f_k17408_e4 fp8gemv_b128f_k5120_e4 fp8gemv_b128f_k6144_e4 fp8gemv_gate_up_silu_k5120_e4"
  HSACOS=$(for c in $E4_CODES; do printf ' %s' "$HERE/hsaco/e4/$c.hsaco"; done)
  OM_BIN="$HERE/bin/launch-e2-x86"
else
  PIN_NODE=""
  HSACOS=""
  OM_BIN="$HERE/bin/launch-nv-x86"
fi
echo "OMEGA_BINARY_BYTES=$(wc -c < "$OM_BIN" | tr -d ' ') OMEGA_NEEDED=$(readelf -d "$OM_BIN" 2>/dev/null | grep -c NEEDED || true)" | tee -a "$OUT/summary.log"

run_om() {
  local lbl=$1 pfile=$2 golden=$3
  local t0=$EPOCHREALTIME
  if [ "$ARCH" = "amd" ]; then
    # shellcheck disable=SC2086
    env -i OMEGA_KFD_NODE="$PIN_NODE" "$OM_BIN" plan4 "$pfile" $HSACOS $SHARDS 120000000000 > "$OUT/om-$lbl.stdout" 2> "$OUT/om-$lbl.stderr"
  else
    # shellcheck disable=SC2086
    env -i "$OM_BIN" plan "$pfile" $SHARDS 120000000000 > "$OUT/om-$lbl.stdout" 2> "$OUT/om-$lbl.stderr"
  fi
  local t1=$EPOCHREALTIME
  local wall_s
  wall_s=$(awk -v a="$t0" -v b="$t1" 'BEGIN { printf "%.3f", (b - a) }')
  local ids_line match="SKIP"
  ids_line=$(grep '^OMEGA_PLAN ids=' "$OUT/om-$lbl.stdout" | tail -n 1 || true)
  printf '%s\n' "$ids_line" > "$OUT/ids-om-$lbl.txt"
  if [ "$golden" = "PREFIX29" ]; then
    case "$ids_line" in "$LH_PREFIX29"*) match="PREFIX29_EXACT" ;; *) match="MISMATCH" ;; esac
  elif [ -n "$golden" ]; then
    [ "$ids_line" = "$golden" ] && match="EXACT" || match="MISMATCH"
  fi
  local stats
  stats=$(awk '
    /^OMEGA_PREFILL / { for (i=1; i<=NF; i++) if ($i ~ /^us=/) p_us = substr($i, 4) + 0 }
    /^OMEGA_STEP /    { for (i=1; i<=NF; i++) if ($i ~ /^us=/) { d_us += substr($i, 4) + 0; d_n += 1 } }
    END {
      if (d_n > 0) { ms = (d_us / d_n) / 1000.0; tps = 1000.0 / ms; printf "prefill_ms=%.3f decode_ms=%.3f decode_tps=%.3f dec_steps=%d", p_us/1000.0, ms, tps, d_n }
      else { printf "prefill_ms=%.3f dec_steps=0", p_us/1000.0 }
    }
  ' "$OUT/om-$lbl.stdout")
  echo "H2H_OMEGA arm=$lbl golden=$match timing_scope=engine_inproc $stats wall_s=$wall_s" | tee -a "$OUT/summary.log"
}

run_om warmup "$OUT/e4-c24.plan" "$C24_GOLDEN"
run_om c24    "$OUT/e4-c24.plan" "$C24_GOLDEN"
run_om lh_r1  "$OUT/e4-lh.plan"  "PREFIX29"
run_om lh_r2  "$OUT/e4-lh.plan"  "PREFIX29"
run_om lh_r3  "$OUT/e4-lh.plan"  "PREFIX29"
run_om p256   "$OUT/e4-p256.plan" ""
if cmp -s "$OUT/ids-om-lh_r1.txt" "$OUT/ids-om-lh_r2.txt" && cmp -s "$OUT/ids-om-lh_r1.txt" "$OUT/ids-om-lh_r3.txt"; then
  echo "H2H_OMEGA_DETERMINISM=EXACT_256" | tee -a "$OUT/summary.log"
else
  echo "H2H_OMEGA_DETERMINISM=MISMATCH" | tee -a "$OUT/summary.log"
fi
if [ "${H2H_PROF_C24:-0}" = "1" ] && [ "$ARCH" = "nv" ]; then
  # shellcheck disable=SC2086
  env -i "$OM_BIN" prof-plan "$OUT/e4-c24.plan" $SHARDS 120000000000 > "$OUT/om-c24-prof.stdout" 2> "$OUT/om-c24-prof.stderr" || true
  grep '^PROF_TOTAL_US=' "$OUT/om-c24-prof.stdout" | tee -a "$OUT/summary.log" || true
fi
rm -f "$OUT"/*.plan
if [ -n "${H2H_MIN_C24_TPS:-}" ]; then
  c24_line=$(grep '^H2H_OMEGA arm=c24 ' "$OUT/summary.log" | tail -n 1 || true)
  c24_ok=$(printf '%s\n' "$c24_line" | awk -v min="$H2H_MIN_C24_TPS" '
    {
      g=""; t=0;
      for (i=1; i<=NF; i++) {
        if ($i ~ /^golden=/) g=substr($i, 8);
        if ($i ~ /^decode_tps=/) t=substr($i, 12) + 0;
      }
      print (g == "EXACT" && t >= (min + 0)) ? "PASS" : "FAIL";
    }')
  if [ "$c24_ok" != "PASS" ]; then
    echo "H2H_FAST_GATE=FAIL min_tps=$H2H_MIN_C24_TPS line=$c24_line" | tee -a "$OUT/summary.log"
    if [ -f /tmp/ktest-tile-sm90.stdout ]; then
      cp /tmp/ktest-tile-sm90.stdout "$OUT/ktest-tile-sm90.stdout"
    fi
    (cd "$OUT" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | sed 's|^\./||' | xargs sha256sum > SHA256SUMS)
    tar -czf "/tmp/omega-results.tar.gz" -C "$HERE" results-h2h
    exit 74
  fi
  echo "H2H_FAST_GATE=PASS min_tps=$H2H_MIN_C24_TPS" | tee -a "$OUT/summary.log"
fi

wait_health() {
  local url=$1 timeout_s=$2 pid=$3
  local t0=$EPOCHREALTIME
  local elapsed=0
  while [ "$elapsed" -lt "$timeout_s" ]; do
    if curl -fsS --max-time 2 "$url" >/dev/null 2>&1; then
      local t1=$EPOCHREALTIME
      awk -v a="$t0" -v b="$t1" 'BEGIN { printf "%.2f", (b - a) }'
      return 0
    fi
    if [ -n "$pid" ] && ! kill -0 "$pid" 2>/dev/null; then
      return 2
    fi
    sleep 2
    elapsed=$((elapsed + 2))
  done
  return 1
}

find_bin_py() {
  local mod=$1
  for py in $(command -v python3 || true) /opt/venv/bin/python3 /opt/conda/bin/python3 /usr/local/bin/python3 $(find /opt /root /home /usr/local -maxdepth 4 -type f \( -name 'python3' -o -name 'python' \) 2>/dev/null || true); do
    if [ -n "$py" ] && [ -x "$py" ] && "$py" -c "import $mod" >/dev/null 2>&1; then
      echo "$py"
      return 0
    fi
  done
  return 1
}

ensure_docker() {
  if ! command -v docker >/dev/null 2>&1; then
    DEBIAN_FRONTEND=noninteractive apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq docker.io >/dev/null 2>&1 || true
  fi
}

log_vram() {
  local eng=$1
  if [ "$ARCH" = "nv" ]; then
    local vline
    vline=$(nvidia-smi --query-gpu=memory.used,memory.total --format=csv,noheader 2>/dev/null | head -n 1 || true)
    printf '%s\n' "$vline" > "$OUT/${eng}-vram.txt"
    echo "H2H_${eng^^}_VRAM $vline" | tee -a "$OUT/summary.log"
  else
    rocm-smi --showmeminfo vram > "$OUT/${eng}-vram.txt" 2>&1 || true
    local vline
    vline=$(grep -i 'VRAM Total Used Memory' "$OUT/${eng}-vram.txt" | head -n 1 | tr -s ' ' || true)
    echo "H2H_${eng^^}_VRAM $vline" | tee -a "$OUT/summary.log"
  fi
}

run_vllm() {
  echo "=== Stage H2H-3: vLLM Same-Box Head-to-Head ===" | tee -a "$OUT/summary.log"
  local vpy="" vmode="" vpid="" vcid="" load_s="" vimg=""
  ensure_docker
  if vpy=$(find_bin_py vllm); then
    vmode="native"
    local vver
    vver=$("$vpy" -c "import vllm; print(getattr(vllm,'__version__','unknown'))" 2>/dev/null || echo "unknown")
    echo "H2H_VLLM mode=native version=$vver python=$vpy" | tee -a "$OUT/summary.log"
    "$vpy" -m vllm.entrypoints.openai.api_server \
      --model "$WEIGHTS_DIR" --host 127.0.0.1 --port 18100 \
      --dtype bfloat16 --tensor-parallel-size 1 --max-model-len 4096 --max-num-seqs 256 \
      --no-enable-prefix-caching \
      > "$OUT/vllm-server.log" 2>&1 &
    vpid=$!
    load_s=$(wait_health "http://127.0.0.1:18100/health" 420 "$vpid" || true)
  elif command -v docker >/dev/null 2>&1; then
    vmode="docker"
    local cands=""
    local local_vimg
    local_vimg=$(docker images --format '{{.Repository}}:{{.Tag}}' 2>/dev/null | grep -i vllm | head -n 1 || true)
    if [ -n "$local_vimg" ]; then
      cands="$local_vimg"
    elif [ "$ARCH" = "nv" ]; then
      cands="vllm/vllm-openai:latest"
    else
      cands="rocm/vllm:latest rocm/vllm:rocm7.14.1_cdna_ubuntu24.04_py3.14_pytorch_2.11_vllm_0.23.0"
    fi
    local cidx=0
    for cand in $cands; do
      cidx=$((cidx + 1))
      if ! docker image inspect "$cand" >/dev/null 2>&1; then
        echo "H2H_VLLM pulling docker image $cand ..." | tee -a "$OUT/summary.log"
        if ! timeout 420 docker pull "$cand" > "$OUT/vllm-pull-$cidx.log" 2>&1; then
          continue
        fi
      fi
      vimg="$cand"
      echo "H2H_VLLM mode=docker image=$vimg" | tee -a "$OUT/summary.log"
      docker image inspect --format 'H2H_VLLM_IMAGE size={{.Size}} digest={{index .RepoDigests 0}}' "$vimg" | tee -a "$OUT/summary.log" || true
      if [ "$ARCH" = "amd" ]; then
        vcid=$(docker run -d --rm --entrypoint "" \
          --device=/dev/kfd --device=/dev/dri --group-add video --security-opt seccomp=unconfined \
          --network host --ipc=host -v "$WEIGHTS_DIR:/models/qwen38:ro" "$vimg" \
          python3 -m vllm.entrypoints.openai.api_server \
          --model /models/qwen38 --host 127.0.0.1 --port 18100 \
          --dtype bfloat16 --tensor-parallel-size 1 --max-model-len 4096 --max-num-seqs 256 \
          --no-enable-prefix-caching 2>"$OUT/vllm-server.log" || true)
      else
        vcid=$(docker run -d --rm --gpus all --network host --ipc=host \
          -v "$WEIGHTS_DIR:/models/qwen38:ro" "$vimg" \
          --model /models/qwen38 --host 127.0.0.1 --port 18100 \
          --dtype bfloat16 --tensor-parallel-size 1 --max-model-len 4096 --max-num-seqs 256 \
          --no-enable-prefix-caching 2>"$OUT/vllm-server.log" || true)
      fi
      if [ -z "$vcid" ]; then
        cp -f "$OUT/vllm-server.log" "$OUT/vllm-server-cand$cidx.log" 2>/dev/null || true
        continue
      fi
      docker logs -f "$vcid" >> "$OUT/vllm-server.log" 2>&1 &
      vpid=$!
      if load_s=$(wait_health "http://127.0.0.1:18100/health" 420 "$vpid"); then
        break
      fi
      load_s=""
      cp -f "$OUT/vllm-server.log" "$OUT/vllm-server-cand$cidx.log" 2>/dev/null || true
      docker rm -f "$vcid" >/dev/null 2>&1 || true
      vcid=""
      kill -TERM "$vpid" 2>/dev/null || true
      wait "$vpid" 2>/dev/null || true
      vpid=""
      sleep 2
    done
  else
    echo "STAGE_H2H_VLLM=NOT_RUN reason=vllm_not_available" | tee -a "$OUT/summary.log"
    return 0
  fi

  if [ -n "$load_s" ]; then
    local mname="$WEIGHTS_DIR"
    [ "$vmode" = "docker" ] && mname="/models/qwen38"
    echo "H2H_VLLM_READY load_s=$load_s" | tee -a "$OUT/summary.log"
    log_vram vllm
    local vllm_fail=0
    bench_sse vllm warmup "http://127.0.0.1:18100/v1/completions" "{\"model\":\"$mname\",\"prompt\":[$C24_PROMPT],\"max_tokens\":24,\"temperature\":0.0,\"ignore_eos\":true,\"stream_options\":{\"include_usage\":true},\"stream\":true}" 24 || vllm_fail=$((vllm_fail + 1))
    bench_sse vllm c24    "http://127.0.0.1:18100/v1/completions" "{\"model\":\"$mname\",\"prompt\":[$C24_PROMPT],\"max_tokens\":24,\"temperature\":0.0,\"ignore_eos\":true,\"stream_options\":{\"include_usage\":true},\"stream\":true}" 24 || vllm_fail=$((vllm_fail + 1))
    bench_sse vllm lh_r1  "http://127.0.0.1:18100/v1/completions" "{\"model\":\"$mname\",\"prompt\":[$LH_PROMPT],\"max_tokens\":256,\"temperature\":0.0,\"ignore_eos\":true,\"stream_options\":{\"include_usage\":true},\"stream\":true}" 256 || vllm_fail=$((vllm_fail + 1))
    bench_sse vllm lh_r2  "http://127.0.0.1:18100/v1/completions" "{\"model\":\"$mname\",\"prompt\":[$LH_PROMPT],\"max_tokens\":256,\"temperature\":0.0,\"ignore_eos\":true,\"stream_options\":{\"include_usage\":true},\"stream\":true}" 256 || vllm_fail=$((vllm_fail + 1))
    bench_sse vllm lh_r3  "http://127.0.0.1:18100/v1/completions" "{\"model\":\"$mname\",\"prompt\":[$LH_PROMPT],\"max_tokens\":256,\"temperature\":0.0,\"ignore_eos\":true,\"stream_options\":{\"include_usage\":true},\"stream\":true}" 256 || vllm_fail=$((vllm_fail + 1))
    bench_sse vllm p256   "http://127.0.0.1:18100/v1/completions" "{\"model\":\"$mname\",\"prompt\":[$P256],\"max_tokens\":16,\"temperature\":0.0,\"ignore_eos\":true,\"stream_options\":{\"include_usage\":true},\"stream\":true}" 16 || vllm_fail=$((vllm_fail + 1))
    if [ "$vllm_fail" -eq 0 ]; then
      echo "STAGE_H2H_VLLM=PASS load_s=$load_s" | tee -a "$OUT/summary.log"
    else
      echo "STAGE_H2H_VLLM=FAIL failed_arms=$vllm_fail load_s=$load_s" | tee -a "$OUT/summary.log"
    fi
  else
    echo "STAGE_H2H_VLLM=NOT_RUN reason=server_start_failed" | tee -a "$OUT/summary.log"
    tail -n 30 "$OUT/vllm-server.log" | tee -a "$OUT/summary.log" || true
  fi

  if [ -n "$vcid" ]; then
    docker rm -f "$vcid" >/dev/null 2>&1 || true
  fi
  if [ -n "$vpid" ]; then
    kill -TERM "$vpid" 2>/dev/null || true
    wait "$vpid" 2>/dev/null || true
  fi
  sleep 3
}

run_sglang() {
  echo "=== Stage H2H-4: SGLang Same-Box Head-to-Head ===" | tee -a "$OUT/summary.log"
  local spy="" smode="" spid="" scid="" load_s="" simg=""
  ensure_docker
  if spy=$(find_bin_py sglang); then
    smode="native"
    local sver
    sver=$("$spy" -c "import sglang; print(getattr(sglang,'__version__','unknown'))" 2>/dev/null || echo "unknown")
    echo "H2H_SGLANG mode=native version=$sver python=$spy" | tee -a "$OUT/summary.log"
    "$spy" -m sglang.launch_server \
      --model-path "$WEIGHTS_DIR" --host 127.0.0.1 --port 18101 \
      --dtype bfloat16 --tp 1 --context-length 4096 \
      --disable-radix-cache --log-level warning \
      > "$OUT/sglang-server.log" 2>&1 &
    spid=$!
    load_s=$(wait_health "http://127.0.0.1:18101/health" 420 "$spid" || true)
  elif command -v docker >/dev/null 2>&1; then
    smode="docker"
    local cands=""
    local local_simg
    local_simg=$(docker images --format '{{.Repository}}:{{.Tag}}' 2>/dev/null | grep -i sglang | head -n 1 || true)
    if [ -n "$local_simg" ]; then
      cands="$local_simg"
    elif [ "$ARCH" = "nv" ]; then
      cands="lmsysorg/sglang:latest"
    else
      cands="lmsysorg/sglang:v1.0.0-rocm724-mi30x lmsysorg/sglang:v1.0.0-rocm10-mi30x rocm/sgl-dev:v1.0.0-rocm724-mi30x-20261212"
    fi
    local cidx=0
    for cand in $cands; do
      cidx=$((cidx + 1))
      if ! docker image inspect "$cand" >/dev/null 2>&1; then
        echo "H2H_SGLANG pulling docker image $cand ..." | tee -a "$OUT/summary.log"
        if ! timeout 420 docker pull "$cand" > "$OUT/sglang-pull-$cidx.log" 2>&1; then
          continue
        fi
      fi
      simg="$cand"
      echo "H2H_SGLANG mode=docker image=$simg" | tee -a "$OUT/summary.log"
      docker image inspect --format 'H2H_SGLANG_IMAGE size={{.Size}} digest={{index .RepoDigests 0}}' "$simg" | tee -a "$OUT/summary.log" || true
      if [ "$ARCH" = "amd" ]; then
        scid=$(docker run -d --rm --entrypoint "" \
          --device=/dev/kfd --device=/dev/dri --group-add video --security-opt seccomp=unconfined \
          --network host --ipc=host -v "$WEIGHTS_DIR:/models/qwen38:ro" "$simg" \
          python3 -m sglang.launch_server \
          --model-path /models/qwen38 --host 127.0.0.1 --port 18101 \
          --dtype bfloat16 --tp 1 --context-length 4096 \
          --disable-radix-cache --log-level warning 2>"$OUT/sglang-server.log" || true)
      else
        scid=$(docker run -d --rm --gpus all --network host --ipc=host \
          -v "$WEIGHTS_DIR:/models/qwen38:ro" "$simg" \
          python3 -m sglang.launch_server \
          --model-path /models/qwen38 --host 127.0.0.1 --port 18101 \
          --dtype bfloat16 --tp 1 --context-length 4096 \
          --disable-radix-cache --log-level warning 2>"$OUT/sglang-server.log" || true)
      fi
      if [ -z "$scid" ]; then
        cp -f "$OUT/sglang-server.log" "$OUT/sglang-server-cand$cidx.log" 2>/dev/null || true
        continue
      fi
      docker logs -f "$scid" >> "$OUT/sglang-server.log" 2>&1 &
      spid=$!
      if load_s=$(wait_health "http://127.0.0.1:18101/health" 420 "$spid"); then
        break
      fi
      load_s=""
      cp -f "$OUT/sglang-server.log" "$OUT/sglang-server-cand$cidx.log" 2>/dev/null || true
      docker rm -f "$scid" >/dev/null 2>&1 || true
      scid=""
      kill -TERM "$spid" 2>/dev/null || true
      wait "$spid" 2>/dev/null || true
      spid=""
      sleep 2
    done
  else
    echo "STAGE_H2H_SGLANG=NOT_RUN reason=sglang_not_available" | tee -a "$OUT/summary.log"
    return 0
  fi

  if [ -n "$load_s" ]; then
    echo "H2H_SGLANG_READY load_s=$load_s" | tee -a "$OUT/summary.log"
    log_vram sglang
    local sglang_fail=0
    bench_sse sglang warmup "http://127.0.0.1:18101/generate" "{\"input_ids\":[$C24_PROMPT],\"sampling_params\":{\"temperature\":0.0,\"max_new_tokens\":24,\"ignore_eos\":true},\"stream\":true}" 24 || sglang_fail=$((sglang_fail + 1))
    bench_sse sglang c24    "http://127.0.0.1:18101/generate" "{\"input_ids\":[$C24_PROMPT],\"sampling_params\":{\"temperature\":0.0,\"max_new_tokens\":24,\"ignore_eos\":true},\"stream\":true}" 24 || sglang_fail=$((sglang_fail + 1))
    bench_sse sglang lh_r1  "http://127.0.0.1:18101/generate" "{\"input_ids\":[$LH_PROMPT],\"sampling_params\":{\"temperature\":0.0,\"max_new_tokens\":256,\"ignore_eos\":true},\"stream\":true}" 256 || sglang_fail=$((sglang_fail + 1))
    bench_sse sglang lh_r2  "http://127.0.0.1:18101/generate" "{\"input_ids\":[$LH_PROMPT],\"sampling_params\":{\"temperature\":0.0,\"max_new_tokens\":256,\"ignore_eos\":true},\"stream\":true}" 256 || sglang_fail=$((sglang_fail + 1))
    bench_sse sglang lh_r3  "http://127.0.0.1:18101/generate" "{\"input_ids\":[$LH_PROMPT],\"sampling_params\":{\"temperature\":0.0,\"max_new_tokens\":256,\"ignore_eos\":true},\"stream\":true}" 256 || sglang_fail=$((sglang_fail + 1))
    bench_sse sglang p256   "http://127.0.0.1:18101/generate" "{\"input_ids\":[$P256],\"sampling_params\":{\"temperature\":0.0,\"max_new_tokens\":16,\"ignore_eos\":true},\"stream\":true}" 16 || sglang_fail=$((sglang_fail + 1))
    if [ "$sglang_fail" -eq 0 ]; then
      echo "STAGE_H2H_SGLANG=PASS load_s=$load_s" | tee -a "$OUT/summary.log"
    else
      echo "STAGE_H2H_SGLANG=FAIL failed_arms=$sglang_fail load_s=$load_s" | tee -a "$OUT/summary.log"
    fi
  else
    echo "STAGE_H2H_SGLANG=NOT_RUN reason=server_start_failed" | tee -a "$OUT/summary.log"
    tail -n 30 "$OUT/sglang-server.log" | tee -a "$OUT/summary.log" || true
  fi

  if [ -n "$scid" ]; then
    docker rm -f "$scid" >/dev/null 2>&1 || true
  fi
  if [ -n "$spid" ]; then
    kill -TERM "$spid" 2>/dev/null || true
    wait "$spid" 2>/dev/null || true
  fi
  sleep 3
}

if [ "$ENGINES" = "vllm" ] || [ "$ENGINES" = "both" ]; then
  run_vllm
fi
if [ "$ENGINES" = "sglang" ] || [ "$ENGINES" = "both" ]; then
  run_sglang
fi

echo "=== Stage H2H-5: Post-run Safety & Seal ===" | tee -a "$OUT/summary.log"
XID_AFTER=0
RAS_AFTER=0
if command -v dmesg >/dev/null 2>&1; then
  dmesg 2>/dev/null > "$OUT/dmesg-after.txt" || true
  XID_AFTER=$(grep -c 'NVRM: Xid' "$OUT/dmesg-after.txt" || true)
  if [ "$ARCH" = "amd" ]; then
    grep -iE 'amdgpu.*(uncorrectable|ecc.*error|gpu reset|ring.*timeout|vm_fault|hardware error|fatal)' "$OUT/dmesg-after.txt" > "$OUT/amd-ras-after.txt" || true
    RAS_AFTER=$(wc -l < "$OUT/amd-ras-after.txt" | tr -d ' ')
  fi
fi
XID_DELTA=$((XID_AFTER - XID_BEFORE))
RAS_DELTA=$((RAS_AFTER - RAS_BEFORE))
echo "STAGE_H2H_5_XID_DELTA=$XID_DELTA xid_before=$XID_BEFORE xid_after=$XID_AFTER" | tee -a "$OUT/summary.log"
if [ "$ARCH" = "amd" ]; then
  echo "STAGE_H2H_5_AMD_RAS_DELTA=$RAS_DELTA ras_before=$RAS_BEFORE ras_after=$RAS_AFTER" | tee -a "$OUT/summary.log"
fi

echo "H2H_RUN_COMPLETE arch=$ARCH engines=$ENGINES xid_delta=$XID_DELTA ras_delta=$RAS_DELTA" | tee -a "$OUT/summary.log"
(cd "$OUT" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | sed 's|^\./||' | xargs sha256sum > SHA256SUMS)
tar -czf "/tmp/omega-results.tar.gz" -C "$HERE" results-h2h
h2h_streams_ok
test "$XID_DELTA" -eq 0
test "$RAS_DELTA" -eq 0
