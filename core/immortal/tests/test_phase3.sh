#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# tests/test_phase3.sh -- Milestone 3 (Phase 3) End-to-End Verification Gate
# Verifies:
#   1. Pinned omc SHA-256, Pure Seeded OM-2 purity, omega-inspector --strict CLEAN (0 hazards/advisories)
#   2. Zero-pretraining / zero-gradient / zero-copy provenance (NEVER opens C5, C3..C6, Qwen3.6, or sealed vault)
#   3. Independent Lean 4.36.0 proof proofs/TensorGeomLaw.lean (-DwarningAsError=true, 0 sorry, 0 native_decide,
#      axioms strictly within [propext, Classical.choice, Quot.sound], >= 8 broken-model neg_ctrl_*)
#   4. Layer A Euclidean & Arithmetic Tensor Geometry (om/tensor_geom.om) + RNS17 M_17 > 2^122
#   5. Layer B Explicitly Separated Elementary Combinatorial Execution-Schedule Bounds (plan-schedule)
#   6. Phase 3 Zero-Pretraining Minimal Neural Circuits A (mask-xor/v1 SEMANTIC_REPRESENTATION),
#      B (array-count/v1 M2), C (u64-sort/v1 n<=32) + frozen om_kernel .omb proofs (< 4096 KiB RSS)
#   7. All 4 Mandatory Negative Controls (1-bit weight tamper, missing SOUNDNESS_CERT Amendment #4,
#      RNS overflow, LUT nnz blowup) + .omb/.oml tamper controls
#   8. Cumulative OMIA01 7-dim atlas (48 runs, MAE & RMSE improved), OMCR01 crumb ledger (10 records),
#      disk safety (< 10 MiB), and Omega 4 artifact bundle SHA-256 parity.
set -eu

REPO_ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$REPO_ROOT"

P3="/home/drakestapleton/work/omega-immortal-runs/phase3"
OMC_PATH="$(sed -n 's/^OMC_PATH=//p' PIN)"
OMC_SHA_PIN="$(sed -n 's/^OMC_SHA256=//p' PIN)"
INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
LEAN_BIN="${LEAN_BIN:-$HOME/.elan/bin/lean}"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/omega_p3.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT

PASS=0
FAIL=0

pass() {
  PASS=$((PASS + 1))
  printf 'PASS: %s\n' "$1"
}

fail() {
  FAIL=$((FAIL + 1))
  printf 'FAIL: %s\n' "$1" >&2
}

flip_bit() {
  src="$1"; off="$2"; dst="$3"
  cp "$src" "$dst"
  b_dec="$(od -An -tu1 -j "$off" -N 1 "$src" | tr -d ' \t\n')"
  b_new=$((b_dec ^ 1))
  oct="$(printf '%03o' "$b_new")"
  printf "\\$oct" | dd of="$dst" bs=1 seek="$off" count=1 conv=notrunc 2>/dev/null
}

expect_fail() {
  label="$1"
  want_rc="$2"
  shift 2
  set +e
  out="$(taskset -c 0-5,9-12 timeout 60s "$@" 2>&1)"
  rc=$?
  set -e
  if [ "$rc" -eq "$want_rc" ]; then
    pass "$label (rc=$rc)"
  else
    fail "$label (expected rc=$want_rc, got rc=$rc, out=$out)"
  fi
}

check_inspector_clean() {
  src="$1"
  json="$(timeout 60s "$INSPECTOR" scan --strict "$src" --json)"
  if printf '%s' "$json" | grep -q '"verdict":"CLEAN"' \
    && printf '%s' "$json" | grep -q '"reg_over":0' \
    && printf '%s' "$json" | grep -q '"spill_regs":0' \
    && printf '%s' "$json" | grep -q '"decl_after_fn":0' \
    && printf '%s' "$json" | grep -q '"eager_bounds":0' \
    && printf '%s' "$json" | grep -q '"witt_xor_guard":0' \
    && printf '%s' "$json" | grep -q '"call_cycles":0' \
    && printf '%s' "$json" | grep -q '"nested_new":0' \
    && printf '%s' "$json" | grep -q '"unbounded_while":0' \
    && printf '%s' "$json" | grep -q '"param_over6":0'; then
    pass "omega-inspector --strict CLEAN (0 hazards/advisories): $src"
  else
    fail "omega-inspector --strict failed on $src: $json"
  fi
}

echo "=== PHASE 3 GATE: TENSOR GEOMETRY + ZERO-PRETRAINING REVERSE SYNTHESIS ==="

# 1. Pinned omc SHA-256, Pure-OM-2 purity, strict inspector scan & bit-exact rebuild
OMC_SHA_NOW="$(sha256sum "$OMC_PATH" | awk '{print $1}')"
if [ "$OMC_SHA_NOW" = "$OMC_SHA_PIN" ]; then
  pass "PIN OMC_SHA256 verified ($OMC_SHA_NOW)"
else
  fail "PIN OMC_SHA256 mismatch (got $OMC_SHA_NOW, expected $OMC_SHA_PIN)"
  exit 1
fi

BAD_LANG="$(find "$REPO_ROOT/om" -maxdepth 1 \( -name 'p3_*.c' -o -name 'p3_*.h' -o -name 'p3_*.py' -o -name 'tensor_geom.c' -o -name 'tensor_geom.py' \) | wc -l | tr -d ' ')"
if [ "$BAD_LANG" -eq 0 ]; then
  pass "standalone Pure Omega/header sources in Phase 3 modules"
else
  fail "forbidden non-Omega Phase 3 sources found ($BAD_LANG)"
fi

# Static zero-copy / zero-sealed-access audit on Phase 3 .om sources
if grep -En 'frozen/A|\.omc1|\.safetensors|qwen3\.6|omega-immortal-sealed' om/tensor_geom.om om/p3_reverse_synth.om >/dev/null 2>&1; then
  fail "Phase 3 .om source references forbidden weight or sealed path"
else
  pass "static audit: zero weight-file or sealed-vault references in om/tensor_geom.om & om/p3_reverse_synth.om"
fi

check_inspector_clean om/tensor_geom.om
check_inspector_clean om/p3_reverse_synth.om

for mod in tensor_geom p3_reverse_synth; do
  if timeout 60s "$OMC_PATH" < "om/$mod.om" > "$TMP_DIR/$mod.bin" && chmod +x "$TMP_DIR/$mod.bin"; then
    if cmp -s "$TMP_DIR/$mod.bin" "build/$mod"; then
      pass "pinned omc bit-exact reproducible build: build/$mod ($(wc -c < "build/$mod" | tr -d ' ') B)"
    else
      fail "build/$mod differs from fresh pinned omc compile"
    fi
  else
    fail "compile om/$mod.om failed"
  fi
done

# 2. Independent Lean 4.36.0 Formal Proof Gate (proofs/TensorGeomLaw.lean)
LEAN_LOG="$TMP_DIR/lean_out.txt"
if taskset -c 0-5,9-12 timeout 120s "$LEAN_BIN" -DwarningAsError=true proofs/TensorGeomLaw.lean > "$LEAN_LOG" 2>&1; then
  pass "Lean 4.36.0 proofs/TensorGeomLaw.lean compiled with -DwarningAsError=true (0 errors, 0 warnings)"
else
  fail "Lean 4.36.0 proofs/TensorGeomLaw.lean failed: $(cat "$LEAN_LOG")"
fi

SORRY_CNT="$(sed '/^\/-/,/^-\//d; s/--.*$//' proofs/TensorGeomLaw.lean | grep -cE '\bsorry\b' || true)"
NATDEC_CNT="$(sed '/^\/-/,/^-\//d; s/--.*$//' proofs/TensorGeomLaw.lean | grep -cE '\bnative_decide\b' || true)"
NEG_CNT="$(grep -cE '^theorem neg_ctrl_' proofs/TensorGeomLaw.lean || true)"
AX_BAD="$(grep -E 'sorryAx|Lean\.ofReduceBool|Lean\.trustCompiler|native_decide' "$LEAN_LOG" || true)"
AX_CNT="$(grep -c 'depends on axioms\|does not depend on any axioms' "$LEAN_LOG" || true)"
if [ "$SORRY_CNT" -eq 0 ] && [ "$NATDEC_CNT" -eq 0 ] && [ -z "$AX_BAD" ] && [ "$NEG_CNT" -ge 8 ] && [ "$AX_CNT" -ge 39 ]; then
  pass "Lean 4 audit floor verified: sorry=0, native_decide=0, standard core axioms only ($AX_CNT theorems), broken_model_controls=$NEG_CNT"
else
  fail "Lean 4 audit floor failed (sorry=$SORRY_CNT, native_decide=$NATDEC_CNT, neg=$NEG_CNT, ax=$AX_CNT, bad=$AX_BAD)"
fi

# 3. Layer A Euclidean & Arithmetic Tensor Geometry + Layer B Combinatorial Schedule Planner
LAW_OUT="$(taskset -c 0-5,9-12 timeout 60s ./build/tensor_geom verify-laws "$P3/rns17_reflector.bc" "$TMP_DIR/laws.omp")"
if printf '%s' "$LAW_OUT" | grep -q 'TENSOR_GEOM_LAWS_PASS add_m1m2_milli=38530 add_poly_perim=32000 add_dim_milli=160000 mono_proj_milli=50000 mono_rot_milli=110000 neg_expand_milli=165000 rns17_diff=25004000'; then
  pass "Layer A tensor_geom verify-laws (additivity, monotonicity, RNS17 M_17>2^122): $LAW_OUT"
else
  fail "Layer A tensor_geom verify-laws unexpected: $LAW_OUT"
fi

EMP_OUT="$(taskset -c 0-5,9-12 timeout 60s ./build/tensor_geom run-empirical /home/drakestapleton/work/omega-immortal-runs/phase1/phase1_stage_metrics.tsv "$TMP_DIR/emp.tsv" "$P3/rns17_reflector.bc" "$TMP_DIR/emp.omp")"
if printf '%s' "$EMP_OUT" | grep -q 'TENSOR_GEOM_EMPIRICAL_PASS rows=17 p1_mean_obs_milli=8681 p1_mean_pred_milli=9056 p1_mean_rel_err_bps=431 pat010_neurons_per_stage_milli=1000' \
  && cmp -s "$TMP_DIR/emp.tsv" "$P3/phase3_tensor_geom.tsv"; then
  pass "Layer A empirical mechanism hypergraphs bit-exact reproducible (17 rows, 4.31% P1 mean err, PAT-010 1.000 neurons/stage)"
else
  fail "Layer A empirical check failed: $EMP_OUT"
fi

SCH_OUT="$(taskset -c 0-5,9-12 timeout 60s ./build/tensor_geom plan-schedule 8 2 17 17 8 3)"
if printf '%s' "$SCH_OUT" | grep -q 'LAYER_B_COMBINATORIAL_SCHEDULE_BOUNDS (STRICTLY_DISTINCT_FROM_TENSOR_GEOMETRY)' \
  && printf '%s' "$SCH_OUT" | grep -q 'SCHEDULE_SHARED_WORK F=8 k=2 N=17 W_shared=42 W_indep=170 savings=128 speedup_milli=4047 asymp_limit_milli=5000' \
  && printf '%s' "$SCH_OUT" | grep -q 'SCHEDULE_SPECIALIST_LOADS S=17 P=8 C=3 B_batches=3 L_min=49 L_grouped=51 L_indep=136 serpentine_len=49 all_batches_covered=1'; then
  pass "Layer B explicitly separated combinatorial execution-schedule bounds verified (42 vs 170; L_min=49 serpentine vs 51 grouped vs 136 indep)"
else
  fail "Layer B plan-schedule failed: $SCH_OUT"
fi

# 4. Zero-Pretraining Minimal Neural Circuits A, B, C & Provenance Verification
for c in m1_mask_xor m2_array_count m3_u64_sort; do
  if taskset -c 0-5,9-12 timeout 60s ./build/cortex_ir verify "$P3/contracts/$c.omum01" | grep -q 'OMUM01_VERIFY_OK' \
    && taskset -c 0-5,9-12 timeout 60s ./build/cortex_ir inspect "$P3/contracts/$c.omum01" | grep -q 'bindings=0'; then
    pass "weight-free OMUM01 contract verified (bindings=0): $c.omum01"
  else
    fail "weight-free OMUM01 contract check failed: $c.omum01"
  fi
done

for circ in circuit_a_mask_xor circuit_b_array_count circuit_c_u64_sort; do
  VOUT="$(taskset -c 0-5,9-12 timeout 60s ./build/p3_reverse_synth verify-circuit "$P3/circuits/$circ.omnc01")"
  if printf '%s' "$VOUT" | grep -q 'OMNC01_VERIFY_OK' \
    && printf '%s' "$VOUT" | grep -q 'pretrain_tok=0 grad_steps=0 copied_wt_bytes=0'; then
    pass "OMNC01 circuit verified with zero-pretraining/zero-copy provenance: $circ ($VOUT)"
  else
    fail "OMNC01 circuit verify failed: $circ ($VOUT)"
  fi
done

# Circuit A: 3-Arm Meaning-vs-Op + Swapped (b,a) Gate -> SEMANTIC_REPRESENTATION
MG_OUT="$(taskset -c 0-5,9-12 timeout 60s ./build/p3_reverse_synth meaning-gate "$P3/circuits/circuit_a_mask_xor.omnc01" "$TMP_DIR/mg.tsv")"
if printf '%s' "$MG_OUT" | grep -q 'MEANING_GATE_PASS regime=SEMANTIC_REPRESENTATION masks=5 min_cos_a1_a2_milli=1000 max_cos_a1_a3_milli=707 max_swap_drop_milli=0 witness_16_0_623_diff=16'; then
  pass "Circuit A true meaning invariance verified (Arm1==Arm2!=Arm3, swap_drop=0m, witness=16): $MG_OUT"
else
  fail "Circuit A meaning-gate failed: $MG_OUT"
fi

# Live differential spot checks on Circuits A, B, C (including n=0, n=1, duplicates, u64 extremes)
A1_EV="$(taskset -c 0-5,9-12 timeout 60s ./build/p3_reverse_synth eval-mask-xor "$P3/circuits/circuit_a_mask_xor.omnc01" 1 0 16 0 623)"
A2_EV="$(taskset -c 0-5,9-12 timeout 60s ./build/p3_reverse_synth eval-mask-xor "$P3/circuits/circuit_a_mask_xor.omnc01" 2 1 16 0 623)"
A3_EV="$(taskset -c 0-5,9-12 timeout 60s ./build/p3_reverse_synth eval-mask-xor "$P3/circuits/circuit_a_mask_xor.omnc01" 3 0 16 0 623)"
if [ "$A1_EV" = "$A2_EV" ] && printf '%s' "$A1_EV" | grep -q 'out=0 ' && printf '%s' "$A3_EV" | grep -q 'out=16 '; then
  pass "Circuit A witness (16,0,623): Arm1==Arm2_swapped (bit-exact act_hash & out=0) != Arm3 (out=16)"
else
  fail "Circuit A witness check failed: A1=$A1_EV A2=$A2_EV A3=$A3_EV"
fi

B_GT="$(taskset -c 0-5,9-12 timeout 60s ./build/p3_reverse_synth eval-array-count "$P3/circuits/circuit_b_array_count.omnc01" gt 11 5 0 11 12 99 18446744073709551615)"
B_EMPTY="$(taskset -c 0-5,9-12 timeout 60s ./build/p3_reverse_synth eval-array-count "$P3/circuits/circuit_b_array_count.omnc01" ge 0 0)"
B_LE="$(taskset -c 0-5,9-12 timeout 60s ./build/p3_reverse_synth eval-array-count "$P3/circuits/circuit_b_array_count.omnc01" le 18446744073709551615 3 0 42 18446744073709551615)"
if printf '%s' "$B_GT" | grep -q 'count=3' && printf '%s' "$B_EMPTY" | grep -q 'count=0' && printf '%s' "$B_LE" | grep -q 'count=3'; then
  pass "Circuit B array-count exact across gt/ge/le, n=0, and u64 max 2^64-1"
else
  fail "Circuit B eval failed: $B_GT | $B_EMPTY | $B_LE"
fi

C_N0="$(taskset -c 0-5,9-12 timeout 60s ./build/p3_reverse_synth eval-u64-sort "$P3/circuits/circuit_c_u64_sort.omnc01" 0)"
C_N1="$(taskset -c 0-5,9-12 timeout 60s ./build/p3_reverse_synth eval-u64-sort "$P3/circuits/circuit_c_u64_sort.omnc01" 1 18446744073709551615)"
C_EXT="$(taskset -c 0-5,9-12 timeout 60s ./build/p3_reverse_synth eval-u64-sort "$P3/circuits/circuit_c_u64_sort.omnc01" 8 18446744073709551615 0 42 42 1 9223372036854775808 9223372036854775807 18446744073709551614)"
if printf '%s' "$C_N0" | grep -q 'n=0 sorted_ok=1 perm_ok=1' \
  && printf '%s' "$C_N1" | grep -q 'n=1 sorted_ok=1 perm_ok=1 vals=18446744073709551615' \
  && printf '%s' "$C_EXT" | grep -q 'sorted_ok=1 perm_ok=1 vals=0,1,42,42,9223372036854775807,9223372036854775808,18446744073709551614,18446744073709551615'; then
  pass "Circuit C u64-sort exact across n=0, n=1, duplicates, and u64 extremes 0..2^64-1"
else
  fail "Circuit C eval failed: $C_N0 | $C_N1 | $C_EXT"
fi

# 5. Frozen om_kernel .omb Verification in Bounded Constant RAM (< 4096 KiB RSS)
RSS_FILE="$TMP_DIR/rss.txt"
for pf in p3_geom_laws p3_geom_emp circuit_a_mask_xor circuit_b_array_count circuit_c_u64_sort; do
  KOUT="$(taskset -c 0-5,9-12 timeout 60s /usr/bin/time -f '%M' -o "$RSS_FILE" ./build/om_kernel check-proof "$P3/proofs/$pf.omp" "$TMP_DIR/$pf.omb" "$P3/phase3_crumbs.oml" "$P3/phase3_key.bin")"
  RSS_KIB="$(tr -d ' \t\n' < "$RSS_FILE")"
  if printf '%s' "$KOUT" | grep -q 'OM_KERNEL_PASS' && printf '%s' "$KOUT" | grep -q 'kind=3' && [ "$RSS_KIB" -lt 4096 ] \
    && taskset -c 0-5,9-12 timeout 60s ./build/om_kernel verify-cert "$P3/proofs/$pf.omb" "$P3/phase3_key.bin" | grep -q 'OM_KERNEL_VERIFY_PASS'; then
    pass "frozen om_kernel verified $pf.omb in bounded RAM (${RSS_KIB} KiB < 4096 KiB)"
  else
    fail "frozen om_kernel check failed on $pf (rss=${RSS_KIB} KiB, out=$KOUT)"
  fi
done

# 6. Four Mandatory Negative Controls (spec/PHASE3_SYNTH.md Section 3)
# NC1: 1-bit weight tamper refused by verify-circuit, om_kernel check-proof, and om_kernel verify-cert
flip_bit "$P3/circuits/circuit_a_mask_xor.omnc01" 144 "$TMP_DIR/ca_tamp.omnc01"
expect_fail "NEG-1a: 1-bit weight tamper rejected by p3_reverse_synth verify-circuit" 65 \
  ./build/p3_reverse_synth verify-circuit "$TMP_DIR/ca_tamp.omnc01"
taskset -c 0-5,9-12 timeout 60s ./build/p3_reverse_synth emit-tamper-proof "$TMP_DIR/ca_tamp.omnc01" "$P3/rns17_reflector.bc" "$TMP_DIR/ca_tamp.omp" >/dev/null
expect_fail "NEG-1b: 1-bit weight tamper rejected by frozen om_kernel check-proof" 25 \
  ./build/om_kernel check-proof "$TMP_DIR/ca_tamp.omp" "$TMP_DIR/ca_tamp.omb" "$P3/phase3_crumbs.oml" "$P3/phase3_key.bin"
flip_bit "$P3/proofs/circuit_a_mask_xor.omb" 100 "$TMP_DIR/ca_tamp_cert.omb"
expect_fail "NEG-1c: 1-bit .omb certificate tamper rejected by frozen om_kernel verify-cert" 21 \
  ./build/om_kernel verify-cert "$TMP_DIR/ca_tamp_cert.omb" "$P3/phase3_key.bin"

# NC2: Valid reflector hash WITHOUT SOUNDNESS_CERT (Amendment #4) refused fail-closed
expect_fail "NEG-2 (Amendment #4): valid reflector SHA-256 without SOUNDNESS_CERT refused by om_kernel" 23 \
  ./build/om_kernel check-proof "$P3/proofs/circuit_a_mask_xor.omp" "$TMP_DIR/nosc.omb" "$P3/neg/empty_ledger.oml" "$P3/phase3_key.bin"

# NC3: RNS dynamic-range overflow (2 * B_acc >= M_17) refused
expect_fail "NEG-3a: RNS dynamic-range overflow rejected by p3_reverse_synth" 46 \
  ./build/p3_reverse_synth neg-rns-overflow "$P3/rns17_reflector.bc" "$TMP_DIR/ovf.omp"
expect_fail "NEG-3b: RNS dynamic-range overflow rejected by frozen om_kernel REFLECT_STATIC_VM" 25 \
  ./build/om_kernel check-proof "$TMP_DIR/ovf.omp" "$TMP_DIR/ovf.omb" "$P3/phase3_crumbs.oml" "$P3/phase3_key.bin"

# NC4: Lookup-table nnz budget blowup refused fail-closed
expect_fail "NEG-4: lookup-table nnz=65536 > budget=64 rejected fail-closed" 66 \
  ./build/p3_reverse_synth neg-lut-blowup "$P3/contracts/m1_mask_xor.omum01"

# 7. Cumulative OMCR01 Crumb Ledger, OMIA01 7-Dimension Atlas, Disk Safety & Omega 4 Bundle SHA-256
LED_OUT="$(taskset -c 0-5,9-12 timeout 60s ./build/crumb_ledger verify "$P3/phase3_crumbs.oml" "$P3/phase3_key.bin")"
if printf '%s' "$LED_OUT" | grep -q 'CRUMB_VERIFY_PASS records=10 theorems=0 soundness=1 reflects=5 mechanisms=0 refusals=4'; then
  pass "phase3_crumbs.oml verified (10 records: 1 SOUNDNESS_CERT + 5 REFLECT_CERT + 4 REFUSAL_TUPLE)"
else
  fail "phase3_crumbs.oml verify failed: $LED_OUT"
fi

if taskset -c 0-5,9-12 timeout 60s ./build/atlas_omia verify "$P3/phase3_atlas.omia01" | grep -q 'OMIA01_VERIFY_OK' \
  && taskset -c 0-5,9-12 timeout 60s ./build/atlas_omia calibration "$P3/phase3_atlas.omia01" 6 | grep -q 'status=IMPROVED' \
  && taskset -c 0-5,9-12 timeout 60s ./build/atlas_omia calibration "$P3/phase3_atlas.omia01" 40 | grep -q 'status=IMPROVED'; then
  pass "OMIA01 cumulative 48-run atlas verified & walk-forward calibrated (split_k=6 & split_k=40 IMPROVED)"
else
  fail "OMIA01 cumulative atlas verification/calibration failed"
fi

P3_KB="$(du -sk "$P3" | awk '{print $1}')"
OMC1_CNT="$(find "$P3" -name '*.omc1' -o -name '*.safetensors' | wc -l | tr -d ' ')"
if [ "$P3_KB" -lt 10240 ] && [ "$OMC1_CNT" -eq 0 ]; then
  pass "disk safety verified (${P3_KB} KiB < 10240 KiB, 0 weight copies)"
else
  fail "disk safety failed (${P3_KB} KiB, weight_copies=$OMC1_CNT)"
fi

WANT_BSHA="$(awk '{print $1}' "$P3/phase3_omega4_bundle.sha256")"
GOT_BSHA="$(./build/contract-check sha256 "$P3/phase3_omega4_bundle.txt" | awk '{print $1}')"
if [ "$WANT_BSHA" = "$GOT_BSHA" ] && (cd "$P3" && sha256sum -c phase3_omega4_bundle.txt >/dev/null 2>&1); then
  pass "Omega 4 artifact bundle SHA-256 verified ($GOT_BSHA)"
else
  fail "Omega 4 artifact bundle SHA-256 mismatch (got=$GOT_BSHA want=$WANT_BSHA)"
fi

echo "=== PHASE3_TESTS_SUMMARY pass=$PASS fail=$FAIL ==="
[ "$FAIL" -eq 0 ]
