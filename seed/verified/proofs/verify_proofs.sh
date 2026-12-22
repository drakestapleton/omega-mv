#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Pure Evidentia OMEV02 replay & negative-control harness for the omc_v0 verified compiler chain.
# Authors all 7 .evp modules deterministically into build/verified/proofs/ (or PROOFS_SLABS_DIR),
# machine-checks every slab with evidentia_kernel_v2_dual (or evidentia_kernel_v2 fallback)
# --no-axioms --require-root against the pure-text pins in SLABS.tsv, asserts exact .omev2 SHA-256
# parity, verifies all 7 *-broken.evp semantic negative controls fail with rc=76, and verifies
# 1-byte certificate tamper detection (rc=74). Zero binary .omev2 files are committed to git.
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

# Pinned canonical OMEV02 Merkle root of the full 7-module chain (01..07)
PINNED_ROOT_07="c201dc545c1d87d708bef3c4a73d13f7903e7ad80895c486f1cfa9f0566328ed"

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
if [ "$UPDATE" -eq 0 ] && [ ! -f "$SLABS_TSV" ]; then
  echo "FAIL: missing slab pin manifest: $SLABS_TSV" >&2
  exit 2
fi

# 0. Policy audit: zero foreign source files, zero committed .omev2 binaries,
#    and zero axiom/quot/opaque/sorry/admit in seed/verified/proofs/
if find "$PROOFS_DIR" \( -name '*.lean' -o -name '*.c' -o -name '*.h' -o -name '*.py' -o -name '*.rs' -o -name '*.omev2' \) | grep -q .; then
  echo "FAIL: forbidden non-Evidentia source or binary .omev2 file found under $PROOFS_DIR" >&2
  exit 3
fi
for f in "$PROOFS_DIR"/0[1-7]_*.evp; do
  if grep -E '^[[:space:]]*(axiom|quot|opaque|sorry|admit)[[:space:]]' "$f" >/dev/null 2>&1; then
    echo "FAIL: forbidden axiom/quot/opaque/sorry/admit declaration in $f" >&2
    exit 3
  fi
done

mkdir -p "$SLABS_DIR"
rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR"
trap 'rm -rf "$WORK_DIR"' EXIT

echo "=== Evidentia OMEV02 Verified Compiler Proof Suite (7-Module Chain) ==="
echo "store : $STORE"
echo "kernel: $KERNEL"
echo "slabs : $SLABS_DIR"

# 1. Trusted kernel selftest
if [ "${SKIP_SELFTEST:-0}" = "1" ]; then
  echo "kernel --selftest: SKIPPED (SKIP_SELFTEST=1)"
else
  SELFTEST_OUT="$("$KERNEL" --selftest)"
  echo "kernel --selftest: $SELFTEST_OUT"
fi

# 2. Positive chain: 01 -> 02 -> 03 -> 04 -> 05 -> 06 -> 07 (zero axioms, zero open goals)
if [ "$UPDATE" -eq 1 ]; then
  UPDATE_TSV="$WORK_DIR/SLABS.tsv.new"
  cat > "$UPDATE_TSV" <<'EOF'
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Pure-text pin manifest for the 7 chained zero-axiom Evidentia OMEV02 proof slabs.
# Binary .omev2 slabs (~57 MiB total) are NOT committed to git (Interplane patch intake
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
  base_col="${base_mod:--}"

  if [ -z "$base_mod" ]; then
    enc_out="$("$STORE" author "$src" "$out")"
  else
    enc_out="$("$STORE" author "$src" "$out" "$SLABS_DIR/${base_mod}.omev2")"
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
    ver_out="$("$KERNEL" --verify-v2 "$out" --no-axioms --require-root "$want_root")"
  else
    ver_out="$("$KERNEL" --verify-v2 "$out" --no-axioms)"
  fi
  case "$ver_out" in
    *"OMEV02_KERNEL_V2_PASS"*"axiom_mask=0"*"declared_axioms=NONE"*) ;;
    *) echo "FAIL: kernel did not return zero-axiom PASS for $mod: $ver_out" >&2; exit 5 ;;
  esac

  digest="$(sha256sum "$out" | awk '{print $1}')"
  got_root="$(printf '%s\n' "$ver_out" | awk '{for (i=1;i<=NF;i++) if (substr($i,1,17)=="slab_merkle_root=") {print substr($i,18); exit}}')"

  if [ "$UPDATE" -eq 1 ]; then
    printf '%s\t%s\t%s\t%s\n' "$mod" "$base_col" "$digest" "$got_root" >> "$UPDATE_TSV"
  else
    if [ "$digest" != "$want_sha" ]; then
      echo "FAIL: sha256 mismatch for $mod (got $digest want $want_sha from SLABS.tsv)" >&2
      exit 7
    fi
    if [ "$mod" = "07_parser_roundtrip" ] && [ "$got_root" != "$PINNED_ROOT_07" ]; then
      echo "FAIL: root mismatch for 07_parser_roundtrip (got $got_root want $PINNED_ROOT_07)" >&2
      exit 7
    fi
  fi

  echo "PASS [pos] ${mod}: sha256=${digest} | ${ver_out}"
}

run_pos "01_core_semantics"     ""
run_pos "02_lower_sound"        "01_core_semantics"
run_pos "03_codegen_sound"      "02_lower_sound"
run_pos "04_enc_roundtrip"      "03_codegen_sound"
run_pos "05_end_to_end_cakeml"  "04_enc_roundtrip"
run_pos "06_isa_bytes_elf"      "05_end_to_end_cakeml"
run_pos "07_parser_roundtrip"   "06_isa_bytes_elf"

if [ "$UPDATE" -eq 1 ]; then
  mv "$UPDATE_TSV" "$SLABS_TSV"
  echo "Updated $SLABS_TSV"
fi

# 3. Verify all 42 required headline theorems across Modules 01..07 exist in final slab goals catalog
GOALS_FILE="$WORK_DIR/final.goals"
"$STORE" goals "$SLABS_DIR/07_parser_roundtrip.omev2" > "$GOALS_FILE"
THM_COUNT="$(wc -l < "$GOALS_FILE" | tr -d ' ')"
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
  Cert.certify_front_elf
do
  if ! grep -q "^goal ${thm} " "$GOALS_FILE"; then
    echo "FAIL: required theorem missing from final slab goals catalog: $thm" >&2
    exit 8
  fi
done
echo "PASS [theorems] 42/42 required headline theorems verified present across 01..07 (total proved theorems in chain: ${THM_COUNT})"

# 4. Mandatory negative controls: each *-broken.evp MUST encode cleanly (rc=0, goals=0)
#    and MUST be semantically rejected by evidentia_kernel_v2 --verify-v2 --no-axioms with rc=76.
run_neg() {
  mod="$1"
  src="$PROOFS_DIR/${mod}-broken.evp"
  base="$SLABS_DIR/${mod}.omev2"
  out="$WORK_DIR/${mod}-broken.omev2"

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

# 5. Tamper negative control: flip 1 byte in 07_parser_roundtrip.omev2 -> must reject (rc=74)
TAMPER="$WORK_DIR/07_tampered.omev2"
cp "$SLABS_DIR/07_parser_roundtrip.omev2" "$TAMPER"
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
echo "PASS [tamper] 1-byte flip on 07_parser_roundtrip.omev2: kernel rejected rc=${tamper_rc} (${tamper_out})"

echo "=== VERIFY_PROOFS_PASS (7/7 positive zero-axiom slabs, pinned_root_07=${PINNED_ROOT_07}, 7/7 rc=76 negative controls, 1/1 rc=74 tamper control) ==="
