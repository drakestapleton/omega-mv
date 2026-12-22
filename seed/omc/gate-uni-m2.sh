#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/omc/gate-uni-m2.sh -- Fail-closed verification gate for Unified Rung-6 omc (Milestone 2).
# Pure POSIX /bin/sh; works on both Darwin (arm64) and Linux (aarch64) with zero Python/Perl/C.
#
# Usage:
#   sh seed/omc/gate-uni-m2.sh [path/to/omc] [--self-host]
#
# Verifies:
#   1. 20-column chips.tsv + legacy 15-column compatibility (seed/ng/target/gate_chips_tsv.om,
#      direct 15-col TSV & bad-column refusal through $OMC, and gpu/tile/gate.om sanity).
#   2. Direct OSC1IR\0 (Omega IR v9/v10) piped into $OMC:
#      - Canonical v9 & v10 round-trip bit-exact & accepted by independent seed/ng/ngcheck.om.
#      - --opt output accepted by independent ngcheck.om with strict op reduction & fixed point.
#      - --egraph EGP3 bundle accepted by independent seed/ng/verify/egp3_checker.om.
#      - --sem-id canonical per-function SEMANTIC_ID output.
#      - Negative controls: corrupt magic, truncated wire, bad version, version/domain mismatch
#        refused fail-closed nonzero with empty stdout.
#   3. Direct OXIR01\0\0 (OXIR v1) piped into $OMC --chip sm121:
#      - Valid OXIR01\0\0 accepted with exact SEMANTIC_ID matching independent seed/oxir/oxcheck,
#        plus unordered 4D (A,B) == (B,A) SEMANTIC_ID invariance.
#      - Negative controls: OX_ERR_SPACE_COERCE (41), OX_ERR_DRAM_IN_RESIDENT (42),
#        OX_ERR_ICACHE_KERNEL (44), and OX_ERR_NONCANONICAL (60) refused fail-closed with exact
#        exit codes and empty stdout.
#   4. Direct tile\n stream piped into $OMC --chip sm121 --cert <tmp.om3c>:
#      - Valid mxfp4_gemv & mxfp4_moe_gemm pass zero-spill + L0I/SMEM budget checks and emit
#        valid 96-byte OM3C01 certificates.
#      - Negative controls: non-NET observer (76), domain overflow (75), impossible budget/spill
#        (72), and unknown chip (73) refused fail-closed with exact exit codes and no cert file.
#   5. Classic ir\n (OSC IR v1) piped into $OMC still works identically (positive, const-fold
#      parity, and contract refusal rc=30).
#   6. Rung-6 M2 self-host fixpoint via omc_compose (uni_s2 == uni_s3 bit-exact + M2 smoke).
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
      echo "GATE_UNI_M2 FAIL unknown argument: $arg" >&2
      exit 2
      ;;
    *)
      if [ -z "$OMC" ]; then
        OMC="$arg"
      else
        echo "GATE_UNI_M2 FAIL unexpected extra argument: $arg" >&2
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
  echo "GATE_UNI_M2 FAIL missing executable compiler: $OMC" >&2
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
  echo "GATE_UNI_M2 NOT_RUN unsupported host $OS-$ARCH (requires Darwin arm64 or Linux aarch64)" >&2
  exit 3
fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/gate-uni-m2.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM
cd "$ROOT"

CHECKS=0

fail() {
  printf 'GATE_UNI_M2 FAIL %s\n' "$*" >&2
  exit 1
}

pass() {
  CHECKS=$((CHECKS + 1))
  printf 'PASS [uni-m2] %s\n' "$*"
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

b_u8() {
  printf "\\$(printf '%03o' "$(( $1 & 255 ))")"
}

b_u16() {
  b_u8 "$1"
  b_u8 "$(( $1 >> 8 ))"
}

b_u32() {
  b_u8 "$1"
  b_u8 "$(( $1 >> 8 ))"
  b_u8 "$(( $1 >> 16 ))"
  b_u8 "$(( $1 >> 24 ))"
}

b_u64_lo() {
  b_u32 "$1"
  b_u32 0
}

b_zeros() {
  bz_n="$1"
  bz_i=0
  while [ "$bz_i" -lt "$bz_n" ]; do
    printf '\000'
    bz_i=$((bz_i + 1))
  done
}

# Build a binary from one or more .om files using $OMC for the host target.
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

build_om_om1() {
  bo_out="$1"
  shift
  {
    printf '%s' "$HOST_HDR"
    cat "$@"
  } | "$OMC" > "$bo_out" 2>"$TMP/build.err" \
    || fail "build failed for $bo_out: $(cat "$TMP/build.err")"
  chmod 755 "$bo_out"
}

# Emit an OXIR v1 48-byte region record:
# ox_region tier spill router cflags smem l2 regs codeb hotb stages wd wk wbanks specf ncnt
ox_region() {
  b_u8 "$1"; b_u8 "$2"; b_u8 "$3"; b_u8 "$4"
  b_u32 "$5"; b_u32 "$6"; b_u32 "$7"; b_u32 "$8"
  b_u32 "$9"; b_u32 "${10}"; b_u32 "${11}"; b_u32 "${12}"
  b_u32 "${13}"; b_u32 "${14}"; b_u32 "${15}"
}

# Emit an OXIR v1 48-byte node record (aux_sha256 zeroed):
# ox_node reg_id opcode space access in_loop hop_depth origin slot_id bit_width
ox_node() {
  b_u16 "$1"
  b_u8 "$2"; b_u8 "$3"; b_u8 "$4"; b_u8 "$5"; b_u8 "$6"; b_u8 "$7"
  b_u32 "$8"; b_u32 "$9"
  b_zeros 32
}

# Emit an OXIR v1 16-byte edge record:
# ox_edge src dst kind slot_tag
ox_edge() {
  b_u32 "$1"; b_u32 "$2"
  b_u8 "$3"; b_u8 0; b_u16 0
  b_u32 "$4"
}

# Emit an OXIR v1 48-byte file header:
# ox_header n_regions n_nodes n_edges flags
ox_header() {
  printf 'OXIR01\000\000'
  b_u32 1
  printf 'omega.x.ir.v1\000\000\000'
  b_u32 "$1"; b_u32 "$2"; b_u32 "$3"
  b_u64_lo "$4"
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
# 1. 20-col chips.tsv + legacy 15-col compatibility + gpu/tile/gate.om sanity
# ---------------------------------------------------------------------------
[ -f seed/ng/target/chips.tsv ] || fail "1a missing seed/ng/target/chips.tsv"

# 1a. Verify canonical 20-column schema on seed/ng/target/chips.tsv
HDR_OK=$(awk -F '\t' '
  /^[[:space:]]*$/ || /^#/ { next }
  !seen_hdr {
    seen_hdr = 1
    if (NF != 20) { print "BAD_HDR_NF=" NF; exit 1 }
    if ($15 != "l0i_kb" || $16 != "l1i_kb" || $17 != "insn_b" || $18 != "max_cryst_b" || $19 != "max_barriers" || $20 != "notes") {
      print "BAD_HDR_COLS=" $15 "," $16 "," $17 "," $18 "," $19 "," $20
      exit 1
    }
    next
  }
  {
    if (NF != 20) { print "BAD_ROW_NF=" NR ":" NF; exit 1 }
    rows++
    if ($1 == "sm121") {
      sm121_l2 = $12
      sm121_cryst = $18
    }
  }
  END {
    if (!seen_hdr) { print "NO_HDR"; exit 1 }
    if (rows < 20) { print "TOO_FEW_ROWS=" rows; exit 1 }
    if (sm121_l2 != "24576") { print "BAD_SM121_L2=" sm121_l2; exit 1 }
    if (sm121_cryst != "4096") { print "BAD_SM121_CRYST=" sm121_cryst; exit 1 }
    print "OK rows=" rows
  }
' seed/ng/target/chips.tsv) || fail "1a 20-col chips.tsv schema check failed: $HDR_OK"
pass "1a seed/ng/target/chips.tsv 20-col schema verified ($HDR_OK, sm121 l2=24576 max_cryst_b=4096)"

# 1b. Compile & run seed/ng/target/gate_chips_tsv.om (20-col + 15-col legacy row + controls)
build_om_om2 "$TMP/gate_chips_tsv" \
  seed/ng/target/target_desc.om \
  seed/ng/target/chips_tsv.om \
  seed/ng/target/gate_chips_tsv.om
"$TMP/gate_chips_tsv" > "$TMP/p1b.out" 2>"$TMP/p1b.err" \
  || fail "1b gate_chips_tsv failed: $(cat "$TMP/p1b.err") $(cat "$TMP/p1b.out")"
grep -q 'NG-CHIPS-TSV-GATE PASS' "$TMP/p1b.out" \
  || fail "1b gate_chips_tsv missing PASS banner: $(tail -n 5 "$TMP/p1b.out")"
pass "1b seed/ng/target/gate_chips_tsv.om PASS (20-col + 15-col legacy + negative controls)"

# 1c. Direct legacy 15-col TSV compatibility & bad-column refusal through $OMC
awk -F '\t' 'BEGIN{OFS="\t"} /^[[:space:]]*$/ || /^#/ { next } { print $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$20 }' \
  seed/ng/target/chips.tsv > "$TMP/legacy15.tsv"
printf 'tile\nop mxfp4_gemv\n' | "$OMC" --chips "$TMP/legacy15.tsv" --chip sm121 --cert "$TMP/p1c.om3c" \
  > "$TMP/p1c.out" 2>"$TMP/p1c.err" \
  || fail "1c legacy 15-col TSV via \$OMC failed: $(cat "$TMP/p1c.err")"
[ "$(file_size "$TMP/p1c.om3c")" -eq 96 ] \
  || fail "1c legacy 15-col TSV did not produce 96B OM3C01 cert"

awk -F '\t' 'BEGIN{OFS="\t"} /^[[:space:]]*$/ || /^#/ { next } { n++; if (n <= 2) print $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17 }' \
  seed/ng/target/chips.tsv > "$TMP/bad17.tsv"
neg_rc=0
printf 'tile\nop mxfp4_gemv\n' | "$OMC" --chips "$TMP/bad17.tsv" --chip sm121 \
  > "$TMP/p1c_bad.out" 2>"$TMP/p1c_bad.err" || neg_rc=$?
[ "$neg_rc" -eq 73 ] || fail "1c malformed 17-col TSV expected rc=73, got $neg_rc"
[ ! -s "$TMP/p1c_bad.out" ] || fail "1c malformed 17-col TSV wrote non-empty stdout"
pass "1c legacy 15-col TSV accepted & malformed 17-col TSV refused (rc=73, empty stdout)"

# 1d. gpu/tile/gate.om sanity check with upgraded 20-col chips.tsv
TILE_UNITS=$(cat gpu/tile/compiler.units)
# shellcheck disable=SC2086
build_om_om2 "$TMP/tile_gate" $TILE_UNITS seed/ng/verify/egp3_checker.om gpu/tile/gate.om
"$TMP/tile_gate" > "$TMP/p1d.out" 2>"$TMP/p1d.err" \
  || fail "1d gpu/tile/gate.om failed: $(cat "$TMP/p1d.err") $(cat "$TMP/p1d.out")"
grep -q 'TILE_UNIFIED_GATE PASS locks=3/3' "$TMP/p1d.out" \
  || fail "1d gpu/tile/gate.om missing PASS banner: $(cat "$TMP/p1d.out")"
pass "1d gpu/tile/gate.om PASS (locks=3/3)"

# 1e. Pure-OM-2 probe verifying all 5 new 20-col physics getters (ct_l0i_kb, ct_l1i_kb,
#     ct_insn_b, ct_max_cryst_b, ct_max_barriers) on 20-col chips.tsv, legacy 15-col defaults,
#     and a non-default 20-col override row (catches hardcoded or broken column parsers).
cat <<'EOF' > "$TMP/phys_custom.tsv"
id	vendor	family	exec	isa	backend	ngpr	nvec	smem	subgroup	l1_kb	l2_kb	mma	feat	l0i_kb	l1i_kb	insn_b	max_cryst_b	max_barriers	notes
sm121	NVIDIA	GB10-Custom	1	16	sm121	64	64	101376	32	128	24576	19	31753	77	88	12	6144	11	Custom 20-col physics override probe
EOF
cat <<'EOF' > "$TMP/probe_phys20.om"
text pp_chips "seed/ng/target/chips.tsv"
text pp_sm121 "sm121"
text pp_apple "apple-m"
text pp_mi300 "amd-mi300x"
text pp_xe3 "intel-xe3-ptl"
text pp_h200 "h200-sxm"
global pp_arg uchar 1024

fn pp_chk name view uchar * l0 ulong l1 ulong ib ulong mc ulong mb ulong base ulong to int
  cid = ctFindChip name len name
  if ge cid ctCount
    ret int add base 1
  end
  if ne ct_l0i_kb cid l0
    ret int add base 2
  end
  if ne ct_l1i_kb cid l1
    ret int add base 3
  end
  if ne ct_insn_b cid ib
    ret int add base 4
  end
  if ne ct_max_cryst_b cid mc
    ret int add base 5
  end
  if ne ct_max_barriers cid mb
    ret int add base 6
  end
  ret 0
end

fn main to int
  tdInitAll
  if ne ctLoadFile pp_chips len pp_chips 0
    ret 10
  end
  r = pp_chk pp_sm121 16 32 16 4096 6 10
  if ne r 0
    ret r
  end
  r = pp_chk pp_apple 128 128 4 32768 0 20
  if ne r 0
    ret r
  end
  r = pp_chk pp_mi300 32 32 8 8192 8 30
  if ne r 0
    ret r
  end
  r = pp_chk pp_xe3 64 64 16 16384 16 40
  if ne r 0
    ret r
  end
  r = pp_chk pp_h200 16 32 16 4096 6 50
  if ne r 0
    ret r
  end
  al1 = argread 1 pp_arg 0 1024
  if le al1 0
    ret 60
  end
  if ne ctLoadFile pp_arg ulong al1 0
    ret 61
  end
  r = pp_chk pp_sm121 16 32 16 4096 6 60
  if ne r 0
    ret r
  end
  r = pp_chk pp_mi300 32 32 8 8192 8 70
  if ne r 0
    ret r
  end
  r = pp_chk pp_xe3 64 64 16 16384 16 80
  if ne r 0
    ret r
  end
  al2 = argread 2 pp_arg 0 1024
  if le al2 0
    ret 90
  end
  if ne ctLoadFile pp_arg ulong al2 0
    ret 91
  end
  r = pp_chk pp_sm121 77 88 12 6144 11 90
  if ne r 0
    ret r
  end
  ret 0
end
EOF
build_om_om2 "$TMP/probe_phys20" \
  seed/ng/target/target_desc.om \
  seed/ng/target/chips_tsv.om \
  "$TMP/probe_phys20.om"
"$TMP/probe_phys20" "$TMP/legacy15.tsv" "$TMP/phys_custom.tsv" 2>"$TMP/p1e.err" \
  || fail "1e 20-col/15-col physics getter probe failed (rc=$?): $(cat "$TMP/p1e.err")"
pass "1e 20-col & 15-col physics getters verified (ct_l0i_kb/ct_l1i_kb/ct_insn_b/ct_max_cryst_b/ct_max_barriers + custom override)"

# ---------------------------------------------------------------------------
# 2. Direct OSC1IR\0 (Omega IR v9/v10) piped into $OMC
# ---------------------------------------------------------------------------
# Build independent verifiers (ZERO code shared with $OMC's seed/ng/src/ir.om or ir_egraph.om)
build_om_om1 "$TMP/ngas" seed/ng/ngtxt.om seed/ng/ngas.om
build_om_om1 "$TMP/ngcheck" seed/ng/sha256.om seed/ng/ngcheck.om seed/ng/ngcheck_core.om
build_om_om1 "$TMP/gate_egp3" seed/ng/verify/egp3_checker.om seed/ng/verify/gate_egp3.om

# 2a. Omega IR v9 (omega.ng.ir.v1) canonical round-trip (ir-copy) + --mode oir
"$TMP/ngas" < seed/ng/tests/opt/arith.oir > "$TMP/v9.oir" 2>"$TMP/v9_as.err" \
  || fail "2a ngas failed on arith.oir: $(cat "$TMP/v9_as.err")"
V9_CHK_IN=$("$TMP/ngcheck" < "$TMP/v9.oir" 2>"$TMP/v9_in.err") \
  || fail "2a independent ngcheck rejected v9 input: $(cat "$TMP/v9_in.err")"
case "$V9_CHK_IN" in
  ACCEPT\ *) ;;
  *) fail "2a unexpected ngcheck input line: $V9_CHK_IN" ;;
esac

"$OMC" < "$TMP/v9.oir" > "$TMP/v9_rt.oir" 2>"$TMP/v9_rt.err" \
  || fail "2a \$OMC OSC1IR v9 round-trip failed: $(cat "$TMP/v9_rt.err")"
cmp -s "$TMP/v9.oir" "$TMP/v9_rt.oir" \
  || fail "2a OSC1IR v9 round-trip is not bit-exact"
V9_CHK_OUT=$("$TMP/ngcheck" < "$TMP/v9_rt.oir" 2>"$TMP/v9_out.err") \
  || fail "2a independent ngcheck rejected \$OMC v9 round-trip: $(cat "$TMP/v9_out.err")"
[ "$V9_CHK_IN" = "$V9_CHK_OUT" ] \
  || fail "2a ngcheck output mismatch after v9 round-trip: '$V9_CHK_IN' != '$V9_CHK_OUT'"

"$OMC" --mode oir < "$TMP/v9.oir" > "$TMP/v9_mode.oir" 2>"$TMP/v9_mode.err" \
  || fail "2a \$OMC --mode oir failed: $(cat "$TMP/v9_mode.err")"
cmp -s "$TMP/v9.oir" "$TMP/v9_mode.oir" \
  || fail "2a --mode oir round-trip differs from auto-detect"
pass "2a OSC1IR v9 canonical round-trip bit-exact & independent ngcheck ACCEPT"

# 2b. Omega IR v10 (omega.ng.ir.v2 with 28-byte @pure/@exact contract) round-trip + --sem-id
cat <<'EOF' > "$TMP/p_pure.oir"
omegair 1
export @f0 flags 0 -> i32
block ^0
%1 = const i32 42
retv %0 %1
end
EOF
"$TMP/ngas" < "$TMP/p_pure.oir" > "$TMP/p_pure_v9.oir" 2>"$TMP/p_pure_as.err" \
  || fail "2b ngas failed on p_pure.oir: $(cat "$TMP/p_pure_as.err")"
{
  printf 'OSC1IR\000\012omega.ng.ir.v2\000\000'
  dd if="$TMP/p_pure_v9.oir" bs=1 skip=24 count=22 2>/dev/null
  # 28-byte v2 contract: purity=1 (@pure), precision=1 (@exact), hard=0, res=0, err=0, dl=0, pwr=0
  printf '\001\001\000\000'
  b_zeros 24
  dd if="$TMP/p_pure_v9.oir" bs=1 skip=46 2>/dev/null
} > "$TMP/v10.oir"
V10_CHK_IN=$("$TMP/ngcheck" < "$TMP/v10.oir" 2>"$TMP/v10_in.err") \
  || fail "2b independent ngcheck rejected v10 fixture: $(cat "$TMP/v10_in.err")"
case "$V10_CHK_IN" in
  ACCEPT\ *) ;;
  *) fail "2b unexpected ngcheck v10 input line: $V10_CHK_IN" ;;
esac

"$OMC" < "$TMP/v10.oir" > "$TMP/v10_rt.oir" 2>"$TMP/v10_rt.err" \
  || fail "2b \$OMC OSC1IR v10 round-trip failed: $(cat "$TMP/v10_rt.err")"
cmp -s "$TMP/v10.oir" "$TMP/v10_rt.oir" \
  || fail "2b OSC1IR v10 round-trip is not bit-exact"
V10_CHK_OUT=$("$TMP/ngcheck" < "$TMP/v10_rt.oir" 2>"$TMP/v10_out.err") \
  || fail "2b independent ngcheck rejected \$OMC v10 round-trip: $(cat "$TMP/v10_out.err")"
[ "$V10_CHK_IN" = "$V10_CHK_OUT" ] \
  || fail "2b ngcheck v10 mismatch after round-trip"

V10_SEM=$("$OMC" --sem-id < "$TMP/v10.oir" 2>"$TMP/v10_sem.err") \
  || fail "2b \$OMC --sem-id on v10 failed: $(cat "$TMP/v10_sem.err")"
echo "$V10_SEM" | grep -Eq '^fn 0 [0-9a-f]{64} pure=1 tier=1 err=0 deadline=0 hard=0 power=0$' \
  || fail "2b --sem-id v10 output mismatch: '$V10_SEM'"
pass "2b OSC1IR v10 (@pure/@exact) round-trip bit-exact, ngcheck ACCEPT & --sem-id verified"

# 2c. --opt on OSC1IR v9 -> independent ngcheck ACCEPT + strict op reduction + fixed point
"$OMC" --opt < "$TMP/v9.oir" > "$TMP/v9_opt.oir" 2>"$TMP/v9_opt.err" \
  || fail "2c \$OMC --opt failed: $(cat "$TMP/v9_opt.err")"
V9_CHK_OPT=$("$TMP/ngcheck" < "$TMP/v9_opt.oir" 2>"$TMP/v9_opt_chk.err") \
  || fail "2c independent ngcheck rejected \$OMC --opt output: $(cat "$TMP/v9_opt_chk.err")"
case "$V9_CHK_OPT" in
  ACCEPT\ *) ;;
  *) fail "2c unexpected ngcheck --opt line: $V9_CHK_OPT" ;;
esac
ORIG_OPS=$(printf '%s\n' "$V9_CHK_IN" | awk '{for(i=1;i<=NF;i++) if($i ~ /^ops=/){sub(/^ops=/,"",$i); print $i}}')
OPT_OPS=$(printf '%s\n' "$V9_CHK_OPT" | awk '{for(i=1;i<=NF;i++) if($i ~ /^ops=/){sub(/^ops=/,"",$i); print $i}}')
[ -n "$ORIG_OPS" ] && [ -n "$OPT_OPS" ] \
  || fail "2c could not parse ops= from ngcheck ('$V9_CHK_IN' / '$V9_CHK_OPT')"
[ "$OPT_OPS" -lt "$ORIG_OPS" ] \
  || fail "2c --opt did not optimize arith.oir (ops=$OPT_OPS not < $ORIG_OPS)"

"$OMC" --opt < "$TMP/v9_opt.oir" > "$TMP/v9_opt2.oir" 2>"$TMP/v9_opt2.err" \
  || fail "2c second --opt pass failed: $(cat "$TMP/v9_opt2.err")"
V9_CHK_OPT2=$("$TMP/ngcheck" < "$TMP/v9_opt2.oir" 2>"$TMP/v9_opt2_chk.err") \
  || fail "2c independent ngcheck rejected second --opt pass: $(cat "$TMP/v9_opt2_chk.err")"
OPT2_OPS=$(printf '%s\n' "$V9_CHK_OPT2" | awk '{for(i=1;i<=NF;i++) if($i ~ /^ops=/){sub(/^ops=/,"",$i); print $i}}')
[ "$OPT2_OPS" -eq "$OPT_OPS" ] \
  || fail "2c --opt not at fixed point (pass1 ops=$OPT_OPS, pass2 ops=$OPT2_OPS)"
pass "2c OSC1IR --opt accepted by independent ngcheck (ops $ORIG_OPS -> $OPT_OPS, fixed-point)"

# 2d. --egraph EGP3 bundle verified by independent seed/ng/verify/egp3_checker.om
cat <<'EOF' > "$TMP/eg_in.txt"
omegair 1
fn @f0 flags 0 %1:i32 %2:i32 %3:i32 -> i32
block ^0
%4 = mul i32 %1 %2
%5 = add i32 %4 %3
%6 = const i32 8
%7 = mul i32 %5 %6
retv %0 %7
end
export @f1 flags 0 -> i32
block ^0
%1 = const i32 3
%2 = const i32 4
%3 = const i32 5
%4 %5 = call i32 %0 @f0 %1 %2 %3
retv %4 %5
end
EOF
"$TMP/ngas" < "$TMP/eg_in.txt" > "$TMP/eg_in.oir" 2>"$TMP/eg_as.err" \
  || fail "2d ngas failed on eg_in.txt: $(cat "$TMP/eg_as.err")"
"$TMP/ngcheck" < "$TMP/eg_in.oir" >/dev/null 2>"$TMP/eg_in_chk.err" \
  || fail "2d independent ngcheck rejected eg_in.oir: $(cat "$TMP/eg_in_chk.err")"

"$OMC" --egraph --chip sm121 < "$TMP/eg_in.oir" > "$TMP/eg.egp3" 2>"$TMP/eg_run.err" \
  || fail "2d \$OMC --egraph failed: $(cat "$TMP/eg_run.err")"
[ -s "$TMP/eg.egp3" ] || fail "2d \$OMC --egraph produced empty output"
EGP_MAG=$(hex_slice "$TMP/eg.egp3" 0 4)
[ "$EGP_MAG" = "45475033" ] || fail "2d expected EGP3 magic 45475033, got $EGP_MAG"
EGP_RES=$("$TMP/gate_egp3" "$TMP/eg.egp3" 2>"$TMP/eg_chk.err") \
  || fail "2d independent egp3_checker rejected EGP3 bundle: $(cat "$TMP/eg_chk.err") $EGP_RES"
echo "$EGP_RES" | grep -Eq '^NG-EGP3-CHECKER PASS certs=[1-9][0-9]* steps=[1-9][0-9]* ' \
  || fail "2d unexpected egp3_checker output (expected certs>=1, steps>=1): '$EGP_RES'"
pass "2d OSC1IR --egraph EGP3 verified by independent egp3_checker ($EGP_RES)"

# 2e. Negative controls on OSC1IR\0 (corrupt magic, truncated, bad version, version/domain mismatch)
{ printf 'OSC1IX\000'; dd if="$TMP/v9.oir" bs=1 skip=7 2>/dev/null; } > "$TMP/v9_badmag.oir"
neg_rc=0
"$OMC" --mode oir < "$TMP/v9_badmag.oir" > "$TMP/n2_mag.out" 2>"$TMP/n2_mag.err" || neg_rc=$?
[ "$neg_rc" -ne 0 ] || fail "2e corrupt OSC1IR magic MUST fail closed nonzero"
[ ! -s "$TMP/n2_mag.out" ] || fail "2e corrupt OSC1IR magic wrote non-empty stdout"
[ -s "$TMP/n2_mag.err" ] || fail "2e corrupt OSC1IR magic wrote empty stderr"

dd if="$TMP/v9.oir" bs=1 count=16 > "$TMP/v9_trunc.oir" 2>/dev/null
neg_rc=0
"$OMC" < "$TMP/v9_trunc.oir" > "$TMP/n2_tr.out" 2>"$TMP/n2_tr.err" || neg_rc=$?
[ "$neg_rc" -ne 0 ] || fail "2e truncated OSC1IR MUST fail closed nonzero"
[ ! -s "$TMP/n2_tr.out" ] || fail "2e truncated OSC1IR wrote non-empty stdout"
[ -s "$TMP/n2_tr.err" ] || fail "2e truncated OSC1IR wrote empty stderr"

{
  printf 'OSC1IR\000'
  b_u8 99
  dd if="$TMP/v9.oir" bs=1 skip=8 2>/dev/null
} > "$TMP/v9_badver.oir"
neg_rc=0
"$OMC" < "$TMP/v9_badver.oir" > "$TMP/n2_ver.out" 2>"$TMP/n2_ver.err" || neg_rc=$?
[ "$neg_rc" -ne 0 ] || fail "2e bad OSC1IR version (99) MUST fail closed nonzero"
[ ! -s "$TMP/n2_ver.out" ] || fail "2e bad OSC1IR version wrote non-empty stdout"
[ -s "$TMP/n2_ver.err" ] || fail "2e bad OSC1IR version wrote empty stderr"

{
  printf 'OSC1IR\000\011omega.ng.ir.v2\000\000'
  dd if="$TMP/v9.oir" bs=1 skip=24 2>/dev/null
} > "$TMP/v9_mismatch.oir"
neg_rc=0
"$OMC" < "$TMP/v9_mismatch.oir" > "$TMP/n2_mm.out" 2>"$TMP/n2_mm.err" || neg_rc=$?
[ "$neg_rc" -ne 0 ] || fail "2e OSC1IR v9/v2 tag mismatch MUST fail closed nonzero"
[ ! -s "$TMP/n2_mm.out" ] || fail "2e OSC1IR v9/v2 tag mismatch wrote non-empty stdout"
pass "2e OSC1IR negative controls refused (corrupt magic, truncated, bad ver, tag mismatch; empty stdout)"

# ---------------------------------------------------------------------------
# 3. Direct OXIR01\0\0 (OXIR v1) piped into $OMC --chip sm121
# ---------------------------------------------------------------------------
[ -f seed/oxir/oxcheck.om ] || fail "3a missing standalone seed/oxir/oxcheck.om"
{
  printf '%s' "$HOST_HDR"
  cat seed/oxir/oxcheck.om
} | "$OMC" > "$TMP/oxcheck" 2>"$TMP/oxcheck_build.err" \
  || fail "3a building standalone seed/oxir/oxcheck.om failed: $(cat "$TMP/oxcheck_build.err")"
chmod 755 "$TMP/oxcheck"

# 3a. Valid OXIR01\0\0 (RESIDENT_SRAM on sm121) -> exact SEMANTIC_ID parity with standalone oxcheck
{
  ox_header 1 2 1 1
  ox_region 0 0 1 1 16384 0 28 4096 16384 0 2048 12 1 7 2
  ox_node 0 6 1 0 1 0 0 0 32
  ox_node 0 7 0 1 1 0 0 0 32
  ox_edge 0 1 0 0
} > "$TMP/ox_ok.bin"

OX_OMC_OUT=$("$OMC" --chip sm121 < "$TMP/ox_ok.bin" 2>"$TMP/ox_ok_omc.err") \
  || fail "3a \$OMC --chip sm121 rejected valid OXIR01: $(cat "$TMP/ox_ok_omc.err")"
check_sem_id_line "$OX_OMC_OUT" "3a \$OMC OXIR01"

OX_IND_OUT=$("$TMP/oxcheck" --chip sm121 < "$TMP/ox_ok.bin" 2>"$TMP/ox_ok_ind.err") \
  || fail "3a standalone oxcheck rejected valid OXIR01: $(cat "$TMP/ox_ok_ind.err")"
check_sem_id_line "$OX_IND_OUT" "3a standalone oxcheck"
[ "$OX_OMC_OUT" = "$OX_IND_OUT" ] \
  || fail "3a SEMANTIC_ID mismatch: \$OMC='$OX_OMC_OUT' vs oxcheck='$OX_IND_OUT'"

# Unordered 4D SEMANTIC_ID invariance: regions (A,B) == (B,A)
{
  ox_header 2 4 2 1
  ox_region 0 0 0 0 4096 0 16 512 512 0 0 0 0 7 2
  ox_region 0 0 0 0 4096 0 16 512 512 0 0 0 0 7 2
  ox_node 0 1 0 0 0 0 0 0 32
  ox_node 0 6 0 0 1 0 0 0 32
  ox_node 1 2 0 0 0 0 0 0 32
  ox_node 1 4 0 0 0 0 0 0 32
  ox_edge 0 1 0 0
  ox_edge 2 3 0 1
} > "$TMP/ox_ab.bin"
{
  ox_header 2 4 2 1
  ox_region 0 0 0 0 4096 0 16 512 512 0 0 0 0 7 2
  ox_region 0 0 0 0 4096 0 16 512 512 0 0 0 0 7 2
  ox_node 0 2 0 0 0 0 0 0 32
  ox_node 0 4 0 0 0 0 0 0 32
  ox_node 1 1 0 0 0 0 0 0 32
  ox_node 1 6 0 0 1 0 0 0 32
  ox_edge 0 1 0 1
  ox_edge 2 3 0 0
} > "$TMP/ox_ba.bin"
OX_AB=$("$OMC" --chip sm121 < "$TMP/ox_ab.bin" 2>"$TMP/ox_ab.err") \
  || fail "3a OXIR01 (A,B) failed: $(cat "$TMP/ox_ab.err")"
OX_BA=$("$OMC" --chip sm121 < "$TMP/ox_ba.bin" 2>"$TMP/ox_ba.err") \
  || fail "3a OXIR01 (B,A) failed: $(cat "$TMP/ox_ba.err")"
[ "$OX_AB" = "$OX_BA" ] \
  || fail "3a OXIR01 unordered 4D SEMANTIC_ID mismatch: (A,B)='$OX_AB' != (B,A)='$OX_BA'"
pass "3a OXIR01 valid accepted ($OX_OMC_OUT, exact parity with standalone oxcheck + 4D invariance)"

# 3b. Negative control: OX_ERR_SPACE_COERCE (41) -- OP_SPACE_CAST (opcode=22)
{
  ox_header 1 3 1 1
  ox_region 0 0 1 1 16384 0 28 4096 16384 0 2048 12 1 7 3
  ox_node 0 6 1 0 1 0 0 0 32
  ox_node 0 7 0 1 1 0 0 0 32
  ox_node 0 22 1 0 0 0 0 0 32
  ox_edge 0 1 0 0
} > "$TMP/ox_neg41.bin"
neg_rc=0
"$OMC" --chip sm121 < "$TMP/ox_neg41.bin" > "$TMP/n3_41.out" 2>"$TMP/n3_41.err" || neg_rc=$?
[ "$neg_rc" -eq 41 ] || fail "3b OX_ERR_SPACE_COERCE expected rc=41, got $neg_rc (stderr: $(cat "$TMP/n3_41.err"))"
[ ! -s "$TMP/n3_41.out" ] || fail "3b OX_ERR_SPACE_COERCE wrote non-empty stdout"
ind_rc=0
"$TMP/oxcheck" --chip sm121 < "$TMP/ox_neg41.bin" >/dev/null 2>&1 || ind_rc=$?
[ "$ind_rc" -eq 41 ] || fail "3b standalone oxcheck expected rc=41, got $ind_rc"
pass "3b negative control OX_ERR_SPACE_COERCE refused (rc=41, empty stdout)"

# 3c. Negative control: OX_ERR_DRAM_IN_RESIDENT (42) -- OP_LOAD(20) on OX_SP_DRAM(4) in RESIDENT_SRAM
{
  ox_header 1 3 1 1
  ox_region 0 0 1 1 16384 0 28 4096 16384 0 2048 12 1 7 3
  ox_node 0 6 1 0 1 0 0 0 32
  ox_node 0 7 0 1 1 0 0 0 32
  ox_node 0 20 4 0 1 0 0 0 32
  ox_edge 0 1 0 0
} > "$TMP/ox_neg42.bin"
neg_rc=0
"$OMC" --chip sm121 < "$TMP/ox_neg42.bin" > "$TMP/n3_42.out" 2>"$TMP/n3_42.err" || neg_rc=$?
[ "$neg_rc" -eq 42 ] || fail "3c OX_ERR_DRAM_IN_RESIDENT expected rc=42, got $neg_rc (stderr: $(cat "$TMP/n3_42.err"))"
[ ! -s "$TMP/n3_42.out" ] || fail "3c OX_ERR_DRAM_IN_RESIDENT wrote non-empty stdout"
pass "3c negative control OX_ERR_DRAM_IN_RESIDENT refused (rc=42, empty stdout)"

# 3d. Negative control: OX_ERR_ICACHE_KERNEL (44) -- req_code_bytes=4112 > sm121 max_cryst_b=4096
{
  ox_header 1 2 1 1
  ox_region 0 0 1 1 16384 0 28 4112 4112 0 2048 12 1 7 2
  ox_node 0 6 1 0 1 0 0 0 32
  ox_node 0 7 0 1 1 0 0 0 32
  ox_edge 0 1 0 0
} > "$TMP/ox_neg44.bin"
neg_rc=0
"$OMC" --chip sm121 < "$TMP/ox_neg44.bin" > "$TMP/n3_44.out" 2>"$TMP/n3_44.err" || neg_rc=$?
[ "$neg_rc" -eq 44 ] || fail "3d OX_ERR_ICACHE_KERNEL expected rc=44, got $neg_rc (stderr: $(cat "$TMP/n3_44.err"))"
[ ! -s "$TMP/n3_44.out" ] || fail "3d OX_ERR_ICACHE_KERNEL wrote non-empty stdout"
pass "3d negative control OX_ERR_ICACHE_KERNEL refused (rc=44, empty stdout)"

# 3e. Negative control: OX_ERR_NONCANONICAL (60) -- truncated wire + reserved flag bit
dd if="$TMP/ox_ok.bin" bs=1 count=24 > "$TMP/ox_neg60_trunc.bin" 2>/dev/null
neg_rc=0
"$OMC" --chip sm121 < "$TMP/ox_neg60_trunc.bin" > "$TMP/n3_60a.out" 2>"$TMP/n3_60a.err" || neg_rc=$?
[ "$neg_rc" -eq 60 ] || fail "3e truncated OXIR01 expected rc=60, got $neg_rc (stderr: $(cat "$TMP/n3_60a.err"))"
[ ! -s "$TMP/n3_60a.out" ] || fail "3e truncated OXIR01 wrote non-empty stdout"

{
  ox_header 1 2 1 2
  ox_region 0 0 1 1 16384 0 28 4096 16384 0 2048 12 1 7 2
  ox_node 0 6 1 0 1 0 0 0 32
  ox_node 0 7 0 1 1 0 0 0 32
  ox_edge 0 1 0 0
} > "$TMP/ox_neg60_flags.bin"
neg_rc=0
"$OMC" --chip sm121 < "$TMP/ox_neg60_flags.bin" > "$TMP/n3_60b.out" 2>"$TMP/n3_60b.err" || neg_rc=$?
[ "$neg_rc" -eq 60 ] || fail "3e reserved-flag OXIR01 expected rc=60, got $neg_rc (stderr: $(cat "$TMP/n3_60b.err"))"
[ ! -s "$TMP/n3_60b.out" ] || fail "3e reserved-flag OXIR01 wrote non-empty stdout"
pass "3e negative control OX_ERR_NONCANONICAL refused (rc=60, trunc & reserved flags, empty stdout)"

# ---------------------------------------------------------------------------
# 4. Direct tile\n stream piped into $OMC --chip sm121 --cert <tmp.om3c>
# ---------------------------------------------------------------------------
# 4a. Valid mxfp4_gemv -> zero-spill + 96B OM3C01 cert
printf 'tile\nop mxfp4_gemv\n' | "$OMC" --chip sm121 --cert "$TMP/t_gemv.om3c" \
  > "$TMP/p4a.out" 2>"$TMP/p4a.err" \
  || fail "4a tile mxfp4_gemv failed: $(cat "$TMP/p4a.err")"
grep -q '^TILE_CHECK PASS ' "$TMP/p4a.out" || fail "4a missing TILE_CHECK PASS: $(cat "$TMP/p4a.out")"
grep -q 'chip=sm121 ' "$TMP/p4a.out" || fail "4a missing chip=sm121: $(cat "$TMP/p4a.out")"
grep -q 'op=mxfp4_gemv ' "$TMP/p4a.out" || fail "4a missing op=mxfp4_gemv: $(cat "$TMP/p4a.out")"
grep -q 'spills=0 ' "$TMP/p4a.out" || fail "4a missing spills=0: $(cat "$TMP/p4a.out")"
[ "$(file_size "$TMP/t_gemv.om3c")" -eq 96 ] \
  || fail "4a OM3C01 cert expected 96 bytes, got $(file_size "$TMP/t_gemv.om3c")"
[ "$(hex_slice "$TMP/t_gemv.om3c" 0 6)" = "4f4d33433031" ] \
  || fail "4a OM3C01 magic mismatch: got $(hex_slice "$TMP/t_gemv.om3c" 0 6)"
pass "4a tile mxfp4_gemv PASS (spills=0, 96B OM3C01 cert)"

# 4b. Valid mxfp4_moe_gemm (in-stream chip/op + raw stdout cert parity)
printf 'tile\nchip sm121\nop mxfp4_moe_gemm\n' | "$OMC" --cert "$TMP/t_moe.om3c" \
  > "$TMP/p4b.out" 2>"$TMP/p4b.err" \
  || fail "4b tile mxfp4_moe_gemm failed: $(cat "$TMP/p4b.err")"
grep -q '^TILE_CHECK PASS ' "$TMP/p4b.out" || fail "4b missing TILE_CHECK PASS: $(cat "$TMP/p4b.out")"
grep -q 'op=mxfp4_moe_gemm ' "$TMP/p4b.out" || fail "4b missing op=mxfp4_moe_gemm: $(cat "$TMP/p4b.out")"
grep -q 'spills=0 ' "$TMP/p4b.out" || fail "4b missing spills=0: $(cat "$TMP/p4b.out")"
[ "$(file_size "$TMP/t_moe.om3c")" -eq 96 ] \
  || fail "4b OM3C01 cert expected 96 bytes, got $(file_size "$TMP/t_moe.om3c")"
[ "$(hex_slice "$TMP/t_moe.om3c" 0 6)" = "4f4d33433031" ] \
  || fail "4b OM3C01 magic mismatch"
printf 'tile\nchip sm121\nop mxfp4_moe_gemm\n' | "$OMC" > "$TMP/t_moe_raw.om3c" 2>"$TMP/p4b_raw.err" \
  || fail "4b tile raw stdout cert failed: $(cat "$TMP/p4b_raw.err")"
cmp -s "$TMP/t_moe.om3c" "$TMP/t_moe_raw.om3c" \
  || fail "4b --cert file and raw stdout OM3C01 bytes differ"
pass "4b tile mxfp4_moe_gemm PASS (spills=0, 96B OM3C01 cert == raw stdout)"

# 4c. Negative control: non-NET observer (rc=76)
neg_rc=0
printf 'tile\nop mxfp4_gemv\nobs 2\n' | "$OMC" --chip sm121 --cert "$TMP/n4_76.om3c" \
  > "$TMP/n4_76.out" 2>"$TMP/n4_76.err" || neg_rc=$?
[ "$neg_rc" -eq 76 ] || fail "4c non-NET observer expected rc=76, got $neg_rc (stderr: $(cat "$TMP/n4_76.err"))"
[ ! -s "$TMP/n4_76.out" ] || fail "4c non-NET observer wrote non-empty stdout"
[ ! -e "$TMP/n4_76.om3c" ] || fail "4c non-NET observer unexpectedly wrote cert file"
pass "4c negative control non-NET observer refused (rc=76, empty stdout, no cert)"

# 4d. Negative control: domain overflow (rc=75)
neg_rc=0
printf 'tile\nop mxfp4_gemv\ndom 2\n' | "$OMC" --chip sm121 --cert "$TMP/n4_75.om3c" \
  > "$TMP/n4_75.out" 2>"$TMP/n4_75.err" || neg_rc=$?
[ "$neg_rc" -eq 75 ] || fail "4d domain overflow expected rc=75, got $neg_rc (stderr: $(cat "$TMP/n4_75.err"))"
[ ! -s "$TMP/n4_75.out" ] || fail "4d domain overflow wrote non-empty stdout"
[ ! -e "$TMP/n4_75.om3c" ] || fail "4d domain overflow unexpectedly wrote cert file"
pass "4d negative control domain overflow refused (rc=75, empty stdout, no cert)"

# 4e. Negative control: impossible budget/spill (rc=72) -- register spill + L0I/icache cap
neg_rc=0
printf 'tile\nop mxfp4_gemv\nextra_regs 100\n' | "$OMC" --chip sm121 --cert "$TMP/n4_72a.om3c" \
  > "$TMP/n4_72a.out" 2>"$TMP/n4_72a.err" || neg_rc=$?
[ "$neg_rc" -eq 72 ] || fail "4e register spill expected rc=72, got $neg_rc (stderr: $(cat "$TMP/n4_72a.err"))"
[ ! -s "$TMP/n4_72a.out" ] || fail "4e register spill wrote non-empty stdout"
[ ! -e "$TMP/n4_72a.om3c" ] || fail "4e register spill unexpectedly wrote cert file"

neg_rc=0
printf 'tile\nop mxfp4_gemv\ncryst 999999\n' | "$OMC" --chip sm121 --cert "$TMP/n4_72b.om3c" \
  > "$TMP/n4_72b.out" 2>"$TMP/n4_72b.err" || neg_rc=$?
[ "$neg_rc" -eq 72 ] || fail "4e icache cap overflow expected rc=72, got $neg_rc (stderr: $(cat "$TMP/n4_72b.err"))"
[ ! -s "$TMP/n4_72b.out" ] || fail "4e icache cap overflow wrote non-empty stdout"
[ ! -e "$TMP/n4_72b.om3c" ] || fail "4e icache cap overflow unexpectedly wrote cert file"
pass "4e negative control impossible budget/spill & icache overflow refused (rc=72, no cert)"

# 4f. Negative control: unknown chip (rc=73)
neg_rc=0
printf 'tile\nop mxfp4_gemv\n' | "$OMC" --chip nonexistent-gpu-999 --cert "$TMP/n4_73.om3c" \
  > "$TMP/n4_73.out" 2>"$TMP/n4_73.err" || neg_rc=$?
[ "$neg_rc" -eq 73 ] || fail "4f unknown chip expected rc=73, got $neg_rc (stderr: $(cat "$TMP/n4_73.err"))"
[ ! -s "$TMP/n4_73.out" ] || fail "4f unknown chip wrote non-empty stdout"
[ ! -e "$TMP/n4_73.om3c" ] || fail "4f unknown chip unexpectedly wrote cert file"
pass "4f negative control unknown chip refused (rc=73, empty stdout, no cert)"

# ---------------------------------------------------------------------------
# 5. Classic ir\n (OSC IR v1) piped into $OMC still works identically
# ---------------------------------------------------------------------------
printf 'ir\nfn f a uint b uint to uint\nret mul a b\nend\n' \
  | "$OMC" > "$TMP/p5_mul.ir" 2>"$TMP/p5_mul.err" \
  || fail "5a classic ir\\n compile failed: $(cat "$TMP/p5_mul.err")"
[ -s "$TMP/p5_mul.ir" ] || fail "5a classic ir\\n produced empty output"
[ "$(hex_slice "$TMP/p5_mul.ir" 0 8)" = "4f53433149520001" ] \
  || fail "5a classic ir\\n expected OSC1IR\\0\\x01 header, got $(hex_slice "$TMP/p5_mul.ir" 0 8)"

printf 'ir\nconst N uint 5\nfn f to uint\nret N\nend\n' \
  | "$OMC" > "$TMP/p5_c1.ir" 2>"$TMP/p5_c1.err" \
  || fail "5b classic ir\\n const fold failed: $(cat "$TMP/p5_c1.err")"
printf 'ir\nfn f to uint\nret uint 5\nend\n' \
  | "$OMC" > "$TMP/p5_c2.ir" 2>"$TMP/p5_c2.err" \
  || fail "5b classic ir\\n literal failed: $(cat "$TMP/p5_c2.err")"
cmp -s "$TMP/p5_c1.ir" "$TMP/p5_c2.ir" \
  || fail "5b classic ir\\n constant folding differs from literal"

neg_rc=0
printf 'ir\nfn f x uint to uint\nrequires lt x 10\nret x\nend\n' \
  | "$OMC" > "$TMP/p5_neg.out" 2>"$TMP/p5_neg.err" || neg_rc=$?
[ "$neg_rc" -eq 30 ] || fail "5c classic ir\\n contract refusal expected rc=30, got $neg_rc"
[ ! -s "$TMP/p5_neg.out" ] || fail "5c classic ir\\n refusal wrote non-empty stdout"
pass "5 classic ir\\n (OSC IR v1) identical (OSC1IR\\0\\x01, const-fold parity, rc=30 control)"

# ---------------------------------------------------------------------------
# 6. Rung-6 M2 self-host fixpoint via omc_compose (uni_s2 == uni_s3 bit-exact)
# ---------------------------------------------------------------------------
if [ -f seed/omc/uni/omc_compose.om ] && [ -f seed/omc/uni/omc-uni.units ]; then
  "$OMC" --target "$HOST_TGT" --out "$TMP/omc_compose" < seed/omc/uni/omc_compose.om \
    2>"$TMP/p6_comp_build.err" \
    || fail "6a compiling omc_compose.om failed: $(cat "$TMP/p6_comp_build.err")"
  chmod 755 "$TMP/omc_compose"

  "$TMP/omc_compose" --manifest seed/omc/uni/omc-uni.units --target "$HOST_TGT" --out "$TMP/uni.om" \
    2>"$TMP/p6_comp_run.err" \
    || fail "6a omc_compose failed: $(cat "$TMP/p6_comp_run.err")"
  [ -s "$TMP/uni.om" ] || fail "6a omc_compose produced empty uni.om"

  "$OMC" < "$TMP/uni.om" > "$TMP/uni_s1" 2>"$TMP/p6_s1.err" \
    || fail "6b uni_s1 compile failed: $(cat "$TMP/p6_s1.err")"
  chmod 755 "$TMP/uni_s1"

  "$TMP/uni_s1" < "$TMP/uni.om" > "$TMP/uni_s2" 2>"$TMP/p6_s2.err" \
    || fail "6b uni_s2 compile failed: $(cat "$TMP/p6_s2.err")"
  chmod 755 "$TMP/uni_s2"

  "$TMP/uni_s2" < "$TMP/uni.om" > "$TMP/uni_s3" 2>"$TMP/p6_s3.err" \
    || fail "6b uni_s3 compile failed: $(cat "$TMP/p6_s3.err")"
  chmod 755 "$TMP/uni_s3"

  cmp -s "$TMP/uni_s2" "$TMP/uni_s3" \
    || fail "6c Rung-6 M2 self-host fixpoint mismatch: uni_s2 != uni_s3"
  U2_SHA=$(sha256_file "$TMP/uni_s2")
  U3_SHA=$(sha256_file "$TMP/uni_s3")
  [ "$U2_SHA" = "$U3_SHA" ] \
    || fail "6c Rung-6 M2 self-host sha256 mismatch: $U2_SHA != $U3_SHA"
  if [ "$OS" = "Darwin" ]; then
    codesign --verify "$TMP/uni_s3" 2>"$TMP/p6_cs.err" \
      || fail "6c uni_s3 codesign --verify failed: $(cat "$TMP/p6_cs.err")"
  fi

  # Smoke-test self-hosted uni_s3 on all 3 new M2 direct IR paths
  "$TMP/uni_s3" < "$TMP/v9.oir" > "$TMP/p6_v9.oir" 2>"$TMP/p6_v9.err" \
    || fail "6d self-hosted uni_s3 OSC1IR round-trip failed: $(cat "$TMP/p6_v9.err")"
  cmp -s "$TMP/v9.oir" "$TMP/p6_v9.oir" \
    || fail "6d self-hosted uni_s3 OSC1IR round-trip not bit-exact"

  S3_OX=$("$TMP/uni_s3" --chip sm121 < "$TMP/ox_ok.bin" 2>"$TMP/p6_ox.err") \
    || fail "6d self-hosted uni_s3 OXIR01 failed: $(cat "$TMP/p6_ox.err")"
  [ "$S3_OX" = "$OX_IND_OUT" ] \
    || fail "6d self-hosted uni_s3 OXIR01 SEMANTIC_ID mismatch"

  printf 'tile\nop mxfp4_gemv\n' | "$TMP/uni_s3" --chip sm121 --cert "$TMP/p6_tile.om3c" \
    >/dev/null 2>"$TMP/p6_tile.err" \
    || fail "6d self-hosted uni_s3 tile failed: $(cat "$TMP/p6_tile.err")"
  cmp -s "$TMP/t_gemv.om3c" "$TMP/p6_tile.om3c" \
    || fail "6d self-hosted uni_s3 OM3C01 cert differs"

  pass "6 Rung-6 M2 self-host fixpoint bit-exact (sha256=$U3_SHA, M2 direct IR smoke PASS)"
elif [ "$REQUIRE_SELF_HOST" -eq 1 ]; then
  fail "6 --self-host requested but seed/omc/uni/omc_compose.om or omc-uni.units missing"
else
  echo "SKIP [uni-m2] 6 self-host fixpoint (seed/omc/uni/omc_compose.om not yet present)"
fi

echo "GATE_UNI_M2 PASS checks=$CHECKS host=$OS-$ARCH omc=$OMC"
