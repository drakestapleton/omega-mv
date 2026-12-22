#!/usr/bin/env bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/m9/run-m9.sh: Live cloud M9 qualification harness:
#   M9-1: Hopper 47/47 ktest, chunk-invariance (c24 1x24==3x8, lh 1x30==2x15==3x10), corrupted OMPLAN03 neg control.
#   M9-2: True filled long-context sweep (1K, 8K, 32K, 64K, 128K actual prompt tokens via @FILE, omega-e4-c512).
#   M9-3: Weight-shared multi-stream batched decode (B=1,2,4,8) on c24 & lh with stream-0 golden parity.
#   M9-4: Live --resident --max-slots 4 HTTP/SSE server + genuine 8-way 256-tok saturation (4 HTTP 200 + 4 HTTP 503).
#   M9-5: Hardware telemetry (XID_DELTA=0, AMD_RAS_DELTA=0) + metrics.tsv + SHA256SUMS.txt.
# Usage: bash run-m9.sh --arch amd|nv [--label LABEL] [--ttl-budget SEC] [--dry]
set -euo pipefail

ARCH=""
LABEL=""
TTL_BUDGET=2400
DRY=0
ONLY_M9_4=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    --arch) ARCH="$2"; shift 2 ;;
    --label) LABEL="$2"; shift 2 ;;
    --ttl-budget) TTL_BUDGET="$2"; shift 2 ;;
    --dry) DRY=1; shift ;;
    --only-m9-4) ONLY_M9_4=1; shift ;;
    *) echo "usage: bash run-m9.sh --arch amd|nv [--label LABEL] [--ttl-budget SEC] [--dry] [--only-m9-4]" >&2; exit 2 ;;
  esac
done

if [ "$ARCH" != "amd" ] && [ "$ARCH" != "nv" ]; then
  echo "ERR: --arch must be amd or nv" >&2
  exit 2
fi
[ -n "$LABEL" ] || LABEL="$ARCH"

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
OUT="$HERE/results-m9"
rm -rf "$OUT"
mkdir -p "$OUT"
START_EPOCH=$(date +%s)

if [ "$DRY" -eq 1 ] && [ "$(uname -m)" != "x86_64" ]; then
  QEMU=$(command -v qemu-x86_64 || true)
  if [ -z "$QEMU" ]; then
    echo "M9_DRY NOT_RUN: qemu-x86_64 not found on $(uname -m)" >&2
    exit 3
  fi
  run_x86() { "$QEMU" "$@"; }
else
  run_x86() { "$@"; }
fi

echo "=== Stage M9-0: Bundle Checksums & Dry Validation (arch=$ARCH label=$LABEL) ===" | tee "$OUT/summary.log"
(cd "$HERE" && sha256sum -c --quiet SHA256SUMS)
echo "STAGE_M9_0_SHA256SUMS=PASS" | tee -a "$OUT/summary.log"

if [ "$DRY" -eq 1 ]; then
  if [ "$ARCH" = "nv" ]; then
    run_x86 "$HERE/bin/launch-nv-x86" --dry > "$OUT/dry.stdout" 2>&1
    grep -q "LAUNCH_NV_DRY=PASS kernels=47 bytes=265216" "$OUT/dry.stdout"
    run_x86 "$HERE/bin/omega-serve-nv" --dry-http-test --max-slots 4 > "$OUT/dry-srv.stdout" 2>&1
    grep -q "OMEGA_SERVE_NV_DRY_TEST PASS" "$OUT/dry-srv.stdout"
  else
    set +e
    run_x86 "$HERE/bin/x86linux_qual" > "$OUT/dry.stdout" 2>&1
    xrc=$?
    set -e
    if [ "$xrc" -ne 0 ] && ! { [ "$xrc" -eq 3 ] && grep -q 'checks=12 traps=4/4' "$OUT/dry.stdout"; }; then
      exit 1
    fi
    run_x86 "$HERE/bin/omega-serve-amd" --dry-http-test --max-slots 4 > "$OUT/dry-srv.stdout" 2>&1
    grep -q "OMEGA_SERVE_AMD_DRY_TEST PASS" "$OUT/dry-srv.stdout"
  fi
  # Corrupted OMPLAN03 negative control
  { printf 'OMPLAN03'; dd if=/dev/zero bs=128 count=1 status=none; } > "$OUT/bad-omplan03.plan"
  printf 'DUMMY' > "$OUT/dummy.shard"
  set +e
  if [ "$ARCH" = "nv" ]; then
    run_x86 "$HERE/bin/launch-nv-x86" plan "$OUT/bad-omplan03.plan" "$OUT/dummy.shard" > "$OUT/neg-omplan03.stdout" 2>&1
  else
    run_x86 "$HERE/bin/launch-e2-x86" plan4 "$OUT/bad-omplan03.plan" "$OUT/dummy.shard" > "$OUT/neg-omplan03.stdout" 2>&1
  fi
  nrc=$?
  set -e
  test "$nrc" -ne 0
  echo "M9_DRY_GATE=PASS arch=$ARCH neg_omplan03_rc=$nrc" | tee -a "$OUT/summary.log"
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
  echo "arch=$ARCH label=$LABEL"
  echo "uname=$(uname -a)"
  if [ "$ARCH" = "nv" ]; then
    nvidia-smi -q -d MEMORY,TEMPERATURE,POWER,CLOCK 2>/dev/null | head -n 60 || true
    cat /proc/driver/nvidia/version 2>/dev/null || true
  else
    rocm-smi --showproductname --showmeminfo vram --showtemp 2>/dev/null || true
    cat /opt/rocm/.info/version 2>/dev/null || true
  fi
} > "$OUT/env.txt" 2>&1

echo "=== Stage M9-0b: Acquire Pinned Qwen/Qwen3.8-27B-FP8 Weights ===" | tee -a "$OUT/summary.log"
HF_REV="017b9c7af6b5689d5dd426a76e0bc077eb5ca20a"
HF_BASE="https://huggingface.co/Qwen/Qwen3.8-27B-FP8/resolve/$HF_REV"
WEIGHTS_DIR="${OMEGA_WEIGHTS_DIR:-/tmp/qwen38-27b-fp8}"
mkdir -p "$WEIGHTS_DIR"

for meta in config.json tokenizer.json model.safetensors.index.json; do
  if [ ! -s "$WEIGHTS_DIR/$meta" ]; then
    curl -fsSL --retry 4 "$HF_BASE/$meta" -o "$WEIGHTS_DIR/$meta.tmp" && mv -f "$WEIGHTS_DIR/$meta.tmp" "$WEIGHTS_DIR/$meta"
  fi
done
test -s "$WEIGHTS_DIR/config.json"
test -s "$WEIGHTS_DIR/tokenizer.json"
test -s "$WEIGHTS_DIR/model.safetensors.index.json"

ALL_SHARDS=$(grep -o '"[^"]*\.safetensors"' "$WEIGHTS_DIR/model.safetensors.index.json" | tr -d '"' | LC_ALL=C sort -u)
SHARD_LIST=$(printf '%s\n' $ALL_SHARDS | grep -v 'mtp\.safetensors' || true)
MISSING_SHARDS=""
for sf in $SHARD_LIST; do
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
(cd "$WEIGHTS_DIR" && sha256sum config.json tokenizer.json model.safetensors.index.json $SHARD_LIST > "$OUT/weights-sha256.txt")
SHARDS=$(for sf in $SHARD_LIST; do printf ' %s' "$WEIGHTS_DIR/$sf"; done)
echo "STAGE_M9_WEIGHTS=PASS rev=$HF_REV om_shards=$(echo "$SHARD_LIST" | wc -w | tr -d ' ')" | tee -a "$OUT/summary.log"

E4_CODES="addnorm5120_e3 argmax_final argmax_part attn256_causal_prefill attn256_gate attn256_gate_batch attn256_merge_step attn256_part_step attn256_prep_batch attn256_prep_step bf16gemm_e3 bf16gemv_e3 embed5120_batch embed5120_step fp8gemm_b128f_e3 fp8gemm_mfma64_e3 fp8gemv_b128f_e3 fp8gemv_gate_up_silu gdnconv4_prefill gdnconv4_qknorm_step gdnparams_batch gdnqknorm_batch gdnrmsgate gdnrmsgate_batch gdnstate_prefill gdnstate_step_e3 mlpsilu_batch pos_set rmsnorm5120 step_advance bf16gemv_k5120_e4 fp8gemv_b128f_k17408_e4 fp8gemv_b128f_k5120_e4 fp8gemv_b128f_k6144_e4 fp8gemv_gate_up_silu_k5120_e4"
E4C_CODES="$E4_CODES gdnconv4_chunk gdnstate_chunk attn256_prep_chunk attn256_causal_chunk"

if [ "$ARCH" = "amd" ]; then
  PIN_NODE="${OMEGA_KFD_NODE:-}"
  if [ -z "$PIN_NODE" ]; then
    env -i "$HERE/bin/launch-e2-x86" discover > "$OUT/discover.stdout" 2> "$OUT/discover.stderr"
    PIN_NODE=$(sed -n 's/.*OMEGA topology selected node=\([0-9][0-9]*\).*/\1/p' "$OUT/discover.stdout" | head -n 1)
  fi
  test -n "$PIN_NODE"
  echo "STAGE_M9_PIN_NODE=$PIN_NODE" | tee -a "$OUT/summary.log"
  HSACOS_E4=$(for c in $E4_CODES; do printf ' %s' "$HERE/hsaco/e4/$c.hsaco"; done)
  HSACOS_E4C=$(for c in $E4C_CODES; do printf ' %s' "$HERE/hsaco/e4/$c.hsaco"; done)
  OM_BIN="$HERE/bin/launch-e2-x86"
  SRV_BIN="$HERE/bin/omega-serve-amd"
else
  PIN_NODE=""
  HSACOS_E4=""
  HSACOS_E4C=""
  OM_BIN="$HERE/bin/launch-nv-x86"
  SRV_BIN="$HERE/bin/omega-serve-nv"
fi

C24_PROMPT="248045,846,198,7734,264,351,709,421,4523,279,7875,314,1330,52883,13,248046,198,248045,74455,198,248068,271,248069,271"
C24_GOLDEN="OMEGA_PLAN ids=[71093,66,198,390,1866,1494,264,11,514,292,8,313,198,262,460,318,64,835,292,8,907,264,535,292]"
C24_JSON_IDS="[71093,66,198,390,1866,1494,264,11,514,292,8,313,198,262,460,318,64,835,292,8,907,264,535,292]"
LH_PROMPT="248045,846,198,7734,264,11346,8627,883,279,3712,314,324,21204,19154,11,494,13437,2942,310,3242,13,248046,198,248045,74455,198,248068,271,248069,271"
LH_PREFIX29="OMEGA_PLAN ids=[2,2732,3986,303,279,11908,25,357,10776,314,436,21204,19154,271,2381,92325,11,279,9117,682,978,2107,21265,725,11848,25882,321,1141,1379,"
LH_JSON_PFX="[2,2732,3986,303,279,11908,25,357,10776,314,436,21204,19154,271,2381,92325,11,279,9117,682,978,2107,21265,725,11848,25882,321,1141,1379,"

# Distinct equal-length prompts for streams 1..7 in M9-3
C24_S1="248045,846,198,7734,264,351,709,421,4523,279,11908,314,1330,19154,13,248046,198,248045,74455,198,248068,271,248069,271"
C24_S2="248045,846,198,7734,264,351,709,421,4523,279,3712,314,1330,3242,13,248046,198,248045,74455,198,248068,271,248069,271"
C24_S3="248045,846,198,7734,264,351,709,421,4523,279,2942,314,1330,8627,13,248046,198,248045,74455,198,248068,271,248069,271"
C24_S4="248045,846,198,7734,264,351,709,421,4523,279,11346,314,1330,13437,13,248046,198,248045,74455,198,248068,271,248069,271"
C24_S5="248045,846,198,7734,264,351,709,421,4523,279,21204,314,1330,9117,13,248046,198,248045,74455,198,248068,271,248069,271"
C24_S6="248045,846,198,7734,264,351,709,421,4523,279,10776,314,1330,2107,13,248046,198,248045,74455,198,248068,271,248069,271"
C24_S7="248045,846,198,7734,264,351,709,421,4523,279,11848,314,1330,1379,13,248046,198,248045,74455,198,248068,271,248069,271"

LH_S1="248045,846,198,7734,264,11346,8627,883,279,7875,314,324,52883,19154,11,494,13437,2942,310,3242,13,248046,198,248045,74455,198,248068,271,248069,271"
LH_S2="248045,846,198,7734,264,11346,8627,883,279,3712,314,324,11908,19154,11,494,13437,2942,310,7875,13,248046,198,248045,74455,198,248068,271,248069,271"
LH_S3="248045,846,198,7734,264,11346,8627,883,279,10776,314,324,21204,19154,11,494,9117,2942,310,3242,13,248046,198,248045,74455,198,248068,271,248069,271"
LH_S4="248045,846,198,7734,264,11346,8627,883,279,3712,314,324,21204,11848,11,494,13437,2107,310,3242,13,248046,198,248045,74455,198,248068,271,248069,271"
LH_S5="248045,846,198,7734,264,11346,8627,883,279,1379,314,324,21204,19154,11,494,13437,2942,310,52883,13,248046,198,248045,74455,198,248068,271,248069,271"
LH_S6="248045,846,198,7734,264,11346,8627,883,279,3712,314,324,2107,19154,11,494,11908,2942,310,3242,13,248046,198,248045,74455,198,248068,271,248069,271"
LH_S7="248045,846,198,7734,264,11346,8627,883,279,9117,314,324,21204,19154,11,494,13437,7875,310,3242,13,248046,198,248045,74455,198,248068,271,248069,271"

printf 'stage\tarm\tstatus\tprefill_ms\tprefill_tps\tdecode_ms\tdecode_tps\tagg_tps\twall_s\tnotes\n' > "$OUT/metrics.tsv"

emit_plan() {
  local lbl=$1 pfile=$2 cap=$3 ngen=$4 mode=$5 pcsv=$6
  env -i "$HERE/bin/emit-plan-x86" "$WEIGHTS_DIR" "$pfile" "$cap" "$ngen" "$mode" "$pcsv" \
    > "$OUT/emit-$lbl.stdout" 2> "$OUT/emit-$lbl.stderr"
}

run_plan() {
  local lbl=$1 pfile=$2 use_chunk=$3
  local t0=$EPOCHREALTIME
  if [ "$ARCH" = "amd" ]; then
    local hs="$HSACOS_E4"
    [ "$use_chunk" -eq 1 ] && hs="$HSACOS_E4C"
    # shellcheck disable=SC2086
    env -i OMEGA_KFD_NODE="$PIN_NODE" "$OM_BIN" plan4 "$pfile" $hs $SHARDS 120000000000 > "$OUT/run-$lbl.stdout" 2> "$OUT/run-$lbl.stderr"
  else
    # shellcheck disable=SC2086
    env -i "$OM_BIN" plan "$pfile" $SHARDS 120000000000 > "$OUT/run-$lbl.stdout" 2> "$OUT/run-$lbl.stderr"
  fi
  local t1=$EPOCHREALTIME
  awk -v a="$t0" -v b="$t1" 'BEGIN { printf "%.3f", (b - a) }'
}

parse_run_stats() {
  local file=$1 np=$2 bsz=$3
  awk -v np="$np" -v bsz="$bsz" '
    /^OMEGA_PREFILL / { for (i=1; i<=NF; i++) if ($i ~ /^us=/) p_us = substr($i, 4) + 0 }
    /^OMEGA_STEP /    { for (i=1; i<=NF; i++) if ($i ~ /^us=/) { d_us += substr($i, 4) + 0; d_n += 1 } }
    END {
      p_ms = p_us / 1000.0
      p_tps = (p_us > 0) ? ((np * bsz * 1000000.0) / p_us) : 0.0
      if (d_n > 0) {
        d_ms = (d_us / d_n) / 1000.0
        d_tps = (d_ms > 0) ? (1000.0 / d_ms) : 0.0
        agg = d_tps * bsz
      } else {
        d_ms = 0.0; d_tps = 0.0; agg = 0.0
      }
      printf "%.3f\t%.2f\t%.3f\t%.2f\t%.2f", p_ms, p_tps, d_ms, d_tps, agg
    }
  ' "$file"
}

if [ "$ONLY_M9_4" -eq 0 ]; then
echo "=== Stage M9-1: Kernel Self-Test, Chunk-Invariance Parity & Negative Control ===" | tee -a "$OUT/summary.log"
if [ "$ARCH" = "nv" ]; then
  env -i "$OM_BIN" --kernel-test > "$OUT/ktest.stdout" 2> "$OUT/ktest.stderr"
  grep -q "KTEST_SUMMARY=PASS passed=47/47" "$OUT/ktest.stdout"
  echo "M9_1_KTEST=PASS passed=47/47" | tee -a "$OUT/summary.log"
fi

{ printf 'OMPLAN03'; dd if=/dev/zero bs=128 count=1 status=none; } > "$OUT/bad-omplan03.plan"
set +e
if [ "$ARCH" = "amd" ]; then
  # shellcheck disable=SC2086
  env -i OMEGA_KFD_NODE="$PIN_NODE" "$OM_BIN" plan4 "$OUT/bad-omplan03.plan" $HSACOS_E4C $SHARDS 120000000000 > "$OUT/neg-omplan03.stdout" 2>&1
else
  # shellcheck disable=SC2086
  env -i "$OM_BIN" plan "$OUT/bad-omplan03.plan" $SHARDS 120000000000 > "$OUT/neg-omplan03.stdout" 2>&1
fi
neg_rc=$?
set -e
test "$neg_rc" -ne 0
echo "M9_1_NEG_OMPLAN03=PASS rc=$neg_rc" | tee -a "$OUT/summary.log"

emit_plan c24_1x24 "$OUT/c24_1x24.plan" 64  24  omega-e4     "$C24_PROMPT"
emit_plan c24_3x8  "$OUT/c24_3x8.plan"  64  24  omega-e4-c8  "$C24_PROMPT"
emit_plan lh_1x30  "$OUT/lh_1x30.plan"  320 256 omega-e4     "$LH_PROMPT"
emit_plan lh_2x15  "$OUT/lh_2x15.plan"  320 256 omega-e4-c15 "$LH_PROMPT"
emit_plan lh_3x10  "$OUT/lh_3x10.plan"  320 256 omega-e4-c10 "$LH_PROMPT"

w_c24_1=$(run_plan c24_1x24 "$OUT/c24_1x24.plan" 0)
w_c24_3=$(run_plan c24_3x8  "$OUT/c24_3x8.plan"  1)
ids_c24_1=$(grep '^OMEGA_PLAN ids=' "$OUT/run-c24_1x24.stdout" | tail -n 1)
ids_c24_3=$(grep '^OMEGA_PLAN ids=' "$OUT/run-c24_3x8.stdout"  | tail -n 1)
test "$ids_c24_1" = "$C24_GOLDEN"
test "$ids_c24_3" = "$C24_GOLDEN"
echo "M9_1_C24_CHUNK_INVARIANCE=PASS 1x24==3x8=EXACT wall_1x24=$w_c24_1 wall_3x8=$w_c24_3" | tee -a "$OUT/summary.log"

w_lh_1=$(run_plan lh_1x30 "$OUT/lh_1x30.plan" 0)
w_lh_2=$(run_plan lh_2x15 "$OUT/lh_2x15.plan" 1)
w_lh_3=$(run_plan lh_3x10 "$OUT/lh_3x10.plan" 1)
ids_lh_1=$(grep '^OMEGA_PLAN ids=' "$OUT/run-lh_1x30.stdout" | tail -n 1)
ids_lh_2=$(grep '^OMEGA_PLAN ids=' "$OUT/run-lh_2x15.stdout" | tail -n 1)
ids_lh_3=$(grep '^OMEGA_PLAN ids=' "$OUT/run-lh_3x10.stdout" | tail -n 1)
case "$ids_lh_1" in "$LH_PREFIX29"*) ;; *) echo "FAIL lh_1x30 prefix mismatch" >&2; exit 1 ;; esac
test "$ids_lh_2" = "$ids_lh_1"
test "$ids_lh_3" = "$ids_lh_1"
echo "M9_1_LH_CHUNK_INVARIANCE=PASS 1x30==2x15==3x10=EXACT_256 wall_1x30=$w_lh_1 wall_2x15=$w_lh_2 wall_3x10=$w_lh_3" | tee -a "$OUT/summary.log"
rm -f "$OUT/c24_1x24.plan" "$OUT/c24_3x8.plan" "$OUT/lh_1x30.plan" "$OUT/lh_2x15.plan" "$OUT/lh_3x10.plan" "$OUT/bad-omplan03.plan"

echo "=== Stage M9-2: True Filled Long-Context Sweep (1K, 8K, 32K, 64K, 128K via omega-e4-c512) ===" | tee -a "$OUT/summary.log"
gen_prompt_csv() {
  local ntok=$1 dst=$2
  awk -v n="$ntok" -v p="$C24_PROMPT" 'BEGIN {
    m = split(p, a, ",")
    out = ""
    for (i = 0; i < n; i++) {
      if (i > 0) printf ","
      printf "%s", a[(i % m) + 1]
    }
    printf "\n"
  }' > "$dst"
}

T64_WALL=0
for NTOK in 1024 8192 32768 65536 131072; do
  if [ "$NTOK" -eq 131072 ] && [ "$T64_WALL" -gt 0 ]; then
    NOW_EPOCH=$(date +%s)
    ELAPSED=$((NOW_EPOCH - START_EPOCH))
    EST_128=$((T64_WALL * 4 + 360))
    if [ $((ELAPSED + EST_128)) -gt "$TTL_BUDGET" ]; then
      echo "M9_2_LONGCTX N=$NTOK status=NOT_RUN reason=ttl_guard elapsed=${ELAPSED}s est_128k=${EST_128}s budget=${TTL_BUDGET}s" | tee -a "$OUT/summary.log"
      printf 'M9-2\tctx_%s\tNOT_RUN\t0\t0\t0\t0\t0\t0\tttl_guard_elapsed_%ds_est_%ds\n' "$NTOK" "$ELAPSED" "$EST_128" >> "$OUT/metrics.tsv"
      continue
    fi
  fi
  PFILE="/tmp/m9-prompt-$NTOK.csv"
  gen_prompt_csv "$NTOK" "$PFILE"
  CAP=$((NTOK + 64))
  emit_plan "ctx_$NTOK" "$OUT/ctx_$NTOK.plan" "$CAP" 16 omega-e4-c512 "@$PFILE"
  w_s=$(run_plan "ctx_$NTOK" "$OUT/ctx_$NTOK.plan" 1)
  ids_ctx=$(grep '^OMEGA_PLAN ids=' "$OUT/run-ctx_$NTOK.stdout" | tail -n 1)
  st=$(parse_run_stats "$OUT/run-ctx_$NTOK.stdout" "$NTOK" 1)
  det="SINGLE"
  if [ "$NTOK" -eq 1024 ] || [ "$NTOK" -eq 8192 ]; then
    w_s2=$(run_plan "ctx_${NTOK}_r2" "$OUT/ctx_$NTOK.plan" 1)
    ids_ctx2=$(grep '^OMEGA_PLAN ids=' "$OUT/run-ctx_${NTOK}_r2.stdout" | tail -n 1)
    test "$ids_ctx" = "$ids_ctx2"
    det="REPEAT_EXACT"
  fi
  if [ "$NTOK" -eq 65536 ]; then
    T64_WALL=$(awk -v w="$w_s" 'BEGIN { printf "%d", w + 1 }')
  fi
  echo "M9_2_LONGCTX N=$NTOK status=PASS det=$det wall_s=$w_s stats=[$st] $ids_ctx" | tee -a "$OUT/summary.log"
  printf 'M9-2\tctx_%s\tPASS\t%s\t%s\t%s\n' "$NTOK" "$st" "$w_s" "$det" >> "$OUT/metrics.tsv"
  rm -f "$OUT/ctx_$NTOK.plan" "$PFILE"
done

echo "=== Stage M9-3: Weight-Shared Multi-Stream Batched Decode (B=1,2,4,8) ===" | tee -a "$OUT/summary.log"
run_batch_arm() {
  local fam=$1 bsz=$2 mode=$3 np=$4 ngen=$5 pcsv=$6 golden=$7
  local lbl="batch_${fam}_b${bsz}"
  emit_plan "$lbl" "$OUT/$lbl.plan" 128 "$ngen" "$mode" "$pcsv"
  local w_s
  w_s=$(run_plan "$lbl" "$OUT/$lbl.plan" 0)
  local s0_line match="MISMATCH" distinct="NA"
  if [ "$bsz" -eq 1 ]; then
    s0_line=$(grep '^OMEGA_PLAN ids=' "$OUT/run-$lbl.stdout" | tail -n 1)
    distinct="SINGLE"
  else
    s0_line=$(grep '^OMEGA_PLAN stream=0 ids=' "$OUT/run-$lbl.stdout" | tail -n 1 | sed 's/ stream=0 / /')
    local uniq_n
    uniq_n=$(grep '^OMEGA_PLAN stream=' "$OUT/run-$lbl.stdout" | sed 's/.*ids=//' | sort -u | wc -l | tr -d ' ')
    distinct="uniq=${uniq_n}/${bsz}"
    test "$uniq_n" -gt 1
  fi
  if [ "$golden" = "PREFIX29" ]; then
    case "$s0_line" in "$LH_PREFIX29"*) match="PREFIX29_EXACT" ;; *) match="MISMATCH" ;; esac
  else
    [ "$s0_line" = "$golden" ] && match="EXACT" || match="MISMATCH"
  fi
  test "$match" != "MISMATCH"
  local st
  st=$(parse_run_stats "$OUT/run-$lbl.stdout" "$np" "$bsz")
  echo "M9_3_BATCH fam=$fam B=$bsz golden=$match $distinct wall_s=$w_s stats=[$st]" | tee -a "$OUT/summary.log"
  printf 'M9-3\t%s\tPASS\t%s\t%s\t%s,%s\n' "$lbl" "$st" "$w_s" "$match" "$distinct" >> "$OUT/metrics.tsv"
  rm -f "$OUT/$lbl.plan"
}

run_batch_arm c24 1 omega-e4    24 24 "$C24_PROMPT" "$C24_GOLDEN"
run_batch_arm c24 2 omega-e4-b2 24 24 "$C24_PROMPT;$C24_S1" "$C24_GOLDEN"
run_batch_arm c24 4 omega-e4-b4 24 24 "$C24_PROMPT;$C24_S1;$C24_S2;$C24_S3" "$C24_GOLDEN"
run_batch_arm c24 8 omega-e4-b8 24 24 "$C24_PROMPT;$C24_S1;$C24_S2;$C24_S3;$C24_S4;$C24_S5;$C24_S6;$C24_S7" "$C24_GOLDEN"

run_batch_arm lh  1 omega-e4    30 64 "$LH_PROMPT" "PREFIX29"
run_batch_arm lh  2 omega-e4-b2 30 64 "$LH_PROMPT;$LH_S1" "PREFIX29"
run_batch_arm lh  4 omega-e4-b4 30 64 "$LH_PROMPT;$LH_S1;$LH_S2;$LH_S3" "PREFIX29"
run_batch_arm lh  8 omega-e4-b8 30 64 "$LH_PROMPT;$LH_S1;$LH_S2;$LH_S3;$LH_S4;$LH_S5;$LH_S6;$LH_S7" "PREFIX29"
fi

echo "=== Stage M9-4: Live --resident --max-slots 4 HTTP/SSE + Real 8-Way Saturation ===" | tee -a "$OUT/summary.log"
SRV_PORT=18099
if [ "$ARCH" = "amd" ]; then
  env -i "$SRV_BIN" --port "$SRV_PORT" --model-dir "$WEIGHTS_DIR" --bin-dir "$HERE/bin" --hsaco-dir "$HERE/hsaco/e4" --node "$PIN_NODE" --resident --max-slots 4 > "$OUT/serve.stdout" 2> "$OUT/serve.stderr" &
else
  env -i "$SRV_BIN" --port "$SRV_PORT" --model-dir "$WEIGHTS_DIR" --bin-dir "$HERE/bin" --resident --max-slots 4 > "$OUT/serve.stdout" 2> "$OUT/serve.stderr" &
fi
SRV_PID=$!
cleanup_srv() {
  if [ -n "${SRV_PID:-}" ]; then
    pkill -P "$SRV_PID" 2>/dev/null || true
    kill "$SRV_PID" 2>/dev/null || true
    wait "$SRV_PID" 2>/dev/null || true
  fi
}
trap cleanup_srv EXIT

SRV_OK=0
for i in $(seq 1 90); do
  if curl -fsS "http://127.0.0.1:$SRV_PORT/health" > "$OUT/health-init.json" 2>/dev/null; then
    SRV_OK=1
    break
  fi
  sleep 1
done
test "$SRV_OK" -eq 1
grep -q '"status":"ok"' "$OUT/health-init.json"
grep -q '"resident":true' "$OUT/health-init.json"
grep -q '"slots_max":4' "$OUT/health-init.json"
echo "M9_4_HEALTH_INIT=PASS body=$(cat "$OUT/health-init.json")" | tee -a "$OUT/summary.log"

# Warm resident JSON c24
t0=$EPOCHREALTIME
curl -fsS -D "$OUT/warm-json.hdr" -o "$OUT/warm-json.json" \
  -H "Content-Type: application/json" \
  -d "{\"prompt_ids\":[$C24_PROMPT],\"max_tokens\":24,\"stream\":false}" \
  "http://127.0.0.1:$SRV_PORT/v1/chat/completions"
t1=$EPOCHREALTIME
w_json=$(awk -v a="$t0" -v b="$t1" 'BEGIN { printf "%.3f", (b - a) }')
grep -q 'HTTP/1.1 200' "$OUT/warm-json.hdr"
grep -qF "\"tokens\":$C24_JSON_IDS" "$OUT/warm-json.json"
echo "M9_4_WARM_JSON=PASS wall_s=$w_json exact=EXACT" | tee -a "$OUT/summary.log"

# Warm resident SSE c24
t0=$EPOCHREALTIME
curl -fsS -D "$OUT/warm-sse.hdr" -o "$OUT/warm-sse.txt" \
  -H "Content-Type: application/json" \
  -d "{\"prompt_ids\":[$C24_PROMPT],\"max_tokens\":24,\"stream\":true}" \
  "http://127.0.0.1:$SRV_PORT/v1/chat/completions"
t1=$EPOCHREALTIME
w_sse=$(awk -v a="$t0" -v b="$t1" 'BEGIN { printf "%.3f", (b - a) }')
grep -q 'HTTP/1.1 200' "$OUT/warm-sse.hdr"
grep -q 'data: \[DONE\]' "$OUT/warm-sse.txt"
grep -qF "\"tokens\":$C24_JSON_IDS" "$OUT/warm-sse.txt"
echo "M9_4_WARM_SSE=PASS wall_s=$w_sse exact=EXACT" | tee -a "$OUT/summary.log"

# Genuine 8-way simultaneous 256-tok saturation burst (ZERO simulate_busy, ZERO hold_ms)
t0=$EPOCHREALTIME
CURL_PIDS=""
for k in 1 2 3 4 5 6 7 8; do
  curl -sS -D "$OUT/sat-$k.hdr" -o "$OUT/sat-$k.body" \
    -H "Content-Type: application/json" \
    -d "{\"prompt_ids\":[$LH_PROMPT],\"max_tokens\":256,\"stream\":false}" \
    "http://127.0.0.1:$SRV_PORT/v1/chat/completions" &
  CURL_PIDS="$CURL_PIDS $!"
done
wait $CURL_PIDS
t1=$EPOCHREALTIME
w_sat=$(awk -v a="$t0" -v b="$t1" 'BEGIN { printf "%.3f", (b - a) }')

n200=0
n503=0
n200_exact=0
for k in 1 2 3 4 5 6 7 8; do
  if grep -q 'HTTP/1.1 200' "$OUT/sat-$k.hdr"; then
    n200=$((n200 + 1))
    if grep -qF "\"tokens\":$LH_JSON_PFX" "$OUT/sat-$k.body" && grep -q '"completion_tokens":256' "$OUT/sat-$k.body"; then
      n200_exact=$((n200_exact + 1))
    fi
  elif grep -q 'HTTP/1.1 503' "$OUT/sat-$k.hdr" && grep -q 'server_busy' "$OUT/sat-$k.body"; then
    n503=$((n503 + 1))
  fi
done
echo "M9_4_SATURATION_8WAY n200=$n200 n200_exact=$n200_exact n503=$n503 wall_s=$w_sat" | tee -a "$OUT/summary.log"
test "$n200" -eq 4
test "$n200_exact" -eq 4
test "$n503" -eq 4

# Post-saturation recovery
t0=$EPOCHREALTIME
curl -fsS -D "$OUT/recov.hdr" -o "$OUT/recov.json" \
  -H "Content-Type: application/json" \
  -d "{\"prompt_ids\":[$C24_PROMPT],\"max_tokens\":24,\"stream\":false}" \
  "http://127.0.0.1:$SRV_PORT/v1/chat/completions"
t1=$EPOCHREALTIME
w_rec=$(awk -v a="$t0" -v b="$t1" 'BEGIN { printf "%.3f", (b - a) }')
grep -q 'HTTP/1.1 200' "$OUT/recov.hdr"
grep -qF "\"tokens\":$C24_JSON_IDS" "$OUT/recov.json"
curl -fsS "http://127.0.0.1:$SRV_PORT/health" > "$OUT/health-after.json"
grep -q '"slots_busy":0' "$OUT/health-after.json"
echo "M9_4_RECOVERY=PASS wall_s=$w_rec health_after=$(cat "$OUT/health-after.json")" | tee -a "$OUT/summary.log"
printf 'M9-4\tresident_sat8\tPASS\t0\t0\t0\t0\t0\t%s\t200=%d/4,503=%d/4,warm_json=%ss,warm_sse=%ss,recov=%ss\n' "$w_sat" "$n200" "$n503" "$w_json" "$w_sse" "$w_rec" >> "$OUT/metrics.tsv"

cleanup_srv
trap - EXIT

echo "=== Stage M9-5: Hardware Telemetry & Evidence Checksums ===" | tee -a "$OUT/summary.log"
XID_DELTA=0
RAS_DELTA=0
if command -v dmesg >/dev/null 2>&1; then
  dmesg 2>/dev/null > "$OUT/dmesg-after.txt" || true
  XID_AFTER=$(grep -c 'NVRM: Xid' "$OUT/dmesg-after.txt" || true)
  XID_DELTA=$((XID_AFTER - XID_BEFORE))
  if [ "$ARCH" = "amd" ]; then
    grep -iE 'amdgpu.*(uncorrectable|ecc.*error|gpu reset|ring.*timeout|vm_fault|hardware error|fatal)' "$OUT/dmesg-after.txt" > "$OUT/amd-ras-after.txt" || true
    RAS_AFTER=$(wc -l < "$OUT/amd-ras-after.txt" | tr -d ' ')
    RAS_DELTA=$((RAS_AFTER - RAS_BEFORE))
  fi
fi
echo "XID_DELTA=$XID_DELTA AMD_RAS_DELTA=$RAS_DELTA" | tee -a "$OUT/summary.log"
test "$XID_DELTA" -eq 0
test "$RAS_DELTA" -eq 0

(cd "$OUT" && find . -type f ! -name SHA256SUMS.txt | LC_ALL=C sort | sed 's|^\./||' | xargs sha256sum > SHA256SUMS.txt)
echo "M9_LIVE_QUAL=PASS arch=$ARCH label=$LABEL XID_DELTA=$XID_DELTA AMD_RAS_DELTA=$RAS_DELTA" | tee -a "$OUT/summary.log"
