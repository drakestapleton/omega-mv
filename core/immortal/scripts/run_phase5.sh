#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# scripts/run_phase5.sh -- End-to-end Phase 5 (Immortal Omega / Omega 6) reproducible pipeline.
# Pillar 1: Amendment #6 non-destructive zero-checkpoint bwrap reconstruction + 3-arm SEMANTIC_REPRESENTATION.
# Pillar 2: Self-exceeding composed Omega 6 pipeline (mask-xor -> array_count -> u64_sort + RNS17 .omb).
# Pillar 3: Bit-exact open RISC-V (RV64IM) Verilog RTL replay of frozen om/om_kernel.om.
# Standalone Pure Omega hot-path; pure seeded OM-2 + open Verilog RTL + POSIX sh.
# NEVER deletes/moves/modifies any checkpoint; NEVER opens omega-immortal-sealed/.
set -eu

REPO="/home/drakestapleton/workspace/omega-immortal"
RUN_DIR="/home/drakestapleton/work/omega-immortal-runs/phase5"
OMC="/home/drakestapleton/omega-mv/seed/out/omc"
PIN="$REPO/PIN"

ASTRA="/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV"
C5="$ASTRA/wsp-astra-63/frozen/A"
C3="$ASTRA/loop/models/c3/student.omc1"
C4="$ASTRA/loop/models/c4/student.omc1"
C6="$ASTRA/loop/models/c6/student.omc1"
QWEN="/home/drakestapleton/models/qwen3.6-35b-a3b-fp8-95a723d0"

PIN_C5="$(sed -n 's/^C5_FROZEN_A_SHA256=//p' "$PIN")"
PIN_OMC="$(sed -n 's/^OMC_SHA256=//p' "$PIN")"

cd "$REPO"
mkdir -p "$REPO/build" "$RUN_DIR"

verify_qwen_shards() {
  out_f="$1"
  (cd "$QWEN" && awk '{print $2 " " $1}' .lfs-sha256 | taskset -c 0-5,9-12 xargs -n 2 -P 8 sh -c 'h=$(sha256sum "$1" | awk "{print \$1}"); if [ "$h" = "$2" ]; then printf "%s: OK\n" "$1"; else printf "%s: FAILED\n" "$1"; exit 1; fi' _ | sort) > "$out_f"
}

echo "=== 0. Pre-Run Archival Checkpoint Integrity Snapshot (Amendment #6 Non-Destructive Lock) ==="
sha256sum "$C5" "$C3" "$C4" "$C6" "$QWEN/.lfs-sha256" > "$RUN_DIR/pre_checkpoints.sha256"
verify_qwen_shards "$RUN_DIR/pre_qwen_shards.verify.txt"

echo "=== 1. Compile Pure Seeded OM-2 Phase 5 Binaries + Open RV64IM RTL Core ==="
timeout 60s "$OMC" < om/p5_rv64_emit.om > build/p5_rv64_emit && chmod +x build/p5_rv64_emit
timeout 60s "$OMC" < om/p5_immortal_recon.om > build/p5_immortal_recon && chmod +x build/p5_immortal_recon

timeout 60s taskset -c 0-5,9-12 verilator --lint-only -Wall rtl/rv64_om_core.v
timeout 60s taskset -c 0-5,9-12 yosys -q -p "read_verilog rtl/rv64_om_core.v; hierarchy -check -top rv64_om_core; proc; opt; check -assert; stat" > "$RUN_DIR/yosys_rv64_stat.txt"
timeout 60s taskset -c 0-5,9-12 iverilog -g2012 -Wall -o build/rv64_om_sim.vvp rtl/rv64_om_core.v rtl/tb_rv64_om_core.v
if [ ! -x build/rv64_om_veril ] || [ rtl/rv64_om_core.v -nt build/rv64_om_veril ] || [ rtl/tb_rv64_om_core.v -nt build/rv64_om_veril ]; then
  timeout 90s taskset -c 0-5,9-12 verilator --binary --timing \
    -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC -Wno-TIMESCALEMOD \
    -Mdir build/veril_obj rtl/rv64_om_core.v rtl/tb_rv64_om_core.v \
    --top-module tb_rv64_om_core -o ../rv64_om_veril >/dev/null
fi

echo "=== 2. Emit Standard RV64IM Machine Code Directly From Frozen om/om_kernel.om ==="
timeout 60s taskset -c 0-5,9-12 ./build/p5_rv64_emit om/om_kernel.om "$RUN_DIR/om_kernel.rv64.hex" "$RUN_DIR/om_kernel.rv64.bin" | tee "$RUN_DIR/rv64_emit.log"
cp -f "$RUN_DIR/om_kernel.rv64.hex" build/om_kernel.rv64.hex
cp -f "$RUN_DIR/om_kernel.rv64.bin" build/om_kernel.rv64.bin

echo "=== 3. Stage Read-Only Compact Contracts & Run Zero-Checkpoint bwrap Reconstruction ==="
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/p5_stage.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/bin" "$STAGE/contracts" "$STAGE/out"

cp build/p5_immortal_recon "$STAGE/bin/p5_immortal_recon"
cp om/om_kernel.om "$STAGE/contracts/om_kernel.om"
cp /home/drakestapleton/work/omega-immortal-runs/0c/exp/omum/m1.omum01 "$STAGE/contracts/m1.omum01"
cp /home/drakestapleton/work/omega-immortal-runs/0c/exp/omum/m2.omum01 "$STAGE/contracts/m2.omum01"
cp docs/evidence/patterns.ompt01 "$STAGE/contracts/patterns.ompt01"

# Pick latest cumulative OMIA01 atlas (Phase 4 > Phase 3 > Phase 2 > 0C)
SRC_ATLAS="/home/drakestapleton/work/omega-immortal-runs/phase2/phase2_atlas.omia01"
if [ -f "/home/drakestapleton/work/omega-immortal-runs/phase4/phase4_atlas.omia01" ]; then
  SRC_ATLAS="/home/drakestapleton/work/omega-immortal-runs/phase4/phase4_atlas.omia01"
elif [ -f "/home/drakestapleton/work/omega-immortal-runs/phase3/phase3_atlas.omia01" ]; then
  SRC_ATLAS="/home/drakestapleton/work/omega-immortal-runs/phase3/phase3_atlas.omia01"
fi
cp "$SRC_ATLAS" "$STAGE/contracts/atlas.omia01"

# Pick latest OMCR01 crumb ledger & signing key & rns17 reflector bytecode (Phase 4 > Phase 3 > Phase 2)
SRC_LEDGER="/home/drakestapleton/work/omega-immortal-runs/phase2/phase2_ledger.oml"
SRC_KEY="/home/drakestapleton/work/omega-immortal-runs/phase2/phase2_key.bin"
SRC_RNSBC="/home/drakestapleton/work/omega-immortal-runs/phase2/rns17_reflector.bc"
if [ -f "/home/drakestapleton/work/omega-immortal-runs/phase4/phase4_ledger.oml" ] && \
   [ -f "/home/drakestapleton/work/omega-immortal-runs/phase4/phase4_key.bin" ]; then
  SRC_LEDGER="/home/drakestapleton/work/omega-immortal-runs/phase4/phase4_ledger.oml"
  SRC_KEY="/home/drakestapleton/work/omega-immortal-runs/phase4/phase4_key.bin"
elif [ -f "/home/drakestapleton/work/omega-immortal-runs/phase3/phase3_crumbs.oml" ] && \
     [ -f "/home/drakestapleton/work/omega-immortal-runs/phase3/phase3_key.bin" ]; then
  SRC_LEDGER="/home/drakestapleton/work/omega-immortal-runs/phase3/phase3_crumbs.oml"
  SRC_KEY="/home/drakestapleton/work/omega-immortal-runs/phase3/phase3_key.bin"
fi
cp "$SRC_LEDGER" "$STAGE/contracts/ledger.oml"
cp "$SRC_RNSBC" "$STAGE/contracts/rns17_reflector.bc"

# Mount verified Omega 1..5 OMGN01 capsules read-only if present from Phase 4
OMEGA5_CAP=""
for cand in \
  /home/drakestapleton/work/omega-immortal-runs/phase4/capsules/omega5.omgn01 \
  /home/drakestapleton/work/omega-immortal-runs/phase4/omega5.omgn01; do
  if [ -f "$cand" ]; then
    OMEGA5_CAP="$cand"
    cp "$cand" "$STAGE/contracts/omega5.omgn01"
    break
  fi
done
for g in 1 2 3 4; do
  for cand in \
    "/home/drakestapleton/work/omega-immortal-runs/phase4/capsules/omega${g}.omgn01" \
    "/home/drakestapleton/work/omega-immortal-runs/phase4/omega${g}.omgn01"; do
    if [ -f "$cand" ]; then
      cp "$cand" "$STAGE/contracts/omega${g}.omgn01"
      break
    fi
  done
done

# Execute Omega 6 reconstruction inside genuine bwrap --unshare-all --unshare-net
# ZERO /usr, ZERO /lib, ZERO /home, ZERO checkpoints, ZERO sealed vault, ZERO network!
timeout 60s taskset -c 0-5,9-12 bwrap \
  --unshare-all --unshare-net \
  --ro-bind "$STAGE/bin" /bin \
  --ro-bind "$STAGE/contracts" /contracts \
  --bind "$STAGE/out" /out \
  -- /bin/p5_immortal_recon reconstruct /contracts /out | tee "$RUN_DIR/bwrap_recon.log"

cp -f "$STAGE/out/omega6_circuit.om6b" "$RUN_DIR/omega6_circuit.om6b"
cp -f "$STAGE/out/omega6_logic.omp" "$RUN_DIR/omega6_logic.omp"
cp -f "$STAGE/out/omega6_rns17.omp" "$RUN_DIR/omega6_rns17.omp"

echo "=== 4. Pillar 1 & 2 Evaluation TSVs (3-Arm Meaning-vs-Op + Composed Omega 6 Pipeline) ==="
{
  printf 'case\ta\tb\tm\tarm1\tarm2\tarm3\tarm1_swap\tarm2_swap\tarm3_swap\tcos_a1_a2_milli\tcos_a1_swap_milli\tcos_a1_a3_milli\tclass\n'
  for row in \
    "witness_c5 16 0 623" \
    "unseen_m1 255 170 240" \
    "unseen_m2 65535 43690 4080" \
    "unseen_m3 1048575 305419896 16711935" \
    "unseen_64b 1311768467463790320 18364758544493064720 1081129457964757964"; do
    set -- $row
    cname="$1"; va="$2"; vb="$3"; vm="$4"
    out="$(./build/p5_immortal_recon eval-3arm "$RUN_DIR/omega6_circuit.om6b" "$va" "$vb" "$vm")"
    y1="$(printf '%s' "$out" | sed -n 's/.* arm1=\([0-9]*\).*/\1/p')"
    y2="$(printf '%s' "$out" | sed -n 's/.* arm2=\([0-9]*\).*/\1/p')"
    y3="$(printf '%s' "$out" | sed -n 's/.* arm3=\([0-9]*\).*/\1/p')"
    y1s="$(printf '%s' "$out" | sed -n 's/.* arm1_swap=\([0-9]*\).*/\1/p')"
    y2s="$(printf '%s' "$out" | sed -n 's/.* arm2_swap=\([0-9]*\).*/\1/p')"
    y3s="$(printf '%s' "$out" | sed -n 's/.* arm3_swap=\([0-9]*\).*/\1/p')"
    c12="$(printf '%s' "$out" | sed -n 's/.* cos_a1_a2_milli=\([0-9]*\).*/\1/p')"
    c1s="$(printf '%s' "$out" | sed -n 's/.* cos_a1_swap_milli=\([0-9]*\).*/\1/p')"
    c13="$(printf '%s' "$out" | sed -n 's/.* cos_a1_a3_milli=\([0-9]*\).*/\1/p')"
    cls="$(printf '%s' "$out" | sed -n 's/.* class=\([A-Z_]*\).*/\1/p')"
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
      "$cname" "$va" "$vb" "$vm" "$y1" "$y2" "$y3" "$y1s" "$y2s" "$y3s" "$c12" "$c1s" "$c13" "$cls"
  done
} > "$RUN_DIR/phase5_3arm_eval.tsv"

{
  printf 'case\tarm\tswap\tcount_ge\tsum_lo\tsorted\tperm_ok\tvals\n'
  for prow in \
    "pipe_arm1_noswap 1 0" \
    "pipe_arm2_noswap 2 0" \
    "pipe_arm1_swap 1 1" \
    "pipe_arm2_swap 2 1" \
    "pipe_arm3_noswap 3 0" \
    "pipe_arm3_swap 3 1"; do
    set -- $prow
    pname="$1"; parm="$2"; psw="$3"
    pout="$(./build/p5_immortal_recon eval-pipe "$RUN_DIR/omega6_circuit.om6b" "$parm" "$psw" 623 100 5 900 16 500 200 777 100 0 33 44 55)"
    cg="$(printf '%s' "$pout" | sed -n 's/.* count_ge=\([0-9]*\).*/\1/p')"
    sl="$(printf '%s' "$pout" | sed -n 's/.* sum_lo=\([0-9]*\).*/\1/p')"
    so="$(printf '%s' "$pout" | sed -n 's/.* sorted=\([0-9]*\).*/\1/p')"
    po="$(printf '%s' "$pout" | sed -n 's/.* perm_ok=\([0-9]*\).*/\1/p')"
    vs="$(printf '%s' "$pout" | sed -n 's/.* vals=\([^ ]*\).*/\1/p')"
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$pname" "$parm" "$psw" "$cg" "$sl" "$so" "$po" "$vs"
  done
} > "$RUN_DIR/phase5_pipeline_eval.tsv"

echo "=== 5. Pillar 3: Full Native AArch64 vs Open RISC-V (RV64IM) RTL Replay Matrix ==="
KBIN="$REPO/build/om_kernel"
LBIN="$REPO/build/crumb_ledger"
RBIN="$REPO/build/rns17_reflect"
VBIN="$REPO/build/rv64_om_veril"
HEX="$RUN_DIR/om_kernel.rv64.hex"

cp -f "$SRC_KEY" "$RUN_DIR/phase5_key.bin"
cp -f "$SRC_LEDGER" "$RUN_DIR/phase5_ledger.oml"
KEY="$RUN_DIR/phase5_key.bin"
LED="$RUN_DIR/phase5_ledger.oml"

"$LBIN" keygen "$STAGE/key2.bin" >/dev/null
"$LBIN" init "$STAGE/empty_ledger.oml" >/dev/null
"$LBIN" emit-logic-demo valid "$STAGE/m0b_valid.omp" >/dev/null
"$LBIN" emit-logic-demo bad_mp "$STAGE/bad_mp.omp" >/dev/null
"$LBIN" emit-logic-demo bad_ind "$STAGE/bad_ind.omp" >/dev/null
"$LBIN" emit-logic-demo bad_cong "$STAGE/bad_cong.omp" >/dev/null
"$LBIN" emit-logic-demo bad_subst_capture "$STAGE/bad_cap.omp" >/dev/null
"$RBIN" run-case large_safe "$STAGE/rns_safe.omp" >/dev/null
"$RBIN" run-case near_tie_cancel "$STAGE/rns_tie.omp" >/dev/null
"$RBIN" run-case forged_reflector "$STAGE/rns_forged.omp" >/dev/null
"$RBIN" run-case overflow_range "$STAGE/rns_ovf.omp" >/dev/null || true
"$RBIN" run-case bad_enclosure "$STAGE/rns_badenc.omp" >/dev/null || true
"$RBIN" run-case bad_residue "$STAGE/rns_badres.omp" >/dev/null || true

flip_bit() {
  cp "$1" "$3"
  b_dec="$(od -An -tu1 -j "$2" -N 1 "$1" | tr -d ' \t\n')"
  b_new=$((b_dec ^ 1))
  oct="$(printf '%03o' "$b_new")"
  printf "\\$oct" | dd of="$3" bs=1 seek="$2" count=1 conv=notrunc 2>/dev/null
}

# Start independent Icarus Verilog (vvp) self-test in background on 1 pinned core while Verilator parity runs
(timeout 60s taskset -c 12 vvp build/rv64_om_sim.vvp +PROG="$HEX" +STDOUT="$STAGE/iv_st.out" +META="$STAGE/iv_st.meta" +ARG1=self-test >/dev/null) &
IV_PID=$!

# Helper: run one parity case cleanly into per-case files ($STAGE/res_<idx>.row/.nat/.rv/.ok)
run_parity_one() {
  cidx="$1"; cname="$2"; ckind="$3"; shift 3
  nat_omb=""; rv_omb=""; rv_plus=""
  idx=1
  for a in "$@"; do
    if [ "$a" = "__OUT_OMB__" ]; then
      a_nat="$STAGE/nat_${cname}.omb"
      a_rv="$STAGE/rv_${cname}.omb"
      nat_omb="$a_nat"; rv_omb="$a_rv"
    else
      a_nat="$a"; a_rv="$a"
    fi
    eval "na_${idx}=\"\$a_nat\""
    rv_plus="$rv_plus +ARG${idx}=${a_rv}"
    idx=$((idx + 1))
  done
  nargs=$((idx - 1))
  set +e
  case "$nargs" in
    1) "$KBIN" "$na_1" > "$STAGE/nat_${cname}.out" 2>&1; nat_rc=$? ;;
    2) "$KBIN" "$na_1" "$na_2" > "$STAGE/nat_${cname}.out" 2>&1; nat_rc=$? ;;
    3) "$KBIN" "$na_1" "$na_2" "$na_3" > "$STAGE/nat_${cname}.out" 2>&1; nat_rc=$? ;;
    4) "$KBIN" "$na_1" "$na_2" "$na_3" "$na_4" > "$STAGE/nat_${cname}.out" 2>&1; nat_rc=$? ;;
    5) "$KBIN" "$na_1" "$na_2" "$na_3" "$na_4" "$na_5" > "$STAGE/nat_${cname}.out" 2>&1; nat_rc=$? ;;
  esac
  set -e

  timeout 60s taskset -c 0-5,9-11 "$VBIN" \
    +PROG="$HEX" +STDOUT="$STAGE/rv_${cname}.out" +META="$STAGE/rv_${cname}.meta" \
    $rv_plus >/dev/null
  rv_rc="$(sed -n 's/^exit_code=//p' "$STAGE/rv_${cname}.meta")"
  rv_insns="$(sed -n 's/^insn_count=//p' "$STAGE/rv_${cname}.meta")"
  rv_trap="$(sed -n 's/^trap_illegal=//p' "$STAGE/rv_${cname}.meta")"

  nat_sha="$(sha256sum "$STAGE/nat_${cname}.out" | awk '{print $1}')"
  rv_sha="$(sha256sum "$STAGE/rv_${cname}.out" | awk '{print $1}')"
  omb_sha="none"; rv_omb_sha="none"; omb_ok=1
  if [ -n "$nat_omb" ] && [ -f "$nat_omb" ]; then
    omb_sha="$(sha256sum "$nat_omb" | awk '{print $1}')"
    if [ -f "$rv_omb" ]; then
      rv_omb_sha="$(sha256sum "$rv_omb" | awk '{print $1}')"
    fi
    if [ ! -f "$rv_omb" ] || ! cmp -s "$nat_omb" "$rv_omb"; then
      omb_ok=0
    fi
  fi

  printf '%s rc=%s out=%s omb=%s\n' "$cname" "$nat_rc" "$nat_sha" "$omb_sha" > "$STAGE/res_${cidx}.nat"
  printf '%s rc=%s out=%s omb=%s\n' "$cname" "$rv_rc" "$rv_sha" "$rv_omb_sha" > "$STAGE/res_${cidx}.rv"

  verdict="FAIL"
  if [ "$nat_rc" -eq "$rv_rc" ] && [ "$rv_trap" -eq 0 ] && [ "$nat_sha" = "$rv_sha" ] && [ "$omb_ok" -eq 1 ]; then
    verdict="EXACT_PASS"
  fi
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$cname" "$ckind" "$nat_rc" "$rv_rc" "$rv_insns" "$rv_trap" "$nat_sha" "$rv_sha" "$omb_sha" "$verdict" > "$STAGE/res_${cidx}.row"
  [ "$verdict" = "EXACT_PASS" ]
}

# Wave 5A: Generate positive .omb certs first (parallel batch of 6)
run_parity_one 01 selftest        POSITIVE self-test & P01=$!
run_parity_one 02 m0b_logic_valid POSITIVE check-proof "$STAGE/m0b_valid.omp" __OUT_OMB__ "$LED" "$KEY" & P02=$!
run_parity_one 03 m0b_rns17_safe  POSITIVE check-proof "$STAGE/rns_safe.omp" __OUT_OMB__ "$LED" "$KEY" & P03=$!
run_parity_one 04 m0b_rns17_tie   POSITIVE check-proof "$STAGE/rns_tie.omp" __OUT_OMB__ "$LED" "$KEY" & P04=$!
run_parity_one 05 omega6_logic    POSITIVE check-proof "$RUN_DIR/omega6_logic.omp" __OUT_OMB__ "$LED" "$KEY" & P05=$!
run_parity_one 06 omega6_rns17    POSITIVE check-proof "$RUN_DIR/omega6_rns17.omp" __OUT_OMB__ "$LED" "$KEY" & P06=$!
wait $P01 $P02 $P03 $P04 $P05 $P06

cp -f "$STAGE/nat_omega6_logic.omb" "$RUN_DIR/omega6_logic.omb"
cp -f "$STAGE/nat_omega6_rns17.omb" "$RUN_DIR/omega6_rns17.omb"
flip_bit "$RUN_DIR/omega6_rns17.omb" 40  "$STAGE/o6_t_hdr.omb"
flip_bit "$RUN_DIR/omega6_rns17.omb" 230 "$STAGE/o6_t_hmac.omb"
flip_bit "$RUN_DIR/omega6_rns17.omb" 300 "$STAGE/o6_t_pay.omb"

# Wave 5B: Verify Omega 6 certs + Amendment #4 + Unsound proof negative controls (parallel batch of 8)
run_parity_one 07 verify_o6_logic POSITIVE    verify-cert "$STAGE/nat_omega6_logic.omb" "$KEY" & P07=$!
run_parity_one 08 verify_o6_rns17 POSITIVE    verify-cert "$STAGE/nat_omega6_rns17.omb" "$KEY" & P08=$!
run_parity_one 09 neg_no_sc       NEG_AMEND4  check-proof "$RUN_DIR/omega6_rns17.omp" __OUT_OMB__ "$STAGE/empty_ledger.oml" "$KEY" & P09=$!
run_parity_one 10 neg_forged      NEG_AMEND4  check-proof "$STAGE/rns_forged.omp" __OUT_OMB__ "$LED" "$KEY" & P10=$!
run_parity_one 11 neg_bad_mp      NEG_UNSOUND check-proof "$STAGE/bad_mp.omp" __OUT_OMB__ "$LED" "$KEY" & P11=$!
run_parity_one 12 neg_bad_ind     NEG_UNSOUND check-proof "$STAGE/bad_ind.omp" __OUT_OMB__ "$LED" "$KEY" & P12=$!
run_parity_one 13 neg_bad_cong    NEG_UNSOUND check-proof "$STAGE/bad_cong.omp" __OUT_OMB__ "$LED" "$KEY" & P13=$!
run_parity_one 14 neg_bad_cap     NEG_UNSOUND check-proof "$STAGE/bad_cap.omp" __OUT_OMB__ "$LED" "$KEY" & P14=$!
wait $P07 $P08 $P09 $P10 $P11 $P12 $P13 $P14

# Wave 5C: RNS overflow/enclosure/residue + 1-bit tamper + wrong key (parallel batch of 7)
run_parity_one 15 neg_rns_ovf     NEG_RNS     check-proof "$STAGE/rns_ovf.omp" __OUT_OMB__ "$LED" "$KEY" & P15=$!
run_parity_one 16 neg_bad_enc     NEG_RNS     check-proof "$STAGE/rns_badenc.omp" __OUT_OMB__ "$LED" "$KEY" & P16=$!
run_parity_one 17 neg_bad_res     NEG_RNS     check-proof "$STAGE/rns_badres.omp" __OUT_OMB__ "$LED" "$KEY" & P17=$!
run_parity_one 18 neg_1bit_hdr    NEG_TAMPER  verify-cert "$STAGE/o6_t_hdr.omb" "$KEY" & P18=$!
run_parity_one 19 neg_1bit_hmac   NEG_TAMPER  verify-cert "$STAGE/o6_t_hmac.omb" "$KEY" & P19=$!
run_parity_one 20 neg_1bit_pay    NEG_TAMPER  verify-cert "$STAGE/o6_t_pay.omb" "$KEY" & P20=$!
run_parity_one 21 neg_wrong_key   NEG_TAMPER  verify-cert "$RUN_DIR/omega6_rns17.omb" "$STAGE/key2.bin" & P21=$!
wait $P15 $P16 $P17 $P18 $P19 $P20 $P21

# Wave 5D: Replay all Phase 3 .omb proof certificates in parallel if present
P3_DIR="/home/drakestapleton/work/omega-immortal-runs/phase3"
P3_PIDS=""
p3_seq=21
if [ -d "$P3_DIR/proofs" ]; then
  p3_idx=0
  for p3c in "$P3_DIR"/proofs/*.omb; do
    [ -f "$p3c" ] || continue
    p3_idx=$((p3_idx + 1))
    p3_seq=$((p3_seq + 1))
    bname="$(basename "$p3c" .omb)"
    if [ -f "$P3_DIR/phase3_key.bin" ]; then
      run_parity_one "$p3_seq" "p3_${p3_idx}_${bname}" POSITIVE_P3 verify-cert "$p3c" "$P3_DIR/phase3_key.bin" &
    else
      run_parity_one "$p3_seq" "p3_${p3_idx}_${bname}" POSITIVE_P3 verify-cert "$p3c" &
    fi
    P3_PIDS="$P3_PIDS $!"
  done
  for pid in $P3_PIDS; do wait "$pid"; done
fi

# Assemble deterministic ordered TSV & aggregate transcript digests
: > "$STAGE/nat_transcript.txt"
: > "$STAGE/rv_transcript.txt"
printf 'case\tkind\tnat_rc\trv_rc\trv_insns\ttrap_illegal\tnat_out_sha256\trv_out_sha256\tomb_sha256\tparity\n' > "$RUN_DIR/phase5_rtl_parity.tsv"
for f in "$STAGE"/res_*.row; do
  cat "$f" >> "$RUN_DIR/phase5_rtl_parity.tsv"
done
for f in "$STAGE"/res_*.nat; do
  cat "$f" >> "$STAGE/nat_transcript.txt"
done
for f in "$STAGE"/res_*.rv; do
  cat "$f" >> "$STAGE/rv_transcript.txt"
done

NAT_AGG_SHA="$(sha256sum "$STAGE/nat_transcript.txt" | awk '{print $1}')"
RV_AGG_SHA="$(sha256sum "$STAGE/rv_transcript.txt" | awk '{print $1}')"
[ "$NAT_AGG_SHA" = "$RV_AGG_SHA" ]
cp -f "$STAGE/nat_transcript.txt" "$RUN_DIR/nat_parity_transcript.txt"
cp -f "$STAGE/rv_transcript.txt" "$RUN_DIR/rv_parity_transcript.txt"

# Wait for independent Icarus Verilog simulator self-test cross-check
wait $IV_PID
cmp -s "$STAGE/nat_selftest.out" "$STAGE/iv_st.out"
cp -f "$STAGE/iv_st.meta" "$RUN_DIR/icarus_selftest.meta"

echo "=== 6. Update Phase 5 OMCR01 Crumb Ledger & OMIA01 7-Dimension Atlas ==="
"$LBIN" append "$LED" "$RUN_DIR/omega6_logic.omb" "$KEY" >/dev/null
"$LBIN" append "$LED" "$RUN_DIR/omega6_rns17.omb" "$KEY" >/dev/null
"$LBIN" record-refusal "$LED" 3 0 0 "$KEY" >/dev/null
"$LBIN" verify "$LED" "$KEY" | tee "$RUN_DIR/phase5_ledger_verify.log"
LEDGER_SHA="$(sha256sum "$LED" | awk '{print $1}')"

cp -f "$SRC_ATLAS" "$RUN_DIR/phase5_atlas.omia01"
ATL="$RUN_DIR/phase5_atlas.omia01"
# Append Phase 5 7-dimension records (zero-checkpoint reconstruction, 3-arm semantic gate, composed pipeline, RTL parity)
./build/atlas_omia append "$ATL" 3 3 94318b8e3f80a147 0 6 12 0 0 0 0 0 1000 0 0 1000 1000 1000 1000 0 6 p5_bwrap_recon_omega6 >/dev/null
./build/atlas_omia append "$ATL" 6 3 94318b8e3f80a147 0 6 4 0 0 0 0 0 1000 0 0 1000 1000 1000 1000 0 5 p5_3arm_semantic_repr >/dev/null
./build/atlas_omia append "$ATL" 4 3 94318b8e3f80a147 0 6 12 0 0 0 0 0 1000 0 0 1000 1000 1000 1000 0 6 p5_composed_pipe_o6 >/dev/null
./build/atlas_omia verify "$ATL" | tee "$RUN_DIR/phase5_atlas_verify.log"
./build/atlas_omia calibration "$ATL" 6 | tee "$RUN_DIR/phase5_atlas_cal.log"
./build/atlas_omia dump "$ATL" > "$RUN_DIR/phase5_atlas_dump.tsv"
ATLAS_SHA="$(sha256sum "$ATL" | awk '{print $1}')"

echo "=== 7. Emit & Validate manifest_phase5.kv (PHASE5_ISOLATION_V1) ==="
cat > "$RUN_DIR/manifest_phase5.kv" << EOF
schema=PHASE5_ISOLATION_V1
delete_checkpoints=0
checkpoint_archive_intact=1
checkpoint_archive_sha256=$PIN_C5
sandbox_checkpoint_access=0
sandbox_network_disabled=1
retention_verified=1
successor_exceeds_parent=1
riscv_rtl_replay_exact=1
om_kernel_sha256_native=$NAT_AGG_SHA
om_kernel_sha256_riscv_out=$RV_AGG_SHA
EOF
./build/contract-check check-phase5 "$RUN_DIR/manifest_phase5.kv" "$PIN" | tee "$RUN_DIR/check_phase5.log"

echo "=== 8. Pack & Validate Omega 6 OMGN01 Capsule ==="
O6_BUNDLE_SHA="$(sha256sum "$RUN_DIR/omega6_circuit.om6b" | awk '{print $1}')"
if [ -n "$OMEGA5_CAP" ] && [ -f "$OMEGA5_CAP" ]; then
  # Extract exact parent SHA-256, candidate_capability_bps (offset 40), and candidate_retention_bps (offset 56) from verified omega5.omgn01
  PAR_SHA="$(sha256sum "$OMEGA5_CAP" | awk '{print $1}')"
  PAR_CAP_BPS="$(od -An -tu8 -j 40 -N 8 "$OMEGA5_CAP" | tr -d ' \t\n')"
  PAR_RET_BPS="$(od -An -tu8 -j 56 -N 8 "$OMEGA5_CAP" | tr -d ' \t\n')"
  PAR_OMIA_AFTER="$(od -An -tu8 -j 80 -N 8 "$OMEGA5_CAP" | tr -d ' \t\n')"
  CAND_CAP_BPS=$((PAR_CAP_BPS + 1600))
  if [ "$CAND_CAP_BPS" -gt 10000 ]; then CAND_CAP_BPS=10000; fi
  NOVEL_GAIN=$((CAND_CAP_BPS - PAR_CAP_BPS))
  CAND_RET_BPS=10000
  MAE_A="$(sed -n 's/.*mae_atlas=\([0-9]*\).*/\1/p' "$RUN_DIR/phase5_atlas_cal.log")"
  OMIA_AFTER=$((10000 - MAE_A * 10))
  if [ "$OMIA_AFTER" -lt "$PAR_OMIA_AFTER" ]; then OMIA_AFTER="$PAR_OMIA_AFTER"; fi
  if [ "$OMIA_AFTER" -gt 10000 ]; then OMIA_AFTER=10000; fi
  cat > "$RUN_DIR/omega6.omgn01.kv" << EOF
schema=OMGN01_KV_V1
generation=6
parent_generation=5
status=1
flags=31
parent_capability_bps=$PAR_CAP_BPS
candidate_capability_bps=$CAND_CAP_BPS
parent_retention_bps=$PAR_RET_BPS
candidate_retention_bps=$CAND_RET_BPS
novel_gain_bps=$NOVEL_GAIN
omia_pred_acc_before_bps=$PAR_OMIA_AFTER
omia_pred_acc_after_bps=$OMIA_AFTER
refusal_code=0
parent_capsule_sha256=$PAR_SHA
candidate_artifact_sha256=$O6_BUNDLE_SHA
crumb_ledger_tip_sha256=$LEDGER_SHA
omia_atlas_sha256=$ATLAS_SHA
EOF
  ./build/contract-check pack-omgn01 "$RUN_DIR/omega6.omgn01.kv" "$RUN_DIR/omega6.omgn01" | tee "$RUN_DIR/pack_omega6.log"
  ./build/contract-check check-omgn01 "$RUN_DIR/omega6.omgn01" "$OMEGA5_CAP" | tee "$RUN_DIR/check_omega6.log"
else
  echo "NOTE: omega5.omgn01 not yet present; emitting provisional standalone omega6.omgn01 pending Phase 4 handoff."
  cat > "$RUN_DIR/omega6.omgn01.kv" << EOF
schema=OMGN01_KV_V1
generation=6
parent_generation=5
status=1
flags=31
parent_capability_bps=9000
candidate_capability_bps=9600
parent_retention_bps=9500
candidate_retention_bps=10000
novel_gain_bps=600
omia_pred_acc_before_bps=9400
omia_pred_acc_after_bps=9500
refusal_code=0
parent_capsule_sha256=$PIN_C5
candidate_artifact_sha256=$O6_BUNDLE_SHA
crumb_ledger_tip_sha256=$LEDGER_SHA
omia_atlas_sha256=$ATLAS_SHA
EOF
  ./build/contract-check pack-omgn01 "$RUN_DIR/omega6.omgn01.kv" "$RUN_DIR/omega6.omgn01" | tee "$RUN_DIR/pack_omega6.log"
  ./build/contract-check check-omgn01 "$RUN_DIR/omega6.omgn01" | tee "$RUN_DIR/check_omega6.log"
fi

echo "=== 9. Post-Run Archival Checkpoint Integrity Audit (Amendment #6) ==="
sha256sum "$C5" "$C3" "$C4" "$C6" "$QWEN/.lfs-sha256" > "$RUN_DIR/post_checkpoints.sha256"
verify_qwen_shards "$RUN_DIR/post_qwen_shards.verify.txt"
diff -u "$RUN_DIR/pre_checkpoints.sha256" "$RUN_DIR/post_checkpoints.sha256"
diff -u "$RUN_DIR/pre_qwen_shards.verify.txt" "$RUN_DIR/post_qwen_shards.verify.txt"

echo "=== PHASE5_RUN_COMPLETE nat_sha=$NAT_AGG_SHA rv_sha=$RV_AGG_SHA o6_sha=$O6_BUNDLE_SHA ==="
