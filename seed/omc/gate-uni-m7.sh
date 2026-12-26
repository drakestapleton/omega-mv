#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/omc/gate-uni-m7.sh -- Fail-closed verification gate for Unified Rung-6 omc (Milestone 7).
# Pure POSIX /bin/sh; self-contained host verification on Linux aarch64 and Darwin arm64.
#
# Usage:
#   sh seed/omc/gate-uni-m7.sh [path/to/omc] [--self-host]
#
# Verifies Milestone 7 Spark GPU Toolchain Integration:
#   1. Single-file "driver spark" + "kernel k0 target sm121" compilation to one static ELF
#      and --host-only verification (baked SASS, OM3C01, HXP1, k0_upload, spark_* fail-closed
#      checks without opening GPU, driver-before/after-kernel ordering, struct ordering,
#      driver spark-nvrm alias, and local driver variable isolation).
#   2. omc --target sm121 --op rope_f32 | omc --disasm sm121 (and --pairs, --out) +
#      negative controls (empty/misaligned -> rc=2, unknown/missing arch -> rc=2,
#      --pairs alone -> rc=2, unknown 16-byte word -> rc=1 with "?? 0x").
#   3. omc --target sm121 --op rope_f32 --cubin [--fn my_rope] ELF64 header/section checks
#      (7f454c46, e_machine=190, ELFOSABI_NV=0x41, .text.my_rope, .note.nv.tkinfo) +
#      negative controls (--fn 123bad, >64B name, non-sm121 target -> fail closed, empty stdout, no --out).
#   4. Fail-closed negative controls on malformed driver directives (rc=61, empty stdout, no --out).
#   5. omc --help documents --disasm sm121, --cubin, and driver spark.
#   6. Rung-6 M7 self-host fixpoint via omc_compose (uni_s2 == uni_s3 bit-exact + M7 smoke).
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
      echo "GATE_UNI_M7 FAIL unknown argument: $arg" >&2
      exit 2
      ;;
    *)
      if [ -z "$OMC" ]; then
        OMC="$arg"
      else
        echo "GATE_UNI_M7 FAIL unexpected extra argument: $arg" >&2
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
  echo "GATE_UNI_M7 FAIL missing executable compiler: $OMC" >&2
  exit 2
fi

if [ "$OS" = "Darwin" ]; then
  HOST_TGT="a64macos"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
  HOST_TGT="a64linux"
else
  echo "GATE_UNI_M7 NOT_RUN unsupported host $OS-$ARCH (requires Darwin arm64 or Linux aarch64)" >&2
  exit 3
fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/gate-uni-m7.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM
cd "$ROOT"

CHECKS=0

fail() {
  printf 'GATE_UNI_M7 FAIL %s\n' "$*" >&2
  exit 1
}

pass() {
  CHECKS=$((CHECKS + 1))
  printf 'PASS [uni-m7] %s\n' "$*"
}

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

hex_slice() {
  # hex_slice <file> <skip_bytes> <count_bytes> -> lowercase contiguous hex string
  dd if="$1" bs=1 skip="$2" count="$3" 2>/dev/null | od -An -tx1 | tr -d ' \n\r\t'
}

le_u64() {
  # le_u64 <file> <offset> -> decimal unsigned 64-bit integer
  dd if="$1" bs=1 skip="$2" count=8 2>/dev/null | od -An -tu1 | awk '
    { for (i = 1; i <= NF; i++) { b[n++] = $i } }
    END {
      v = 0; m = 1
      for (k = 0; k < 8; k++) { v += b[k] * m; m *= 256 }
      printf "%.0f\n", v
    }'
}

le_u32() {
  # le_u32 <file> <offset> -> decimal unsigned 32-bit integer
  dd if="$1" bs=1 skip="$2" count=4 2>/dev/null | od -An -tu1 | awk '
    { for (i = 1; i <= NF; i++) { b[n++] = $i } }
    END {
      v = 0; m = 1
      for (k = 0; k < 4; k++) { v += b[k] * m; m *= 256 }
      printf "%.0f\n", v
    }'
}

le_u16() {
  # le_u16 <file> <offset> -> decimal unsigned 16-bit integer
  dd if="$1" bs=1 skip="$2" count=2 2>/dev/null | od -An -tu1 | awk '
    { for (i = 1; i <= NF; i++) { b[n++] = $i } }
    END { printf "%d\n", b[0] + b[1] * 256 }'
}

cubin_sh_field() {
  # cubin_sh_field <file> <sec_index> <field_off_u64> -> u64 field of ELF64 section header
  shoff=$(le_u64 "$1" 40)
  entry=$((shoff + $2 * 64 + $3))
  le_u64 "$1" "$entry"
}

# Reference standalone SM121 SASS for rope_f32
"$OMC" --target sm121 --op rope_f32 --cert "$TMP/ref_rope.cert" --hxp "$TMP/ref_rope.hxp" < /dev/null > "$TMP/ref_rope.sass" \
  || fail "0 standalone sm121 rope_f32 failed"
[ -s "$TMP/ref_rope.sass" ] || fail "0 standalone sm121 rope_f32 empty"

# ---------------------------------------------------------------------------
# 1. Single-file "driver spark" + "kernel k0 target sm121" host-only tests
# ---------------------------------------------------------------------------
if [ "$OS" = "Linux" ]; then
  cat <<'EOF' > "$TMP/m7_driver_before.om"
om2
driver spark

kernel k0 target sm121 chip sm121
  op rope_f32
  obs 1
  dom 1
end

text t_host "--host-only"
text t_ok "M7_SPARK_HOST_ONLY PASS\n"
global g_arg uchar 64

fn main to int
  if ge argcnt 2
    al = argread 1 g_arg 0 64
    if ne al long len t_host
      ret 2
    end
    for i ulong len t_host bound 64
      if ne get g_arg i get t_host i
        ret 2
      end
    end
  end
  if eq k0_len 0
    ret 10
  end
  if ne k0_cert_len 96
    ret 11
  end
  if eq k0_hxp_len 0
    ret 12
  end
  buf = new uchar k0_len 0
  gn = k0_load buf
  if ne gn k0_len
    ret 13
  end
  cert = new uchar 96 0
  cn = k0_load_cert cert
  if ne cn 96
    ret 14
  end
  if or ne get cert 0 79 or ne get cert 1 77 or ne get cert 2 51 or ne get cert 3 67 or ne get cert 4 48 ne get cert 5 49
    ret 15
  end
  hxp = new uchar k0_hxp_len 0
  hn = k0_load_hxp hxp
  if ne hn k0_hxp_len
    ret 16
  end
  if or ne get hxp 0 72 or ne get hxp 1 88 or ne get hxp 2 80 ne get hxp 3 49
    ret 17
  end
  note Verify k0_upload and spark_* fail closed without opening the GPU
  if k0_upload
    ret 18
  end
  if spark_load_sass buf gn
    ret 19
  end
  if spark_launch 1 32 32 0
    ret 20
  end
  if ge spark_alloc 4096 true 0
    ret 21
  end
  if spark_free 0
    ret 22
  end
  vbuf = new uchar 512 0
  vn = spark_vecadd_emit vbuf
  if ne vn 512
    ret 23
  end
  p = ulong 0
  while lt p k0_len bound 1000000
    w = write 1 buf p sub k0_len p
    if le w 0
      ret 24
    end
    p = add p ulong w
  end
  w2 = write 2 t_ok 0 len t_ok
  ret 0
end
EOF

  "$OMC" --target "$HOST_TGT" --out "$TMP/m7_driver_before" < "$TMP/m7_driver_before.om" \
    2>"$TMP/m7_db.err" || fail "1a driver-before-kernel compile failed: $(cat "$TMP/m7_db.err")"
  chmod 755 "$TMP/m7_driver_before"
  "$TMP/m7_driver_before" --host-only > "$TMP/m7_db.sass" 2>"$TMP/m7_db.msg" \
    || fail "1a driver-before-kernel --host-only failed (rc=$?, stderr=$(cat "$TMP/m7_db.msg"))"
  cmp -s "$TMP/ref_rope.sass" "$TMP/m7_db.sass" || fail "1a baked SASS != standalone rope_f32"
  grep -q '^M7_SPARK_HOST_ONLY PASS$' "$TMP/m7_db.msg" || fail "1a missing PASS banner"
  pass "1a single-file driver spark + kernel k0 (before) compiled & --host-only verified"

  # 1b: driver spark AFTER kernel + struct after driver spark + spark-nvrm alias + duplicate once-only
  cat <<'EOF' > "$TMP/m7_driver_after.om"
om2
struct M7Cfg gx uint bx uint end

kernel k0 target sm121 chip sm121
  op rope_f32
end

driver spark-nvrm
driver spark

fn main to int
  cfg = new M7Cfg 1 32
  if ne get cfg gx 1
    ret 10
  end
  if k0_upload
    ret 11
  end
  if eq k0_len 0
    ret 12
  end
  ret 0
end
EOF
  "$OMC" --target "$HOST_TGT" --out "$TMP/m7_driver_after" < "$TMP/m7_driver_after.om" \
    2>"$TMP/m7_da.err" || fail "1b driver-after-kernel compile failed: $(cat "$TMP/m7_da.err")"
  chmod 755 "$TMP/m7_driver_after"
  "$TMP/m7_driver_after" || fail "1b driver-after-kernel runtime failed (rc=$?)"
  pass "1b driver spark-nvrm after kernel + struct ordering + duplicate once-only splice PASS"

  # 1c: struct declared AFTER driver spark (ensures spark_nvrm_rt is spliced after struct/layout)
  cat <<'EOF' > "$TMP/m7_struct_after_drv.om"
om2
driver spark
struct M7Pair a ulong b ulong end

fn main to int
  p = new M7Pair 7 9
  if ne add get p a get p b 16
    ret 10
  end
  if spark_launch 1 32 32 0
    ret 11
  end
  ret 0
end
EOF
  "$OMC" --target "$HOST_TGT" --out "$TMP/m7_struct_after_drv" < "$TMP/m7_struct_after_drv.om" \
    2>"$TMP/m7_sad.err" || fail "1c struct-after-driver compile failed: $(cat "$TMP/m7_sad.err")"
  chmod 755 "$TMP/m7_struct_after_drv"
  "$TMP/m7_struct_after_drv" || fail "1c struct-after-driver runtime failed (rc=$?)"
  pass "1c struct declared after driver spark compiles & runs cleanly"

  # 1d: local variable named driver inside fn main (must NOT trigger top-level driver directive)
  cat <<'EOF' > "$TMP/m7_local_driver.om"
om2
fn main to int
  driver = ulong 42
  if ne driver 42
    ret 1
  end
  ret 0
end
EOF
  "$OMC" --target "$HOST_TGT" --out "$TMP/m7_local_driver" < "$TMP/m7_local_driver.om" \
    2>"$TMP/m7_ld.err" || fail "1d local driver variable compile failed: $(cat "$TMP/m7_ld.err")"
  chmod 755 "$TMP/m7_local_driver"
  "$TMP/m7_local_driver" || fail "1d local driver variable runtime failed (rc=$?)"
  pass "1d local variable named driver inside fn body ignored by top-level scanner"

  # 1e: struct and layout placed AFTER kernel ... end (before fn main) hoist cleanly (P2-2)
  cat <<'EOF' > "$TMP/m7_types_after_kernel.om"
om2
driver spark
kernel k0 target sm121 chip sm121
  op rope_f32
end

struct PostKern a ulong b ulong end

layout PostLay 16
  field lo ulong at 0 little
  field hi ulong at 8 little
end

fn chk_lay p view PostLay to ulong
  ret add get p lo get p hi
end

fn main to int
  s = new PostKern 11 31
  if ne add get s a get s b 42
    ret 10
  end
  raw = new uchar 16 0
  put raw 0 5
  put raw 8 7
  if ne chk_lay raw 12
    ret 11
  end
  if k0_upload
    ret 12
  end
  ret 0
end
EOF
  "$OMC" --target "$HOST_TGT" --out "$TMP/m7_types_after_kernel" < "$TMP/m7_types_after_kernel.om" \
    2>"$TMP/m7_tak.err" || fail "1e struct/layout after kernel failed: $(cat "$TMP/m7_tak.err")"
  chmod 755 "$TMP/m7_types_after_kernel"
  "$TMP/m7_types_after_kernel" || fail "1e struct/layout after kernel runtime failed (rc=$?)"
  pass "1e struct & layout after kernel (before fn main) hoisted cleanly"

  # 1f: illegal struct AFTER fn main must still be rejected by omc (rc=9)
  cat <<'EOF' > "$TMP/m7_bad_struct_after_fn.om"
om2
kernel k0 target sm121 chip sm121
  op rope_f32
end
fn main to int
  ret 0
end
struct IllegalAfterFn x ulong end
EOF
  rc=0
  "$OMC" --target "$HOST_TGT" --out "$TMP/m7_bad_saf" < "$TMP/m7_bad_struct_after_fn.om" > "$TMP/m7_bad_saf.out" 2>"$TMP/m7_bad_saf.err" || rc=$?
  [ "$rc" -eq 9 ] || fail "1f struct after fn expected rc=9 got $rc"
  pass "1f neg illegal struct after fn main still rejected (rc=9)"
else
  pass "1a-1f driver spark Linux ELF host-only checks skipped on $OS (Linux-only device words)"
fi

# ---------------------------------------------------------------------------
# 2. omc --disasm sm121 [--pairs] [--out <path>] + negative controls
# ---------------------------------------------------------------------------
"$OMC" --target sm121 --op rope_f32 < /dev/null | "$OMC" --disasm sm121 > "$TMP/dis_rope.txt" 2>"$TMP/dis_rope.err" \
  || fail "2a --disasm sm121 failed: $(cat "$TMP/dis_rope.err")"
grep -q '/\*0000\*/' "$TMP/dis_rope.txt" || fail "2a --disasm sm121 missing /*0000*/"
grep -q ';' "$TMP/dis_rope.txt" || fail "2a --disasm sm121 missing instruction terminator"
pass "2a omc --target sm121 --op rope_f32 | omc --disasm sm121 PASS ($(wc -l < "$TMP/dis_rope.txt" | tr -d ' ') lines)"

"$OMC" --target sm121 --op rope_f32 < /dev/null | "$OMC" --disasm sm121 --pairs > "$TMP/dis_pairs.txt" 2>"$TMP/dis_pairs.err" \
  || fail "2b --disasm sm121 --pairs failed: $(cat "$TMP/dis_pairs.err")"
grep -Eq '^0000 [0-9a-f]{16} [0-9a-f]{16} ' "$TMP/dis_pairs.txt" \
  || fail "2b --disasm sm121 --pairs unexpected format: $(head -n 1 "$TMP/dis_pairs.txt")"
pass "2b omc --disasm sm121 --pairs PASS"

"$OMC" --disasm sm121 --out "$TMP/dis_out.txt" < "$TMP/ref_rope.sass" > "$TMP/dis_out.stdout" 2>"$TMP/dis_out.err" \
  || fail "2c --disasm sm121 --out failed: $(cat "$TMP/dis_out.err")"
[ ! -s "$TMP/dis_out.stdout" ] || fail "2c --disasm --out leaked stdout"
cmp -s "$TMP/dis_rope.txt" "$TMP/dis_out.txt" || fail "2c --disasm --out content mismatch"
pass "2c omc --disasm sm121 --out byte-exact match"

# 2c2: >64 KiB dynamic-buffer disassembly path (sdis_ens_in / sdis_disasm_in)
: > "$TMP/big_rope.sass"
big_i=0
while [ "$big_i" -lt 140 ]; do
  cat "$TMP/ref_rope.sass" >> "$TMP/big_rope.sass"
  big_i=$((big_i + 1))
done
"$OMC" --disasm sm121 < "$TMP/big_rope.sass" > "$TMP/big_rope.txt" 2>"$TMP/big_rope.err" \
  || fail "2c2 >64KiB --disasm sm121 failed: $(cat "$TMP/big_rope.err")"
big_lines=$(wc -l < "$TMP/big_rope.txt" | tr -d ' ')
[ "$big_lines" -eq 4480 ] || fail "2c2 >64KiB --disasm expected 4480 lines got $big_lines"
grep -q '/\*10000\*/' "$TMP/big_rope.txt" || fail "2c2 >64KiB --disasm missing /*10000*/ (offset wrapped at 64KiB)"
pass "2c2 >64KiB dynamic --disasm sm121 path PASS (71680 B -> 4480 lines, /*10000*/ verified)"

# 2d negative controls
# Misaligned (15 bytes) -> rc=2, empty stdout, no --out
printf '123456789012345' > "$TMP/misaligned.bin"
rc=0
"$OMC" --disasm sm121 --out "$TMP/neg_mis.out" < "$TMP/misaligned.bin" > "$TMP/neg_mis.stdout" 2>"$TMP/neg_mis.err" || rc=$?
[ "$rc" -eq 2 ] || fail "2d misaligned expected rc=2 got $rc"
[ ! -s "$TMP/neg_mis.stdout" ] || fail "2d misaligned leaked stdout"
[ ! -e "$TMP/neg_mis.out" ] || fail "2d misaligned created --out"
pass "2d neg misaligned input -> rc=2, empty stdout, no --out"

# Empty input -> rc=2, empty stdout, no --out
rc=0
"$OMC" --disasm sm121 --out "$TMP/neg_empty.out" < /dev/null > "$TMP/neg_empty.stdout" 2>"$TMP/neg_empty.err" || rc=$?
[ "$rc" -eq 2 ] || fail "2e empty input expected rc=2 got $rc"
[ ! -s "$TMP/neg_empty.stdout" ] || fail "2e empty input leaked stdout"
[ ! -e "$TMP/neg_empty.out" ] || fail "2e empty input created --out"
pass "2e neg empty input -> rc=2, empty stdout, no --out"

# Unknown arch -> rc=2, empty stdout, no --out
rc=0
"$OMC" --disasm sm99 --out "$TMP/neg_arch.out" < "$TMP/ref_rope.sass" > "$TMP/neg_arch.stdout" 2>"$TMP/neg_arch.err" || rc=$?
[ "$rc" -eq 2 ] || fail "2f unknown arch expected rc=2 got $rc"
[ ! -s "$TMP/neg_arch.stdout" ] || fail "2f unknown arch leaked stdout"
[ ! -e "$TMP/neg_arch.out" ] || fail "2f unknown arch created --out"
pass "2f neg unknown --disasm arch -> rc=2, empty stdout, no --out"

# Missing arch -> rc=2
rc=0
"$OMC" --disasm < "$TMP/ref_rope.sass" > "$TMP/neg_no_arch.stdout" 2>"$TMP/neg_no_arch.err" || rc=$?
[ "$rc" -eq 2 ] || fail "2g missing --disasm arch expected rc=2 got $rc"
[ ! -s "$TMP/neg_no_arch.stdout" ] || fail "2g missing --disasm arch leaked stdout"
pass "2g neg missing --disasm arch -> rc=2"

# --pairs without --disasm -> rc=2
rc=0
"$OMC" --pairs < /dev/null > "$TMP/neg_pairs.stdout" 2>"$TMP/neg_pairs.err" || rc=$?
[ "$rc" -eq 2 ] || fail "2h --pairs without --disasm expected rc=2 got $rc"
[ ! -s "$TMP/neg_pairs.stdout" ] || fail "2h --pairs without --disasm leaked stdout"
pass "2h neg --pairs without --disasm -> rc=2"

# Unknown 16-byte word (0xdeadbeefcafebabe / 0x0102030405060708) -> rc=1, empty stdout, stderr "?? 0x"
printf '\276\272\376\312\357\276\255\336\010\007\006\005\004\003\002\001' > "$TMP/unk_word.bin"
rc=0
"$OMC" --disasm sm121 < "$TMP/unk_word.bin" > "$TMP/unk_word.txt" 2>"$TMP/unk_word.err" || rc=$?
[ "$rc" -eq 1 ] || fail "2i unknown word expected rc=1 got $rc (out=$(cat "$TMP/unk_word.txt") err=$(cat "$TMP/unk_word.err"))"
[ ! -s "$TMP/unk_word.txt" ] || fail "2i unknown word leaked stdout: $(cat "$TMP/unk_word.txt")"
grep -q '?? 0x' "$TMP/unk_word.err" || fail "2i unknown word stderr missing '?? 0x': $(cat "$TMP/unk_word.err")"
pass "2i neg unknown SM121 word -> rc=1, empty stdout, stderr '?? 0x...'"

# ---------------------------------------------------------------------------
# 3. omc --target sm121 --op rope_f32 --cubin [--fn my_rope] + negative controls
# ---------------------------------------------------------------------------
"$OMC" --target sm121 --op rope_f32 --cubin --fn my_rope < /dev/null > "$TMP/my_rope.cubin" 2>"$TMP/cubin.err" \
  || fail "3a --cubin --fn my_rope failed: $(cat "$TMP/cubin.err")"
[ -s "$TMP/my_rope.cubin" ] || fail "3a --cubin output empty"

ELF_MAG=$(hex_slice "$TMP/my_rope.cubin" 0 4)
[ "$ELF_MAG" = "7f454c46" ] || fail "3a bad ELF magic=$ELF_MAG expected 7f454c46"
ELF_CLS=$(hex_slice "$TMP/my_rope.cubin" 4 1)
[ "$ELF_CLS" = "02" ] || fail "3a bad EI_CLASS=$ELF_CLS expected 02"
ELF_OSABI=$(hex_slice "$TMP/my_rope.cubin" 7 1)
[ "$ELF_OSABI" = "41" ] || fail "3a bad ELFOSABI_NV=$ELF_OSABI expected 41"
ELF_MACH=$(hex_slice "$TMP/my_rope.cubin" 18 2)
[ "$ELF_MACH" = "be00" ] || fail "3a bad e_machine=$ELF_MACH expected be00 (190)"
LC_ALL=C grep -a -q -F '.text.my_rope' "$TMP/my_rope.cubin" || fail "3a cubin missing .text.my_rope"
LC_ALL=C grep -a -q -F '.note.nv.tkinfo' "$TMP/my_rope.cubin" || fail "3a cubin missing .note.nv.tkinfo"
# P1-1 ELF-vs-SASS parameter consistency check for rope_f32 (3x 8B ptrs @0x380..0x390 + 1x 4B u32 @0x398)
ROPE_CB0_SZ=$(cubin_sh_field "$TMP/my_rope.cubin" 5 32)
ROPE_INFO_OFF=$(cubin_sh_field "$TMP/my_rope.cubin" 8 24)
ROPE_INFO_SZ=$(cubin_sh_field "$TMP/my_rope.cubin" 8 32)
ROPE_SMEM_SZ=$(cubin_sh_field "$TMP/my_rope.cubin" 9 32)
[ "$ROPE_CB0_SZ" -eq 924 ] || fail "3a rope_f32 .nv.constant0 size=$ROPE_CB0_SZ expected 924"
[ "$ROPE_INFO_SZ" -eq 112 ] || fail "3a rope_f32 .nv.info size=$ROPE_INFO_SZ expected 112 (4 params)"
[ "$ROPE_SMEM_SZ" -eq 2048 ] || fail "3a rope_f32 default smem=$ROPE_SMEM_SZ expected 2048"
# Verify all 4 parameter descriptors in .nv.info.my_rope match SASS CB0 offsets & pointer/scalar kinds
P0_OFF=$(le_u16 "$TMP/my_rope.cubin" $((ROPE_INFO_OFF + 8 + 0 * 16 + 10)))
P0_TY=$(le_u32 "$TMP/my_rope.cubin" $((ROPE_INFO_OFF + 8 + 0 * 16 + 12)))
P1_OFF=$(le_u16 "$TMP/my_rope.cubin" $((ROPE_INFO_OFF + 8 + 1 * 16 + 10)))
P1_TY=$(le_u32 "$TMP/my_rope.cubin" $((ROPE_INFO_OFF + 8 + 1 * 16 + 12)))
P2_OFF=$(le_u16 "$TMP/my_rope.cubin" $((ROPE_INFO_OFF + 8 + 2 * 16 + 10)))
P2_TY=$(le_u32 "$TMP/my_rope.cubin" $((ROPE_INFO_OFF + 8 + 2 * 16 + 12)))
P3_OFF=$(le_u16 "$TMP/my_rope.cubin" $((ROPE_INFO_OFF + 8 + 3 * 16 + 10)))
P3_TY=$(le_u32 "$TMP/my_rope.cubin" $((ROPE_INFO_OFF + 8 + 3 * 16 + 12)))
[ "$P0_OFF" -eq 0 ] && [ "$P0_TY" -eq 2225408 ] || fail "3a param0 mismatch off=$P0_OFF ty=$P0_TY"
[ "$P1_OFF" -eq 8 ] && [ "$P1_TY" -eq 2225408 ] || fail "3a param1 mismatch off=$P1_OFF ty=$P1_TY"
[ "$P2_OFF" -eq 16 ] && [ "$P2_TY" -eq 2225408 ] || fail "3a param2 mismatch off=$P2_OFF ty=$P2_TY"
[ "$P3_OFF" -eq 24 ] && [ "$P3_TY" -eq 1175552 ] || fail "3a param3 mismatch off=$P3_OFF ty=$P3_TY"
grep -q '0x380' "$TMP/dis_rope.txt" && grep -q '0x398' "$TMP/dis_rope.txt" \
  || fail "3a SASS disassembly missing CB0 0x380..0x398 loads"
pass "3a omc --target sm121 --op rope_f32 --cubin --fn my_rope ELF64+SASS params verified (cb0=924 info=112 3xptr+1xu32)"

# 3a2: P1-1 5-param op (mxfp4_b32_gemv: 4x8B ptr + 1x4B u32 -> cb0=932, info=128)
"$OMC" --target sm121 --op mxfp4_b32_gemv --cubin < /dev/null > "$TMP/b32_gemv.cubin" 2>"$TMP/b32_gemv.err" \
  || fail "3a2 mxfp4_b32_gemv --cubin failed: $(cat "$TMP/b32_gemv.err")"
B32_CB0=$(cubin_sh_field "$TMP/b32_gemv.cubin" 5 32)
B32_INFO=$(cubin_sh_field "$TMP/b32_gemv.cubin" 8 32)
[ "$B32_CB0" -eq 932 ] && [ "$B32_INFO" -eq 128 ] || fail "3a2 mxfp4_b32_gemv cb0=$B32_CB0 info=$B32_INFO expected 932/128"
pass "3a2 mxfp4_b32_gemv 5-param cubin verified (cb0=932 info=128 4xptr+1xu32)"

# 3a3: P1-3 preserved smem overrides (4096 & 32768 differ from 2048 default; <2048 & unaligned refused)
printf 'op rope_f32\nsmem 4096\n' | "$OMC" --target sm121 --cubin > "$TMP/rope_s4k.cubin" 2>"$TMP/rope_s4k.err" \
  || fail "3a3 smem 4096 cubin failed: $(cat "$TMP/rope_s4k.err")"
printf 'op rope_f32\nsmem 32768\n' | "$OMC" --target sm121 --cubin > "$TMP/rope_s32k.cubin" 2>"$TMP/rope_s32k.err" \
  || fail "3a3 smem 32768 cubin failed: $(cat "$TMP/rope_s32k.err")"
S4K_SZ=$(cubin_sh_field "$TMP/rope_s4k.cubin" 9 32)
S32K_SZ=$(cubin_sh_field "$TMP/rope_s32k.cubin" 9 32)
[ "$S4K_SZ" -eq 4096 ] || fail "3a3 smem 4096 emitted $S4K_SZ"
[ "$S32K_SZ" -eq 32768 ] || fail "3a3 smem 32768 emitted $S32K_SZ"
assert_files_differ() {
  [ -f "$1" ] && [ -r "$1" ] && [ -f "$2" ] && [ -r "$2" ] || return 1
  _afd_err=$(mktemp "${TMPDIR:-/tmp}/omc-m7-cmp.XXXXXX") || return 1
  _afd_rc=0
  cmp -s "$1" "$2" >"$_afd_err" 2>&1 || _afd_rc=$?
  _afd_sz=$(wc -c < "$_afd_err" | tr -d ' ')
  rm -f "$_afd_err"
  [ "$_afd_rc" -eq 1 ] && [ "$_afd_sz" -eq 0 ]
}
assert_files_differ "$TMP/rope_s4k.cubin" "$TMP/rope_s32k.cubin" \
  || fail "3a3 smem 4096 and 32768 must differ with clean cmp rc=1 and zero diagnostics"
rc=0
printf 'op rope_f32\nsmem 1024\n' | "$OMC" --target sm121 --cubin --out "$TMP/rope_s1k.cubin" > "$TMP/rope_s1k.out" 2>"$TMP/rope_s1k.err" || rc=$?
[ "$rc" -eq 72 ] && [ ! -s "$TMP/rope_s1k.out" ] && [ ! -e "$TMP/rope_s1k.cubin" ] || fail "3a3 smem 1024 (<2048) expected rc=72 got $rc"
rc=0
printf 'op rope_f32\nsmem 4097\n' | "$OMC" --target sm121 --cubin --out "$TMP/rope_sunaln.cubin" > "$TMP/rope_sunaln.out" 2>"$TMP/rope_sunaln.err" || rc=$?
[ "$rc" -eq 2 ] && [ ! -s "$TMP/rope_sunaln.out" ] && [ ! -e "$TMP/rope_sunaln.cubin" ] || fail "3a3 unaligned smem 4097 expected rc=2 got $rc"
pass "3a3 smem overrides preserved in cubin (2048/4096/32768) and below-min/unaligned refused"

# 3b: default symbol name (op name) + --out
"$OMC" --target sm121 --op rope_f32 --cubin --out "$TMP/def_rope.cubin" < /dev/null > "$TMP/def_rope.stdout" 2>"$TMP/def_rope.err" \
  || fail "3b default --cubin --out failed: $(cat "$TMP/def_rope.err")"
[ ! -s "$TMP/def_rope.stdout" ] || fail "3b --cubin --out leaked stdout"
LC_ALL=C grep -a -q -F '.text.rope_f32' "$TMP/def_rope.cubin" || fail "3b cubin missing .text.rope_f32"
LC_ALL=C grep -a -q -F '.note.nv.tkinfo' "$TMP/def_rope.cubin" || fail "3b cubin missing .note.nv.tkinfo"
pass "3b omc --target sm121 --op rope_f32 --cubin --out default symbol verified"

# 3c negative control: --fn 123bad -> fail closed, empty stdout, no --out
rc=0
"$OMC" --target sm121 --op rope_f32 --cubin --fn 123bad --out "$TMP/bad_fn.cubin" < /dev/null > "$TMP/bad_fn.stdout" 2>"$TMP/bad_fn.err" || rc=$?
[ "$rc" -ne 0 ] || fail "3c --fn 123bad unexpectedly succeeded"
[ ! -s "$TMP/bad_fn.stdout" ] || fail "3c --fn 123bad leaked stdout"
[ ! -e "$TMP/bad_fn.cubin" ] || fail "3c --fn 123bad created --out"
pass "3c neg --cubin --fn 123bad refused fail-closed (rc=$rc, empty stdout, no --out)"

# 3d negative control: --fn > 64 bytes
LONG_FN="a1234567890123456789012345678901234567890123456789012345678901234"
rc=0
"$OMC" --target sm121 --op rope_f32 --cubin --fn "$LONG_FN" --out "$TMP/long_fn.cubin" < /dev/null > "$TMP/long_fn.stdout" 2>"$TMP/long_fn.err" || rc=$?
[ "$rc" -ne 0 ] || fail "3d --fn >64B unexpectedly succeeded"
[ ! -s "$TMP/long_fn.stdout" ] || fail "3d --fn >64B leaked stdout"
[ ! -e "$TMP/long_fn.cubin" ] || fail "3d --fn >64B created --out"
pass "3d neg --cubin --fn >64B refused fail-closed (rc=$rc, empty stdout, no --out)"

# 3e negative control: --cubin on non-SM121 target -> rc=2, empty stdout, no --out
rc=0
"$OMC" --target sm90 --op bf16_block_gemm --cubin --out "$TMP/sm90.cubin" < /dev/null > "$TMP/sm90.stdout" 2>"$TMP/sm90.err" || rc=$?
[ "$rc" -eq 2 ] || fail "3e --target sm90 --cubin expected rc=2 got $rc"
[ ! -s "$TMP/sm90.stdout" ] || fail "3e --target sm90 --cubin leaked stdout"
[ ! -e "$TMP/sm90.cubin" ] || fail "3e --target sm90 --cubin created --out"
pass "3e neg --target sm90 --cubin refused fail-closed (rc=2, empty stdout, no --out)"

# 3f negative controls (P1-2 central --cubin gate): --mode tile --target a64linux --cubin, --mode om3 --cubin, bare --cubin
rc=0
"$OMC" --mode tile --target a64linux --op rope_f32 --cubin --out "$TMP/tile_cpu.cubin" < /dev/null > "$TMP/tile_cpu.stdout" 2>"$TMP/tile_cpu.err" || rc=$?
[ "$rc" -eq 2 ] && [ ! -s "$TMP/tile_cpu.stdout" ] && [ ! -e "$TMP/tile_cpu.cubin" ] \
  || fail "3f --mode tile --target a64linux --cubin expected rc=2 empty stdout no --out (got rc=$rc)"
rc=0
"$OMC" --cubin --out "$TMP/bare_cub.cubin" < /dev/null > "$TMP/bare_cub.stdout" 2>"$TMP/bare_cub.err" || rc=$?
[ "$rc" -eq 2 ] && [ ! -s "$TMP/bare_cub.stdout" ] && [ ! -e "$TMP/bare_cub.cubin" ] \
  || fail "3f bare --cubin expected rc=2 empty stdout no --out (got rc=$rc)"
pass "3f neg central --cubin gate rejects --mode tile --target a64linux and bare --cubin (rc=2)"

# 3g negative control (P2-1): failed primary --out leaves zero orphan --cert/--hxp sidecars
rc=0
"$OMC" --target sm121 --op rope_f32 --cubin --out "$TMP/missing_dir_m7/out.cubin" --cert "$TMP/orphan_cb.cert" --hxp "$TMP/orphan_cb.hxp" < /dev/null > "$TMP/orphan_cb.stdout" 2>"$TMP/orphan_cb.err" || rc=$?
[ "$rc" -eq 2 ] && [ ! -s "$TMP/orphan_cb.stdout" ] && [ ! -e "$TMP/orphan_cb.cert" ] && [ ! -e "$TMP/orphan_cb.hxp" ] \
  || fail "3g failed primary --out left orphan sidecar or wrong rc=$rc"
rc=0
"$OMC" --target sm121 --op rope_f32 --out "$TMP/missing_dir_m7/out.sass" --cert "$TMP/orphan_s.cert" --hxp "$TMP/orphan_s.hxp" < /dev/null > "$TMP/orphan_s.stdout" 2>"$TMP/orphan_s.err" || rc=$?
[ "$rc" -eq 2 ] && [ ! -s "$TMP/orphan_s.stdout" ] && [ ! -e "$TMP/orphan_s.cert" ] && [ ! -e "$TMP/orphan_s.hxp" ] \
  || fail "3g failed raw SASS --out left orphan sidecar or wrong rc=$rc"
pass "3g neg failed primary --out leaves zero orphan --cert/--hxp sidecars"

# ---------------------------------------------------------------------------
# 4. Negative controls on driver directive (rc=61, empty stdout, no --out)
# ---------------------------------------------------------------------------
check_drv_neg() {
  dlabel="$1"
  dsrc="$2"
  dout="$TMP/drv_${dlabel}.out"
  dstdout="$TMP/drv_${dlabel}.stdout"
  derr="$TMP/drv_${dlabel}.err"
  rm -f "$dout" "$dstdout" "$derr"
  drc=0
  "$OMC" --target "$HOST_TGT" --out "$dout" < "$dsrc" > "$dstdout" 2>"$derr" || drc=$?
  [ "$drc" -eq 61 ] || fail "4 $dlabel expected rc=61 got $drc (stderr=$(cat "$derr"))"
  [ ! -s "$dstdout" ] || fail "4 $dlabel leaked stdout"
  [ ! -e "$dout" ] || fail "4 $dlabel created --out"
  pass "4 neg driver $dlabel refused fail-closed (rc=61, empty stdout, no --out)"
}

cat <<'EOF' > "$TMP/neg_drv_unk.om"
om2
driver unknown
fn main to int
  ret 0
end
EOF
check_drv_neg "unknown" "$TMP/neg_drv_unk.om"

cat <<'EOF' > "$TMP/neg_drv_bare.om"
om2
driver
fn main to int
  ret 0
end
EOF
check_drv_neg "bare" "$TMP/neg_drv_bare.om"

cat <<'EOF' > "$TMP/neg_drv_extra.om"
om2
driver spark extra_token
fn main to int
  ret 0
end
EOF
check_drv_neg "extra" "$TMP/neg_drv_extra.om"

# ---------------------------------------------------------------------------
# 5. omc --help documentation check
# ---------------------------------------------------------------------------
"$OMC" --help > "$TMP/help.txt" 2>"$TMP/help.err" || fail "5 omc --help failed"
grep -q -- '--disasm sm121' "$TMP/help.txt" || fail "5 --help missing --disasm sm121"
grep -q -- '--cubin' "$TMP/help.txt" || fail "5 --help missing --cubin"
grep -q -- 'driver spark' "$TMP/help.txt" || fail "5 --help missing driver spark"
pass "5 omc --help documents --disasm sm121, --cubin, and driver spark"

# ---------------------------------------------------------------------------
# 6. Rung-6 M7 self-host fixpoint via omc_compose (uni_s2 == uni_s3 bit-exact)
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
    || fail "6c Rung-6 M7 self-host fixpoint mismatch: uni_s2 != uni_s3"
  U3_SHA=$(sha256_file "$TMP/uni_s3")
  if [ "$OS" = "Darwin" ]; then
    codesign --verify "$TMP/uni_s3" 2>"$TMP/p6_cs.err" \
      || fail "6c uni_s3 codesign --verify failed: $(cat "$TMP/p6_cs.err")"
  fi

  # Live M7 smoke on self-hosted uni_s3
  "$TMP/uni_s3" --target sm121 --op rope_f32 < /dev/null | "$TMP/uni_s3" --disasm sm121 > "$TMP/s3_dis.txt" \
    || fail "6d uni_s3 --disasm sm121 smoke failed"
  cmp -s "$TMP/dis_rope.txt" "$TMP/s3_dis.txt" || fail "6d uni_s3 --disasm output mismatch"

  "$TMP/uni_s3" --target sm121 --op rope_f32 --cubin --fn my_rope < /dev/null > "$TMP/s3_rope.cubin" \
    || fail "6d uni_s3 --cubin smoke failed"
  cmp -s "$TMP/my_rope.cubin" "$TMP/s3_rope.cubin" || fail "6d uni_s3 --cubin output mismatch"

  if [ "$OS" = "Linux" ]; then
    "$TMP/uni_s3" --target "$HOST_TGT" --out "$TMP/s3_drv" < "$TMP/m7_driver_before.om" \
      2>"$TMP/p6_s3_drv.err" \
      || fail "6d uni_s3 driver spark compile failed: $(cat "$TMP/p6_s3_drv.err")"
    chmod 755 "$TMP/s3_drv"
    "$TMP/s3_drv" --host-only >/dev/null 2>&1 || fail "6d uni_s3 driver spark runtime failed"
  fi

  pass "6 Rung-6 M7 self-host fixpoint bit-exact (sha256=$U3_SHA, disasm/cubin/driver smoke PASS)"
elif [ "$REQUIRE_SELF_HOST" -eq 1 ]; then
  fail "6 --self-host requested but seed/omc/uni/omc_compose.om or omc-uni.units missing"
else
  echo "SKIP [uni-m7] 6 self-host fixpoint (seed/omc/uni/omc_compose.om not yet present)"
fi

echo "GATE_UNI_M7 PASS checks=$CHECKS host=$OS-$ARCH omc=$OMC"
