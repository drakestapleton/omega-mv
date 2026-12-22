#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/m11/run-m11-nv.sh: Remote H200 141GB M11 qualification (20/20 ktest + Qwen3.6-35B-A3B-FP8).
set -eu

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
OUT="$HERE/results"
WDIR="/tmp/weights-35b"
mkdir -p "$OUT" "$WDIR"

C24_PROMPT="248045,846,198,7734,264,351,709,421,4523,279,7875,314,1330,52883,13,248046,198,248045,74455,198,248068,271,248069,271"
LH_PROMPT="248045,846,198,7734,264,11346,8627,883,279,3712,314,324,21204,19154,11,494,13437,2942,310,3242,13,248046,198,248045,74455,198,248068,271,248069,271"

REPO="Qwen/Qwen3.6-35B-A3B-FP8"
REV="c653bba46dfa06e9658dcc0b0dc87fe4685f14a2"
BASE_URL="https://huggingface.co/$REPO/resolve/$REV"

pack_results() {
  tar -czf /tmp/omega-results.tar.gz -C "$OUT" .
}
trap pack_results EXIT

echo "=== 0. Telemetry baseline ===" | tee "$OUT/summary.log"
nvidia-smi > "$OUT/nvidia-smi.txt" 2>&1 || true
XID0=$(dmesg 2>/dev/null | grep -ci 'NVRM: Xid' || true)
echo "XID_BEFORE=$XID0" | tee -a "$OUT/summary.log"

echo "=== 1. Hopper SM90 MoE 20/20 Kernel Unit Tests ===" | tee -a "$OUT/summary.log"
"$HERE/bin/launch_nv_moe" --kernel-test > "$OUT/ktest.log" 2>&1
cat "$OUT/ktest.log"
grep -q "KTEST_SUMMARY=PASS passed=20/20" "$OUT/ktest.log"
echo "M11_NV_KTEST=PASS passed=20/20" | tee -a "$OUT/summary.log"

echo "=== 2. Download Qwen3.6-35B-A3B-FP8 text shards ===" | tee -a "$OUT/summary.log"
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
' > "$OUT/shards_35b.txt"
SHARD_CNT=$(wc -l < "$OUT/shards_35b.txt")
echo "TEXT_SHARDS_35B=$SHARD_CNT" | tee -a "$OUT/summary.log"
xargs -P 8 -I {} sh -c "curl -fsSL '$BASE_URL/{}' -o '$WDIR/{}'" < "$OUT/shards_35b.txt"
SHARDS=$(awk -v d="$WDIR" '{printf "%s/%s ", d, $0}' "$OUT/shards_35b.txt")

echo "=== 3. Emit OMPLAN04 plans (c24 64-gen, lh 256-gen) ===" | tee -a "$OUT/summary.log"
"$HERE/bin/emit_plan_moe" "$WDIR" "$OUT/c24.plan" 128 64 "$C24_PROMPT" | tee "$OUT/emit-c24.log"
"$HERE/bin/emit_plan_moe" "$WDIR" "$OUT/lh.plan" 384 256 "$LH_PROMPT" | tee "$OUT/emit-lh.log"

echo "=== 4. Run c24 x2 determinism ===" | tee -a "$OUT/summary.log"
"$HERE/bin/launch_nv_moe" plan "$OUT/c24.plan" $SHARDS 120000000000 > "$OUT/c24-rep1.log" 2>&1
"$HERE/bin/launch_nv_moe" plan "$OUT/c24.plan" $SHARDS 120000000000 > "$OUT/c24-rep2.log" 2>&1
IDS1=$(grep '^OMEGA_PLAN ids=' "$OUT/c24-rep1.log" | tail -n 1)
IDS2=$(grep '^OMEGA_PLAN ids=' "$OUT/c24-rep2.log" | tail -n 1)
echo "C24_REP1=$IDS1" | tee -a "$OUT/summary.log"
echo "C24_REP2=$IDS2" | tee -a "$OUT/summary.log"
test -n "$IDS1"
test "$IDS1" = "$IDS2"
echo "M11_NV_35B_REPEAT_EXACT=PASS" | tee -a "$OUT/summary.log"

echo "=== 5. Run lh 256-gen ===" | tee -a "$OUT/summary.log"
"$HERE/bin/launch_nv_moe" plan "$OUT/lh.plan" $SHARDS 120000000000 > "$OUT/lh.log" 2>&1
IDSLH=$(grep '^OMEGA_PLAN ids=' "$OUT/lh.log" | tail -n 1)
echo "LH_IDS=$IDSLH" | tee -a "$OUT/summary.log"

echo "=== 6. Decode outputs & compute tok/s ===" | tee -a "$OUT/summary.log"
python3 -c '
import json, re
t = json.load(open("'"$WDIR"'/tokenizer.json"))
v = {idx: tok for tok, idx in t["model"]["vocab"].items()}
for tok in t.get("added_tokens", []): v[tok["id"]] = tok["content"]
def dec(logp):
    txt = open(logp).read()
    m = re.search(r"OMEGA_PLAN ids=\[([0-9,]+)\]", txt)
    ids = [int(x) for x in m.group(1).split(",")]
    us = [int(x) for x in re.findall(r"OMEGA_STEP step=\d+ tok=\d+ us=(\d+)", txt) if int(x) > 0]
    tps = (len(us) * 1e6 / sum(us)) if us else 0.0
    s = "".join(v.get(i, f"<{i}>") for i in ids).replace("Ġ", " ").replace("Ċ", "\n")
    return len(ids), tps, sum(us)/max(len(us),1)/1000.0, s
for tag, p in [("c24", "'"$OUT"'/c24-rep1.log"), ("lh", "'"$OUT"'/lh.log")]:
    n, tps, ms, s = dec(p)
    print(f"DECODE_{tag}: n={n} tok_s={tps:.2f} ms_tok={ms:.2f}")
    open(f"'"$OUT"'/decoded-{tag}.txt", "w").write(s + "\n")
    print(f"--- {tag} preview ---\n{s[:400]}\n")
' | tee -a "$OUT/summary.log"

echo "=== 7. Negative control: corrupted OMPLAN04 -> rc=64 ===" | tee -a "$OUT/summary.log"
cp "$OUT/c24.plan" "$OUT/bad.plan"
printf '\377' | dd of="$OUT/bad.plan" bs=1 seek=0 count=1 conv=notrunc status=none
set +e
"$HERE/bin/launch_nv_moe" plan "$OUT/bad.plan" $SHARDS 120000000000 > "$OUT/neg-bad-plan.log" 2>&1
RC_BAD=$?
set -e
rm -f "$OUT/bad.plan" "$OUT/c24.plan" "$OUT/lh.plan"
echo "BAD_PLAN_RC=$RC_BAD" | tee -a "$OUT/summary.log"
test "$RC_BAD" -eq 64

XID1=$(dmesg 2>/dev/null | grep -ci 'NVRM: Xid' || true)
XID_DELTA=$((XID1 - XID0))
echo "XID_AFTER=$XID1 XID_DELTA=$XID_DELTA" | tee -a "$OUT/summary.log"
test "$XID_DELTA" -eq 0
echo "M11_NV_H200_35B=PASS" | tee -a "$OUT/summary.log"
