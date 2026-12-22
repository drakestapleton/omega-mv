#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Pure Evidentia OMEV02 replay & negative-control harness for the omc_v0 verified compiler chain.
# Authors all 11 .evp modules (01..11) deterministically into build/verified/proofs/ (or PROOFS_SLABS_DIR),
# machine-checks every slab with evidentia_kernel_v2_dual (or evidentia_kernel_v2 fallback)
# --no-axioms --require-root against the pure-text pins in SLABS.tsv, asserts exact SLABS.tsv and
# .omev2 SHA-256 parity, verifies all 118 required headline theorems across 01..11, verifies all
# 11 *-broken.evp semantic negative controls fail with rc=76, and verifies 1-byte certificate tamper
# detection on 11_kernel_metatheory.omev2 (rc=74). Zero binary .omev2 files are committed to git.
# Zero C/Python/Rust/Lean invoked.

set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)"
PROOFS_DIR="$ROOT/seed/verified/proofs"
SLABS_DIR="${PROOFS_SLABS_DIR:-$ROOT/build/verified/proofs}"
SLABS_TSV="$PROOFS_DIR/SLABS.tsv"
WORK_DIR="$ROOT/build/verified/proofs_check"

STORE="${EVIDENTIA_STORE:-$ROOT/build/verified/prover/bin/evidentia_store}"
if [ -n "${EVIDENTIA_KERNEL:-}" ]; then
  KERNEL="$EVIDENTIA_KERNEL"
elif [ -x "$ROOT/build/verified/prover/bin/evidentia_kernel_v2_dual" ]; then
  KERNEL="$ROOT/build/verified/prover/bin/evidentia_kernel_v2_dual"
else
  KERNEL="$ROOT/build/verified/prover/bin/evidentia_kernel_v2"
fi

# Pinned canonical OMEV02 Merkle root of the full 11-module chain (01..11) and SLABS.tsv SHA-256
PINNED_ROOT_11="88eb08f88a6ef41c6527114a9828e5459563f50c6d68b5722e4fef7b71d569f5"
PINNED_SLABS_TSV_SHA256="454aa306fed2f54f1c571038cac39f5c85124d0aac0647b44363940e94343f1c"

UPDATE=0
if [ "${1:-}" = "--update" ]; then
  UPDATE=1
fi

if [ ! -x "$STORE" ]; then
  echo "FAIL: evidentia_store not found or not executable: $STORE" >&2
  exit 2
fi
if [ ! -x "$KERNEL" ]; then
  echo "FAIL: evidentia_kernel_v2 not found or not executable: $KERNEL" >&2
  exit 2
fi
if [ "$UPDATE" -eq 0 ]; then
  if [ ! -f "$SLABS_TSV" ]; then
    echo "FAIL: missing slab pin manifest: $SLABS_TSV" >&2
    exit 2
  fi
  GOT_SLABS_TSV_SHA="$(sha256sum "$SLABS_TSV" | awk '{print $1}')"
  if [ "$GOT_SLABS_TSV_SHA" != "$PINNED_SLABS_TSV_SHA256" ]; then
    echo "FAIL: SLABS.tsv sha256 mismatch (got $GOT_SLABS_TSV_SHA want $PINNED_SLABS_TSV_SHA256)" >&2
    exit 2
  fi
fi

# 0. Policy audit: zero foreign source files, zero committed .omev2 binaries,
#    and zero axiom/quot/opaque/sorry/admit in seed/verified/proofs/
if find "$PROOFS_DIR" \( -name '*.lean' -o -name '*.c' -o -name '*.h' -o -name '*.py' -o -name '*.rs' -o -name '*.omev2' \) | grep -q .; then
  echo "FAIL: forbidden non-Evidentia source or binary .omev2 file found under $PROOFS_DIR" >&2
  exit 3
fi
for f in "$PROOFS_DIR"/*.evp; do
  if grep -E '^[[:space:]]*(axiom|quot|opaque|sorry|admit)[[:space:]]' "$f" >/dev/null 2>&1; then
    echo "FAIL: forbidden axiom/quot/opaque/sorry/admit declaration in $f" >&2
    exit 3
  fi
done

mkdir -p "$SLABS_DIR"
rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR"
trap 'rm -rf "$WORK_DIR"' EXIT

echo "=== Evidentia OMEV02 Verified Compiler Proof Suite (11-Module Chain) ==="
echo "store : $STORE"
echo "kernel: $KERNEL"
echo "slabs : $SLABS_DIR"
if [ "$UPDATE" -eq 0 ]; then
  echo "manifest: $SLABS_TSV (sha256=${PINNED_SLABS_TSV_SHA256})"
fi

# 1. Trusted kernel selftest
if [ "${SKIP_SELFTEST:-0}" = "1" ]; then
  echo "kernel --selftest: SKIPPED (SKIP_SELFTEST=1)"
else
  SELFTEST_OUT="$("$KERNEL" --selftest)"
  echo "kernel --selftest: $SELFTEST_OUT"
fi

# 2. Positive chain: 01 -> 02 -> ... -> 11 (zero axioms, zero open goals)
if [ "$UPDATE" -eq 1 ]; then
  UPDATE_TSV="$WORK_DIR/SLABS.tsv.new"
  cat > "$UPDATE_TSV" <<'EOF'
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Pure-text pin manifest for the 11 chained zero-axiom Evidentia OMEV02 proof slabs.
# Binary .omev2 slabs (~118 MiB total) are NOT committed to git (Interplane patch intake
# rejects binary patches); sh seed/verified/proofs/verify_proofs.sh builds them
# deterministically into build/verified/proofs/ and verifies exact SHA-256 + Merkle root.
# Columns: module	base_module	omev2_sha256	slab_merkle_root
EOF
fi

run_pos() {
  mod="$1"
  base_mod="$2"
  src="$PROOFS_DIR/${mod}.evp"
  out="$SLABS_DIR/${mod}.omev2"
  tmp_out="$WORK_DIR/${mod}.omev2"
  base_col="${base_mod:--}"

  rm -f "$tmp_out"
  if [ -z "$base_mod" ]; then
    enc_out="$("$STORE" author "$src" "$tmp_out")"
  else
    enc_out="$("$STORE" author "$src" "$tmp_out" "$SLABS_DIR/${base_mod}.omev2")"
  fi

  case "$enc_out" in
    *"goals=0"*) ;;
    *) echo "FAIL: open goals or unexpected author output for $mod: $enc_out" >&2; exit 4 ;;
  esac

  want_sha=""
  want_root=""
  if [ "$UPDATE" -eq 0 ]; then
    pin_row="$(awk -F'\t' -v m="$mod" '!/^#/ && $1==m {print $2"\t"$3"\t"$4}' "$SLABS_TSV")"
    if [ -z "$pin_row" ]; then
      echo "FAIL: missing pin row for $mod in $SLABS_TSV" >&2
      exit 6
    fi
    want_base="$(printf '%s' "$pin_row" | awk -F'\t' '{print $1}')"
    want_sha="$(printf '%s' "$pin_row" | awk -F'\t' '{print $2}')"
    want_root="$(printf '%s' "$pin_row" | awk -F'\t' '{print $3}')"
    if [ "$want_base" != "$base_col" ]; then
      echo "FAIL: base mismatch for $mod in $SLABS_TSV (got $want_base expected $base_col)" >&2
      exit 6
    fi
    ver_out="$("$KERNEL" --verify-v2 "$tmp_out" --no-axioms --require-root "$want_root")"
  else
    ver_out="$("$KERNEL" --verify-v2 "$tmp_out" --no-axioms)"
  fi
  case "$ver_out" in
    *"OMEV02_KERNEL_V2_PASS"*"axiom_mask=0"*"declared_axioms=NONE"*) ;;
    *) echo "FAIL: kernel did not return zero-axiom PASS for $mod: $ver_out" >&2; exit 5 ;;
  esac

  digest="$(sha256sum "$tmp_out" | awk '{print $1}')"
  got_root="$(printf '%s\n' "$ver_out" | awk '{for (i=1;i<=NF;i++) if (substr($i,1,17)=="slab_merkle_root=") {print substr($i,18); exit}}')"

  if [ "$UPDATE" -eq 1 ]; then
    printf '%s\t%s\t%s\t%s\n' "$mod" "$base_col" "$digest" "$got_root" >> "$UPDATE_TSV"
  else
    if [ "$digest" != "$want_sha" ]; then
      echo "FAIL: sha256 mismatch for $mod (got $digest want $want_sha from SLABS.tsv)" >&2
      exit 7
    fi
    if [ "$mod" = "11_kernel_metatheory" ] && [ "$got_root" != "$PINNED_ROOT_11" ]; then
      echo "FAIL: root mismatch for 11_kernel_metatheory (got $got_root want $PINNED_ROOT_11)" >&2
      exit 7
    fi
  fi

  mv -f "$tmp_out" "$out"
  echo "PASS [pos] ${mod}: sha256=${digest} | ${ver_out}"
}

run_pos "01_core_semantics"     ""
run_pos "02_lower_sound"        "01_core_semantics"
run_pos "03_codegen_sound"      "02_lower_sound"
run_pos "04_enc_roundtrip"      "03_codegen_sound"
run_pos "05_end_to_end_cakeml"  "04_enc_roundtrip"
run_pos "06_isa_bytes_elf"      "05_end_to_end_cakeml"
run_pos "07_parser_roundtrip"   "06_isa_bytes_elf"
run_pos "08_ascii_lexer_parser" "07_parser_roundtrip"
run_pos "09_word64_ring_euclid" "08_ascii_lexer_parser"
run_pos "10_cakeml_sealer_bft"  "09_word64_ring_euclid"
run_pos "11_kernel_metatheory"  "10_cakeml_sealer_bft"

if [ "$UPDATE" -eq 1 ]; then
  mv "$UPDATE_TSV" "$SLABS_TSV"
  echo "Updated $SLABS_TSV"
fi

# 3. Verify all 118 required headline theorems across Modules 01..11 exist in final slab goals catalog
GOALS_FILE="$WORK_DIR/final.goals"
"$STORE" goals "$SLABS_DIR/11_kernel_metatheory.omev2" > "$GOALS_FILE"
THM_COUNT="$(wc -l < "$GOALS_FILE" | tr -d ' ')"
REQ_COUNT=0
for thm in \
  WordOps.inhabited \
  Core.core_deterministic \
  Core.divZero_traps \
  Core.whileBoundZero_traps \
  Core.whileFalse_noTrap \
  Lower.lowerExpr_sound \
  Lower.lowerStmt_sound \
  Lower.lower_sound \
  Codegen.fetch_append \
  Codegen.run_compose \
  Codegen.emitLi_sound \
  Codegen.codegenOps_sound \
  Codegen.codegenStmt_sound \
  Codegen.codegen_sound \
  RvCodec.enc_dec_roundtrip \
  RvCodec.illegal_zero_none \
  RvCodec.bad_slli_hi6_none \
  Compiler.compile_end_to_end \
  CakeML.cakeml_ddc_closure \
  CakeML.thompson_fixpoint_insufficient \
  Bytes.wfStmtFullB_sound \
  Bytes.compileToWords_ok \
  Bytes.stepWord_refines_stepInsn \
  Bytes.compileToWords_sound \
  Bytes.compile_words_end_to_end \
  Elf64.word32_bytes_roundtrip \
  Elf64.emit_parse_roundtrip \
  Elf64.emit_is_wx \
  Elf64.rwx_rejected \
  Elf64.compile_elf_end_to_end \
  CakeML.cakeml_elf_ddc_closure \
  Front.parseExpr_printExpr \
  Front.printExpr_injective \
  Front.parseStmt_printStmt \
  Front.parseProg_printStmt \
  Front.printStmt_injective \
  Front.printStmt_prefix_free \
  Front.parseProg_rejects_trailing \
  Front.full_pipeline_parse_sound \
  Front.full_pipeline_end_to_end \
  Cert.certify_elf \
  Cert.certify_front_elf \
  ByteFront.decToNat_natToDigits \
  ByteFront.parseHex16_printWord64HexDigits \
  ByteFront.lex_printToks_roundtrip \
  ByteFront.parseSrc_printSrc_roundtrip \
  ByteFront.printSrc_injective \
  ByteFront.bytes_to_elf_parse_sound \
  ByteFront.bytes_to_elf_end_to_end \
  Cert.certify_src_to_elf \
  Cert.certify_src_to_elf_wf \
  Cert.certify_src_sound \
  ByteFront.gcd_parse_ok \
  ByteFront.wrap64_parse_ok \
  Arith64.add_comm \
  Arith64.add_assoc \
  Arith64.sub_self \
  Arith64.sub_add_cancel \
  Arith64.add_sub_cancel \
  Arith64.sub_zero_r \
  Arith64.cmp_refl \
  Arith64.cmp_eq_iff \
  Arith64.cmp_antisym \
  Arith64.cmp_trans \
  Arith64.ltu_irrefl \
  Arith64.ltu_asymm \
  Arith64.ltu_trans \
  Arith64.mul_zero_l \
  Arith64.mul_zero_r \
  Arith64.mul_one_l \
  Arith64.mul_one_r \
  Arith64.mul_comm \
  Arith64.mul_assoc \
  Arith64.mul_add_dist_r \
  Arith64.divStep_euclid_inv \
  Arith64.divu_euclid_rem_lt \
  Arith64.divu_euclid_eq \
  Arith64.divu_one \
  Arith64.divu_self \
  CakeML.concrete_H_src_correct \
  CakeML.concrete_H_T_accurate \
  CakeML.concrete_H_ddc_eq \
  CakeML.concrete_unconditional_elf_soundness \
  CakeML.bft4_quorum_elf_soundness \
  Sealer.dual_isa_single_fault_eliminated \
  Sealer.admit_src_to_elf_sound \
  Sealer.admitRc_zero_sound \
  Sealer.reject_bad_base \
  Sealer.reject_forged_goal \
  Sealer.reject_nonzero_axiom_mask \
  Sealer.reject_src_mismatch \
  Sealer.reject_elf_mismatch \
  Sealer.reject_oracle_divergence \
  Sealer.no_goal_pin_insufficient \
  Sealer.single_oracle_insufficient \
  KernelMeta.univ_ltb_iff \
  KernelMeta.univ_irrefl \
  KernelMeta.univ_ltb_irrefl \
  KernelMeta.univ_trans \
  KernelMeta.univ_asymm \
  KernelMeta.corett_renaming \
  KernelMeta.corett_weakening \
  KernelMeta.corett_psubst_pres \
  KernelMeta.corett_subst_pres \
  KernelMeta.corett_subject_reduction \
  KernelMeta.corett_multi_step_pres \
  KernelMeta.corett_soundness_model \
  KernelMeta.corett_consistent \
  KernelMeta.corett_progress \
  KernelMeta.axiom_mask_zero_iff \
  KernelMeta.zero_axiom_env_consistent \
  KernelMeta.unchecked_axiom_inconsistent \
  KernelMeta.unchecked_axiom_breaks_consistency \
  KernelMeta.hasNoAxiom_nth \
  KernelMeta.merkle_binds_chain_eq \
  KernelMeta.merkle_binds_chain \
  KernelMeta.merkle_binds_prefix_root \
  KernelMeta.merkle_tamper_changes_root
do
  REQ_COUNT=$((REQ_COUNT + 1))
  if ! grep -q "^goal ${thm} " "$GOALS_FILE"; then
    echo "FAIL: required theorem missing from final slab goals catalog: $thm" >&2
    exit 8
  fi
done
echo "PASS [theorems] ${REQ_COUNT}/${REQ_COUNT} required headline theorems verified present across 01..11 (total proved theorems in chain: ${THM_COUNT})"

# 4. Mandatory negative controls: each *-broken.evp MUST encode cleanly (rc=0, goals=0)
#    and MUST be semantically rejected by evidentia_kernel_v2 --verify-v2 --no-axioms with rc=76.
run_neg() {
  mod="$1"
  src="$PROOFS_DIR/${mod}-broken.evp"
  base="$SLABS_DIR/${mod}.omev2"
  out="$WORK_DIR/${mod}-broken.omev2"

  rm -f "$out"
  enc_out="$("$STORE" author "$src" "$out" "$base")"
  case "$enc_out" in
    *"goals=0"*) ;;
    *) echo "FAIL: broken control $mod did not encode cleanly: $enc_out" >&2; exit 9 ;;
  esac

  set +e
  ver_out="$("$KERNEL" --verify-v2 "$out" --no-axioms 2>&1)"
  rc="$?"
  set -e

  if [ "$rc" -ne 76 ]; then
    echo "FAIL: broken control ${mod}-broken expected kernel rc=76 (K_ERR_DEFEQ), got rc=$rc ($ver_out)" >&2
    exit 10
  fi
  echo "PASS [neg] ${mod}-broken: encoded cleanly, kernel rejected rc=${rc} (${ver_out})"
}

run_neg "01_core_semantics"
run_neg "02_lower_sound"
run_neg "03_codegen_sound"
run_neg "04_enc_roundtrip"
run_neg "05_end_to_end_cakeml"
run_neg "06_isa_bytes_elf"
run_neg "07_parser_roundtrip"
run_neg "08_ascii_lexer_parser"
run_neg "09_word64_ring_euclid"
run_neg "10_cakeml_sealer_bft"
run_neg "11_kernel_metatheory"

# 5. Tamper negative control: flip 1 byte in 11_kernel_metatheory.omev2 -> must reject (rc=74)
TAMPER="$WORK_DIR/11_tampered.omev2"
cp "$SLABS_DIR/11_kernel_metatheory.omev2" "$TAMPER"
# Flip byte at offset 16 (inside OMEV02 header/digest area) using POSIX dd + printf
orig_oct="$(od -An -j16 -N1 -to1 "$TAMPER" | tr -d ' \n')"
if [ "$orig_oct" = "000" ]; then
  flip_oct="001"
else
  flip_oct="000"
fi
printf "\\$flip_oct" | dd of="$TAMPER" bs=1 seek=16 count=1 conv=notrunc 2>/dev/null

set +e
tamper_out="$("$KERNEL" --verify-v2 "$TAMPER" --no-axioms 2>&1)"
tamper_rc="$?"
set -e
if [ "$tamper_rc" -ne 74 ]; then
  echo "FAIL: 1-byte tampered certificate expected rc=74 (K_ERR_CORRUPT), got rc=${tamper_rc} (${tamper_out})" >&2
  exit 11
fi
echo "PASS [tamper] 1-byte flip on 11_kernel_metatheory.omev2: kernel rejected rc=${tamper_rc} (${tamper_out})"

echo "=== VERIFY_PROOFS_PASS (11/11 positive zero-axiom slabs, pinned_root_11=${PINNED_ROOT_11}, 11/11 rc=76 negative controls, 1/1 rc=74 tamper control) ==="
