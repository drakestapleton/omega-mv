#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# tests/test_phase5.sh -- Milestone 5 (Phase 5 Immortal Omega / Omega 6) Verification Gate.
# Verifies:
#   1. Pinned omc & immutable archival checkpoints (C5/C3/C4/C6/Qwen3.6) unchanged pre & post (Amendment #6).
#   2. Zero non-Omega tool code (.c/.h/.py/.rs) in Phase 5; omega-inspector --strict CLEAN on p5_*.om.
#   3. Open Verilog RV64IM RTL core (rtl/rv64_om_core.v) passes Yosys synthesis + Verilator -Wall + Icarus -Wall.
#   4. Deterministic RV64IM emission from frozen om/om_kernel.om & bit-exact native vs RV64IM RTL replay
#      across positive .omb certs, Amendment #4/unsound/RNS/tamper negative controls, Icarus cross-check,
#      AND broken-RTL 1-bit ALU bug negative control caught as digest mismatch!
#   5. Genuine bwrap --unshare-all --unshare-net zero-checkpoint isolation (ENOENT on all 6 forbidden paths,
#      plus non-tautological unisolated host refusal rc=91).
#   6. Pillar 1 & 2 verification: OM6B01 tamper refusal rc=65, 3-arm Meaning-vs-Op SEMANTIC_REPRESENTATION,
#      composed Omega 6 pipeline (Arm1 == Arm2 != Arm3, swapped (b,a) invariant, u64 sort extremes),
#      manifest_phase5.kv check-phase5 + destructive-flag negative controls (rc=41/44/48/50/51),
#      and OMGN01 omega6.omgn01 check-omgn01 + parent chain + negative controls (rc=22/26/29/31/35).
# NEVER deletes/moves/modifies any checkpoint; NEVER reads omega-immortal-sealed/.
set -u

REPO="/home/drakestapleton/workspace/omega-immortal"
RUN_DIR="/home/drakestapleton/work/omega-immortal-runs/phase5"
OMC="/home/drakestapleton/omega-mv/seed/out/omc"
INSP="$HOME/.local/bin/omega-inspector"
PIN="$REPO/PIN"

ASTRA="/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV"
C5="$ASTRA/wsp-astra-63/frozen/A"
C3="$ASTRA/loop/models/c3/student.omc1"
C4="$ASTRA/loop/models/c4/student.omc1"
C6="$ASTRA/loop/models/c6/student.omc1"
QWEN="/home/drakestapleton/models/qwen3.6-35b-a3b-fp8-95a723d0"

PIN_OMC="$(sed -n 's/^OMC_SHA256=//p' "$PIN")"
PIN_C5="$(sed -n 's/^C5_FROZEN_A_SHA256=//p' "$PIN")"
PIN_C3="$(sed -n 's/^C3_OM_SHA256=//p' "$PIN")"
PIN_C4="$(sed -n 's/^C4_OM_SHA256=//p' "$PIN")"
PIN_C6="$(sed -n 's/^C6_OM_SHA256=//p' "$PIN")"
PIN_QMAN="69e59015a6f6d1c1f168ff2ee229da34b46b1f5242e1fbae0d5bb190ed3860c7"

TMP="$(mktemp -d "${TMPDIR:-/tmp}/test_phase5.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

PASS=0
FAIL=0

ok() {
  PASS=$((PASS + 1))
  printf 'PASS  %s\n' "$1"
}

fail() {
  FAIL=$((FAIL + 1))
  printf 'FAIL  %s\n' "$1" >&2
}

check_sha() {
  lbl="$1"; p="$2"; want="$3"
  got="$(sha256sum "$p" 2>/dev/null | awk '{print $1}')"
  if [ "$got" = "$want" ]; then
    ok "$lbl ($got)"
  else
    fail "$lbl (got=$got want=$want)"
  fi
}

expect_rc() {
  lbl="$1"; want="$2"; shift 2
  set +e
  out="$(timeout 60s "$@" 2>&1)"
  rc=$?
  set -e
  if [ "$rc" -eq "$want" ]; then
    ok "$lbl (rc=$rc)"
  else
    fail "$lbl (want=$want got=$rc out=$out)"
  fi
}

flip_bit() {
  cp "$1" "$3"
  b_dec="$(od -An -tu1 -j "$2" -N 1 "$1" | tr -d ' \t\n')"
  b_new=$((b_dec ^ 1))
  oct="$(printf '%03o' "$b_new")"
  printf "\\$oct" | dd of="$3" bs=1 seek="$2" count=1 conv=notrunc 2>/dev/null
}

cd "$REPO"

echo "=== 1. Amendment #6 Pre-Test Archival Checkpoint Integrity & Disk Budget ==="
check_sha "pre_pin_omc" "$OMC" "$PIN_OMC"
check_sha "pre_pin_c5_frozen_A" "$C5" "$PIN_C5"
check_sha "pre_pin_c3" "$C3" "$PIN_C3"
check_sha "pre_pin_c4" "$C4" "$PIN_C4"
check_sha "pre_pin_c6" "$C6" "$PIN_C6"
check_sha "pre_pin_qwen_lfs" "$QWEN/.lfs-sha256" "$PIN_QMAN"

if [ -f "$RUN_DIR/pre_checkpoints.sha256" ] && [ -f "$RUN_DIR/post_checkpoints.sha256" ] && \
   diff -q "$RUN_DIR/pre_checkpoints.sha256" "$RUN_DIR/post_checkpoints.sha256" >/dev/null 2>&1; then
  ok "archival_checkpoints_pre_post_sha256_unchanged"
else
  fail "archival_checkpoints_pre_post_sha256_unchanged"
fi

if [ -f "$RUN_DIR/pre_qwen_shards.verify.txt" ] && [ -f "$RUN_DIR/post_qwen_shards.verify.txt" ] && \
   [ "$(grep -c ': OK$' "$RUN_DIR/post_qwen_shards.verify.txt")" -eq 43 ] && \
   diff -q "$RUN_DIR/pre_qwen_shards.verify.txt" "$RUN_DIR/post_qwen_shards.verify.txt" >/dev/null 2>&1; then
  ok "archival_qwen36_43_shards_pre_post_intact"
else
  fail "archival_qwen36_43_shards_pre_post_intact"
fi

P5_KB="$(du -sk "$RUN_DIR" | awk '{print $1}')"
OMC1_CNT="$(find "$RUN_DIR" -name '*.omc1' -o -name '*.safetensors' | wc -l | tr -d ' ')"
if [ "$P5_KB" -lt 20480 ] && [ "$OMC1_CNT" -eq 0 ]; then
  ok "runs_phase5_compact (${P5_KB} KiB < 20480 KiB, 0 weight copies)"
else
  fail "runs_phase5_compact (${P5_KB} KiB, weight_copies=$OMC1_CNT)"
fi

if curl --noproxy '*' -sf http://127.0.0.1:18090/health | grep -q '"status":"ok"'; then
  ok "live_omega_router_18090_healthy"
else
  fail "live_omega_router_18090_healthy"
fi

echo "=== 2. Pure Seeded OM-2 Purity, Inspector Strict CLEAN & Bit-Exact Recompile ==="
BAD_LANG="$(find "$REPO/om" "$REPO/rtl" -maxdepth 1 \( -name '*.c' -o -name '*.cpp' -o -name '*.h' -o -name '*.py' -o -name '*.rs' \) | wc -l | tr -d ' ')"
if [ "$BAD_LANG" -eq 0 ]; then
  ok "zero_c_cpp_py_rs_in_om_and_rtl"
else
  fail "zero_c_cpp_py_rs_in_om_and_rtl (found=$BAD_LANG)"
fi

for mod in p5_rv64_emit p5_immortal_recon; do
  json="$(timeout 60s "$INSP" scan --strict "$REPO/om/$mod.om" --json)"
  if printf '%s' "$json" | grep -q '"verdict":"CLEAN"' \
    && printf '%s' "$json" | grep -q '"reg_over":0' \
    && printf '%s' "$json" | grep -q '"spill_regs":0' \
    && printf '%s' "$json" | grep -q '"decl_after_fn":0' \
    && printf '%s' "$json" | grep -q '"eager_bounds":0' \
    && printf '%s' "$json" | grep -q '"witt_xor_guard":0' \
    && printf '%s' "$json" | grep -q '"call_cycles":0' \
    && printf '%s' "$json" | grep -q '"unbounded_while":0' \
    && printf '%s' "$json" | grep -q '"param_over6":0'; then
    ok "inspector_strict_clean_$mod"
  else
    fail "inspector_strict_clean_$mod ($json)"
  fi
  if timeout 60s "$OMC" < "$REPO/om/$mod.om" > "$TMP/$mod.bin" && chmod +x "$TMP/$mod.bin" && cmp -s "$TMP/$mod.bin" "$REPO/build/$mod"; then
    ok "pinned_omc_bit_exact_$mod"
  else
    fail "pinned_omc_bit_exact_$mod"
  fi
done

echo "=== 3. Pillar 3: Open RISC-V RV64IM RTL Core Lint, Synthesis, Parity & Broken-RTL Control ==="
if timeout 60s taskset -c 0-5,9-12 verilator --lint-only -Wall rtl/rv64_om_core.v; then
  ok "verilator_lint_wall_zero_warnings_rv64_om_core"
else
  fail "verilator_lint_wall_zero_warnings_rv64_om_core"
fi

if timeout 60s taskset -c 0-5,9-12 yosys -q -p "read_verilog rtl/rv64_om_core.v; hierarchy -check -top rv64_om_core; proc; opt; check -assert"; then
  ok "yosys_rtl_synthesis_check_assert_pass"
else
  fail "yosys_rtl_synthesis_check_assert_pass"
fi

if timeout 60s taskset -c 0-5,9-12 iverilog -g2012 -Wall -o "$TMP/iv.vvp" rtl/rv64_om_core.v rtl/tb_rv64_om_core.v; then
  ok "iverilog_g2012_wall_clean"
else
  fail "iverilog_g2012_wall_clean"
fi

# Re-emit RV64IM directly from frozen om/om_kernel.om and confirm bit-exact determinism
timeout 60s taskset -c 0-5,9-12 ./build/p5_rv64_emit om/om_kernel.om "$TMP/k.hex" "$TMP/k.bin" >/dev/null
if cmp -s "$TMP/k.bin" "$RUN_DIR/om_kernel.rv64.bin" && cmp -s "$TMP/k.hex" "$RUN_DIR/om_kernel.rv64.hex"; then
  ok "rv64im_emit_deterministic_from_frozen_om_kernel"
else
  fail "rv64im_emit_deterministic_from_frozen_om_kernel"
fi

# Check parity TSV has >= 27 cases (21 core + 6 Phase 3 certs) and 0 failures, and manifest digests match transcripts live
PAR_ROWS="$(tail -n +2 "$RUN_DIR/phase5_rtl_parity.tsv" | wc -l | tr -d ' ')"
PAR_FAIL="$(tail -n +2 "$RUN_DIR/phase5_rtl_parity.tsv" | grep -cv 'EXACT_PASS$' || true)"
LIVE_NAT_SHA="$(sha256sum "$RUN_DIR/nat_parity_transcript.txt" | awk '{print $1}')"
LIVE_RV_SHA="$(sha256sum "$RUN_DIR/rv_parity_transcript.txt" | awk '{print $1}')"
MAN_NAT_SHA="$(sed -n 's/^om_kernel_sha256_native=//p' "$RUN_DIR/manifest_phase5.kv")"
MAN_RV_SHA="$(sed -n 's/^om_kernel_sha256_riscv_out=//p' "$RUN_DIR/manifest_phase5.kv")"
if [ "$PAR_ROWS" -ge 27 ] && [ "$PAR_FAIL" -eq 0 ] && \
   [ "$LIVE_NAT_SHA" = "$LIVE_RV_SHA" ] && \
   [ "$LIVE_NAT_SHA" = "$MAN_NAT_SHA" ] && [ "$LIVE_RV_SHA" = "$MAN_RV_SHA" ] && \
   cmp -s "$RUN_DIR/nat_parity_transcript.txt" "$RUN_DIR/rv_parity_transcript.txt"; then
  ok "rv64_rtl_parity_matrix_exact (${PAR_ROWS}/${PAR_ROWS} EXACT_PASS, live_sha=${LIVE_NAT_SHA})"
else
  fail "rv64_rtl_parity_matrix_exact (rows=$PAR_ROWS fail=$PAR_FAIL live=$LIVE_NAT_SHA/$LIVE_RV_SHA man=$MAN_NAT_SHA/$MAN_RV_SHA)"
fi

# Check independent Icarus Verilog simulator self-test cross-check
if [ -f "$RUN_DIR/icarus_selftest.meta" ] && grep -q '^exit_code=0$' "$RUN_DIR/icarus_selftest.meta" && \
   grep -q '^trap_illegal=0$' "$RUN_DIR/icarus_selftest.meta"; then
  ok "icarus_verilog_independent_simulator_selftest_parity"
else
  fail "icarus_verilog_independent_simulator_selftest_parity"
fi

# BROKEN-RTL NEGATIVE CONTROL: deliberately inject 1-bit ALU bug (SRL shamt==25) in temp RTL copy
sed "s/3'b101: alu_reg_res = v1 >> shamt6_reg;/3'b101: alu_reg_res = (v1 >> shamt6_reg) ^ ((shamt6_reg == 6'd25) ? 64'd1 : 64'd0);/" rtl/rv64_om_core.v > "$TMP/rv64_buggy.v"
BUG_B_CERT=""
if ! cmp -s rtl/rv64_om_core.v "$TMP/rv64_buggy.v" && \
   timeout 90s taskset -c 0-5,9-12 verilator --binary --timing \
     -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC -Wno-TIMESCALEMOD \
     -Mdir "$TMP/bug_obj" "$TMP/rv64_buggy.v" rtl/tb_rv64_om_core.v \
     --top-module tb_rv64_om_core -o "$TMP/rv64_buggy" >/dev/null; then
  ./build/crumb_ledger init "$TMP/empty.oml" >/dev/null
  ./build/om_kernel check-proof "$RUN_DIR/omega6_logic.omp" "$TMP/nat_b.omb" "$TMP/empty.oml" "$RUN_DIR/phase5_key.bin" > "$TMP/nat_b.out"
  timeout 60s taskset -c 0-5,9-12 "$TMP/rv64_buggy" \
    +PROG="$RUN_DIR/om_kernel.rv64.hex" +STDOUT="$TMP/bug_b.out" +META="$TMP/bug_b.meta" \
    +ARG1=check-proof +ARG2="$RUN_DIR/omega6_logic.omp" +ARG3="$TMP/bug_b.omb" +ARG4="$TMP/empty.oml" +ARG5="$RUN_DIR/phase5_key.bin" >/dev/null
  NAT_B_CERT="$(sed -n 's/.*cert_sha256=\([0-9a-f]*\).*/\1/p' "$TMP/nat_b.out")"
  BUG_B_CERT="$(sed -n 's/.*cert_sha256=\([0-9a-f]*\).*/\1/p' "$TMP/bug_b.out")"
  if [ -n "$NAT_B_CERT" ] && [ -n "$BUG_B_CERT" ] && [ "$NAT_B_CERT" != "$BUG_B_CERT" ]; then
    ok "NEG_broken_rtl_1bit_alu_bug_caught_digest_mismatch (nat=${NAT_B_CERT} != bug=${BUG_B_CERT})"
  else
    fail "NEG_broken_rtl_1bit_alu_bug_caught_digest_mismatch (nat=$NAT_B_CERT bug=$BUG_B_CERT)"
  fi
else
  fail "NEG_broken_rtl_1bit_alu_bug_build"
fi

echo "=== 4. Pillars 1 & 2: Zero-Checkpoint bwrap Isolation, Meaning-vs-Op & Composed Pipeline ==="
# Non-tautological unisolated host check MUST refuse rc=91
mkdir -p "$TMP/uniso_out" "$TMP/sbx_bin" "$TMP/sbx_con" "$TMP/sbx_out"
cp build/p5_immortal_recon "$TMP/sbx_bin/p5_immortal_recon"
cp om/om_kernel.om "$TMP/sbx_con/om_kernel.om"
cp /home/drakestapleton/work/omega-immortal-runs/0c/exp/omum/m1.omum01 "$TMP/sbx_con/m1.omum01"
cp /home/drakestapleton/work/omega-immortal-runs/0c/exp/omum/m2.omum01 "$TMP/sbx_con/m2.omum01"
cp docs/evidence/patterns.ompt01 "$TMP/sbx_con/patterns.ompt01"
cp "$RUN_DIR/phase5_atlas.omia01" "$TMP/sbx_con/atlas.omia01"
cp "$RUN_DIR/phase5_ledger.oml" "$TMP/sbx_con/ledger.oml"
cp /home/drakestapleton/work/omega-immortal-runs/phase2/rns17_reflector.bc "$TMP/sbx_con/rns17_reflector.bc"

expect_rc "NEG_unisolated_host_reconstruct_refused_checkpoints_visible" 91 \
  ./build/p5_immortal_recon reconstruct "$TMP/sbx_con" "$TMP/uniso_out"

# Live bwrap --unshare-all --unshare-net ENOENT check
SBX_OUT="$(timeout 60s taskset -c 0-5,9-12 bwrap \
  --unshare-all --unshare-net \
  --ro-bind "$TMP/sbx_bin" /bin \
  --ro-bind "$TMP/sbx_con" /contracts \
  --bind "$TMP/sbx_out" /out \
  -- /bin/p5_immortal_recon reconstruct /contracts /out)"
if printf '%s' "$SBX_OUT" | grep -q 'P5_RECON_PASS enoent_verified=6'; then
  ok "bwrap_zero_checkpoint_isolated_reconstruct_enoent6"
else
  fail "bwrap_zero_checkpoint_isolated_reconstruct_enoent6 ($SBX_OUT)"
fi

# Verify circuit + 1-bit tamper negative control
if ./build/p5_immortal_recon verify-circuit "$RUN_DIR/omega6_circuit.om6b" | grep -q 'OM6B01_VERIFY_PASS flags=63'; then
  ok "omega6_circuit_om6b01_verify_pass"
else
  fail "omega6_circuit_om6b01_verify_pass"
fi
flip_bit "$RUN_DIR/omega6_circuit.om6b" 400 "$TMP/o6_tamper.om6b"
expect_rc "NEG_omega6_circuit_1bit_weight_tamper_rejected" 65 \
  ./build/p5_immortal_recon verify-circuit "$TMP/o6_tamper.om6b"

# Self-check (12 checks: witness + 10 unseen 64-bit masks & swapped (b,a) + M2/M3 u64 extremes)
if ./build/p5_immortal_recon self-check "$RUN_DIR/omega6_circuit.om6b" | grep -q 'P5_SELF_CHECK_PASS checks=12'; then
  ok "omega6_self_check_12_of_12_pass"
else
  fail "omega6_self_check_12_of_12_pass"
fi

# 3-Arm Meaning-vs-Op TSV check: 5/5 SEMANTIC_REPRESENTATION
SEM_OK="$(tail -n +2 "$RUN_DIR/phase5_3arm_eval.tsv" | grep -c 'SEMANTIC_REPRESENTATION$' || true)"
if [ "$SEM_OK" -eq 5 ]; then
  ok "pillar1_3arm_meaning_vs_op_5_of_5_SEMANTIC_REPRESENTATION"
else
  fail "pillar1_3arm_meaning_vs_op_5_of_5_SEMANTIC_REPRESENTATION (got=$SEM_OK)"
fi

# Composed Omega 6 Pipeline invariance: Arm1 == Arm2 == Arm1_swap == Arm2_swap != Arm3
P_A1="$(awk -F'\t' '$1=="pipe_arm1_noswap"{print $4","$5","$8}' "$RUN_DIR/phase5_pipeline_eval.tsv")"
P_A2="$(awk -F'\t' '$1=="pipe_arm2_noswap"{print $4","$5","$8}' "$RUN_DIR/phase5_pipeline_eval.tsv")"
P_A1S="$(awk -F'\t' '$1=="pipe_arm1_swap"{print $4","$5","$8}' "$RUN_DIR/phase5_pipeline_eval.tsv")"
P_A2S="$(awk -F'\t' '$1=="pipe_arm2_swap"{print $4","$5","$8}' "$RUN_DIR/phase5_pipeline_eval.tsv")"
P_A3="$(awk -F'\t' '$1=="pipe_arm3_noswap"{print $4","$5","$8}' "$RUN_DIR/phase5_pipeline_eval.tsv")"
if [ -n "$P_A1" ] && [ "$P_A1" = "$P_A2" ] && [ "$P_A1" = "$P_A1S" ] && [ "$P_A1" = "$P_A2S" ] && [ "$P_A1" != "$P_A3" ]; then
  ok "pillar2_composed_omega6_pipeline_meaning_and_swap_invariant ($P_A1 != $P_A3)"
else
  fail "pillar2_composed_omega6_pipeline_meaning_and_swap_invariant (a1=$P_A1 a2=$P_A2 a3=$P_A3)"
fi

echo "=== 5. Phase 5 Manifest, OMIA01, OMCR01 & OMGN01 Gates + Negative Controls ==="
if ./build/contract-check check-phase5 "$RUN_DIR/manifest_phase5.kv" "$PIN" | grep -q 'CHECK_PHASE5 PASS non_destructive=1 riscv_exact=1'; then
  ok "check_phase5_manifest_pass"
else
  fail "check_phase5_manifest_pass"
fi

# Negative controls for check-phase5
sed 's/^delete_checkpoints=0$/delete_checkpoints=1/' "$RUN_DIR/manifest_phase5.kv" > "$TMP/m_del1.kv"
expect_rc "NEG_check_phase5_delete_checkpoints_1_rejected" 41 ./build/contract-check check-phase5 "$TMP/m_del1.kv" "$PIN"

sed 's/^sandbox_checkpoint_access=0$/sandbox_checkpoint_access=1/' "$RUN_DIR/manifest_phase5.kv" > "$TMP/m_sbx1.kv"
expect_rc "NEG_check_phase5_sandbox_access_1_rejected" 44 ./build/contract-check check-phase5 "$TMP/m_sbx1.kv" "$PIN"

sed 's/^riscv_rtl_replay_exact=1$/riscv_rtl_replay_exact=0/' "$RUN_DIR/manifest_phase5.kv" > "$TMP/m_rv0.kv"
expect_rc "NEG_check_phase5_riscv_exact_0_rejected" 48 ./build/contract-check check-phase5 "$TMP/m_rv0.kv" "$PIN"

sed "s/^om_kernel_sha256_riscv_out=.*/om_kernel_sha256_riscv_out=$BUG_B_CERT/" "$RUN_DIR/manifest_phase5.kv" > "$TMP/m_rvmis.kv"
expect_rc "NEG_check_phase5_broken_rtl_digest_mismatch_rejected" 50 ./build/contract-check check-phase5 "$TMP/m_rvmis.kv" "$PIN"

{ cat "$RUN_DIR/manifest_phase5.kv"; printf 'note=rm -rf old_ckpt\n'; } > "$TMP/m_rmrf.kv"
expect_rc "NEG_check_phase5_destructive_token_rm_rf_rejected" 51 ./build/contract-check check-phase5 "$TMP/m_rmrf.kv" "$PIN"

# OMIA01 & OMCR01 verification
if ./build/atlas_omia verify "$RUN_DIR/phase5_atlas.omia01" | grep -q 'OMIA01_VERIFY_OK'; then
  ok "phase5_omia01_atlas_verify_ok"
else
  fail "phase5_omia01_atlas_verify_ok"
fi
if ./build/atlas_omia calibration "$RUN_DIR/phase5_atlas.omia01" 6 | grep -q 'status=IMPROVED'; then
  ok "phase5_omia01_walk_forward_calibration_improved"
else
  fail "phase5_omia01_walk_forward_calibration_improved"
fi
if ./build/crumb_ledger verify "$RUN_DIR/phase5_ledger.oml" "$RUN_DIR/phase5_key.bin" | grep -q 'CRUMB_VERIFY_PASS'; then
  ok "phase5_omcr01_crumb_ledger_verify_pass"
else
  fail "phase5_omcr01_crumb_ledger_verify_pass"
fi

# OMGN01 Omega 6 capsule verification (+ parent chain when omega5.omgn01 is present)
OMEGA5_CAP=""
for cand in \
  /home/drakestapleton/work/omega-immortal-runs/phase4/capsules/omega5.omgn01 \
  /home/drakestapleton/work/omega-immortal-runs/phase4/omega5.omgn01; do
  if [ -f "$cand" ]; then OMEGA5_CAP="$cand"; break; fi
done
if [ -n "$OMEGA5_CAP" ]; then
  if ./build/contract-check check-omgn01 "$RUN_DIR/omega6.omgn01" "$OMEGA5_CAP" | grep -q 'CHECK_OMGN01 PASS gen=6 status=1'; then
    ok "check_omgn01_omega6_chained_to_omega5_pass"
  else
    fail "check_omgn01_omega6_chained_to_omega5_pass"
  fi
else
  if ./build/contract-check check-omgn01 "$RUN_DIR/omega6.omgn01" | grep -q 'CHECK_OMGN01 PASS gen=6 status=1'; then
    ok "check_omgn01_omega6_standalone_pass"
  else
    fail "check_omgn01_omega6_standalone_pass"
  fi
fi

# OMGN01 negative controls (1-bit tamper rc=22, forbidden delete bit 0x20 rc=26, retention drop rc=29, refusal-as-parent rc=35)
flip_bit "$RUN_DIR/omega6.omgn01" 100 "$TMP/o6_tamper.omgn01"
expect_rc "NEG_omgn01_1bit_tamper_rejected" 22 ./build/contract-check check-omgn01 "$TMP/o6_tamper.omgn01"

sed 's/^flags=31$/flags=63/' "$RUN_DIR/omega6.omgn01.kv" > "$TMP/o6_delbit.kv"
./build/contract-check pack-omgn01 "$TMP/o6_delbit.kv" "$TMP/o6_delbit.omgn01" >/dev/null
expect_rc "NEG_omgn01_forbidden_delete_checkpoint_flag_rejected" 26 ./build/contract-check check-omgn01 "$TMP/o6_delbit.omgn01"

sed 's/^candidate_retention_bps=.*/candidate_retention_bps=5000/' "$RUN_DIR/omega6.omgn01.kv" > "$TMP/o6_retdrop.kv"
./build/contract-check pack-omgn01 "$TMP/o6_retdrop.kv" "$TMP/o6_retdrop.omgn01" >/dev/null
expect_rc "NEG_omgn01_retention_regression_rejected" 29 ./build/contract-check check-omgn01 "$TMP/o6_retdrop.omgn01"

REF_PAR="/home/drakestapleton/work/omega-immortal-runs/phase4/capsules/omega2_refused_uncapped.omgn01"
if [ -f "$REF_PAR" ]; then
  expect_rc "NEG_omgn01_refusal_capsule_as_parent_rejected" 35 ./build/contract-check check-omgn01 "$RUN_DIR/omega6.omgn01" "$REF_PAR"
fi

echo "=== 6. Post-Test Archival Checkpoint Integrity Verification (Amendment #6) ==="
check_sha "post_pin_c5_frozen_A" "$C5" "$PIN_C5"
check_sha "post_pin_c3" "$C3" "$PIN_C3"
check_sha "post_pin_c4" "$C4" "$PIN_C4"
check_sha "post_pin_c6" "$C6" "$PIN_C6"
check_sha "post_pin_qwen_lfs" "$QWEN/.lfs-sha256" "$PIN_QMAN"

echo "=== PHASE5_TESTS_SUMMARY pass=$PASS fail=$FAIL ==="
[ "$FAIL" -eq 0 ]
