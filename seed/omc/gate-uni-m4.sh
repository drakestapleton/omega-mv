#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/omc/gate-uni-m4.sh -- Fail-closed verification gate for Unified Rung-6 omc (Milestone 4).
# Pure POSIX /bin/sh; works on both Darwin (arm64) and Linux (aarch64) with zero Python/Perl/C.
#
# Usage:
#   sh seed/omc/gate-uni-m4.sh [path/to/omc] [--self-host]
#
# Verifies all four Milestone 4 target backends + Rung-6 M4 self-host fixpoint:
#   1. wasm (--target wasm / target wasm\n):
#      - Direct binary OSC1IR v1 input (integers, control, mutant) matches standalone irwasm byte-for-byte.
#      - One-shot .om (target wasm\n, om2\n, --target wasm) & .omi source matches standalone irwasm byte-for-byte.
#      - Negative controls (bad magic=20, bad version=21, truncated=22, bad op=24, bad tag=25, bad reg=26)
#        refused fail-closed with empty stdout and no --out file.
#   2. stablehlo (--target stablehlo / target stablehlo\n, --n, --fn):
#      - Direct binary OSC1IR v1 (vecadd.unit.om default N=8 first fn, --n 16 --fn madi32) and wire v7 (f32)
#        match standalone irstablehlo byte-for-byte.
#      - One-shot .om (target stablehlo\n) & .omi source match standalone irstablehlo byte-for-byte.
#      - Negative controls (refuse.unit.om divi32=24, bad magic=20, bad version=21, --n 0=29,
#        missing --fn=30, bad --n=2) refused fail-closed with empty stdout and no --out file.
#   3. nki (--target nki / target nki\n, --f32):
#      - Direct binary OSC1IR v1 (vecadd.unit.om, ops.unit.om) in u32 & --f32 match standalone irnki byte-for-byte.
#      - One-shot .om (target nki\n) & .omi source match standalone irnki byte-for-byte.
#      - Negative controls (non-elementwise shape=29, bad magic=20, bad version=21) refused fail-closed.
#   4. rv64 (--target rv64 / target rv64\n):
#      - Real static Linux ELF64 EM_RISCV=243 (0x00f3), W^X (p_flags=5) from direct scalar OSC1IR v1/v7
#        and one-shot .om / .omi source.
#      - Standalone seed/rv64/rv64_sim.om (and qemu-riscv64 if installed) executes emitted ELF64 with
#        bit-exact exit-code parity vs native $OMC across arithmetic, loops, helper calls, branches,
#        AND Omega traps (signed overflow=101, div-by-zero=102, checked cast=105, shift-oob=107).
#      - Negative controls (bad magic=20, bad version=21, truncated=22, bad op=24, bad --target=2,
#        bad target header=25) refused fail-closed with empty stdout and no --out file.
#   5. Rung-6 M4 self-host fixpoint via omc_compose (uni_s2 == uni_s3 bit-exact + live 4-target smoke).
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
      echo "GATE_UNI_M4 FAIL unknown argument: $arg" >&2
      exit 2
      ;;
    *)
      if [ -z "$OMC" ]; then
        OMC="$arg"
      else
        echo "GATE_UNI_M4 FAIL unexpected extra argument: $arg" >&2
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
  echo "GATE_UNI_M4 FAIL missing executable compiler: $OMC" >&2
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
  echo "GATE_UNI_M4 NOT_RUN unsupported host $OS-$ARCH (requires Darwin arm64 or Linux aarch64)" >&2
  exit 3
fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/gate-uni-m4.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM
cd "$ROOT"

CHECKS=0

fail() {
  printf 'GATE_UNI_M4 FAIL %s\n' "$*" >&2
  exit 1
}

pass() {
  CHECKS=$((CHECKS + 1))
  printf 'PASS [uni-m4] %s\n' "$*"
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

emit_bytes() {
  for eb in "$@"; do
    printf "\\$(printf '%03o' "$eb")"
  done
}

# Replace 1 byte at offset $2 in $1 with decimal byte $3, writing to $4 (pure POSIX sh).
patch_byte() {
  pb_in="$1"
  pb_off="$2"
  pb_val="$3"
  pb_out="$4"
  {
    if [ "$pb_off" -gt 0 ]; then
      dd if="$pb_in" bs=1 count="$pb_off" 2>/dev/null
    fi
    printf "\\$(printf '%03o' "$pb_val")"
    dd if="$pb_in" bs=1 skip="$((pb_off + 1))" 2>/dev/null
  } > "$pb_out"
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

emit_ir_v1() {
  ei_src="$1"
  ei_out="$2"
  { printf 'ir\n'; cat "$ei_src"; } | "$OMC" > "$ei_out" 2>"$TMP/ir.err" \
    || fail "emit_ir_v1 failed on $ei_src: $(cat "$TMP/ir.err")"
}

# Verify RV64 ELF64 header: magic 7f454c46, class=2, data=1, e_machine=0x00f3 (f300 LE),
# and PT_LOAD (p_type=1) W^X p_flags=5 (PF_R|PF_X, never PF_W|PF_X).
check_rv64_elf_hdr() {
  cr_bin="$1"
  cr_lbl="$2"
  [ "$(file_size "$cr_bin")" -ge 120 ] || fail "$cr_lbl: RV64 ELF too small ($(file_size "$cr_bin")B)"
  cr_mag=$(hex_slice "$cr_bin" 0 8)
  [ "$cr_mag" = "7f454c4602010100" ] || fail "$cr_lbl: bad ELF64 ident $cr_mag"
  cr_em=$(hex_slice "$cr_bin" 18 2)
  [ "$cr_em" = "f300" ] || fail "$cr_lbl: expected EM_RISCV=f300, got $cr_em"
  cr_pt=$(hex_slice "$cr_bin" 64 4)
  [ "$cr_pt" = "01000000" ] || fail "$cr_lbl: expected PT_LOAD=01000000 at phdr[0], got $cr_pt"
  cr_pf=$(hex_slice "$cr_bin" 68 4)
  [ "$cr_pf" = "05000000" ] || fail "$cr_lbl: expected W^X p_flags=05000000, got $cr_pf"
}

# ---------------------------------------------------------------------------
# 1. Target wasm (seed/wasm/irwasm_lib.om) & parity vs standalone irwasm.om
# ---------------------------------------------------------------------------
build_om_standalone "$TMP/irwasm_ref" seed/wasm/irwasm.om

for u in integers control mutant; do
  emit_ir_v1 "seed/wasm/$u.unit.om" "$TMP/w_$u.ir"
  "$TMP/irwasm_ref" < "$TMP/w_$u.ir" > "$TMP/w_${u}_ref.wasm" 2>"$TMP/w_${u}_ref.err" \
    || fail "1a standalone irwasm failed on $u: $(cat "$TMP/w_${u}_ref.err")"
  "$OMC" --target wasm < "$TMP/w_$u.ir" > "$TMP/w_${u}_uni.wasm" 2>"$TMP/w_${u}_uni.err" \
    || fail "1a \$OMC --target wasm failed on $u.ir: $(cat "$TMP/w_${u}_uni.err")"
  cmp -s "$TMP/w_${u}_ref.wasm" "$TMP/w_${u}_uni.wasm" \
    || fail "1a \$OMC --target wasm differs from standalone irwasm on $u.ir"
  [ "$(hex_slice "$TMP/w_${u}_uni.wasm" 0 8)" = "0061736d01000000" ] \
    || fail "1a $u.wasm bad magic/version"
done
"$OMC" --target wasm --out "$TMP/w_out.wasm" < "$TMP/w_integers.ir" > "$TMP/w_out.stdout" 2>"$TMP/w_out.err" \
  || fail "1a --target wasm --out failed: $(cat "$TMP/w_out.err")"
[ ! -s "$TMP/w_out.stdout" ] || fail "1a --target wasm --out wrote unexpected stdout"
cmp -s "$TMP/w_integers_ref.wasm" "$TMP/w_out.wasm" || fail "1a --target wasm --out mismatch"
pass "1a wasm direct OSC1IR v1 matches standalone irwasm byte-for-byte (integers, control, mutant, --out)"

# 1b. One-shot .om (target wasm\n, om2\n, --target wasm) & .omi source
for u in integers control; do
  { printf 'target wasm\n'; cat "seed/wasm/$u.unit.om"; } \
    | "$OMC" > "$TMP/w_${u}_hdr.wasm" 2>"$TMP/w_${u}_hdr.err" \
    || fail "1b target wasm\\n failed on $u: $(cat "$TMP/w_${u}_hdr.err")"
  cmp -s "$TMP/w_${u}_ref.wasm" "$TMP/w_${u}_hdr.wasm" \
    || fail "1b target wasm\\n one-shot differs from standalone irwasm on $u"
done
{ printf 'target wasm\nom2\n'; cat seed/wasm/mutant.unit.om; } \
  | "$OMC" > "$TMP/w_om2_hdr.wasm" 2>"$TMP/w_om2_hdr.err" \
  || fail "1b target wasm\\nom2\\n failed: $(cat "$TMP/w_om2_hdr.err")"
cmp -s "$TMP/w_mutant_ref.wasm" "$TMP/w_om2_hdr.wasm" \
  || fail "1b target wasm\\nom2\\n differs from standalone irwasm"

cat <<'EOF' > "$TMP/w_omi.omi"
target wasm
omi
fn sum2(a: int, b: int) -> int {
  return a + b
}
EOF
"$OMC" < "$TMP/w_omi.omi" > "$TMP/w_omi.wasm" 2>"$TMP/w_omi.err" \
  || fail "1b one-shot .omi target wasm failed: $(cat "$TMP/w_omi.err")"
[ "$(hex_slice "$TMP/w_omi.wasm" 0 8)" = "0061736d01000000" ] \
  || fail "1b .omi wasm bad magic"
printf 'ir\nfn sum2 a int b int to int\n  ret add a b\nend\n' | "$OMC" | "$TMP/irwasm_ref" > "$TMP/w_omi_ref.wasm"
cmp -s "$TMP/w_omi_ref.wasm" "$TMP/w_omi.wasm" \
  || fail "1b .omi target wasm differs from standalone irwasm"
pass "1b wasm one-shot .om (target wasm, om2) & .omi match standalone irwasm byte-for-byte"

# 1c. wasm negative controls (exact exit code parity with standalone irwasm, empty stdout, no --out)
patch_byte "$TMP/w_mutant.ir" 0 88 "$TMP/w_neg_20.ir"
patch_byte "$TMP/w_mutant.ir" 7 2 "$TMP/w_neg_21.ir"
dd if="$TMP/w_mutant.ir" bs=1 count=9 > "$TMP/w_neg_22.ir" 2>/dev/null
patch_byte "$TMP/w_mutant.ir" 38 7 "$TMP/w_neg_24.ir"
patch_byte "$TMP/w_mutant.ir" 18 10 "$TMP/w_neg_25.ir"
patch_byte "$TMP/w_mutant.ir" 44 3 "$TMP/w_neg_26.ir"

for spec in "w_neg_20.ir:20" "w_neg_21.ir:21" "w_neg_22.ir:22" "w_neg_24.ir:24" "w_neg_25.ir:25" "w_neg_26.ir:26"; do
  nf=${spec%%:*}
  ne=${spec#*:}
  ref_rc=0
  "$TMP/irwasm_ref" < "$TMP/$nf" > "$TMP/$nf.ref" 2>"$TMP/$nf.rerr" || ref_rc=$?
  [ "$ref_rc" -eq "$ne" ] || fail "1c standalone irwasm $nf expected rc=$ne got $ref_rc"
  uni_rc=0
  "$OMC" --target wasm --out "$TMP/$nf.out" < "$TMP/$nf" > "$TMP/$nf.stdout" 2>"$TMP/$nf.uerr" || uni_rc=$?
  [ "$uni_rc" -eq "$ne" ] || fail "1c \$OMC --target wasm $nf expected rc=$ne got $uni_rc"
  [ ! -s "$TMP/$nf.stdout" ] || fail "1c wasm $nf wrote non-empty stdout"
  [ ! -e "$TMP/$nf.out" ] || fail "1c wasm $nf created --out file on refusal"
  cmp -s "$TMP/$nf.rerr" "$TMP/$nf.uerr" || fail "1c wasm $nf stderr mismatch vs standalone irwasm"
done
pass "1c wasm negative controls match standalone irwasm (20/21/22/24/25/26, exact stderr, empty stdout, no --out)"

# ---------------------------------------------------------------------------
# 2. Target stablehlo (seed/stablehlo/irstablehlo_lib.om) & parity
# ---------------------------------------------------------------------------
build_om_standalone "$TMP/irstablehlo_ref" seed/stablehlo/irstablehlo.om
emit_ir_v1 seed/stablehlo/vecadd.unit.om "$TMP/s_vecadd.ir"
emit_ir_v1 seed/stablehlo/refuse.unit.om "$TMP/s_refuse.ir"

# 2a. Direct OSC1IR v1 (default N=8 first fn, explicit --n 16 --fn madi32) + wire v7 f32 fixture
"$TMP/irstablehlo_ref" 8 vaddi32 < "$TMP/s_vecadd.ir" > "$TMP/s_v8_ref.mlir" 2>"$TMP/s_v8_ref.err" \
  || fail "2a standalone irstablehlo 8 vaddi32 failed: $(cat "$TMP/s_v8_ref.err")"
"$OMC" --target stablehlo < "$TMP/s_vecadd.ir" > "$TMP/s_v8_uni.mlir" 2>"$TMP/s_v8_uni.err" \
  || fail "2a \$OMC --target stablehlo default failed: $(cat "$TMP/s_v8_uni.err")"
cmp -s "$TMP/s_v8_ref.mlir" "$TMP/s_v8_uni.mlir" \
  || fail "2a \$OMC --target stablehlo default differs from standalone irstablehlo 8 vaddi32"

"$TMP/irstablehlo_ref" 16 madi32 < "$TMP/s_vecadd.ir" > "$TMP/s_m16_ref.mlir" 2>"$TMP/s_m16_ref.err" \
  || fail "2a standalone irstablehlo 16 madi32 failed"
"$OMC" --target stablehlo --n 16 --fn madi32 --out "$TMP/s_m16_uni.mlir" < "$TMP/s_vecadd.ir" \
  > "$TMP/s_m16.stdout" 2>"$TMP/s_m16_uni.err" \
  || fail "2a \$OMC --target stablehlo --n 16 --fn madi32 failed: $(cat "$TMP/s_m16_uni.err")"
[ ! -s "$TMP/s_m16.stdout" ] || fail "2a --out wrote unexpected stdout"
cmp -s "$TMP/s_m16_ref.mlir" "$TMP/s_m16_uni.mlir" \
  || fail "2a --n 16 --fn madi32 differs from standalone irstablehlo"

# Wire v7 f32 fixture (same bytes as seed/stablehlo/gate-irstablehlo.sh)
{
  emit_bytes 79 83 67 49 73 82 0 7 0 0 0 1 0 7 118 97 100 100 102 51 50
  emit_bytes 2 13 3 0 13 13 13 1 0 0 0 0 0 2 0 0 0 2 0 0 0
  emit_bytes 3 1 2 0 0 0 1 0 15 2 0 0 0 0 0
} > "$TMP/s_v7f32.ir"
"$TMP/irstablehlo_ref" 8 vaddf32 < "$TMP/s_v7f32.ir" > "$TMP/s_f32_ref.mlir" \
  || fail "2a standalone irstablehlo v7 f32 failed"
"$OMC" --target stablehlo --n 8 --fn vaddf32 < "$TMP/s_v7f32.ir" > "$TMP/s_f32_uni.mlir" 2>"$TMP/s_f32_uni.err" \
  || fail "2a \$OMC --target stablehlo v7 f32 failed: $(cat "$TMP/s_f32_uni.err")"
cmp -s "$TMP/s_f32_ref.mlir" "$TMP/s_f32_uni.mlir" \
  || fail "2a v7 f32 output differs from standalone irstablehlo"
pass "2a stablehlo direct OSC1IR v1 (default N=8, --n 16 --fn madi32) & v7 f32 match standalone irstablehlo"

# 2b. One-shot .om (target stablehlo\n) & .omi source
{ printf 'target stablehlo\n'; cat seed/stablehlo/vecadd.unit.om; } \
  | "$OMC" --n 16 --fn madi32 > "$TMP/s_hdr_uni.mlir" 2>"$TMP/s_hdr_uni.err" \
  || fail "2b target stablehlo\\n failed: $(cat "$TMP/s_hdr_uni.err")"
cmp -s "$TMP/s_m16_ref.mlir" "$TMP/s_hdr_uni.mlir" \
  || fail "2b target stablehlo\\n differs from standalone irstablehlo"

cat <<'EOF' > "$TMP/s_omi.omi"
target stablehlo
omi
fn vaddi32(a: int, b: int) -> int {
  return a + b
}
EOF
"$OMC" < "$TMP/s_omi.omi" > "$TMP/s_omi.mlir" 2>"$TMP/s_omi.err" \
  || fail "2b .omi target stablehlo failed: $(cat "$TMP/s_omi.err")"
cmp -s "$TMP/s_v8_ref.mlir" "$TMP/s_omi.mlir" \
  || fail "2b .omi target stablehlo differs from standalone irstablehlo"
pass "2b stablehlo one-shot .om & .omi match standalone irstablehlo byte-for-byte"

# 2c. stablehlo negative controls
neg_rc=0
"$OMC" --target stablehlo --n 8 --fn divi32 --out "$TMP/s_n24.mlir" < "$TMP/s_refuse.ir" \
  > "$TMP/s_n24.stdout" 2>"$TMP/s_n24.err" || neg_rc=$?
[ "$neg_rc" -eq 24 ] || fail "2c stablehlo divi32 expected rc=24 got $neg_rc"
[ ! -s "$TMP/s_n24.stdout" ] && [ ! -e "$TMP/s_n24.mlir" ] || fail "2c stablehlo divi32 leaked output"

neg_rc=0
"$OMC" --target stablehlo --n 0 --fn vaddi32 < "$TMP/s_vecadd.ir" > "$TMP/s_n29.stdout" 2>"$TMP/s_n29.err" || neg_rc=$?
[ "$neg_rc" -eq 29 ] || fail "2c stablehlo --n 0 expected rc=29 got $neg_rc"
[ ! -s "$TMP/s_n29.stdout" ] || fail "2c stablehlo --n 0 wrote stdout"

neg_rc=0
"$OMC" --target stablehlo --fn nonexistent < "$TMP/s_vecadd.ir" > "$TMP/s_n30.stdout" 2>"$TMP/s_n30.err" || neg_rc=$?
[ "$neg_rc" -eq 30 ] || fail "2c stablehlo missing fn expected rc=30 got $neg_rc"
[ ! -s "$TMP/s_n30.stdout" ] || fail "2c stablehlo missing fn wrote stdout"

neg_rc=0
"$OMC" --target stablehlo --n abc < "$TMP/s_vecadd.ir" > "$TMP/s_n2.stdout" 2>"$TMP/s_n2.err" || neg_rc=$?
[ "$neg_rc" -eq 2 ] || fail "2c stablehlo --n abc expected rc=2 got $neg_rc"
[ ! -s "$TMP/s_n2.stdout" ] || fail "2c stablehlo --n abc wrote stdout"

patch_byte "$TMP/s_vecadd.ir" 0 88 "$TMP/s_neg_20.ir"
neg_rc=0
"$OMC" --target stablehlo < "$TMP/s_neg_20.ir" > "$TMP/s_n20.stdout" 2>"$TMP/s_n20.err" || neg_rc=$?
[ "$neg_rc" -eq 20 ] || fail "2c stablehlo bad magic expected rc=20 got $neg_rc"
[ ! -s "$TMP/s_n20.stdout" ] || fail "2c stablehlo bad magic wrote stdout"
pass "2c stablehlo negative controls refused (divi32=24, --n 0=29, missing fn=30, --n abc=2, bad magic=20)"

# ---------------------------------------------------------------------------
# 3. Target nki (seed/nki/irnki_lib.om) & parity vs standalone irnki.om
# ---------------------------------------------------------------------------
build_om_standalone "$TMP/irnki_ref" seed/nki/irnki.om
emit_ir_v1 seed/nki/vecadd.unit.om "$TMP/n_vecadd.ir"
emit_ir_v1 seed/nki/ops.unit.om "$TMP/n_ops.ir"

# 3a. Direct OSC1IR v1 (u32 & --f32)
for u in vecadd ops; do
  "$TMP/irnki_ref" < "$TMP/n_$u.ir" > "$TMP/n_${u}_u32_ref.py" \
    || fail "3a standalone irnki u32 failed on $u"
  "$OMC" --target nki < "$TMP/n_$u.ir" > "$TMP/n_${u}_u32_uni.py" 2>"$TMP/n_${u}_u32_uni.err" \
    || fail "3a \$OMC --target nki failed on $u: $(cat "$TMP/n_${u}_u32_uni.err")"
  cmp -s "$TMP/n_${u}_u32_ref.py" "$TMP/n_${u}_u32_uni.py" \
    || fail "3a \$OMC --target nki u32 differs from standalone irnki on $u"
done
"$TMP/irnki_ref" f32 < "$TMP/n_vecadd.ir" > "$TMP/n_vecadd_f32_ref.py" \
  || fail "3a standalone irnki f32 failed"
"$OMC" --target nki --f32 --out "$TMP/n_vecadd_f32_uni.py" < "$TMP/n_vecadd.ir" \
  > "$TMP/n_f32.stdout" 2>"$TMP/n_f32.err" \
  || fail "3a \$OMC --target nki --f32 failed: $(cat "$TMP/n_f32.err")"
[ ! -s "$TMP/n_f32.stdout" ] || fail "3a --out wrote unexpected stdout"
cmp -s "$TMP/n_vecadd_f32_ref.py" "$TMP/n_vecadd_f32_uni.py" \
  || fail "3a --target nki --f32 differs from standalone irnki f32"
pass "3a nki direct OSC1IR v1 (vecadd, ops, u32 & --f32) matches standalone irnki byte-for-byte"

# 3b. One-shot .om (target nki\n) & .omi source
{ printf 'target nki\n'; cat seed/nki/vecadd.unit.om; } \
  | "$OMC" > "$TMP/n_hdr_u32.py" 2>"$TMP/n_hdr_u32.err" \
  || fail "3b target nki\\n u32 failed: $(cat "$TMP/n_hdr_u32.err")"
cmp -s "$TMP/n_vecadd_u32_ref.py" "$TMP/n_hdr_u32.py" \
  || fail "3b target nki\\n u32 differs from standalone irnki"

{ printf 'target nki\n'; cat seed/nki/vecadd.unit.om; } \
  | "$OMC" --f32 > "$TMP/n_hdr_f32.py" 2>"$TMP/n_hdr_f32.err" \
  || fail "3b target nki\\n --f32 failed: $(cat "$TMP/n_hdr_f32.err")"
cmp -s "$TMP/n_vecadd_f32_ref.py" "$TMP/n_hdr_f32.py" \
  || fail "3b target nki\\n --f32 differs from standalone irnki"

cat <<'EOF' > "$TMP/n_omi.omi"
target nki
omi
fn vecadd(a: uint, b: uint) -> uint {
  return a + b
}
EOF
"$OMC" < "$TMP/n_omi.omi" > "$TMP/n_omi.py" 2>"$TMP/n_omi.err" \
  || fail "3b .omi target nki failed: $(cat "$TMP/n_omi.err")"
cmp -s "$TMP/n_vecadd_u32_ref.py" "$TMP/n_omi.py" \
  || fail "3b .omi target nki differs from standalone irnki"
pass "3b nki one-shot .om (u32 & --f32) & .omi match standalone irnki byte-for-byte"

# 3c. nki negative controls (invalid shape=29, wrong tag=25, bad magic=20, bad version=21)
printf 'ir\nfn badshape a uint to uint\n  ret add a uint 1\nend\n' | "$OMC" > "$TMP/n_badshape.ir"
neg_rc=0
"$OMC" --target nki --out "$TMP/n_n29.py" < "$TMP/n_badshape.ir" > "$TMP/n_n29.stdout" 2>"$TMP/n_n29.err" || neg_rc=$?
[ "$neg_rc" -eq 29 ] || fail "3c nki non-elementwise shape expected rc=29 got $neg_rc"
[ ! -s "$TMP/n_n29.stdout" ] && [ ! -e "$TMP/n_n29.py" ] || fail "3c nki shape refusal leaked output"

neg_rc=0
"$OMC" --target nki --out "$TMP/n_n25.py" < "$TMP/s_vecadd.ir" > "$TMP/n_n25.stdout" 2>"$TMP/n_n25.err" || neg_rc=$?
[ "$neg_rc" -eq 25 ] || fail "3c nki unsupported i32 tag expected rc=25 got $neg_rc"
[ ! -s "$TMP/n_n25.stdout" ] && [ ! -e "$TMP/n_n25.py" ] || fail "3c nki tag refusal leaked output"

patch_byte "$TMP/n_vecadd.ir" 0 88 "$TMP/n_neg_20.ir"
neg_rc=0
"$OMC" --target nki < "$TMP/n_neg_20.ir" > "$TMP/n_n20.stdout" 2>"$TMP/n_n20.err" || neg_rc=$?
[ "$neg_rc" -eq 20 ] || fail "3c nki bad magic expected rc=20 got $neg_rc"
[ ! -s "$TMP/n_n20.stdout" ] || fail "3c nki bad magic wrote stdout"

patch_byte "$TMP/n_vecadd.ir" 7 2 "$TMP/n_neg_21.ir"
neg_rc=0
"$OMC" --target nki < "$TMP/n_neg_21.ir" > "$TMP/n_n21.stdout" 2>"$TMP/n_n21.err" || neg_rc=$?
[ "$neg_rc" -eq 21 ] || fail "3c nki bad version expected rc=21 got $neg_rc"
[ ! -s "$TMP/n_n21.stdout" ] || fail "3c nki bad version wrote stdout"
pass "3c nki negative controls refused (shape=29, tag=25, bad magic=20, bad version=21; empty stdout, no --out)"

# ---------------------------------------------------------------------------
# 4. Target rv64 (seed/rv64/rv64_lib.om + seed/rv64/rv64_sim.om)
# ---------------------------------------------------------------------------
build_om_standalone "$TMP/rv64_sim" seed/rv64/rv64_sim.om
QEMU_RV64=$(command -v qemu-riscv64 || true)

run_rv64_case() {
  r_name="$1"
  r_src="$2"
  r_exp="$3"
  r_elf="$TMP/rv_${r_name}.elf"
  # One-shot target rv64\n
  { printf 'target rv64\n'; cat "$r_src"; } | "$OMC" --out "$r_elf" > "$TMP/rv_${r_name}.stdout" 2>"$TMP/rv_${r_name}.err" \
    || fail "4 rv64 one-shot failed on $r_name: $(cat "$TMP/rv_${r_name}.err")"
  [ ! -s "$TMP/rv_${r_name}.stdout" ] || fail "4 rv64 --out wrote stdout on $r_name"
  check_rv64_elf_hdr "$r_elf" "4 rv64 $r_name"
  # Strict ir source stays v1. Extended source uses --emit-ir to select v7.
  if [ "${4:-1}" = 7 ]; then
    "$OMC" --emit-ir < "$r_src" > "$TMP/rv_${r_name}.ir" || fail "rv64 $r_name --emit-ir"
    [ "$(hex_slice "$TMP/rv_${r_name}.ir" 7 4)" = 07000000 ] || fail "rv64 $r_name expected scalar v7"
  else
    emit_ir_v1 "$r_src" "$TMP/rv_${r_name}.ir"
  fi
  "$OMC" --target rv64 < "$TMP/rv_${r_name}.ir" > "$TMP/rv_${r_name}_oir.elf" 2>"$TMP/rv_${r_name}_oir.err" \
    || fail "4 rv64 direct OSC1IR failed on $r_name: $(cat "$TMP/rv_${r_name}_oir.err")"
  cmp -s "$r_elf" "$TMP/rv_${r_name}_oir.elf" \
    || fail "4 rv64 one-shot != direct OSC1IR on $r_name"
  # Execute in standalone Pure-OM-2 rv64_sim
  sim_rc=0
  "$TMP/rv64_sim" "$r_elf" >/dev/null 2>"$TMP/rv_${r_name}.sim.err" || sim_rc=$?
  [ "$sim_rc" -eq "$r_exp" ] \
    || fail "4 rv64_sim $r_name exit $sim_rc expected $r_exp ($(cat "$TMP/rv_${r_name}.sim.err"))"
  # Optional qemu-riscv64 cross-check when present
  if [ -n "$QEMU_RV64" ]; then
    chmod 755 "$r_elf"
    q_rc=0
    "$QEMU_RV64" "$r_elf" >/dev/null 2>&1 || q_rc=$?
    [ "$q_rc" -eq "$r_exp" ] || fail "4 qemu-riscv64 $r_name exit $q_rc expected $r_exp"
  fi
  # Native $OMC parity check
  "$OMC" --target "$HOST_TGT" --out "$TMP/rv_${r_name}_nat" < "$r_src" 2>"$TMP/rv_${r_name}_nat.err" \
    || fail "4 native compile failed on $r_name: $(cat "$TMP/rv_${r_name}_nat.err")"
  chmod 755 "$TMP/rv_${r_name}_nat"
  nat_rc=0
  "$TMP/rv_${r_name}_nat" >/dev/null 2>&1 || nat_rc=$?
  [ "$nat_rc" -eq "$r_exp" ] || fail "4 native $r_name exit $nat_rc expected $r_exp"
}

# 4a. Scalar arithmetic, bitwise, helper call, branch, bounded loop + .omi
cat <<'EOF' > "$TMP/rv_arith.om"
fn helper x int y int to int
  a = add mul x 3 sub y 5
  b = rem div a 2 17
  c = xor or and b 15 16 3
  ret shl shr c 1 1
end
fn main to int
  s = int 0
  i = int 1
  while le i 10 bound 16
    s = add s i
    i = add i 1
  end
  if gt s 50
    ret add s helper 7 11
  end
  ret 0
end
EOF
# helper(7,11): a = 21+6=27, b = (27/2)%17 = 13, c = ((13&15)|16)^3 = 29^3 = 30, (30>>1)<<1 = 30; s=55 -> 55+30 = 85
run_rv64_case arith "$TMP/rv_arith.om" 85

run_rv64_case scalar_fd seed/rv64/fd_scalar.om 73 7
"$OMC" --rv64 < seed/rv64/fd_scalar.om > "$TMP/rv_compat.elf" || fail "rv64 compatibility CLI"
cmp -s "$TMP/rv_scalar_fd.elf" "$TMP/rv_compat.elf" || fail "rv64 compatibility ELF differs"
{ printf 'target rv64\nom2\n'; cat seed/rv64/fd_scalar.om; } | "$OMC" --pack-native > "$TMP/rv_fd.omg" \
  || fail "rv64 pack scalar PROGRAM"
"$OMC" --native < "$TMP/rv_fd.omg" > "$TMP/rv_program.elf" || fail "rv64 unpack scalar PROGRAM"
cmp -s "$TMP/rv_scalar_fd.elf" "$TMP/rv_program.elf" || fail "rv64 PROGRAM ELF differs"
for board in --rv64-virt --rv64-virt-uart --rv64-rtl; do
  board_rc=0
  "$OMC" "$board" < "$TMP/rv_fd.omg" > "$TMP/board.out" 2> "$TMP/board.err" || board_rc=$?
  [ "$board_rc" = 9 ] && [ ! -s "$TMP/board.out" ] && [ -s "$TMP/board.err" ] \
    || fail "$board accepted scalar F/D or returned the wrong diagnostic: $board_rc"
done
pass "4a scalar F/D and bitcasts through Linux ELF, source and PROGRAM, IM boards rejected"

# PROGRAM used to redirect before validation and exit without renaming the file.
printf '%som2\nfn main to int\nret 73\nend\n' "$HOST_HDR" | "$OMC" --pack-native > "$TMP/host.omg" || fail "pack host PROGRAM"
"$OMC" --native < "$TMP/host.omg" > "$TMP/host.program" || fail "host PROGRAM reference"
printf 'previous file\n' > "$TMP/sentinel"
mkdir "$TMP/directory"
for arch in "$HOST_TGT" rv64; do
  input="$TMP/host.omg"
  reference="$TMP/host.program"
  header="$HOST_HDR"
  bare_rc=61
  # The Mach-O emitter itself rejects bare units before ob_require_program.
  if [ "$arch" = a64macos ]; then bare_rc=25; fi
  if [ "$arch" = rv64 ]; then
    input="$TMP/rv_fd.omg"
    reference="$TMP/rv_scalar_fd.elf"
    header="target rv64
"
  fi
  cp "$TMP/sentinel" "$TMP/program.out"
  "$OMC" --target "$arch" --out "$TMP/program.out" < "$input" > "$TMP/program.stdout" || fail "$arch PROGRAM --out"
  [ ! -s "$TMP/program.stdout" ] && cmp -s "$reference" "$TMP/program.out" || fail "$arch PROGRAM --out bytes"
  printf '%som2\nfn helper to int\nret 7\nend\n' "$header" | "$OMC" --pack-native > "$TMP/bare.omg" || fail "pack bare $arch"
  program_rc=0
  "$OMC" --out "$TMP/program.out" < "$TMP/bare.omg" > "$TMP/program.stdout" 2> "$TMP/program.err" || program_rc=$?
  [ "$program_rc" = "$bare_rc" ] && [ ! -s "$TMP/program.stdout" ] && [ -s "$TMP/program.err" ] \
    && cmp -s "$reference" "$TMP/program.out" || fail "$arch missing main changed output or returned $program_rc"
  program_rc=0
  "$OMC" --out "$TMP/directory" < "$input" > "$TMP/program.stdout" 2> "$TMP/program.err" || program_rc=$?
  [ "$program_rc" = 2 ] && [ ! -s "$TMP/program.stdout" ] && [ -s "$TMP/program.err" ] && [ -d "$TMP/directory" ] \
    || fail "$arch failed rename reported $program_rc"
  for leftover in "$TMP"/*.omctmp.*; do
    [ ! -e "$leftover" ] || fail "$arch PROGRAM leaked a temporary output"
  done
done
pass "4a host and rv64 PROGRAM --out replacement, missing main and failed rename"

# A global forces the private linker to lay out both helpers and user code
# again. Unpatched call sites used to be zero words (simulator fault 92).
cat > "$TMP/rv_relink.om" <<'EOF'
global cell ulong 1
fn next n ulong to ulong
  put cell 0 add n 1
  ret get cell 0
end
fn main to int
  ret int next 72
end
EOF
check_private_rv64() {
  p="$TMP/rv_$1"
  "$OMC" --target rv64 --out "$p.elf" < "$p.om" || fail "rv64 $1 private calls"
  # A PROGRAM has a mandatory om2 line immediately after its target.
  { printf 'target rv64\nom2\n'; sed '/^om2$/d' "$p.om"; } | "$OMC" --pack-native > "$p.omg" || fail "pack $1"
  "$OMC" --native < "$p.omg" > "$p.packed" || fail "unpack $1"
  cmp -s "$p.elf" "$p.packed" || fail "rv64 $1 private call layout differs"
  sim_rc=0
  "$TMP/rv64_sim" "$p.elf" || sim_rc=$?
  [ "$sim_rc" = "$2" ] || fail "rv64 $1 returned $sim_rc, expected $2"
  if [ -n "$QEMU_RV64" ]; then
    chmod 755 "$p.elf"
    q_rc=0
    "$QEMU_RV64" "$p.elf" || q_rc=$?
    [ "$q_rc" = "$2" ] || fail "qemu $1 returned $q_rc, expected $2"
  fi
}
check_private_rv64 relink 73
pass "4a rv64 re-emission resolves user calls and global accessors"

# Exercise the original cancellation, overflow, subnormal and NaN checks.
# The source-only instruction is never part of the public OSC1IR format.
cp seed/omc/tests/float/fma.om "$TMP/rv_fma.om"
cp seed/omc/tests/float/globals.om "$TMP/rv_float_globals.om"
cp seed/rv64/fd_fma.om "$TMP/rv_fma_order.om"
check_private_rv64 fma 0
check_private_rv64 float_globals 0
check_private_rv64 fma_order 73
"$OMC" --rv64 < "$TMP/rv_fma_order.om" > "$TMP/rv_fma.direct" || fail "rv64 direct om2 FMA"
cmp -s "$TMP/rv_fma_order.elf" "$TMP/rv_fma.direct" || fail "rv64 direct om2 FMA differs"
# Packed L554 programs have a mandatory om2 header and historical scalar
# identifiers such as field. Do not enable unrelated keywords on this path.
cat > "$TMP/rv_legacy_field.om" <<'EOF'
fn number field ulong to int
  ret int field
end
fn main to int
  ret number 73
end
EOF
check_private_rv64 legacy_field 73
for literal in 0x 0X49 0xAC 0x00000000000000001 -0x1; do
  rc=0
  printf 'om2\nfn main to int\nret int %s\nend\n' "$literal" | "$OMC" --target rv64 \
    > "$TMP/reject.out" 2> "$TMP/reject.err" || rc=$?
  [ "$rc" = 6 ] && [ ! -s "$TMP/reject.out" ] || fail "rv64 malformed literal $literal rc=$rc"
done
printf 'target rv64\nomi\nfn main() -> int {\n  return int(fma(f64(2), f64(3), f64(1)))\n}\n' > "$TMP/rv_fma.omi"
"$OMC" --out "$TMP/rv_fma_omi.elf" < "$TMP/rv_fma.omi" || fail "rv64 .omi FMA"
sim_rc=0
"$TMP/rv64_sim" "$TMP/rv_fma_omi.elf" || sim_rc=$?
[ "$sim_rc" = 7 ] || fail "rv64 .omi FMA returned $sim_rc"
printf 'fn main to int\nret int fma 2.0f64 3.0f64 1.0f64\nend\n' > "$TMP/rv_only.om"
for dst in --emit-ir --sem-id --rv64-virt --rv64-virt-uart --rv64-rtl; do
  rc=0
  "$OMC" "$dst" < "$TMP/rv_only.om" > "$TMP/reject.out" 2> "$TMP/reject.err" || rc=$?
  case "$dst" in --emit-ir|--sem-id) want=7 ;; *) want=3 ;; esac
  [ "$rc" = "$want" ] && [ ! -s "$TMP/reject.out" ] && [ -s "$TMP/reject.err" ] || fail "$dst FMA rc=$rc"
done
for bad in fma_ir:3 fma_int:7 fma_int2:7 fma_int3:7 fma_ambig:11 fma_ambig2:11 fma_ambig3:11 fma_mix2:7 fma_mix3:7 int_put:7; do
  rc=0
  "$OMC" --target rv64 --out "$TMP/reject.elf" < "seed/omc/tests/float/neg_${bad%:*}.om" \
    > "$TMP/reject.out" 2> "$TMP/reject.err" || rc=$?
  [ "$rc" = "${bad#*:}" ] && [ ! -s "$TMP/reject.out" ] && [ ! -e "$TMP/reject.elf" ] && [ -s "$TMP/reject.err" ] \
    || fail "rv64 negative $bad rc=$rc"
done
pass "4a rv64 private fused F/D, typed globals, operand order and target isolation"

# Each recursive activation owns its arrays and can still edit a caller's.
cat > "$TMP/rv_recursive.om" <<'EOF'
global calls ulong 1
fn visit parent edit ulong 2 depth ulong to ulong
  childbuf = new ulong 2 0
  scratch = new ulong 2 0
  put calls 0 add get calls 0 1
  put childbuf 0 depth
  put childbuf 1 20
  put scratch 0 31
  put parent 1 add get parent 1 1
  if gt depth 0
    r = visit childbuf sub depth 1
    if ne get childbuf 1 21
      ret 87
    end
    if ne get scratch 0 31
      ret 89
    end
    ret add r get childbuf 0
  end
  ret get childbuf 0
end
fn main to int
  top = new ulong 2 0
  r = visit top 4
  if ne get top 1 1
    ret 91
  end
  if ne get calls 0 5
    ret 92
  end
  ret int add r 63
end
EOF
check_private_rv64 recursive 73

# Two 16 KiB frames fit exactly and must be released between calls.
cat > "$TMP/rv_limit.om" <<'EOF'
fn fill n ulong to ulong
  words = new ulong 2048 0
  put words 2047 add 35 n
  if ne n 0
    x = fill sub n 1
    ret add x get words 2047
  end
  ret get words 2047
end
fn main to int
  x = fill 1
  if ne x 71
    ret 85
  end
  ret int fill 1
end
EOF
check_private_rv64 limit 71
{ printf 'global keep ulong 1\n'; cat "$TMP/rv_limit.om"; } > "$TMP/rv_exhaust.om"
check_private_rv64 exhaust 103
pass "4a rv64 recursive local frames, caller references and arena boundary"

cat > "$TMP/rv_alias.om" <<'EOF'
fn both x edit ulong 2 y edit ulong 2 to void
  put x 0 73
  put y 0 86
end
fn main to int
  a = new ulong 2 0
  both a a
  ret int get a 0
end
EOF
cat > "$TMP/rv_escape.om" <<'EOF'
fn main to ulong
  a = new ulong 2 0
  put a 0 73
  ret a
end
EOF
for bad_local in alias escape; do
  bad_rc=0
  "$OMC" --target rv64 < "$TMP/rv_$bad_local.om" > "$TMP/local.out" 2> "$TMP/local.err" || bad_rc=$?
  [ "$bad_rc" = 61 ] && [ ! -s "$TMP/local.out" ] && [ -s "$TMP/local.err" ] || fail "rv64 $bad_local refusal $bad_rc"
done
pass "4a rv64 refuses aliased and escaping local arrays"

# An RTL image is byte-oriented readmemh with an input length and payload.
printf 'fn main to int\nret 4\nend\n' > "$TMP/rtl.om"
printf '\000\377' > "$TMP/rtl.input"
"$OMC" --rv64-rtl "$TMP/rtl.om" "$TMP/rtl.input" > "$TMP/rtl.hex" || fail "rv64-rtl image"
printf '@000ffff8\n02\n00\n00\n00\n00\n00\n00\n00\n00\nff\n' > "$TMP/rtl.tail"
tail -n 11 "$TMP/rtl.hex" | cmp -s "$TMP/rtl.tail" - || fail "rv64-rtl ROM input layout"
grep -Eq '^[0-9a-f]{2}$' "$TMP/rtl.hex" && ! grep -Evq '^([0-9a-f]{2}|@000ffff8)$' "$TMP/rtl.hex" \
  || fail "rv64-rtl emitted non-hex bytes"
pass "4a rv64-rtl readmemh image and binary payload"

cat <<'EOF' > "$TMP/rv_omi.omi"
target rv64
omi
fn twice(x: int) -> int {
  return x + x
}
fn main() -> int {
  return twice(21)
}
EOF
"$OMC" --out "$TMP/rv_omi.elf" < "$TMP/rv_omi.omi" 2>"$TMP/rv_omi.err" \
  || fail "4a .omi target rv64 failed: $(cat "$TMP/rv_omi.err")"
check_rv64_elf_hdr "$TMP/rv_omi.elf" "4a rv64 .omi"
sim_rc=0
"$TMP/rv64_sim" "$TMP/rv_omi.elf" >/dev/null 2>"$TMP/rv_omi.sim.err" || sim_rc=$?
[ "$sim_rc" -eq 42 ] || fail "4a rv64 .omi expected exit 42 got $sim_rc"
if [ -n "$QEMU_RV64" ]; then
  chmod 755 "$TMP/rv_omi.elf"
  q_rc=0
  "$QEMU_RV64" "$TMP/rv_omi.elf" >/dev/null 2>&1 || q_rc=$?
  [ "$q_rc" -eq 42 ] || fail "4a qemu-riscv64 .omi expected exit 42 got $q_rc"
fi
if [ -n "$QEMU_RV64" ]; then
  pass "4a rv64 ELF64 EM_RISCV=243 W^X (one-shot .om == direct OSC1IR, .omi, rv64_sim + qemu-riscv64 + native parity)"
else
  pass "4a rv64 ELF64 EM_RISCV=243 W^X (one-shot .om == direct OSC1IR, .omi, rv64_sim + native parity)"
fi

# 4b. Omega trap parity: 101 (signed overflow), 102 (div-by-zero), 105 (checked cast), 107 (shift >= width)
cat <<'EOF' > "$TMP/rv_trap101.om"
fn main to int
  x = int 2147483647
  ret add x 1
end
EOF
cat <<'EOF' > "$TMP/rv_trap102.om"
fn main to int
  x = int 42
  z = int 0
  ret div x z
end
EOF
cat <<'EOF' > "$TMP/rv_trap105.om"
fn main to int
  x = int -1
  u = uint x
  ret int u
end
EOF
cat <<'EOF' > "$TMP/rv_trap107.om"
fn main to int
  x = int 1
  s = int 32
  ret shl x s
end
EOF
run_rv64_case trap101 "$TMP/rv_trap101.om" 101
run_rv64_case trap102 "$TMP/rv_trap102.om" 102
run_rv64_case trap105 "$TMP/rv_trap105.om" 105
run_rv64_case trap107 "$TMP/rv_trap107.om" 107
pass "4b rv64 Omega trap parity verified (overflow=101, div0=102, cast=105, shift=107)"

# 4c. rv64 & CLI negative controls
patch_byte "$TMP/rv_arith.ir" 0 88 "$TMP/rv_neg_20.ir"
patch_byte "$TMP/rv_arith.ir" 7 2 "$TMP/rv_neg_21.ir"
dd if="$TMP/rv_arith.ir" bs=1 count=9 > "$TMP/rv_neg_22.ir" 2>/dev/null
patch_byte "$TMP/w_mutant.ir" 38 7 "$TMP/rv_neg_24.ir"

# Single-function v7 controls. Assert wire layout before mutating operands.
printf 'fn main to int\nret bitcast int uint 1\nend\n' | "$OMC" --emit-ir > "$TMP/rv_bits.ir"
printf 'fn main to int\nret int 1.0f32\nend\n' | "$OMC" --emit-ir > "$TMP/rv_float.ir"
[ "$(hex_slice "$TMP/rv_bits.ir" 49 5)" = 2001000000 ] || fail "unexpected bitcast layout"
[ "$(hex_slice "$TMP/rv_float.ir" 41 8)" = 0000803f00000000 ] || fail "unexpected f32 immediate"
patch_byte "$TMP/rv_bits.ir" 8 1 "$TMP/rv_ext.ir"
patch_byte "$TMP/rv_bits.ir" 9 1 "$TMP/rv_region.ir"
patch_byte "$TMP/rv_bits.ir" 22 5 "$TMP/rv_width.ir"
patch_byte "$TMP/rv_bits.ir" 52 1 "$TMP/rv_undef.ir"
patch_byte "$TMP/rv_bits.ir" 49 6 "$TMP/rv_no_feature.ir"
patch_byte "$TMP/rv_bits.ir" 49 34 "$TMP/rv_private_fma.ir"
patch_byte "$TMP/rv_float.ir" 45 1 "$TMP/rv_high.ir"
patch_byte "$TMP/rv_float.ir" 22 12 "$TMP/rv_tag.ir"
{ cat "$TMP/rv_bits.ir"; printf '\000'; } > "$TMP/rv_tail.ir"
for spec in "rv_neg_20.ir:20" "rv_neg_21.ir:21" "rv_neg_22.ir:22" "rv_neg_24.ir:24" \
  "rv_ext.ir:25" "rv_region.ir:24" "rv_width.ir:26" "rv_undef.ir:26" \
  "rv_no_feature.ir:21" "rv_private_fma.ir:24" "rv_high.ir:26" "rv_tag.ir:25" "rv_tail.ir:27"; do
  nf=${spec%%:*}
  ne=${spec#*:}
  uni_rc=0
  "$OMC" --target rv64 --out "$TMP/$nf.out" < "$TMP/$nf" > "$TMP/$nf.stdout" 2>"$TMP/$nf.uerr" || uni_rc=$?
  [ "$uni_rc" -eq "$ne" ] || fail "4c rv64 $nf expected rc=$ne got $uni_rc"
  [ ! -s "$TMP/$nf.stdout" ] && [ ! -e "$TMP/$nf.out" ] || fail "4c rv64 $nf leaked output"
done

neg_rc=0
"$OMC" --target bogus99 < "$TMP/rv_arith.om" > "$TMP/rv_btgt.stdout" 2>"$TMP/rv_btgt.err" || neg_rc=$?
[ "$neg_rc" -eq 2 ] || fail "4c bad --target bogus99 expected rc=2 got $neg_rc"
[ ! -s "$TMP/rv_btgt.stdout" ] || fail "4c bad --target wrote stdout"

neg_rc=0
{ printf 'target bogus99\n'; cat "$TMP/rv_arith.om"; } | "$OMC" > "$TMP/rv_bhdr.stdout" 2>"$TMP/rv_bhdr.err" || neg_rc=$?
[ "$neg_rc" -eq 25 ] || fail "4c bad target header bogus99 expected rc=25 got $neg_rc"
[ ! -s "$TMP/rv_bhdr.stdout" ] || fail "4c bad target header wrote stdout"
pass "4c rv64 v1/v7 malformed IR and target negative controls refused with empty stdout and no --out"

# ---------------------------------------------------------------------------
# 5. Rung-6 M4 self-host fixpoint via omc_compose (uni_s2 == uni_s3 bit-exact)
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
    || fail "5c Rung-6 M4 self-host fixpoint mismatch: uni_s2 != uni_s3"
  U2_SHA=$(sha256_file "$TMP/uni_s2")
  U3_SHA=$(sha256_file "$TMP/uni_s3")
  [ "$U2_SHA" = "$U3_SHA" ] \
    || fail "5c Rung-6 M4 self-host sha256 mismatch: $U2_SHA != $U3_SHA"
  if [ "$OS" = "Darwin" ]; then
    codesign --verify "$TMP/uni_s3" 2>"$TMP/p5_cs.err" \
      || fail "5c uni_s3 codesign --verify failed: $(cat "$TMP/p5_cs.err")"
  fi

  # Live 4-target smoke test on self-hosted uni_s3
  { printf 'target wasm\n'; cat seed/wasm/integers.unit.om; } | "$TMP/uni_s3" > "$TMP/p5_w.wasm" 2>"$TMP/p5_w.err" \
    || fail "5d self-hosted uni_s3 wasm failed: $(cat "$TMP/p5_w.err")"
  cmp -s "$TMP/w_integers_ref.wasm" "$TMP/p5_w.wasm" || fail "5d uni_s3 wasm mismatch"

  { printf 'target stablehlo\n'; cat seed/stablehlo/vecadd.unit.om; } | "$TMP/uni_s3" > "$TMP/p5_s.mlir" 2>"$TMP/p5_s.err" \
    || fail "5d self-hosted uni_s3 stablehlo failed: $(cat "$TMP/p5_s.err")"
  cmp -s "$TMP/s_v8_ref.mlir" "$TMP/p5_s.mlir" || fail "5d uni_s3 stablehlo mismatch"

  { printf 'target nki\n'; cat seed/nki/vecadd.unit.om; } | "$TMP/uni_s3" > "$TMP/p5_n.py" 2>"$TMP/p5_n.err" \
    || fail "5d self-hosted uni_s3 nki failed: $(cat "$TMP/p5_n.err")"
  cmp -s "$TMP/n_vecadd_u32_ref.py" "$TMP/p5_n.py" || fail "5d uni_s3 nki mismatch"

  { printf 'target rv64\n'; cat "$TMP/rv_arith.om"; } | "$TMP/uni_s3" > "$TMP/p5_rv.elf" 2>"$TMP/p5_rv.err" \
    || fail "5d self-hosted uni_s3 rv64 failed: $(cat "$TMP/p5_rv.err")"
  cmp -s "$TMP/rv_arith.elf" "$TMP/p5_rv.elf" || fail "5d uni_s3 rv64 mismatch"

  pass "5 Rung-6 M4 self-host fixpoint bit-exact (sha256=$U3_SHA, all 4 M4 targets smoke PASS)"
elif [ "$REQUIRE_SELF_HOST" -eq 1 ]; then
  fail "5 --self-host requested but seed/omc/uni/omc_compose.om or omc-uni.units missing"
else
  echo "SKIP [uni-m4] 5 self-host fixpoint (seed/omc/uni/omc_compose.om not yet present)"
fi

echo "GATE_UNI_M4 PASS checks=$CHECKS host=$OS-$ARCH omc=$OMC"
