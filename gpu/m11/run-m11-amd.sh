#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/m11/run-m11-amd.sh: Remote MI325X 256GB M11 qualification (Arm 1: 35B-A3B, Arm 2: 122B-A10B).
set -eu

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
OUT="$HERE/results"
mkdir -p "$OUT"

C24_PROMPT="248045,846,198,7734,264,351,709,421,4523,279,7875,314,1330,52883,13,248046,198,248045,74455,198,248068,271,248069,271"
LH_PROMPT="248045,846,198,7734,264,11346,8627,883,279,3712,314,324,21204,19154,11,494,13437,2942,310,3242,13,248046,198,248045,74455,198,248068,271,248069,271"

HSACO_LIST=""
for k in addnorm_h argmax_final argmax_part attn256_gate_h attn256_merge_h \
         attn256_part_h attn256_prep_h bf16gemv_e3 embed_h_step fp8gemv_b128f_e3 \
         gdnconv4_h_step gdnparams_h gdnqknorm_h gdnrmsgate_h gdnstate_h_step \
         moe_down_accum_9 moe_gate_up_silu_9 moe_router_top8_256 rmsnorm_h step_advance; do
  HSACO_LIST="$HSACO_LIST $HERE/hsaco/$k.hsaco"
done

pack_results() {
  tar -czf /tmp/omega-results.tar.gz -C "$OUT" .
}
trap pack_results EXIT

echo "=== 0. Telemetry & KFD node discovery ===" | tee "$OUT/summary.log"
amd-smi static > "$OUT/amd-smi.txt" 2>&1 || rocm-smi > "$OUT/amd-smi.txt" 2>&1 || true
"$HERE/bin/launch_amd_moe" discover > "$OUT/discover.log" 2>&1
cat "$OUT/discover.log"
PIN_NODE=$(grep -oE 'node=[0-9]+' "$OUT/discover.log" | head -n 1 | cut -d= -f2)
test -n "$PIN_NODE"
echo "PIN_NODE=$PIN_NODE" | tee -a "$OUT/summary.log"
RAS0=$(dmesg 2>/dev/null | grep -ciE 'amdgpu.*(RAS|ECC|uncorrectable|ring.*timeout|GPU reset)' || true)
echo "RAS_BEFORE=$RAS0" | tee -a "$OUT/summary.log"

run_model_arm() {
  TAG="$1"
  REPO="$2"
  REV="$3"
  WDIR="/tmp/weights-$TAG"
  AOUT="$OUT/$TAG"
  mkdir -p "$WDIR" "$AOUT"
  BASE_URL="https://huggingface.co/$REPO/resolve/$REV"
  echo "=== ARM $TAG: $REPO @ $REV ===" | tee -a "$OUT/summary.log"
  for f in config.json tokenizer.json model.safetensors.index.json; do
    curl -fsSL "$BASE_URL/$f" -o "$WDIR/$f"
  done
  python3 -c '
import json
idx = json.load(open("'"$WDIR"'/model.safetensors.index.json"))
files = sorted({v for k, v in idx["weight_map"].items()
                if (k == "lm_head.weight" or k.startswith("model.language_model.")) and ".mtp." not in k})
for fn in files:
    print(fn)
' > "$AOUT/shards.txt"
  SCNT=$(wc -l < "$AOUT/shards.txt")
  echo "TEXT_SHARDS_$TAG=$SCNT" | tee -a "$OUT/summary.log"
  xargs -P 8 -I {} sh -c "curl -fsSL '$BASE_URL/{}' -o '$WDIR/{}'" < "$AOUT/shards.txt"
  SHARDS=$(awk -v d="$WDIR" '{printf "%s/%s ", d, $0}' "$AOUT/shards.txt")

  "$HERE/bin/emit_plan_moe" "$WDIR" "$AOUT/c24.plan" 128 64 "$C24_PROMPT" | tee "$AOUT/emit-c24.log"
  "$HERE/bin/emit_plan_moe" "$WDIR" "$AOUT/lh.plan" 384 256 "$LH_PROMPT" | tee "$AOUT/emit-lh.log"

  env -i OMEGA_KFD_NODE="$PIN_NODE" "$HERE/bin/launch_amd_moe" plan3 "$AOUT/c24.plan" $HSACO_LIST $SHARDS 120000000000 > "$AOUT/c24-rep1.log" 2>&1
  env -i OMEGA_KFD_NODE="$PIN_NODE" "$HERE/bin/launch_amd_moe" plan3 "$AOUT/c24.plan" $HSACO_LIST $SHARDS 120000000000 > "$AOUT/c24-rep2.log" 2>&1
  IDS1=$(grep '^OMEGA_PLAN ids=' "$AOUT/c24-rep1.log" | tail -n 1)
  IDS2=$(grep '^OMEGA_PLAN ids=' "$AOUT/c24-rep2.log" | tail -n 1)
  echo "${TAG}_C24_REP1=$IDS1" | tee -a "$OUT/summary.log"
  echo "${TAG}_C24_REP2=$IDS2" | tee -a "$OUT/summary.log"
  test -n "$IDS1"
  test "$IDS1" = "$IDS2"
  echo "M11_AMD_${TAG}_REPEAT_EXACT=PASS" | tee -a "$OUT/summary.log"

  env -i OMEGA_KFD_NODE="$PIN_NODE" "$HERE/bin/launch_amd_moe" plan3 "$AOUT/lh.plan" $HSACO_LIST $SHARDS 120000000000 > "$AOUT/lh.log" 2>&1
  IDSLH=$(grep '^OMEGA_PLAN ids=' "$AOUT/lh.log" | tail -n 1)
  echo "${TAG}_LH_IDS=$IDSLH" | tee -a "$OUT/summary.log"

  python3 -c '
import json, re
t = json.load(open("'"$WDIR"'/tokenizer.json"))
v = {idx: tok for tok, idx in t["model"]["vocab"].items()}
for tok in t.get("added_tokens", []): v[tok["id"]] = tok["content"]
def dec(logp):
    txt = open(logp).read()
    m = re.search(r"OMEGA_PLAN ids=\[([0-9,]+)\]", txt)
    ids = [int(x) for x in m.group(1).split(",")]
    ns = [int(x) for x in re.findall(r"step=\d+.*?ns=(\d+)", txt)]
    if not ns:
        ns = [int(x)*1000 for x in re.findall(r"us=(\d+)", txt) if int(x) > 0]
    tps = (len(ns) * 1e9 / sum(ns)) if ns else 0.0
    ms = (sum(ns)/max(len(ns),1)/1e6) if ns else 0.0
    s = "".join(v.get(i, f"<{i}>") for i in ids).replace("Ġ", " ").replace("Ċ", "\n")
    return len(ids), tps, ms, s
for ptag, p in [("c24", "'"$AOUT"'/c24-rep1.log"), ("lh", "'"$AOUT"'/lh.log")]:
    n, tps, ms, s = dec(p)
    print(f"DECODE_'"$TAG"'_{ptag}: n={n} tok_s={tps:.2f} ms_tok={ms:.2f}")
    open(f"'"$AOUT"'/decoded-{ptag}.txt", "w").write(s + "\n")
    print(f"--- '"$TAG"' {ptag} preview ---\n{s[:400]}\n")
' | tee -a "$OUT/summary.log"

  cp "$AOUT/c24.plan" "$AOUT/bad.plan"
  printf '\377' | dd of="$AOUT/bad.plan" bs=1 seek=0 count=1 conv=notrunc status=none
  set +e
  env -i OMEGA_KFD_NODE="$PIN_NODE" "$HERE/bin/launch_amd_moe" plan3 "$AOUT/bad.plan" $HSACO_LIST $SHARDS 120000000000 > "$AOUT/neg-bad-plan.log" 2>&1
  RC_BAD=$?
  set -e
  echo "${TAG}_BAD_PLAN_RC=$RC_BAD" | tee -a "$OUT/summary.log"
  test "$RC_BAD" -eq 64
  rm -f "$AOUT/bad.plan" "$AOUT/c24.plan" "$AOUT/lh.plan"
  rm -rf "$WDIR"
}

run_model_arm "35b" "Qwen/Qwen3.6-35B-A3B-FP8" "c653bba46dfa06e9658dcc0b0dc87fe4685f14a2"
run_model_arm "122b" "Qwen/Qwen3.5-122B-A10B-FP8" "a099dee70ccfcd8d5dda56aaa0b60cb8ecadabc9"

RAS1=$(dmesg 2>/dev/null | grep -ciE 'amdgpu.*(RAS|ECC|uncorrectable|ring.*timeout|GPU reset)' || true)
AMD_RAS_DELTA=$((RAS1 - RAS0))
echo "RAS_AFTER=$RAS1 AMD_RAS_DELTA=$AMD_RAS_DELTA" | tee -a "$OUT/summary.log"
test "$AMD_RAS_DELTA" -eq 0
echo "M11_AMD_MI325X_35B_122B=PASS" | tee -a "$OUT/summary.log"
