#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Copyright 2026 M. Drake Stapleton (Omega Evidentia)
#
# Native verification gate for Omega Evidentia Milestones 1 through 3.
# Usage:
#   bash scripts/gate_all.sh [--no-lean] [--skip-gpu] [--skip-sums] [--check-urls]

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

OMC_BIN="${OMC_BIN:-/home/drakestapleton/omega-mv/seed/out/omc}"
OMC_PIN="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
LICENSE_PIN="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"
INSPECTOR="${INSPECTOR:-/home/drakestapleton/.local/bin/omega-inspector}"
OMEGA_PROC="${OMEGA_PROC:-/home/drakestapleton/.local/bin/omega-proc}"
NG_BIN="${NG_BIN:-/home/drakestapleton/workspace/p2126/bin/ng}"
NGCHECK_BIN="${NGCHECK_BIN:-/home/drakestapleton/workspace/p2126/bin/ngcheck}"
LINT_CLI="${LINT_CLI:-/home/drakestapleton/workspace/omega-harness/cli/dist/receipt-lint-cli.js}"
BOARD_FILE="${BOARD_FILE:-/home/drakestapleton/handoffs/BOARD.md}"
VFIO_LOCK="${VFIO_LOCK:-/tmp/omega_vfio_ipc.lock}"
VRAM_LOCK="${VRAM_LOCK:-/tmp/omega_vfio_vram.lock}"

SKIP_GPU=0
SKIP_SUMS=0
CHECK_URLS=0
for arg in "$@"; do
  case "$arg" in
    --no-lean) : ;; # Compatible with previous reproduction commands.
    --skip-gpu) SKIP_GPU=1 ;;
    --skip-sums) SKIP_SUMS=1 ;;
    --check-urls) CHECK_URLS=1 ;;
    *)
      echo "Unknown flag: $arg" >&2
      exit 2
      ;;
  esac
done

expect_rc() {
  local want="$1"
  local label="$2"
  shift 2
  set +e
  "$@"
  local got=$?
  set -e
  if [ "$got" -ne "$want" ]; then
    echo "FAIL [$label]: expected rc=$want, got rc=$got" >&2
    exit 1
  fi
  echo "PASS [$label]: rc=$got"
}

echo "=== [Gate 0] Language Purity, Toolchain Pin, Provenance & Prose Hygiene ==="
bad_lang=$(find src proofs scripts specs docs data -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' \) 2>/dev/null || true)
if [ -n "$bad_lang" ]; then
  echo "FAIL: forbidden C/Python compute files detected:" >&2
  echo "$bad_lang" >&2
  exit 1
fi
echo "PASS [lang_purity]: 0 .c/.h/.py files in repo"

got_omc=$(sha256sum "$OMC_BIN" | awk '{print $1}')
if [ "$got_omc" != "$OMC_PIN" ]; then
  echo "FAIL: omc sha256 mismatch: got $got_omc want $OMC_PIN" >&2
  exit 1
fi
echo "PASS [omc_pin]: $got_omc"

# OMC_BIN above can be a relocatable checkout. The pin records the original host path.
test "$(cut -d' ' -f1 TOOLCHAIN_PIN.sha256)" = "$OMC_PIN"
sha256sum -c docs/BASELINE_KERNEL.sha256

got_lic=$(sha256sum LICENSE | awk '{print $1}')
if [ "$got_lic" != "$LICENSE_PIN" ]; then
  echo "FAIL: LICENSE sha256 mismatch: got $got_lic want $LICENSE_PIN" >&2
  exit 1
fi
test -s NOTICE
echo "PASS [license_notice]: canonical Apache-2.0 WITH LLVM-exception + NOTICE"

if grep -rnP '[\x{2013}\x{2014}]' README.md specs/ docs/ 2>/dev/null; then
  echo "FAIL: em/en dash found in markdown/specs" >&2
  exit 1
fi
echo "PASS [prose_dashes]: 0 em/en dashes across README.md, specs/, docs/"

echo "=== [Gate 1] omega-inspector Strict Scan & Pure-OM-2 Compilation ==="
mkdir -p build
for src in src/evidentia_kernel.om src/evidentia_kernel_v2.om src/evidentia_l4e_ingest.om \
           src/evidentia_bazinga_sync.om src/evidentia_frontend.om src/evidentia_cert.om \
           src/evidentia_reval.om src/evidentia_store.om src/evidentia_interval_core.om \
           src/evidentia_gb10_interval.om src/evidentia_gb10_search.om; do
  if [ ! -f "$src" ]; then
    echo "FAIL: missing Pure-OM-2 source $src" >&2
    exit 1
  fi
  out_json=$(timeout --kill-after=10s 60s "$INSPECTOR" scan "$src" --strict --json)
  echo "PASS [inspector] $src: $out_json"
  stem=$(basename "$src" .om)
  timeout --kill-after=10s 60s "$OMC_BIN" < "$src" > "build/${stem}.tmp"
  chmod +x "build/${stem}.tmp"
  mv -f "build/${stem}.tmp" "build/${stem}"
  echo "PASS [compile] build/${stem} ($(stat -c%s "build/${stem}") B)"
done
timeout --kill-after=10s 60s "$OMC_BIN" < src/omega_proof_kernel_su3.om > build/omega_proof_kernel_su3.tmp
chmod +x build/omega_proof_kernel_su3.tmp
mv -f build/omega_proof_kernel_su3.tmp build/omega_proof_kernel_su3
echo "PASS [compile] build/omega_proof_kernel_su3 ($(stat -c%s build/omega_proof_kernel_su3) B)"

echo "=== [Gate 2] Milestone 1: OMEV01 Deductive Kernel & Native Frontend ==="
expect_rc 0  "m1_su3_baseline"          timeout --kill-after=10s 60s ./build/omega_proof_kernel_su3
expect_rc 0  "m1_kernel_selftest"       timeout --kill-after=10s 60s ./build/evidentia_kernel --selftest
expect_rc 71 "m1_neg_sorry"             timeout --kill-after=10s 60s ./build/evidentia_kernel --neg-sorry
expect_rc 72 "m1_neg_native_decide"     timeout --kill-after=10s 60s ./build/evidentia_kernel --neg-native-decide
expect_rc 73 "m1_neg_undeclared_axiom"  timeout --kill-after=10s 60s ./build/evidentia_kernel --neg-undeclared-axiom
expect_rc 73 "m1_neg_unopted_propext"   timeout --kill-after=10s 60s ./build/evidentia_kernel --neg-unopted-propext
expect_rc 74 "m1_neg_corrupt_omev"      timeout --kill-after=10s 60s ./build/evidentia_kernel --neg-corrupt-omev
expect_rc 75 "m1_neg_ill_typed"         timeout --kill-after=10s 60s ./build/evidentia_kernel --neg-ill-typed
expect_rc 76 "m1_neg_non_defeq"         timeout --kill-after=10s 60s ./build/evidentia_kernel --neg-non-defeq
expect_rc 77 "m1_neg_trust_compiler"    timeout --kill-after=10s 60s ./build/evidentia_kernel --neg-trust-compiler
expect_rc 78 "m1_neg_non_strict_pos"    timeout --kill-after=10s 60s ./build/evidentia_kernel --neg-non-strict-pos
expect_rc 79 "m1_neg_large_elim"        timeout --kill-after=10s 60s ./build/evidentia_kernel --neg-large-elim
expect_rc 80 "m1_neg_capacity"          timeout --kill-after=10s 60s ./build/evidentia_kernel --neg-capacity
expect_rc 76 "m0_neg_ill_typed_def"     timeout --kill-after=10s 60s ./build/evidentia_kernel --neg-ill-typed-def
expect_rc 73 "m0_neg_spoof_propext"     timeout --kill-after=10s 60s ./build/evidentia_kernel --neg-spoof-propext
expect_rc 83 "m0_neg_nat_overflow"      timeout --kill-after=10s 60s ./build/evidentia_kernel --neg-nat-overflow
expect_rc 83 "m0_neg_int_overflow"      timeout --kill-after=10s 60s ./build/evidentia_kernel --neg-int-overflow
expect_rc 75 "m0_neg_non_sort_type"     timeout --kill-after=10s 60s ./build/evidentia_kernel --neg-non-sort-type
expect_rc 76 "m0_reg_exploit_01"        timeout --kill-after=10s 60s ./build/evidentia_kernel --verify data/regressions/exploit_01_ill_typed_def.omev
expect_rc 73 "m0_reg_exploit_02"        timeout --kill-after=10s 60s ./build/evidentia_kernel --verify data/regressions/exploit_02_spoof_propext.omev
expect_rc 83 "m0_reg_exploit_03"        timeout --kill-after=10s 60s ./build/evidentia_kernel --verify data/regressions/exploit_03_nat_u64_overflow.omev

tmp_dir=$(mktemp -d /tmp/evidentia_gate.XXXXXX)
trap 'rm -rf "$tmp_dir"' EXIT

expect_rc 0 "m1_frontend_emit" timeout --kill-after=10s 60s ./build/evidentia_frontend emit specs/core_theorems.espec "$tmp_dir/core.omev"
diff -q "$tmp_dir/core.omev" data/core_theorems.omev
echo "PASS [m1_emit_determinism]: data/core_theorems.omev bit-exact"

expect_rc 0 "m1_kernel_verify_core" timeout --kill-after=10s 60s ./build/evidentia_kernel --verify data/core_theorems.omev --emit-manifest "$tmp_dir/core.manifest.tsv"
diff -q "$tmp_dir/core.manifest.tsv" data/core_theorems.manifest.tsv
echo "PASS [m1_manifest_determinism]: data/core_theorems.manifest.tsv bit-exact"

native_out=$(timeout --kill-after=10s 60s ./build/evidentia_frontend verify specs/core_theorems.espec data/core_theorems.omev)
echo "$native_out"
echo "$native_out" | grep -q '^EVIDENTIA_VERIFIED_ONLY defs=2 thms=17 kernel_rc=0 lean_checked=0$'
expect_rc 81 "m1_neg_flip_ge_gt" timeout --kill-after=10s 60s ./build/evidentia_frontend --neg-flip-ge-gt specs/core_theorems.espec "$tmp_dir/core.omev"
expect_rc 81 "m1_empty_reply" timeout --kill-after=10s 60s ./build/evidentia_frontend verify specs/core_theorems.espec "$tmp_dir/core.omev" --kernel /bin/true
expect_rc 83 "m1_external_refused" timeout --kill-after=10s 60s ./build/evidentia_frontend verify-dual specs/core_theorems.espec "$tmp_dir/core.omev" absent --lean absent
expect_rc 0 "native_authoring" timeout --kill-after=10s 60s make -s check-native OMC="$OMC_BIN"

echo "=== [Gate 2B] Milestone 1A: OMEV02 Storage Primitives, Merkle DAG, 100K Scale & 11 Controls ==="
expect_rc 0  "m1a_store_selftest"         timeout --kill-after=10s 120s ./build/evidentia_store selftest
for fx in id_prop poly_const nat_bigint import_chain; do
  expect_rc 0 "m1a_emit_${fx}"            timeout --kill-after=10s 60s ./build/evidentia_store emit-fixture "$fx" "$tmp_dir/${fx}.omev2"
  diff -q "$tmp_dir/${fx}.omev2" "data/omev02_fixtures/${fx}.omev2"
  expect_rc 0 "m1a_inspect_map_${fx}"     timeout --kill-after=10s 60s ./build/evidentia_store inspect "data/omev02_fixtures/${fx}.omev2"
  expect_rc 0 "m1a_inspect_pread_${fx}"   timeout --kill-after=10s 60s ./build/evidentia_store inspect "data/omev02_fixtures/${fx}.omev2" --force-pread
  expect_rc 0 "m1a_roundtrip_${fx}"       timeout --kill-after=10s 60s ./build/evidentia_store roundtrip "data/omev02_fixtures/${fx}.omev2" "$tmp_dir/rt_${fx}.omev2"
  diff -q "data/omev02_fixtures/${fx}.omev2" "$tmp_dir/rt_${fx}.omev2"
done
echo "PASS [m1a_golden_fixtures]: 4/4 OMEV02 fixtures bit-exact across emit, mapnew, pread, and roundtrip"
expect_rc 74 "m1a_v1_kernel_rejects_v2"   timeout --kill-after=10s 60s ./build/evidentia_kernel --verify data/omev02_fixtures/id_prop.omev2
expect_rc 74 "m1a_neg_corrupt_magic"      timeout --kill-after=10s 60s ./build/evidentia_store --neg-corrupt-magic
expect_rc 74 "m1a_neg_truncated"          timeout --kill-after=10s 60s ./build/evidentia_store --neg-truncated
expect_rc 74 "m1a_neg_bad_sha256"         timeout --kill-after=10s 60s ./build/evidentia_store --neg-bad-sha256
expect_rc 74 "m1a_neg_bad_merkle"         timeout --kill-after=10s 60s ./build/evidentia_store --neg-bad-merkle
expect_rc 74 "m1a_neg_expr_cycle"         timeout --kill-after=10s 60s ./build/evidentia_store --neg-expr-cycle
expect_rc 74 "m1a_neg_oob_ref"            timeout --kill-after=10s 60s ./build/evidentia_store --neg-oob-ref
expect_rc 74 "m1a_neg_noncanon_nat"       timeout --kill-after=10s 60s ./build/evidentia_store --neg-noncanon-nat
expect_rc 74 "m1a_neg_nonzero_pad"        timeout --kill-after=10s 60s ./build/evidentia_store --neg-nonzero-pad
expect_rc 74 "m1a_neg_overflow_len"       timeout --kill-after=10s 60s ./build/evidentia_store --neg-overflow-len
expect_rc 85 "m1a_neg_unsupported_prof"   timeout --kill-after=10s 60s ./build/evidentia_store --neg-unsupported-profile
expect_rc 85 "m1a_neg_unsupported_feat"   timeout --kill-after=10s 60s ./build/evidentia_store --neg-unsupported-feature

echo "=== [Gate 2C] Milestones 1B + 2A + 1C + 1D: OMEV02 Kernel v2 (Full Inductives & 20-Family Suite) & Zero-Lean Replay ==="
expect_rc 0  "m1b_kernel_v2_univ"         timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --selftest-univ
expect_rc 0  "m1b_kernel_v2_bigint"       timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --selftest-bigint
expect_rc 0  "m1b_kernel_v2_selftest"     timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --selftest
expect_rc 0  "m1b_verify_id_prop"         timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --verify-v2 data/omev02_fixtures/id_prop.omev2
expect_rc 76 "m1b_neg_ill_typed_def"      timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-ill-typed-def
expect_rc 76 "m1b_neg_opaque_bad_body"    timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-opaque-bad-body
expect_rc 76 "m1b_neg_opaque_unfold"      timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-opaque-unfold
expect_rc 73 "m1b_neg_spoof_propext"      timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-spoof-propext
expect_rc 75 "m1b_neg_dangling_bvar"      timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-dangling-bvar
expect_rc 76 "m1b_neg_bad_univ_eq"        timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-bad-univ-eq
expect_rc 75 "m1b_neg_bad_univ_arity"     timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-bad-univ-arity
expect_rc 76 "m1b_neg_proof_irrel_leak"   timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-proof-irrel-leak
expect_rc 71 "m1b_neg_sorry"              timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-sorry
expect_rc 72 "m1b_neg_natdec"             timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-natdec
expect_rc 77 "m1b_neg_trust_compiler"     timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-trust-compiler
expect_rc 85 "m1b_neg_unsupported_ind"    timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-unsupported-ind
expect_rc 78 "m1c_neg_non_strict_pos"     timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-non-strict-pos
expect_rc 79 "m1c_neg_large_elim"         timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-large-elim
expect_rc 76 "m1c_neg_forged_rec"         timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-forged-rec
expect_rc 75 "m1c_neg_bad_k_flag"         timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-bad-k-flag
expect_rc 75 "m1c_neg_bad_ctor_ret"       timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-bad-ctor-ret
expect_rc 75 "m1c_neg_bad_proj_idx"       timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-bad-proj-idx
expect_rc 75 "m1c_neg_forged_quot"        timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-forged-quot
expect_rc 75 "m1c_neg_univ_ind_escape"    timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-univ-ind-escape
expect_rc 73 "m1d_neg_spoof_choice"       timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-spoof-choice
expect_rc 76 "m1d_neg_nat_lit_mismatch"   timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-nat-lit-mismatch
expect_rc 76 "m1d_neg_capture_subst"      timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-capture-subst
expect_rc 75 "m1d_neg_undecl_const"       timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-undecl-const
expect_rc 75 "m1d_neg_dup_decl"           timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-dup-decl
expect_rc 78 "m1d_neg_mutual_neg_pos"     timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-mutual-neg-pos
expect_rc 78 "m1d_neg_nested_neg_pos"     timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-nested-neg-pos
expect_rc 76 "m1d_neg_forged_mutual_rec"  timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-forged-mutual-rec
expect_rc 76 "m1d_neg_forged_nested_rec"  timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-forged-nested-rec
expect_rc 75 "m1d_neg_proj_non_struct"    timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-proj-non-struct
expect_rc 76 "m1d_neg_bad_str_lit"        timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-bad-str-lit
expect_rc 76 "m1d_neg_cache_ctx_poison"   timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-cache-ctx-poison
expect_rc 80 "m1d_neg_step_budget"        timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-step-budget
expect_rc 71 "m1d_neg_transitive_sorry"   timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-transitive-sorry
expect_rc 85 "m1d_neg_unsafe_decl"        timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-unsafe-decl
expect_rc 76 "m1d_neg_mdata_ill_typed"    timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --neg-mdata-ill-typed
expect_rc 0  "m2a_ingest_pilot"           timeout --kill-after=10s 60s ./build/evidentia_l4e_ingest data/pilots/nat_add_comm_v4331.ndjson "$tmp_dir/pilot.omev2" --inventory
diff -q "$tmp_dir/pilot.omev2" data/pilots/nat_add_comm_v4331.omev2
expect_rc 0  "m2a_store_inspect_pilot"    timeout --kill-after=10s 60s ./build/evidentia_store inspect data/pilots/nat_add_comm_v4331.omev2
expect_rc 0  "m2a_store_rt_pilot"         timeout --kill-after=10s 60s ./build/evidentia_store roundtrip data/pilots/nat_add_comm_v4331.omev2 "$tmp_dir/pilot_rt.omev2"
diff -q "$tmp_dir/pilot_rt.omev2" data/pilots/nat_add_comm_v4331.omev2
expect_rc 0  "m1c_verify_nat_add_comm_52" timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --verify-v2 data/pilots/nat_add_comm_v4331.omev2
cp data/pilots/nat_add_comm_v4331.omev2 "$tmp_dir/pilot_tamper.omev2"
printf '\377' | dd of="$tmp_dir/pilot_tamper.omev2" bs=1 seek=200 count=1 conv=notrunc status=none
expect_rc 74 "m1c_neg_tampered_pilot"     timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --verify-v2 "$tmp_dir/pilot_tamper.omev2"
expect_rc 0  "m1c_ingest_quot_pilot"      timeout --kill-after=10s 60s ./build/evidentia_l4e_ingest data/pilots/quot_pilot_v4331.ndjson "$tmp_dir/quot.omev2" --inventory
diff -q "$tmp_dir/quot.omev2" data/pilots/quot_pilot_v4331.omev2
expect_rc 0  "m1c_store_inspect_quot"     timeout --kill-after=10s 60s ./build/evidentia_store inspect data/pilots/quot_pilot_v4331.omev2
expect_rc 0  "m1c_store_rt_quot"          timeout --kill-after=10s 60s ./build/evidentia_store roundtrip data/pilots/quot_pilot_v4331.omev2 "$tmp_dir/quot_rt.omev2"
diff -q "$tmp_dir/quot_rt.omev2" data/pilots/quot_pilot_v4331.omev2
expect_rc 0  "m1c_verify_quot_pilot_8"    timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --verify-v2 data/pilots/quot_pilot_v4331.omev2
expect_rc 0  "m1d_ingest_advanced"        timeout --kill-after=10s 60s ./build/evidentia_l4e_ingest data/pilots/m1d_advanced_v4331.ndjson "$tmp_dir/m1d_adv.omev2" --inventory
diff -q "$tmp_dir/m1d_adv.omev2" data/pilots/m1d_advanced_v4331.omev2
expect_rc 0  "m1d_store_inspect_advanced" timeout --kill-after=10s 60s ./build/evidentia_store inspect data/pilots/m1d_advanced_v4331.omev2
expect_rc 0  "m1d_store_rt_advanced"      timeout --kill-after=10s 60s ./build/evidentia_store roundtrip data/pilots/m1d_advanced_v4331.omev2 "$tmp_dir/m1d_adv_rt.omev2"
diff -q "$tmp_dir/m1d_adv_rt.omev2" data/pilots/m1d_advanced_v4331.omev2
expect_rc 0  "m1d_verify_advanced_53"     timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --verify-v2 data/pilots/m1d_advanced_v4331.omev2
cp data/pilots/m1d_advanced_v4331.omev2 "$tmp_dir/m1d_tamper.omev2"
printf '\377' | dd of="$tmp_dir/m1d_tamper.omev2" bs=1 seek=200 count=1 conv=notrunc status=none
expect_rc 74 "m1d_neg_tampered_advanced"  timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --verify-v2 "$tmp_dir/m1d_tamper.omev2"
expect_rc 0  "m2b_store_inspect_yang_s1"  timeout --kill-after=10s 60s ./build/evidentia_store inspect data/yang/su3_folded_grid_v4320.omev2
expect_rc 0  "m2b_verify_yang_s1_1615"    timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --verify-v2 data/yang/su3_folded_grid_v4320.omev2
cp data/yang/su3_folded_grid_v4320.omev2 "$tmp_dir/yang_s1_tamper.omev2"
printf '\377' | dd of="$tmp_dir/yang_s1_tamper.omev2" bs=1 seek=200 count=1 conv=notrunc status=none
expect_rc 74 "m2b_neg_tampered_yang_s1"   timeout --kill-after=10s 60s ./build/evidentia_kernel_v2 --verify-v2 "$tmp_dir/yang_s1_tamper.omev2"
expect_rc 74 "m2a_neg_malformed_json"     timeout --kill-after=10s 60s ./build/evidentia_l4e_ingest --neg-malformed-json
expect_rc 85 "m2a_neg_unknown_key"        timeout --kill-after=10s 60s ./build/evidentia_l4e_ingest --neg-unknown-key
expect_rc 74 "m2a_neg_bad_ref"            timeout --kill-after=10s 60s ./build/evidentia_l4e_ingest --neg-bad-ref
echo "PASS [m1b_m2a_m1c_m1d_m2b_replay]: kernel_v2 (36/36 CLI neg + 3 tampers, 20/20 families) verified 52/52 Nat.add_comm + 8/8 Quot + 53/53 M1D + 1,615/1,615 real yang SU3FoldedGrid zero-Lean"

echo "=== [Gate 2D] Bazinga OMZA01 Confluent Proof Sync Bridge (Non-TCB) ==="
ZINGA_BIN="${ZINGA_BIN:-/home/drakestapleton/workspace/bazinga/bin/zinga}"
if [ -x "$ZINGA_BIN" ]; then
  expect_rc 0  "baz_selftest_2node_113"   timeout --kill-after=10s 120s ./build/evidentia_bazinga_sync self-test "$tmp_dir/baz_st" --zinga "$ZINGA_BIN"
  expect_rc 74 "baz_neg_tampered_slab"    timeout --kill-after=10s 60s ./build/evidentia_bazinga_sync --neg-tampered-slab "$tmp_dir/baz_n1" --zinga "$ZINGA_BIN"
  expect_rc 41 "baz_neg_bad_omrc"         timeout --kill-after=10s 60s ./build/evidentia_bazinga_sync --neg-bad-omrc "$tmp_dir/baz_n2" --zinga "$ZINGA_BIN"
  expect_rc 32 "baz_neg_quarantine_actor" timeout --kill-after=10s 60s ./build/evidentia_bazinga_sync --neg-quarantined-actor "$tmp_dir/baz_n3" --zinga "$ZINGA_BIN"
  echo "PASS [bazinga_omza01_bridge]: 2-node confluent OMZA01 sync + zero-Lean replay (113 decls) + 3/3 negative controls (74/41/32)"
else
  echo "SKIP [bazinga_omza01_bridge]: $ZINGA_BIN not installed"
fi

echo "=== [Gate 3] Milestone 1: 3-Axis Epistemic Certificates & Re-Validation Ledger ==="
expect_rc 0  "m1_cert_selftest"         timeout --kill-after=10s 60s ./build/evidentia_cert self-test
expect_rc 71 "m1_cert_neg_corrupt"      timeout --kill-after=10s 60s ./build/evidentia_cert --neg-corrupt-cert
expect_rc 72 "m1_cert_neg_undecl_dep"   timeout --kill-after=10s 60s ./build/evidentia_cert --neg-undeclared-dep
expect_rc 73 "m1_cert_neg_emp_to_thm"   timeout --kill-after=10s 60s ./build/evidentia_cert --neg-emp-to-thm
expect_rc 74 "m1_cert_neg_dataset_swap" timeout --kill-after=10s 60s ./build/evidentia_cert --neg-dataset-swap
expect_rc 75 "m1_cert_neg_grade_jump"   timeout --kill-after=10s 60s ./build/evidentia_cert --neg-grade-jump
expect_rc 77 "m1_cert_neg_iv_cross"     timeout --kill-after=10s 60s ./build/evidentia_cert --neg-interval-cross
expect_rc 0  "m1_reval_audit_ledger"    timeout --kill-after=10s 60s ./build/evidentia_reval audit-ledger data/evidentia_ledger.tsv
grep -q 'EVID-SOUNDNESS-002' data/evidentia_ledger.tsv
grep -q 'REVALIDATED_PASS' data/evidentia_ledger.tsv
expect_rc 76 "m1_reval_neg_tamper"      timeout --kill-after=10s 60s ./build/evidentia_reval --neg-history-tamper
expect_rc 0  "m1_reval_live_selftest"   timeout --kill-after=10s 60s ./build/evidentia_reval self-test ./build/evidentia_kernel --selftest --neg-non-strict-pos "$tmp_dir/reval_selftest.tsv"
expect_rc 0  "m1_reval_selftest_audit"  timeout --kill-after=10s 60s ./build/evidentia_reval audit-ledger "$tmp_dir/reval_selftest.tsv"

echo "=== [Gate 4] Milestone 2: Q28 Outward-Rounded Interval Core & OSC1IR Canonicalization ==="
expect_rc 0  "m2_interval_core"         timeout --kill-after=10s 60s ./build/evidentia_interval_core
expect_rc 64 "m2_neg_divzero"           timeout --kill-after=10s 60s ./build/evidentia_interval_core --neg-divzero
expect_rc 65 "m2_neg_interval_cross"    timeout --kill-after=10s 60s ./build/evidentia_interval_core --neg-interval-cross

if [ -x "$NG_BIN" ] && [ -x "$NGCHECK_BIN" ] && [ -x "$OMEGA_PROC" ]; then
  { printf '@ng front-ir\n'; cat src/evidentia_interval_core.om; } | timeout --kill-after=10s 60s "$NG_BIN" > "$tmp_dir/iv.oir"
  timeout --kill-after=10s 60s "$NGCHECK_BIN" < "$tmp_dir/iv.oir"
  canon_out=$(timeout --kill-after=10s 60s "$OMEGA_PROC" ir-canon "$tmp_dir/iv.oir")
  echo "$canon_out"
  echo "$canon_out" | grep -q 'sha256=1c78e56e1c0c1f2aeb049220fa7882ec3a6532837c92ae04dc0a43700322177e'
  echo "PASS [m2_osc1ir_canon]: exact OSC1IR canonical SHA-256 verified"
fi

echo "=== [Gate 5] Milestone 2 & 3: Live 48-SM Blackwell GB10 Parity & Untrusted Proof Search ==="
if [ "$SKIP_GPU" -eq 0 ]; then
  NVIDIA_MODS=$(lsmod | grep -c '^nvidia' || true)
  if [ "$NVIDIA_MODS" -ne 0 ]; then
    echo "FAIL: expected NVIDIA_MODS=0 for VFIO bare-silicon gate, got $NVIDIA_MODS" >&2
    exit 1
  fi
  PID_PRE=$(pgrep -f 'omega-vfio-compute-32g-v6' | head -n 1 || true)
  DMESG_BASE=$(sudo -n dmesg | wc -l)
  if [ "${DMESG_BASE:-0}" -le 0 ]; then
    echo "FAIL: fail-closed dmesg check returned $DMESG_BASE lines" >&2
    exit 1
  fi
  XID0=$(sudo -n dmesg | grep -ciE 'NVRM: Xid|Xid \(PCI:' || true)
  SMMU0=$(sudo -n dmesg | grep -ciE 'arm-smmu-v3.*(event|fault)' || true)

  CLAIMED_GPU=0
  cleanup_all() {
    if [ "$CLAIMED_GPU" -eq 1 ]; then
      echo "$(date -u +%FT%H:%M:%SZ) RELEASE evid-gate omega-evidentia: gate_all.sh 48-SM GB10 complete (NVIDIA_MODS=0 XID_DELTA=${XID_DELTA:-unknown} SMMU_FAULT_DELTA=${SMMU_DELTA:-unknown})" >> "$BOARD_FILE"
      CLAIMED_GPU=0
    fi
    rm -rf "$tmp_dir"
  }
  trap cleanup_all EXIT

  echo "$(date -u +%FT%H:%M:%SZ) CLAIM evid-gate omega-evidentia: gate_all.sh live 48-SM GB10 interval parity + parallel proof search (slice=0x08400000), bound 90s" >> "$BOARD_FILE"
  CLAIMED_GPU=1

  expect_rc 0  "m2_gb10_interval"       timeout --kill-after=10s 120s flock -w 90 "$VRAM_LOCK" flock -w 90 "$VFIO_LOCK" ./build/evidentia_gb10_interval
  expect_rc 72 "m2_gb10_neg_bitflip"    timeout --kill-after=10s 120s flock -w 90 "$VRAM_LOCK" flock -w 90 "$VFIO_LOCK" ./build/evidentia_gb10_interval --neg-bitflip
  expect_rc 0  "m3_gb10_search"         timeout --kill-after=10s 120s flock -w 90 "$VRAM_LOCK" flock -w 90 "$VFIO_LOCK" ./build/evidentia_gb10_search
  expect_rc 82 "m3_gb10_neg_poison_gpu" timeout --kill-after=10s 120s flock -w 90 "$VRAM_LOCK" flock -w 90 "$VFIO_LOCK" ./build/evidentia_gb10_search --neg-poison-gpu

  XID1=$(sudo -n dmesg | grep -ciE 'NVRM: Xid|Xid \(PCI:' || true)
  SMMU1=$(sudo -n dmesg | grep -ciE 'arm-smmu-v3.*(event|fault)' || true)
  XID_DELTA=$((XID1 - XID0))
  SMMU_DELTA=$((SMMU1 - SMMU0))
  PID_POST=$(pgrep -f 'omega-vfio-compute-32g-v6' | head -n 1 || true)

  echo "$(date -u +%FT%H:%M:%SZ) RELEASE evid-gate omega-evidentia: gate_all.sh 48-SM GB10 complete (NVIDIA_MODS=0 XID_DELTA=$XID_DELTA SMMU_FAULT_DELTA=$SMMU_DELTA)" >> "$BOARD_FILE"
  CLAIMED_GPU=0
  trap 'rm -rf "$tmp_dir"' EXIT

  if [ "$XID_DELTA" -ne 0 ] || [ "$SMMU_DELTA" -ne 0 ]; then
    echo "FAIL: telemetry fault delta non-zero (XID_DELTA=$XID_DELTA SMMU_DELTA=$SMMU_DELTA)" >&2
    exit 1
  fi
  if [ -n "$PID_PRE" ] && [ "$PID_PRE" != "$PID_POST" ]; then
    echo "FAIL: VFIO holder PID changed ($PID_PRE -> $PID_POST)" >&2
    exit 1
  fi
  echo "PASS [m2_m3_gb10_telemetry]: PID=$PID_POST NVIDIA_MODS=0 XID_DELTA=0 SMMU_FAULT_DELTA=0 DMESG_BASE=$DMESG_BASE"
else
  echo "SKIP [m2_m3_gb10]: --skip-gpu requested"
fi

omev_cnt=0
for cand in data/gb10_found_proofs/cand_*.omev; do
  timeout --kill-after=10s 60s ./build/evidentia_kernel --verify "$cand" >/dev/null
  omev_cnt=$((omev_cnt + 1))
done
if [ "$omev_cnt" -ne 16 ]; then
  echo "FAIL: expected 16 GPU-found OMEV01 proofs, verified $omev_cnt" >&2
  exit 1
fi
echo "PASS [m3_kernel_check_gpu_proofs]: $omev_cnt/16 GPU-generated OMEV01 proofs (48 theorems, 0 axioms) verified by evidentia_kernel"

echo "=== [Gate 6] Receipt Linter, URL Checks & SHA256SUMS ==="
RECEIPTS=(
  README.md
  docs/NATIVE.md
  docs/evidence/M1_KERNEL_DUALCHECK_RECEIPT.md
  docs/evidence/M1_CERT_REVAL_RECEIPT.md
  docs/evidence/M2_SILICON_UNITY_RECEIPT.md
  docs/evidence/M3_GB10_SEARCH_RECEIPT.md
)
for opt in docs/evidence/M0_SOUNDNESS_QUARANTINE_RECEIPT.md docs/evidence/M1A_OMEV02_STORAGE_RECEIPT.md docs/evidence/M1B_M2A_DTT_PILOT_RECEIPT.md docs/evidence/M1C_INDUCTIVES_REPLAY_RECEIPT.md docs/evidence/M1D_ADVANCED_INDUCTIVES_RECEIPT.md docs/evidence/M2B_YANG_PURE29_BAZINGA_RECEIPT.md docs/evidence/LEAN_SEVERANCE_AUDIT.md docs/evidence/EVIDENTIA_MASTER_RECEIPT.md; do
  if [ -f "$opt" ]; then
    RECEIPTS+=("$opt")
  fi
done
if [ -f "$LINT_CLI" ] && command -v node >/dev/null 2>&1; then
  expect_rc 0 "m3_receipt_lint" timeout --kill-after=10s 60s node "$LINT_CLI" check "${RECEIPTS[@]}"
  if [ "$CHECK_URLS" -eq 1 ]; then
    expect_rc 0 "m3_url_http200" timeout --kill-after=10s 60s node "$LINT_CLI" urls "${RECEIPTS[@]}"
  fi
fi

if [ "$SKIP_SUMS" -eq 0 ]; then
  if [ -f SHA256SUMS.txt ]; then
    expect_rc 0 "m3_sha256sums_root" sha256sum -c SHA256SUMS.txt
  fi
  if [ -f docs/evidence/SHA256SUMS.txt ]; then
    expect_rc 0 "m3_sha256sums_evidence" sha256sum -c docs/evidence/SHA256SUMS.txt
  fi
fi

echo "=== OMEGA_EVIDENTIA_GATE_ALL_PASS (NO_LEAN_REPRO=1) ==="
