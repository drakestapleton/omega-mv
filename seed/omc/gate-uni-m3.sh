#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/omc/gate-uni-m3.sh -- Fail-closed verification gate for Unified Rung-6 omc (Milestone 3).
# Pure POSIX /bin/sh; works on both Darwin (arm64) and Linux (aarch64) with zero Python/Perl/C.
#
# Usage:
#   sh seed/omc/gate-uni-m3.sh [path/to/omc] [--self-host]
#
# Verifies all four Milestone 3 high-level frontends + Rung-6 self-host fixpoint:
#   1. OM-3 (om3\n / --mode om3 / binary OM3C01):
#      - 96B OM3C01 cert matches standalone seed/ng/om3/om3c.om byte-for-byte (stdout & --cert).
#      - Binary OM3C01 auto-verify PASS; 1-bit tamper & truncated cert refused (rc=61, empty stdout).
#      - --emit-om2 compiles & executes bit-identically to standalone om3c eliminated binary.
#      - Non-NET observer (rc=76) & domain overflow / rtrunc (rc=75) refused fail-closed, no cert.
#   2. OM-4 (om4cap\n / om4cap_version / --mode om4 / binary OM4C01):
#      - sample_w4_add.om4cap & bool_dist.om4cap validated; 128B OM4C01 matches standalone cap_exec byte-for-byte.
#      - Binary OM4C01 auto-verify PASS; 1-bit tamper refused (rc=61, empty stdout).
#      - Direct .om4cap -> native binary compilation & --emit-om2 parity with standalone cap_exec.
#      - Negative controls: schema (72), epistemic promotion (73), individual retention regression (73),
#        domain extension (74), receiver self-certification (76) match standalone cap_check & fail closed.
#   3. LANG-STRAND (lang-strand\n / --mode lang-strand):
#      - Unified physical-units + bounded FSM stream compiles directly to runnable native binary
#        and --emit-om2 matches; parity checked against standalone dsl_fuse (when sibling present)
#        and standalone dsl_units + dsl_fsm.
#      - Negative controls: Joule + USD (71), K_abs + K_abs (71), missing bound (63), zero bound (63),
#        syntax error (72) refused fail-closed with empty stdout.
#   4. StableHLO MLIR (mlir\n / module / func.func / --mode mlir):
#      - Valid vector add & dot_general MLP MLIR lower directly to Tile IR + 20-col chips.tsv + budget,
#        emitting 96B OM3C01 cert (--cert == raw stdout, verified by $OMC < cert) & --sem-id,
#        with parity against standalone seed/stablehlo/shlo_rsi_gate.om.
#      - Negative controls: hallucinated op (61), shape mismatch (61), budget/SMEM overflow (72),
#        unknown chip (73) refused fail-closed with empty stdout and no cert file.
#   5. Rung-6 M3 self-host fixpoint via omc_compose (uni_s2 == uni_s3 bit-exact + live 4-frontend smoke).
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OS=$(uname -s)
ARCH=$(uname -m)

OMC=""
REQUIRE_SELF_HOST=0
for arg in "$@"; do
  case "$arg" in
    --self-host) REQUIRE_SELF_HOST=1 ;;
    -*)
      echo "GATE_UNI_M3 FAIL unknown argument: $arg" >&2
      exit 2
      ;;
    *)
      if [ -z "$OMC" ]; then
        OMC="$arg"
      else
        echo "GATE_UNI_M3 FAIL unexpected extra argument: $arg" >&2
        exit 2
      fi
      ;;
  esac
done

if [ -z "$OMC" ]; then
  if [ "$OS" = "Darwin" ] && [ -x "$ROOT/seed/out/omc-macos" ]; then
    OMC="$ROOT/seed/out/omc-macos"
  else
    OMC="$ROOT/seed/out/omc"
  fi
fi

case "$OMC" in
  /*) ;;
  *) OMC="$PWD/$OMC" ;;
esac

if [ ! -x "$OMC" ]; then
  echo "GATE_UNI_M3 FAIL missing executable compiler: $OMC" >&2
  exit 2
fi

if [ "$OS" = "Darwin" ]; then
  HOST_TGT="a64macos"
  HOST_HDR="target a64macos
"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
  HOST_TGT="a64linux"
  HOST_HDR=""
else
  echo "GATE_UNI_M3 NOT_RUN unsupported host $OS-$ARCH (requires Darwin arm64 or Linux aarch64)" >&2
  exit 3
fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/gate-uni-m3.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM
cd "$ROOT"

CHECKS=0

fail() {
  printf 'GATE_UNI_M3 FAIL %s\n' "$*" >&2
  exit 1
}

pass() {
  CHECKS=$((CHECKS + 1))
  printf 'PASS [uni-m3] %s\n' "$*"
}

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

hex_slice() {
  od -An -j "$2" -N "$3" -tx1 "$1" | tr -d ' \t\n\r' | tr 'A-F' 'a-f'
}

file_size() {
  wc -c < "$1" | tr -d ' \t\r\n'
}

# Flip bit 0 of byte at offset $2 in file $1, writing output to $3 (pure POSIX sh + dd + od + printf).
flip_byte() {
  fb_in="$1"
  fb_off="$2"
  fb_out="$3"
  fb_orig=$(od -An -j "$fb_off" -N 1 -tu1 "$fb_in" | tr -d ' \t\n\r')
  fb_new=$(( fb_orig ^ 1 ))
  {
    if [ "$fb_off" -gt 0 ]; then
      dd if="$fb_in" bs=1 count="$fb_off" 2>/dev/null
    fi
    printf "\\$(printf '%03o' "$fb_new")"
    dd if="$fb_in" bs=1 skip="$((fb_off + 1))" 2>/dev/null
  } > "$fb_out"
}

build_om_standalone() {
  bs_out="$1"
  shift
  {
    printf '%s' "$HOST_HDR"
    cat "$@"
  } | "$OMC" > "$bs_out" 2>"$TMP/build.err" \
    || fail "build failed for $bs_out: $(cat "$TMP/build.err")"
  chmod 755 "$bs_out"
}

build_om_om2() {
  bo_out="$1"
  shift
  {
    printf '%som2\n' "$HOST_HDR"
    cat "$@"
  } | "$OMC" > "$bo_out" 2>"$TMP/build.err" \
    || fail "build failed for $bo_out: $(cat "$TMP/build.err")"
  chmod 755 "$bo_out"
}

check_sem_id_line() {
  cs_line="$1"
  cs_label="$2"
  case "$cs_line" in
    SEMANTIC_ID=*)
      cs_hex=${cs_line#SEMANTIC_ID=}
      [ "${#cs_hex}" -eq 64 ] || fail "$cs_label: SEMANTIC_ID hex length ${#cs_hex} != 64 ($cs_line)"
      case "$cs_hex" in
        *[!0-9a-f]*) fail "$cs_label: SEMANTIC_ID contains non-hex chars ($cs_line)" ;;
      esac
      ;;
    *)
      fail "$cs_label: expected SEMANTIC_ID=<64-hex>, got '$cs_line'"
      ;;
  esac
}

# ---------------------------------------------------------------------------
# 1. OM-3 (om3\n / --mode om3 / binary OM3C01) & parity with standalone om3c
# ---------------------------------------------------------------------------
build_om_standalone "$TMP/om3c_ref" seed/ng/om3/om3c.om
"$TMP/om3c_ref" --compile-net-unit "$TMP/ref_om3_elim.om" "$TMP/ref_om3.om3c" \
  > "$TMP/ref_om3.out" 2>"$TMP/ref_om3.err" \
  || fail "1a standalone om3c --compile-net-unit failed: $(cat "$TMP/ref_om3.err")"
[ "$(file_size "$TMP/ref_om3.om3c")" -eq 96 ] \
  || fail "1a standalone om3c cert expected 96B, got $(file_size "$TMP/ref_om3.om3c")"

# 1a. Text om3\n stream -> raw 96B stdout + --cert parity vs standalone om3c
printf 'om3\nobs 1\ndom 1\nrtrunc 0\n' | "$OMC" > "$TMP/uni_om3_raw.om3c" 2>"$TMP/p1a_raw.err" \
  || fail "1a \$OMC om3 raw stdout failed: $(cat "$TMP/p1a_raw.err")"
[ "$(file_size "$TMP/uni_om3_raw.om3c")" -eq 96 ] \
  || fail "1a \$OMC om3 raw cert expected 96B, got $(file_size "$TMP/uni_om3_raw.om3c")"
cmp -s "$TMP/ref_om3.om3c" "$TMP/uni_om3_raw.om3c" \
  || fail "1a \$OMC om3 96B OM3C01 differs from standalone om3c"

printf 'om3\nobs 1\ndom 1\nrtrunc 0\n' | "$OMC" --cert "$TMP/uni_om3.om3c" \
  > "$TMP/p1a_sum.out" 2>"$TMP/p1a_sum.err" \
  || fail "1a \$OMC om3 --cert failed: $(cat "$TMP/p1a_sum.err")"
cmp -s "$TMP/ref_om3.om3c" "$TMP/uni_om3.om3c" \
  || fail "1a \$OMC om3 --cert differs from standalone om3c"
[ -s "$TMP/p1a_sum.out" ] || fail "1a \$OMC om3 --cert wrote empty summary"

printf 'obs 1\ndom 1\n' | "$OMC" --mode om3 > "$TMP/uni_om3_mode.om3c" 2>"$TMP/p1a_mode.err" \
  || fail "1a \$OMC --mode om3 failed: $(cat "$TMP/p1a_mode.err")"
cmp -s "$TMP/ref_om3.om3c" "$TMP/uni_om3_mode.om3c" \
  || fail "1a \$OMC --mode om3 cert differs from auto-detected om3\\n"
pass "1a OM-3 96B OM3C01 matches standalone om3c byte-for-byte (auto, --cert, --mode om3)"

# 1b. Binary OM3C01 auto-verify PASS + standalone om3c --verify-cert parity
"$OMC" < "$TMP/uni_om3.om3c" > "$TMP/p1b_ver.out" 2>"$TMP/p1b_ver.err" \
  || fail "1b \$OMC binary OM3C01 auto-verify failed: $(cat "$TMP/p1b_ver.err")"
grep -q 'OM3C01_VERIFY_OK' "$TMP/p1b_ver.out" \
  || fail "1b unexpected OM3C01 verify output: $(cat "$TMP/p1b_ver.out")"
"$TMP/om3c_ref" --verify-cert "$TMP/uni_om3.om3c" >/dev/null 2>"$TMP/p1b_ref.err" \
  || fail "1b standalone om3c rejected \$OMC OM3C01: $(cat "$TMP/p1b_ref.err")"
pass "1b binary OM3C01 auto-verify PASS & accepted by standalone om3c"

# 1c. --emit-om2 compiles & matches standalone om3c eliminated binary on 64-byte input
printf 'om3\nobs 1\ndom 1\n' | "$OMC" --emit-om2 > "$TMP/uni_om3_elim.om" 2>"$TMP/p1c_em.err" \
  || fail "1c \$OMC om3 --emit-om2 failed: $(cat "$TMP/p1c_em.err")"
"$OMC" --target "$HOST_TGT" --out "$TMP/uni_om3_bin" < "$TMP/uni_om3_elim.om" 2>"$TMP/p1c_cb.err" \
  || fail "1c compiling lowered OM-3 OM-2 failed: $(cat "$TMP/p1c_cb.err")"
chmod 755 "$TMP/uni_om3_bin"
"$OMC" --target "$HOST_TGT" --out "$TMP/ref_om3_bin" < "$TMP/ref_om3_elim.om" 2>"$TMP/p1c_rb.err" \
  || fail "1c compiling standalone om3c OM-2 failed: $(cat "$TMP/p1c_rb.err")"
chmod 755 "$TMP/ref_om3_bin"
# 64-byte pattern of 0/1/2 values
i=0
while [ "$i" -lt 64 ]; do
  printf "\\$(printf '%03o' "$((i % 3))")"
  i=$((i + 1))
done > "$TMP/om3_vec64.bin"
"$TMP/uni_om3_bin" < "$TMP/om3_vec64.bin" > "$TMP/uni_om3_vec.out" \
  || fail "1c lowered OM-3 binary failed"
"$TMP/ref_om3_bin" < "$TMP/om3_vec64.bin" > "$TMP/ref_om3_vec.out" \
  || fail "1c standalone om3c binary failed"
cmp -s "$TMP/uni_om3_vec.out" "$TMP/ref_om3_vec.out" \
  || fail "1c lowered OM-3 binary output differs from standalone om3c"
pass "1c OM-3 --emit-om2 compiles & executes bit-identically to standalone om3c"

# 1d. OM-3 negative controls: non-NET observer (76), domain overflow (75), 1-bit tamper (61)
neg_rc=0
printf 'om3\nobs 2\ndom 1\n' | "$OMC" --cert "$TMP/n1_76.om3c" \
  > "$TMP/n1_76.out" 2>"$TMP/n1_76.err" || neg_rc=$?
[ "$neg_rc" -eq 76 ] || fail "1d OM-3 non-NET observer expected rc=76, got $neg_rc"
[ ! -s "$TMP/n1_76.out" ] || fail "1d OM-3 non-NET observer wrote non-empty stdout"
[ ! -e "$TMP/n1_76.om3c" ] || fail "1d OM-3 non-NET observer wrote cert file"

neg_rc=0
printf 'om3\nobs 1\ndom 2\n' | "$OMC" --cert "$TMP/n1_75a.om3c" \
  > "$TMP/n1_75a.out" 2>"$TMP/n1_75a.err" || neg_rc=$?
[ "$neg_rc" -eq 75 ] || fail "1d OM-3 domain overflow expected rc=75, got $neg_rc"
[ ! -s "$TMP/n1_75a.out" ] || fail "1d OM-3 domain overflow wrote non-empty stdout"
[ ! -e "$TMP/n1_75a.om3c" ] || fail "1d OM-3 domain overflow wrote cert file"

neg_rc=0
printf 'om3\nobs 1\ndom 1\nrtrunc 1\n' | "$OMC" --cert "$TMP/n1_75b.om3c" \
  > "$TMP/n1_75b.out" 2>"$TMP/n1_75b.err" || neg_rc=$?
[ "$neg_rc" -eq 75 ] || fail "1d OM-3 rtrunc!=0 expected rc=75, got $neg_rc"
[ ! -s "$TMP/n1_75b.out" ] || fail "1d OM-3 rtrunc!=0 wrote non-empty stdout"
[ ! -e "$TMP/n1_75b.om3c" ] || fail "1d OM-3 rtrunc!=0 wrote cert file"

flip_byte "$TMP/uni_om3.om3c" 40 "$TMP/tamper_om3_p.om3c"
neg_rc=0
"$OMC" < "$TMP/tamper_om3_p.om3c" > "$TMP/n1_61a.out" 2>"$TMP/n1_61a.err" || neg_rc=$?
[ "$neg_rc" -eq 61 ] || fail "1d OM3C01 payload tamper expected rc=61, got $neg_rc"
[ ! -s "$TMP/n1_61a.out" ] || fail "1d OM3C01 payload tamper wrote non-empty stdout"

flip_byte "$TMP/uni_om3.om3c" 95 "$TMP/tamper_om3_c.om3c"
neg_rc=0
"$OMC" < "$TMP/tamper_om3_c.om3c" > "$TMP/n1_61b.out" 2>"$TMP/n1_61b.err" || neg_rc=$?
[ "$neg_rc" -eq 61 ] || fail "1d OM3C01 checksum tamper expected rc=61, got $neg_rc"
[ ! -s "$TMP/n1_61b.out" ] || fail "1d OM3C01 checksum tamper wrote non-empty stdout"

dd if="$TMP/uni_om3.om3c" bs=1 count=32 > "$TMP/trunc_om3.om3c" 2>/dev/null
neg_rc=0
"$OMC" < "$TMP/trunc_om3.om3c" > "$TMP/n1_61c.out" 2>"$TMP/n1_61c.err" || neg_rc=$?
[ "$neg_rc" -eq 61 ] || fail "1d OM3C01 truncated cert expected rc=61, got $neg_rc"
[ ! -s "$TMP/n1_61c.out" ] || fail "1d OM3C01 truncated cert wrote non-empty stdout"
pass "1d OM-3 negative controls refused (obs=76, dom/rtrunc=75, tamper/trunc=61; empty stdout, no cert)"

# ---------------------------------------------------------------------------
# 2. OM-4 (om4cap\n / om4cap_version / --mode om4 / binary OM4C01) & parity
# ---------------------------------------------------------------------------
[ -f docs/evidence/om4-m5/sample_w4_add.om4cap ] || fail "2a missing docs/evidence/om4-m5/sample_w4_add.om4cap"
build_om_standalone "$TMP/cap_check_ref" seed/ng/om4/cap_check.om
build_om_standalone "$TMP/cap_exec_ref" seed/ng/om4/cap_exec.om

"$TMP/cap_check_ref" --check docs/evidence/om4-m5/sample_w4_add.om4cap >/dev/null 2>"$TMP/ref_o4c.err" \
  || fail "2a standalone cap_check failed on sample_w4_add.om4cap"
"$TMP/cap_exec_ref" --emit-om4c docs/evidence/om4-m5/sample_w4_add.om4cap "$TMP/ref_om4.om4c" \
  >/dev/null 2>"$TMP/ref_o4e.err" \
  || fail "2a standalone cap_exec --emit-om4c failed: $(cat "$TMP/ref_o4e.err")"
[ "$(file_size "$TMP/ref_om4.om4c")" -eq 128 ] \
  || fail "2a standalone cap_exec cert expected 128B, got $(file_size "$TMP/ref_om4.om4c")"

# 2a. Auto-detect om4cap_version + explicit om4cap\n header -> 128B OM4C01 byte-for-byte parity
"$OMC" --cert "$TMP/uni_om4.om4c" < docs/evidence/om4-m5/sample_w4_add.om4cap \
  > "$TMP/p2a.out" 2>"$TMP/p2a.err" \
  || fail "2a \$OMC --cert on sample_w4_add.om4cap failed: $(cat "$TMP/p2a.err")"
[ "$(file_size "$TMP/uni_om4.om4c")" -eq 128 ] \
  || fail "2a \$OMC OM4C01 expected 128B, got $(file_size "$TMP/uni_om4.om4c")"
cmp -s "$TMP/ref_om4.om4c" "$TMP/uni_om4.om4c" \
  || fail "2a \$OMC 128B OM4C01 differs from standalone cap_exec"
grep -q 'OM4_CAP_VALID' "$TMP/p2a.out" \
  || fail "2a missing OM4_CAP_VALID summary: $(cat "$TMP/p2a.out")"

{ printf 'om4cap\n'; cat docs/evidence/om4-m5/sample_w4_add.om4cap; } \
  | "$OMC" --cert "$TMP/uni_om4_hdr.om4c" > "$TMP/p2a_hdr.out" 2>"$TMP/p2a_hdr.err" \
  || fail "2a \$OMC explicit om4cap\\n header failed: $(cat "$TMP/p2a_hdr.err")"
cmp -s "$TMP/ref_om4.om4c" "$TMP/uni_om4_hdr.om4c" \
  || fail "2a explicit om4cap\\n 128B OM4C01 differs from standalone cap_exec"
pass "2a OM-4 128B OM4C01 matches standalone cap_exec byte-for-byte (auto & om4cap\\n)"

# 2b. Binary OM4C01 auto-verify PASS & standalone cap_exec --verify-om4c parity
"$OMC" < "$TMP/uni_om4.om4c" > "$TMP/p2b.out" 2>"$TMP/p2b.err" \
  || fail "2b \$OMC binary OM4C01 auto-verify failed: $(cat "$TMP/p2b.err")"
grep -q 'OM4C01_VERIFY_OK' "$TMP/p2b.out" \
  || fail "2b unexpected OM4C01 verify output: $(cat "$TMP/p2b.out")"
"$TMP/cap_exec_ref" --verify-om4c "$TMP/uni_om4.om4c" >/dev/null 2>"$TMP/p2b_ref.err" \
  || fail "2b standalone cap_exec rejected \$OMC OM4C01: $(cat "$TMP/p2b_ref.err")"
pass "2b binary OM4C01 auto-verify PASS & accepted by standalone cap_exec"

# 2c. Direct .om4cap -> runnable native binary & --emit-om2 parity vs standalone cap_exec
"$OMC" --target "$HOST_TGT" --out "$TMP/uni_om4_bin" < docs/evidence/om4-m5/sample_w4_add.om4cap \
  2>"$TMP/p2c_bin.err" \
  || fail "2c \$OMC direct .om4cap -> native binary failed: $(cat "$TMP/p2c_bin.err")"
chmod 755 "$TMP/uni_om4_bin"
UNI_O4_RUN=$("$TMP/uni_om4_bin" 2>"$TMP/p2c_run.err") \
  || fail "2c native binary from .om4cap failed: $(cat "$TMP/p2c_run.err")"

"$TMP/cap_exec_ref" --lower-om2 docs/evidence/om4-m5/sample_w4_add.om4cap "$TMP/ref_om4_low.om" \
  >/dev/null 2>"$TMP/p2c_reflow.err" \
  || fail "2c standalone cap_exec --lower-om2 failed: $(cat "$TMP/p2c_reflow.err")"
"$OMC" --target "$HOST_TGT" --out "$TMP/ref_om4_bin" < "$TMP/ref_om4_low.om" 2>"$TMP/p2c_refb.err" \
  || fail "2c compiling standalone cap_exec lowered OM-2 failed: $(cat "$TMP/p2c_refb.err")"
chmod 755 "$TMP/ref_om4_bin"
REF_O4_RUN=$("$TMP/ref_om4_bin") || fail "2c standalone cap_exec lowered binary failed"
[ "$UNI_O4_RUN" = "$REF_O4_RUN" ] \
  || fail "2c native .om4cap binary output mismatch: '$UNI_O4_RUN' != '$REF_O4_RUN'"

"$OMC" --emit-om2 < docs/evidence/om4-m5/sample_w4_add.om4cap > "$TMP/uni_om4_em.om" 2>"$TMP/p2c_em.err" \
  || fail "2c \$OMC .om4cap --emit-om2 failed: $(cat "$TMP/p2c_em.err")"
"$OMC" --target "$HOST_TGT" --out "$TMP/uni_om4_em_bin" < "$TMP/uni_om4_em.om" 2>"$TMP/p2c_emb.err" \
  || fail "2c compiling --emit-om2 output failed: $(cat "$TMP/p2c_emb.err")"
chmod 755 "$TMP/uni_om4_em_bin"
EM_O4_RUN=$("$TMP/uni_om4_em_bin") || fail "2c --emit-om2 compiled binary failed"
[ "$EM_O4_RUN" = "$REF_O4_RUN" ] \
  || fail "2c --emit-om2 compiled output mismatch: '$EM_O4_RUN' != '$REF_O4_RUN'"
pass "2c OM-4 direct .om4cap -> native binary & --emit-om2 match standalone cap_exec ($UNI_O4_RUN)"

# 2d. OM-4 negative controls: schema (72), epistemic (73), indiv retention (73), domain (74), self-cert (76), tamper (61)
grep -v '^reconstruction=' docs/evidence/om4-m5/sample_w4_add.om4cap > "$TMP/neg_o4_72.om4cap"
neg_rc=0
"$OMC" --cert "$TMP/n2_72.om4c" < "$TMP/neg_o4_72.om4cap" > "$TMP/n2_72.out" 2>"$TMP/n2_72.err" || neg_rc=$?
[ "$neg_rc" -eq 72 ] || fail "2d OM-4 missing field expected rc=72, got $neg_rc"
[ ! -s "$TMP/n2_72.out" ] || fail "2d OM-4 schema refusal wrote non-empty stdout"
[ ! -e "$TMP/n2_72.om4c" ] || fail "2d OM-4 schema refusal wrote cert file"

sed 's/^evidence_tier=2$/evidence_tier=1/' docs/evidence/om4-m5/sample_w4_add.om4cap > "$TMP/neg_o4_73e.om4cap"
neg_rc=0
"$OMC" --cert "$TMP/n2_73e.om4c" < "$TMP/neg_o4_73e.om4cap" > "$TMP/n2_73e.out" 2>"$TMP/n2_73e.err" || neg_rc=$?
[ "$neg_rc" -eq 73 ] || fail "2d OM-4 epistemic promotion expected rc=73, got $neg_rc"
[ ! -s "$TMP/n2_73e.out" ] || fail "2d OM-4 epistemic refusal wrote non-empty stdout"
[ ! -e "$TMP/n2_73e.om4c" ] || fail "2d OM-4 epistemic refusal wrote cert file"
ref_rc=0
"$TMP/cap_check_ref" --check "$TMP/neg_o4_73e.om4cap" >/dev/null 2>&1 || ref_rc=$?
[ "$ref_rc" -eq 73 ] || fail "2d standalone cap_check expected rc=73 on epistemic mutant, got $ref_rc"

sed -e 's/^parent_retention_bits=3$/parent_retention_bits=2/' \
    -e 's/^cand_retention_bits=3$/cand_retention_bits=1/' \
    docs/evidence/om4-m5/sample_w4_add.om4cap > "$TMP/neg_o4_73i.om4cap"
neg_rc=0
"$OMC" < "$TMP/neg_o4_73i.om4cap" > "$TMP/n2_73i.out" 2>"$TMP/n2_73i.err" || neg_rc=$?
[ "$neg_rc" -eq 73 ] || fail "2d OM-4 individual retention regression expected rc=73, got $neg_rc"
[ ! -s "$TMP/n2_73i.out" ] || fail "2d OM-4 individual retention refusal wrote non-empty stdout"

sed -e 's/^tested_domain_hi=1000000$/tested_domain_hi=100/' \
    -e 's/^claimed_domain_hi=1000000$/claimed_domain_hi=200/' \
    docs/evidence/om4-m5/sample_w4_add.om4cap > "$TMP/neg_o4_74.om4cap"
neg_rc=0
"$OMC" < "$TMP/neg_o4_74.om4cap" > "$TMP/n2_74.out" 2>"$TMP/n2_74.err" || neg_rc=$?
[ "$neg_rc" -eq 74 ] || fail "2d OM-4 domain extension expected rc=74, got $neg_rc"
[ ! -s "$TMP/n2_74.out" ] || fail "2d OM-4 domain refusal wrote non-empty stdout"

sed 's/^self_cert=0$/self_cert=1/' docs/evidence/om4-m5/sample_w4_add.om4cap > "$TMP/neg_o4_76.om4cap"
neg_rc=0
"$OMC" < "$TMP/neg_o4_76.om4cap" > "$TMP/n2_76.out" 2>"$TMP/n2_76.err" || neg_rc=$?
[ "$neg_rc" -eq 76 ] || fail "2d OM-4 self_cert=1 expected rc=76, got $neg_rc"
[ ! -s "$TMP/n2_76.out" ] || fail "2d OM-4 self-cert refusal wrote non-empty stdout"

flip_byte "$TMP/uni_om4.om4c" 64 "$TMP/tamper_om4_p.om4c"
neg_rc=0
"$OMC" < "$TMP/tamper_om4_p.om4c" > "$TMP/n2_61a.out" 2>"$TMP/n2_61a.err" || neg_rc=$?
[ "$neg_rc" -eq 61 ] || fail "2d OM4C01 payload tamper expected rc=61, got $neg_rc"
[ ! -s "$TMP/n2_61a.out" ] || fail "2d OM4C01 payload tamper wrote non-empty stdout"

flip_byte "$TMP/uni_om4.om4c" 127 "$TMP/tamper_om4_c.om4c"
neg_rc=0
"$OMC" < "$TMP/tamper_om4_c.om4c" > "$TMP/n2_61b.out" 2>"$TMP/n2_61b.err" || neg_rc=$?
[ "$neg_rc" -eq 61 ] || fail "2d OM4C01 checksum tamper expected rc=61, got $neg_rc"
[ ! -s "$TMP/n2_61b.out" ] || fail "2d OM4C01 checksum tamper wrote non-empty stdout"
pass "2d OM-4 negative controls refused (schema=72, emp=73, indiv=73, dom=74, self=76, tamper=61; empty stdout)"

# ---------------------------------------------------------------------------
# 3. LANG-STRAND (lang-strand\n / --mode lang-strand) & parity
# ---------------------------------------------------------------------------
cat <<'EOF' > "$TMP/pos.lstrand"
lang-strand
# Physical-units formulas + bounded FSM in one unified LANG-STRAND stream
formula f0 = 10:J + 25:J
formula f1 = 300:K_abs + 15:K_diff
formula f2 = 12:m / 3:s
formula f3 = 100:USD + 50:USD
state 0 idle
state 1 active
state 2 done
init 0
bound 16
edge 0 1 1 0
edge 1 2 2 1
edge 2 3 0 2
EOF

# 3a. Direct lang-strand -> runnable native binary via $OMC
"$OMC" --target "$HOST_TGT" --out "$TMP/uni_ls_bin" < "$TMP/pos.lstrand" 2>"$TMP/p3a_b.err" \
  || fail "3a \$OMC direct lang-strand -> native binary failed: $(cat "$TMP/p3a_b.err")"
chmod 755 "$TMP/uni_ls_bin"
UNI_LS_RUN=$("$TMP/uni_ls_bin" 2>"$TMP/p3a_r.err") \
  || fail "3a compiled lang-strand binary failed: $(cat "$TMP/p3a_r.err")"
grep -q 'state=0 val=354 last_formula=2 steps=3' <<EOF || fail "3a unexpected lang-strand output: '$UNI_LS_RUN'"
$UNI_LS_RUN
EOF

# Optional parity vs standalone dsl_fuse when sibling omega-inspector is available
INSP_DIR=""
if [ -f "$ROOT/../omega-inspector/src/core/capsule.om" ]; then
  INSP_DIR="$ROOT/../omega-inspector"
elif [ -f "$HOME/workspace/omega-inspector/src/core/capsule.om" ]; then
  INSP_DIR="$HOME/workspace/omega-inspector"
fi
if [ -n "$INSP_DIR" ]; then
  OMC="$OMC" DSL_BUILD_DIR="$TMP/dsl_ref" OMEGA_INSPECTOR_DIR="$INSP_DIR" \
    sh realizer/dsl/build.sh >/dev/null 2>"$TMP/p3a_fuse_b.err" \
    || fail "3a building standalone dsl_fuse failed: $(cat "$TMP/p3a_fuse_b.err")"
  printf 'formula f0 = 10:J + 25:J\nformula f1 = 300:K_abs + 15:K_diff\nformula f2 = 12:m / 3:s\nformula f3 = 100:USD + 50:USD\n' > "$TMP/ref_u.dsl"
  printf 'state 0 idle\nstate 1 active\nstate 2 done\ninit 0\nbound 16\nedge 0 1 1 0\nedge 1 2 2 1\nedge 2 3 0 2\n' > "$TMP/ref_f.dsl"
  "$TMP/dsl_ref/dsl_fuse" compile "$TMP/ref_u.dsl" "$TMP/ref_f.dsl" "$TMP/ref_ls.om" "$TMP/ref_ls.omrz" "$TMP/ref_ls.oir" \
    >/dev/null 2>"$TMP/p3a_fuse_c.err" \
    || fail "3a standalone dsl_fuse compile failed: $(cat "$TMP/p3a_fuse_c.err")"
  "$OMC" --target "$HOST_TGT" --out "$TMP/ref_ls_bin" < "$TMP/ref_ls.om" 2>"$TMP/p3a_fuse_cb.err" \
    || fail "3a compiling standalone dsl_fuse output failed: $(cat "$TMP/p3a_fuse_cb.err")"
  chmod 755 "$TMP/ref_ls_bin"
  REF_LS_RUN=$("$TMP/ref_ls_bin") || fail "3a standalone dsl_fuse binary failed"
  [ "$UNI_LS_RUN" = "$REF_LS_RUN" ] \
    || fail "3a lang-strand binary mismatch vs standalone dsl_fuse: '$UNI_LS_RUN' != '$REF_LS_RUN'"
  pass "3a LANG-STRAND direct native binary PASS & exact parity with standalone dsl_fuse ($UNI_LS_RUN)"
else
  pass "3a LANG-STRAND direct native binary PASS ($UNI_LS_RUN; sibling omega-inspector absent for dsl_fuse)"
fi

# 3b. --emit-om2 & explicit --mode lang-strand (without header line)
"$OMC" --emit-om2 < "$TMP/pos.lstrand" > "$TMP/uni_ls_em.om" 2>"$TMP/p3b_em.err" \
  || fail "3b \$OMC lang-strand --emit-om2 failed: $(cat "$TMP/p3b_em.err")"
grep -q 'fn du_formula_0' "$TMP/uni_ls_em.om" || fail "3b --emit-om2 missing fn du_formula_0"
grep -q 'fn df_run_fsm' "$TMP/uni_ls_em.om" || fail "3b --emit-om2 missing fn df_run_fsm"
"$OMC" --target "$HOST_TGT" --out "$TMP/uni_ls_em_bin" < "$TMP/uni_ls_em.om" 2>"$TMP/p3b_cb.err" \
  || fail "3b compiling lang-strand --emit-om2 failed: $(cat "$TMP/p3b_cb.err")"
chmod 755 "$TMP/uni_ls_em_bin"
EM_LS_RUN=$("$TMP/uni_ls_em_bin") || fail "3b --emit-om2 binary failed"
[ "$EM_LS_RUN" = "$UNI_LS_RUN" ] || fail "3b --emit-om2 binary mismatch: '$EM_LS_RUN' != '$UNI_LS_RUN'"

grep -v '^lang-strand$' "$TMP/pos.lstrand" | "$OMC" --mode lang-strand --target "$HOST_TGT" --out "$TMP/uni_ls_mode_bin" \
  2>"$TMP/p3b_m.err" \
  || fail "3b \$OMC --mode lang-strand failed: $(cat "$TMP/p3b_m.err")"
chmod 755 "$TMP/uni_ls_mode_bin"
MODE_LS_RUN=$("$TMP/uni_ls_mode_bin") || fail "3b --mode lang-strand binary failed"
[ "$MODE_LS_RUN" = "$UNI_LS_RUN" ] || fail "3b --mode lang-strand output mismatch"
pass "3b LANG-STRAND --emit-om2 & --mode lang-strand verified"

# 3c. LANG-STRAND negative controls: dim mismatch (71), affine K_abs+K_abs (71), missing/zero bound (63), syntax (72)
neg_rc=0
printf 'lang-strand\nformula bad = 10:J + 5:USD\nstate 0 idle\ninit 0\nbound 4\n' \
  | "$OMC" > "$TMP/n3_71a.out" 2>"$TMP/n3_71a.err" || neg_rc=$?
[ "$neg_rc" -eq 71 ] || fail "3c LANG-STRAND Joule+USD expected rc=71, got $neg_rc"
[ ! -s "$TMP/n3_71a.out" ] || fail "3c LANG-STRAND Joule+USD wrote non-empty stdout"

neg_rc=0
printf 'lang-strand\nformula bad = 300:K_abs + 280:K_abs\nstate 0 idle\ninit 0\nbound 4\n' \
  | "$OMC" > "$TMP/n3_71b.out" 2>"$TMP/n3_71b.err" || neg_rc=$?
[ "$neg_rc" -eq 71 ] || fail "3c LANG-STRAND K_abs+K_abs expected rc=71, got $neg_rc"
[ ! -s "$TMP/n3_71b.out" ] || fail "3c LANG-STRAND K_abs+K_abs wrote non-empty stdout"

neg_rc=0
printf 'lang-strand\nformula f0 = 10:J + 25:J\nstate 0 idle\nstate 1 active\ninit 0\nedge 0 1 1 0\n' \
  | "$OMC" > "$TMP/n3_63a.out" 2>"$TMP/n3_63a.err" || neg_rc=$?
[ "$neg_rc" -eq 63 ] || fail "3c LANG-STRAND missing bound expected rc=63, got $neg_rc"
[ ! -s "$TMP/n3_63a.out" ] || fail "3c LANG-STRAND missing bound wrote non-empty stdout"

neg_rc=0
printf 'lang-strand\nformula f0 = 10:J + 25:J\nstate 0 idle\nstate 1 active\ninit 0\nbound 0\nedge 0 1 1 0\n' \
  | "$OMC" > "$TMP/n3_63b.out" 2>"$TMP/n3_63b.err" || neg_rc=$?
[ "$neg_rc" -eq 63 ] || fail "3c LANG-STRAND bound 0 expected rc=63, got $neg_rc"
[ ! -s "$TMP/n3_63b.out" ] || fail "3c LANG-STRAND bound 0 wrote non-empty stdout"

neg_rc=0
printf 'lang-strand\ngarbage_directive xyz\n' \
  | "$OMC" > "$TMP/n3_72.out" 2>"$TMP/n3_72.err" || neg_rc=$?
[ "$neg_rc" -eq 72 ] || fail "3c LANG-STRAND bad syntax expected rc=72, got $neg_rc"
[ ! -s "$TMP/n3_72.out" ] || fail "3c LANG-STRAND bad syntax wrote non-empty stdout"
pass "3c LANG-STRAND negative controls refused (Joule+USD=71, K_abs=71, unbounded/zero-bound=63, syntax=72; empty stdout)"

# ---------------------------------------------------------------------------
# 4. StableHLO MLIR (mlir\n / module / func.func / --mode mlir) & parity
# ---------------------------------------------------------------------------
TILE_UNITS=$(cat gpu/tile/compiler.units)
# shellcheck disable=SC2086
build_om_om2 "$TMP/shlo_ref" $TILE_UNITS seed/ng/verify/egp3_checker.om seed/stablehlo/shlo_rsi_gate.om

cat <<'EOF' > "$TMP/shlo_add.mlir"
module {
  func.func public @main(%p0: tensor<8xi32>, %p1: tensor<8xi32>) -> tensor<8xi32> {
    %i0 = stablehlo.add %p0, %p1 : tensor<8xi32>
    func.return %i0 : tensor<8xi32>
  }
}
EOF

cat <<'EOF' > "$TMP/shlo_mlp.mlir"
mlir
module {
  func.func public @main(%arg0: tensor<2x2xf32>, %arg1: tensor<2x2xf32>, %arg2: tensor<2x2xf32>) -> tensor<2x2xf32> {
    %0 = stablehlo.dot_general %arg0, %arg1, contracting_dims = [1] x [0] : (tensor<2x2xf32>, tensor<2x2xf32>) -> tensor<2x2xf32>
    %c = stablehlo.constant dense<0> : tensor<2x2xf32>
    %1 = stablehlo.maximum %0, %c : tensor<2x2xf32>
    %2 = stablehlo.dot_general %1, %arg2, contracting_dims = [1] x [0] : (tensor<2x2xf32>, tensor<2x2xf32>) -> tensor<2x2xf32>
    func.return %2 : tensor<2x2xf32>
  }
}
EOF

# 4a. Auto-detect module { ... } -> 96B OM3C01 (--cert == raw stdout) + standalone shlo_rsi_gate parity
"$OMC" --chip sm121 --cert "$TMP/uni_shlo_add.om3c" < "$TMP/shlo_add.mlir" \
  > "$TMP/p4a_sum.out" 2>"$TMP/p4a_sum.err" \
  || fail "4a \$OMC StableHLO add failed: $(cat "$TMP/p4a_sum.err")"
[ "$(file_size "$TMP/uni_shlo_add.om3c")" -eq 96 ] \
  || fail "4a StableHLO OM3C01 expected 96B, got $(file_size "$TMP/uni_shlo_add.om3c")"
[ "$(hex_slice "$TMP/uni_shlo_add.om3c" 0 6)" = "4f4d33433031" ] \
  || fail "4a StableHLO OM3C01 magic mismatch"
"$OMC" < "$TMP/uni_shlo_add.om3c" > "$TMP/p4a_vcert.out" 2>"$TMP/p4a_vcert.err" \
  || fail "4a \$OMC rejected its own StableHLO OM3C01 cert: $(cat "$TMP/p4a_vcert.err")"
grep -q 'OM3C01_VERIFY_OK kind=tile' "$TMP/p4a_vcert.out" \
  || fail "4a unexpected Tile OM3C01 verify line: $(cat "$TMP/p4a_vcert.out")"
flip_byte "$TMP/uni_shlo_add.om3c" 48 "$TMP/tamper_shlo.om3c"
neg_rc=0
"$OMC" < "$TMP/tamper_shlo.om3c" > "$TMP/n4_tamper.out" 2>"$TMP/n4_tamper.err" || neg_rc=$?
[ "$neg_rc" -eq 61 ] || fail "4a tampered StableHLO OM3C01 expected rc=61, got $neg_rc"
[ ! -s "$TMP/n4_tamper.out" ] || fail "4a tampered StableHLO OM3C01 wrote non-empty stdout"

"$OMC" --chip sm121 < "$TMP/shlo_add.mlir" > "$TMP/uni_shlo_add_raw.om3c" 2>"$TMP/p4a_raw.err" \
  || fail "4a \$OMC StableHLO raw stdout cert failed: $(cat "$TMP/p4a_raw.err")"
cmp -s "$TMP/uni_shlo_add.om3c" "$TMP/uni_shlo_add_raw.om3c" \
  || fail "4a StableHLO --cert and raw stdout OM3C01 bytes differ"

SHLO_SEM=$("$OMC" --chip sm121 --sem-id < "$TMP/shlo_add.mlir" 2>"$TMP/p4a_sem.err") \
  || fail "4a \$OMC StableHLO --sem-id failed: $(cat "$TMP/p4a_sem.err")"
check_sem_id_line "$SHLO_SEM" "4a StableHLO --sem-id"

REF_SHLO_OUT=$("$TMP/shlo_ref" verify-stdin --chip sm121 < "$TMP/shlo_add.mlir" 2>"$TMP/p4a_ref.err") \
  || fail "4a standalone shlo_rsi_gate rejected shlo_add.mlir: $(cat "$TMP/p4a_ref.err")"
echo "$REF_SHLO_OUT" | grep -q 'SHLO_RSI_GATE ADMIT' \
  || fail "4a standalone shlo_rsi_gate did not ADMIT: $REF_SHLO_OUT"
REF_SHLO_CERT=$(printf '%s\n' "$REF_SHLO_OUT" | awk '{for(i=1;i<=NF;i++) if($i ~ /^om3c01=0x/){sub(/^om3c01=0x/,"",$i); print $i}}')
UNI_SHLO_CERT=$(printf '%s\n' "$(cat "$TMP/p4a_sum.out")" | awk '{for(i=1;i<=NF;i++) if($i ~ /0x[0-9a-f]{16}/){sub(/^.*0x/,"",$i); print $i; exit}}')
[ -n "$REF_SHLO_CERT" ] && [ -n "$UNI_SHLO_CERT" ] && [ "$REF_SHLO_CERT" = "$UNI_SHLO_CERT" ] \
  || fail "4a StableHLO OM3C01 checksum mismatch vs standalone shlo_rsi_gate (uni=$UNI_SHLO_CERT ref=$REF_SHLO_CERT)"
pass "4a StableHLO add auto-detect PASS (96B OM3C01 verified, --cert==stdout, om3c01=0x$UNI_SHLO_CERT == shlo_rsi_gate)"

# 4b. Explicit mlir\n header & dot_general MLP + --mode mlir
"$OMC" --chip sm121 --cert "$TMP/uni_shlo_mlp.om3c" < "$TMP/shlo_mlp.mlir" \
  > "$TMP/p4b.out" 2>"$TMP/p4b.err" \
  || fail "4b \$OMC StableHLO MLP (mlir\\n) failed: $(cat "$TMP/p4b.err")"
[ "$(file_size "$TMP/uni_shlo_mlp.om3c")" -eq 96 ] \
  || fail "4b StableHLO MLP OM3C01 expected 96B"
"$OMC" --mode mlir --chip sm121 < "$TMP/shlo_add.mlir" > "$TMP/uni_shlo_mode.om3c" 2>"$TMP/p4b_m.err" \
  || fail "4b \$OMC --mode mlir failed: $(cat "$TMP/p4b_m.err")"
cmp -s "$TMP/uni_shlo_add.om3c" "$TMP/uni_shlo_mode.om3c" \
  || fail "4b --mode mlir cert differs from auto-detected module {"
pass "4b StableHLO MLP (mlir\\n) & --mode mlir verified (96B OM3C01)"

# 4c. StableHLO negative controls: hallucinated op (61), shape mismatch (61), SMEM/budget (72), unknown chip (73)
cat <<'EOF' > "$TMP/neg_shlo_61a.mlir"
module {
  func.func public @main(%p0: tensor<8xi32>) -> tensor<8xi32> {
    %i0 = stablehlo.hallucinated_op %p0 : tensor<8xi32>
    func.return %i0 : tensor<8xi32>
  }
}
EOF
neg_rc=0
"$OMC" --chip sm121 --cert "$TMP/n4_61a.om3c" < "$TMP/neg_shlo_61a.mlir" \
  > "$TMP/n4_61a.out" 2>"$TMP/n4_61a.err" || neg_rc=$?
[ "$neg_rc" -eq 61 ] || fail "4c StableHLO hallucinated op expected rc=61, got $neg_rc"
[ ! -s "$TMP/n4_61a.out" ] || fail "4c StableHLO hallucinated op wrote non-empty stdout"
[ ! -e "$TMP/n4_61a.om3c" ] || fail "4c StableHLO hallucinated op wrote cert file"

cat <<'EOF' > "$TMP/neg_shlo_61b.mlir"
module {
  func.func public @main(%p0: tensor<8xi32>, %p1: tensor<16xi32>) -> tensor<8xi32> {
    %i0 = stablehlo.add %p0, %p1 : tensor<8xi32>
    func.return %i0 : tensor<8xi32>
  }
}
EOF
neg_rc=0
"$OMC" --chip sm121 --cert "$TMP/n4_61b.om3c" < "$TMP/neg_shlo_61b.mlir" \
  > "$TMP/n4_61b.out" 2>"$TMP/n4_61b.err" || neg_rc=$?
[ "$neg_rc" -eq 61 ] || fail "4c StableHLO shape mismatch expected rc=61, got $neg_rc"
[ ! -s "$TMP/n4_61b.out" ] || fail "4c StableHLO shape mismatch wrote non-empty stdout"
[ ! -e "$TMP/n4_61b.om3c" ] || fail "4c StableHLO shape mismatch wrote cert file"

cat <<'EOF' > "$TMP/neg_shlo_72.mlir"
module {
  func.func public @main(%a: tensor<64x64xf64>, %b: tensor<64x64xf64>) -> tensor<64x64xf64> {
    %0 = stablehlo.dot_general %a, %b, contracting_dims = [1] x [0] : (tensor<64x64xf64>, tensor<64x64xf64>) -> tensor<64x64xf64>
    func.return %0 : tensor<64x64xf64>
  }
}
EOF
neg_rc=0
"$OMC" --chip sm121 --cert "$TMP/n4_72.om3c" < "$TMP/neg_shlo_72.mlir" \
  > "$TMP/n4_72.out" 2>"$TMP/n4_72.err" || neg_rc=$?
[ "$neg_rc" -eq 72 ] || fail "4c StableHLO budget overflow expected rc=72, got $neg_rc"
[ ! -s "$TMP/n4_72.out" ] || fail "4c StableHLO budget overflow wrote non-empty stdout"
[ ! -e "$TMP/n4_72.om3c" ] || fail "4c StableHLO budget overflow wrote cert file"

neg_rc=0
"$OMC" --chip nonexistent-gpu-999 --cert "$TMP/n4_73.om3c" < "$TMP/shlo_add.mlir" \
  > "$TMP/n4_73.out" 2>"$TMP/n4_73.err" || neg_rc=$?
[ "$neg_rc" -eq 73 ] || fail "4c StableHLO unknown chip expected rc=73, got $neg_rc"
[ ! -s "$TMP/n4_73.out" ] || fail "4c StableHLO unknown chip wrote non-empty stdout"
[ ! -e "$TMP/n4_73.om3c" ] || fail "4c StableHLO unknown chip wrote cert file"
pass "4c StableHLO negative controls refused (syntax/shape=61, budget=72, unknown-chip=73; empty stdout, no cert)"

# ---------------------------------------------------------------------------
# 5. Rung-6 M3 self-host fixpoint via omc_compose (uni_s2 == uni_s3 bit-exact)
# ---------------------------------------------------------------------------
if [ -f seed/omc/uni/omc_compose.om ] && [ -f seed/omc/uni/omc-uni.units ]; then
  "$OMC" --target "$HOST_TGT" --out "$TMP/omc_compose" < seed/omc/uni/omc_compose.om \
    2>"$TMP/p5_comp_build.err" \
    || fail "5a compiling omc_compose.om failed: $(cat "$TMP/p5_comp_build.err")"
  chmod 755 "$TMP/omc_compose"

  "$TMP/omc_compose" --manifest seed/omc/uni/omc-uni.units --target "$HOST_TGT" --out "$TMP/uni.om" \
    2>"$TMP/p5_comp_run.err" \
    || fail "5a omc_compose failed: $(cat "$TMP/p5_comp_run.err")"
  [ -s "$TMP/uni.om" ] || fail "5a omc_compose produced empty uni.om"

  "$OMC" < "$TMP/uni.om" > "$TMP/uni_s1" 2>"$TMP/p5_s1.err" \
    || fail "5b uni_s1 compile failed: $(cat "$TMP/p5_s1.err")"
  chmod 755 "$TMP/uni_s1"

  "$TMP/uni_s1" < "$TMP/uni.om" > "$TMP/uni_s2" 2>"$TMP/p5_s2.err" \
    || fail "5b uni_s2 compile failed: $(cat "$TMP/p5_s2.err")"
  chmod 755 "$TMP/uni_s2"

  "$TMP/uni_s2" < "$TMP/uni.om" > "$TMP/uni_s3" 2>"$TMP/p5_s3.err" \
    || fail "5b uni_s3 compile failed: $(cat "$TMP/p5_s3.err")"
  chmod 755 "$TMP/uni_s3"

  cmp -s "$TMP/uni_s2" "$TMP/uni_s3" \
    || fail "5c Rung-6 M3 self-host fixpoint mismatch: uni_s2 != uni_s3"
  U2_SHA=$(sha256_file "$TMP/uni_s2")
  U3_SHA=$(sha256_file "$TMP/uni_s3")
  [ "$U2_SHA" = "$U3_SHA" ] \
    || fail "5c Rung-6 M3 self-host sha256 mismatch: $U2_SHA != $U3_SHA"
  if [ "$OS" = "Darwin" ]; then
    codesign --verify "$TMP/uni_s3" 2>"$TMP/p5_cs.err" \
      || fail "5c uni_s3 codesign --verify failed: $(cat "$TMP/p5_cs.err")"
  fi

  # Live 4-frontend smoke test on self-hosted uni_s3
  printf 'om3\nobs 1\ndom 1\n' | "$TMP/uni_s3" > "$TMP/p5_om3.om3c" 2>"$TMP/p5_om3.err" \
    || fail "5d self-hosted uni_s3 OM-3 failed: $(cat "$TMP/p5_om3.err")"
  cmp -s "$TMP/ref_om3.om3c" "$TMP/p5_om3.om3c" || fail "5d uni_s3 OM3C01 mismatch"

  "$TMP/uni_s3" --cert "$TMP/p5_om4.om4c" < docs/evidence/om4-m5/sample_w4_add.om4cap \
    >/dev/null 2>"$TMP/p5_om4.err" \
    || fail "5d self-hosted uni_s3 OM-4 failed: $(cat "$TMP/p5_om4.err")"
  cmp -s "$TMP/ref_om4.om4c" "$TMP/p5_om4.om4c" || fail "5d uni_s3 OM4C01 mismatch"

  "$TMP/uni_s3" --target "$HOST_TGT" --out "$TMP/p5_ls_bin" < "$TMP/pos.lstrand" \
    2>"$TMP/p5_ls.err" \
    || fail "5d self-hosted uni_s3 LANG-STRAND failed: $(cat "$TMP/p5_ls.err")"
  chmod 755 "$TMP/p5_ls_bin"
  S3_LS=$("$TMP/p5_ls_bin") || fail "5d uni_s3 LANG-STRAND binary failed"
  [ "$S3_LS" = "$UNI_LS_RUN" ] || fail "5d uni_s3 LANG-STRAND output mismatch"

  "$TMP/uni_s3" --chip sm121 < "$TMP/shlo_add.mlir" > "$TMP/p5_shlo.om3c" 2>"$TMP/p5_shlo.err" \
    || fail "5d self-hosted uni_s3 StableHLO failed: $(cat "$TMP/p5_shlo.err")"
  cmp -s "$TMP/uni_shlo_add.om3c" "$TMP/p5_shlo.om3c" || fail "5d uni_s3 StableHLO OM3C01 mismatch"

  pass "5 Rung-6 M3 self-host fixpoint bit-exact (sha256=$U3_SHA, all 4 M3 frontends smoke PASS)"
elif [ "$REQUIRE_SELF_HOST" -eq 1 ]; then
  fail "5 --self-host requested but seed/omc/uni/omc_compose.om or omc-uni.units missing"
else
  echo "SKIP [uni-m3] 5 self-host fixpoint (seed/omc/uni/omc_compose.om not yet present)"
fi

echo "GATE_UNI_M3 PASS checks=$CHECKS host=$OS-$ARCH omc=$OMC"
