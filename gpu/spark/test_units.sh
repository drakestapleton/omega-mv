#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/spark/test_units.sh: Host-only verification suite for Pure Seeded OM-2 Spark GPU units.
# Compiles and verifies spark_nvrm_rt.om, sm121_disasm.om, cubin_pack.om, and bw_enc_sm121_v2.om
# using seed/out/omc without opening any GPU device.
#
# Usage:
#   sh gpu/spark/test_units.sh               # Full repo mode (requires refs & omega-inspector in omega-mv;
#                                            # auto-switches to standalone mode when external refs are absent)
#   sh gpu/spark/test_units.sh --standalone  # Standalone MIT omega-compiler mode (only gpu/spark/* + omc)

set -eu

STANDALONE=0
for arg in "$@"; do
  case "$arg" in
    --standalone) STANDALONE=1 ;;
    *)
      echo "FAIL: unknown argument: $arg (expected: [--standalone])" >&2
      exit 2
      ;;
  esac
done

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/../.." && pwd)
if [ -n "${OMC:-}" ]; then
  :
elif [ -x "$ROOT/seed/out/omc" ]; then
  OMC="$ROOT/seed/out/omc"
elif command -v omc >/dev/null 2>&1; then
  OMC=$(command -v omc)
else
  echo "FAIL: omc binary not found (set OMC=... or build seed/out/omc)" >&2
  exit 1
fi
INSPECTOR="${INSPECTOR:-$HOME/.local/bin/omega-inspector}"
UNITS_MANIFEST="$ROOT/seed/omc/uni/omc-uni.units"

HAVE_VEC_REF=0
[ -f "$ROOT/gpu/nvidia/native/blackwell/vector.om" ] && HAVE_VEC_REF=1
HAVE_DIS_REF=0
if [ -f "$ROOT/gpu/nvidia/om/disasm/words.om" ] && \
   [ -f "$ROOT/gpu/nvidia/om/disasm/sm121_dis.om" ] && \
   [ -f "$ROOT/gpu/nvidia/tools/sm121dis/main.om" ]; then
  HAVE_DIS_REF=1
fi
HAVE_CUBIN_REF=0
[ -f "$ROOT/gpu/nvidia/om/cubin/cubin_elf.om" ] && HAVE_CUBIN_REF=1
HAVE_UNI_MAN=0
[ -f "$UNITS_MANIFEST" ] && HAVE_UNI_MAN=1
HAVE_INSPECTOR=0
[ -x "$INSPECTOR" ] && HAVE_INSPECTOR=1

if [ "$STANDALONE" -eq 1 ]; then
  HAVE_VEC_REF=0
  HAVE_DIS_REF=0
  HAVE_CUBIN_REF=0
  HAVE_UNI_MAN=0
elif [ "$HAVE_UNI_MAN" -eq 1 ]; then
  # Full omega-mv repo: require all reference oracles and omega-inspector (fail closed).
  if [ "$HAVE_VEC_REF" -ne 1 ] || [ "$HAVE_DIS_REF" -ne 1 ] || [ "$HAVE_CUBIN_REF" -ne 1 ]; then
    echo "FAIL: missing gpu/nvidia reference oracle(s) in full omega-mv checkout" >&2
    exit 1
  fi
  if [ "$HAVE_INSPECTOR" -ne 1 ]; then
    echo "FAIL: omega-inspector not found at $INSPECTOR" >&2
    exit 1
  fi
else
  # Standalone MIT omega-compiler layout (no seed/omc/uni/omc-uni.units)
  STANDALONE=1
fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/spark-units-test.XXXXXX")
trap 'rm -rf "$TMP"' EXIT

UNIT_FILES="
$ROOT/gpu/spark/spark_nvrm_rt.om
$ROOT/gpu/spark/sm121_disasm.om
$ROOT/gpu/spark/cubin_pack.om
$ROOT/gpu/spark/bw_enc_sm121_v2.om
"

echo "=== [1/6] Positive copy, library-unit contract, and symbol isolation ==="
if grep -inE 'zero[- ](cuda|c([^a-z0-9_]|$)|c\+\+|python|gcc|llvm|rust|rocm|libc|pytorch|vulkan|jvm|docker|nodejs)' $UNIT_FILES; then
  echo "FAIL: banned negative-definition phrasing detected" >&2
  exit 1
fi

for f in $UNIT_FILES; do
  if grep -nE '^[[:space:]]*om2([[:space:]]|$)|^fn main([[:space:]]|$)' "$f"; then
    echo "FAIL: library unit must omit bare om2 header and fn main: $f" >&2
    exit 1
  fi
done

grep -E '^(fn|const|global|text|struct)[[:space:]]+' "$ROOT/gpu/spark/sm121_disasm.om" | awk '{print $2}' | sort -u > "$TMP/sdis.syms"
if grep -vE '^(sdis_|SDIS_)' "$TMP/sdis.syms"; then
  echo "FAIL: sm121_disasm.om has top-level symbol outside sdis_/SDIS_ prefix" >&2
  exit 1
fi
grep -E '^(fn|const|global|text|struct)[[:space:]]+' "$ROOT/gpu/spark/cubin_pack.om" | awk '{print $2}' | sort -u > "$TMP/cb.syms"
if grep -vE '^(cb_|CB_)' "$TMP/cb.syms"; then
  echo "FAIL: cubin_pack.om has top-level symbol outside cb_/CB_ prefix" >&2
  exit 1
fi
grep -E '^(fn|const|global|text|struct)[[:space:]]+' "$ROOT/gpu/spark/spark_nvrm_rt.om" | awk '{print $2}' | sort -u > "$TMP/spk.syms"
if grep -vE '^(spark_|spk_|SPK_)' "$TMP/spk.syms"; then
  echo "FAIL: spark_nvrm_rt.om has top-level symbol outside spark_/spk_/SPK_ prefix" >&2
  exit 1
fi

if comm -12 "$TMP/sdis.syms" "$TMP/cb.syms" | grep .; then
  echo "FAIL: symbol collision between sm121_disasm.om and cubin_pack.om" >&2
  exit 1
fi
if comm -12 "$TMP/sdis.syms" "$TMP/spk.syms" | grep .; then
  echo "FAIL: symbol collision between sm121_disasm.om and spark_nvrm_rt.om" >&2
  exit 1
fi
if comm -12 "$TMP/cb.syms" "$TMP/spk.syms" | grep .; then
  echo "FAIL: symbol collision between cubin_pack.om and spark_nvrm_rt.om" >&2
  exit 1
fi

if [ "$HAVE_UNI_MAN" -eq 1 ]; then
  for u in $(awk '!/^#/ && NF>=2 && $1 !~ /^source:/ && $1 != "chip-sm121" && $2 !~ /^gpu\/spark\// {print $2}' "$UNITS_MANIFEST"); do
    grep -E '^(fn|const|global|text|struct)[[:space:]]+' "$ROOT/$u" | awk '{print $2}'
  done | sort -u > "$TMP/uni.syms"

  for symf in "$TMP/sdis.syms" "$TMP/cb.syms" "$TMP/spk.syms"; do
    if comm -12 "$symf" "$TMP/uni.syms" | grep .; then
      echo "FAIL: symbol collision against omc-uni.units in $symf" >&2
      exit 1
    fi
  done
  echo "PASS [1/6]: positive copy clean, library units clean, 0 collisions vs omc-uni.units and pairwise"
else
  echo "PASS [1/6]: positive copy clean, library units clean, 0 pairwise collisions (standalone mode)"
fi

echo "=== [2/6] omega-inspector scan --strict on all 4 .om units ==="
if [ "$HAVE_INSPECTOR" -eq 1 ]; then
  for f in $UNIT_FILES; do
    out=$("$INSPECTOR" scan "$f" --strict --json)
    echo "$out" | grep -q '"verdict":"CLEAN"' || {
      echo "FAIL: omega-inspector --strict failed on $f: $out" >&2
      exit 1
    }
  done
  echo "PASS [2/6]: 4/4 units CLEAN under omega-inspector --strict"
else
  echo "SKIP [2/6]: omega-inspector not installed (standalone mode)"
fi

echo "=== [3/6] spark_nvrm_rt.om host-only compile, vecadd parity & fail-closed guards ==="
cat > "$TMP/test_rt_common.om" << 'EOF_RT'
fn rt_u32 b view uchar 512 off ulong to uint
  v = uint get b off
  v = or v shl uint get b add off 1 8
  v = or v shl uint get b add off 2 16
  v = or v shl uint get b add off 3 24
  ret v
end

fn rt_check_all vec edit uchar 512 to int
  small = new uchar 511 0
  if ne spark_vecadd_emit edit small 0
    ret 1
  end
  if ne spark_last_err neg long 22
    ret 2
  end

  if ne spark_vecadd_emit edit vec 512
    ret 3
  end
  note Verify first instruction word, EXIT word at insn 19 (0x794d), and trailing NOP at insn 31 (0x7918)
  if ne rt_u32 view vec 0 4278287234
    ret 4
  end
  if ne rt_u32 view vec 304 31053
    ret 4
  end
  if ne rt_u32 view vec 496 31000
    ret 4
  end

  note spark_open input validation must fail closed (-22) before any device open
  if spark_open 0
    ret 6
  end
  if ne spark_last_err neg long 22
    ret 7
  end
  if spark_open 15
    ret 8
  end
  if ne spark_last_err neg long 22
    ret 9
  end
  if spark_open 67108865
    ret 10
  end
  if ne spark_last_err neg long 22
    ret 11
  end

  note spark_alloc, spark_addr, spark_free validation and closed-state refusals
  if ne spark_alloc 0 true neg long 1
    ret 12
  end
  if ne spark_last_err neg long 22
    ret 13
  end
  if ne spark_alloc 68719476737 false neg long 1
    ret 14
  end
  if ne spark_last_err neg long 22
    ret 15
  end
  if ne spark_alloc 4096 true neg long 1
    ret 16
  end
  if ne spark_last_err neg long 5
    ret 17
  end
  if ne spark_addr 0 0
    ret 18
  end
  if ne spark_addr neg long 1 0
    ret 19
  end
  if ne spark_addr 999 0
    ret 20
  end
  if spark_free 0
    ret 21
  end
  if ne spark_last_err neg long 22
    ret 22
  end
  if spark_free 1
    ret 23
  end
  if ne spark_last_err neg long 5
    ret 24
  end

  note spark_load_sass / spark_load_sass_at alignment, bounds & closed refusals
  if spark_load_sass view vec 0
    ret 25
  end
  if ne spark_last_err neg long 22
    ret 26
  end
  if spark_load_sass view vec 15
    ret 27
  end
  if ne spark_last_err neg long 22
    ret 28
  end
  if spark_load_sass view vec 528
    ret 29
  end
  if ne spark_last_err neg long 22
    ret 30
  end
  if spark_load_sass_at 16 view vec 512
    ret 31
  end
  if ne spark_last_err neg long 22
    ret 32
  end
  if spark_load_sass_at 0 view vec 512
    ret 33
  end
  if ne spark_last_err neg long 5
    ret 34
  end

  note grid, block, regs<=128, smem<=102400, code_off alignment, and arg<=32 guards
  if spark_launch 0 64 32 0
    ret 35
  end
  if ne spark_last_err neg long 22
    ret 36
  end
  if spark_launch 2147483648 64 32 0
    ret 37
  end
  if ne spark_last_err neg long 22
    ret 38
  end
  spark_set_grid 1 0 1 64
  spark_set_cfg 32 0
  if spark_launch_at 0
    ret 39
  end
  if ne spark_last_err neg long 22
    ret 40
  end
  spark_set_grid 1 65536 1 64
  if spark_launch_at 0
    ret 41
  end
  if ne spark_last_err neg long 22
    ret 42
  end
  spark_set_grid 1 1 0 64
  if spark_launch_at 0
    ret 43
  end
  if ne spark_last_err neg long 22
    ret 44
  end
  spark_set_grid 1 1 65536 64
  if spark_launch_at 0
    ret 45
  end
  if ne spark_last_err neg long 22
    ret 46
  end
  if spark_launch 1 0 32 0
    ret 47
  end
  if ne spark_last_err neg long 22
    ret 48
  end
  if spark_launch 1 1025 32 0
    ret 49
  end
  if ne spark_last_err neg long 22
    ret 50
  end
  if spark_launch 1 64 0 0
    ret 51
  end
  if ne spark_last_err neg long 22
    ret 52
  end
  if spark_launch 1 64 129 0
    ret 53
  end
  if ne spark_last_err neg long 22
    ret 54
  end
  if spark_launch 1 64 32 102401
    ret 55
  end
  if ne spark_last_err neg long 22
    ret 56
  end
  spark_set_grid 1 1 1 64
  spark_set_cfg 32 0
  if spark_launch_at 16
    ret 57
  end
  if ne spark_last_err neg long 22
    ret 58
  end

  note arg overflow (>32 scalar words and >16 64-bit pointers) must fail closed (-22)
  spark_arg_reset
  for a ulong 33 bound 33
    spark_arg uint a
  end
  if spark_launch 1 64 32 0
    ret 59
  end
  if ne spark_last_err neg long 22
    ret 60
  end
  spark_arg_reset
  for p ulong 17 bound 17
    spark_arg_ptr add ulong 4096 mul p 64
  end
  if spark_launch 1 64 32 0
    ret 61
  end
  if ne spark_last_err neg long 22
    ret 62
  end

  note Boundary valid launch config (regs=128, smem=102400, 32 args) passes guards and returns -5 (closed)
  spark_arg_reset
  for a2 ulong 32 bound 32
    spark_arg uint a2
  end
  if spark_launch 1 1024 128 102400
    ret 63
  end
  if ne spark_last_err neg long 5
    ret 64
  end

  note Batch API guards and closed-state refusals
  if spark_batch_begin 0
    ret 65
  end
  if ne spark_last_err neg long 22
    ret 66
  end
  if spark_batch_begin 513
    ret 67
  end
  if ne spark_last_err neg long 75
    ret 68
  end
  if spark_batch_begin 1
    ret 69
  end
  if ne spark_last_err neg long 5
    ret 70
  end
  if spark_batch_record 1 16
    ret 71
  end
  if ne spark_last_err neg long 22
    ret 72
  end
  if spark_batch_submit 0
    ret 73
  end
  if ne spark_last_err neg long 22
    ret 74
  end
  if spark_batch_submit 30000000001
    ret 75
  end
  if ne spark_last_err neg long 22
    ret 76
  end
  if spark_batch_submit 1000000
    ret 77
  end
  if ne spark_last_err neg long 5
    ret 78
  end

  note QMDv5 SMEM carveout word encoding check (0B -> 78923784, >32KiB -> sc=17, >64KiB -> sc=26)
  if ne spk_smem_word 0 78923784
    ret 79
  end
  if ne spk_smem_word 32768 78924032
    ret 80
  end
  if ne spk_smem_word 65536 146049536
    ret 81
  end
  if ne spk_smem_word 102400 221565728
    ret 82
  end

  note Close idempotency and metadata getters (stat-only spark_has_device never opens GPU)
  if not spark_close
    ret 83
  end
  if ne spark_sm_id 0
    ret 84
  end
  st = spark_last_stage
  hd = spark_has_device
  if and hd ne st st
    ret 85
  end
  ret 0
end
EOF_RT

if [ "$HAVE_VEC_REF" -eq 1 ]; then
  cat > "$TMP/test_rt_main.om" << 'EOF_RTM_REF'
fn main to int
  vec = new uchar 512 0
  rc = rt_check_all edit vec
  if ne rc 0
    ret rc
  end
  gbvec
  if ne get gblen 0 512
    ret 87
  end
  for i ulong 512 bound 512
    if ne get vec i get gbcode i
      ret 5
    end
  end
  w = write 1 vec 0 512
  if ne w 512
    ret 86
  end
  ret 0
end
EOF_RTM_REF
  {
    printf 'om2\n'
    cat "$ROOT/gpu/nvidia/native/blackwell/vector.om"
    cat "$ROOT/gpu/spark/spark_nvrm_rt.om"
    cat "$TMP/test_rt_common.om"
    cat "$TMP/test_rt_main.om"
  } | "$OMC" > "$TMP/test_rt"
else
  cat > "$TMP/test_rt_main.om" << 'EOF_RTM_SA'
fn main to int
  vec = new uchar 512 0
  rc = rt_check_all edit vec
  if ne rc 0
    ret rc
  end
  w = write 1 vec 0 512
  if ne w 512
    ret 86
  end
  ret 0
end
EOF_RTM_SA
  {
    printf 'om2\n'
    cat "$ROOT/gpu/spark/spark_nvrm_rt.om"
    cat "$TMP/test_rt_common.om"
    cat "$TMP/test_rt_main.om"
  } | "$OMC" > "$TMP/test_rt"
fi
chmod +x "$TMP/test_rt"
"$TMP/test_rt" > "$TMP/vecadd.sass"
test "$(wc -c < "$TMP/vecadd.sass")" -eq 512
echo "PASS [3/6]: spark_nvrm_rt.om compiled, vecadd 512B verified, all host guards verified (0 GPU open)"

echo "=== [4/6] sm121_disasm.om parity, >64KiB PC offsets, and negative controls ==="
if [ "$HAVE_DIS_REF" -eq 1 ]; then
  {
    cat "$ROOT/gpu/nvidia/om/disasm/words.om"
    cat "$ROOT/gpu/nvidia/om/disasm/sm121_dis.om"
    cat "$ROOT/gpu/nvidia/tools/sm121dis/main.om"
  } | "$OMC" > "$TMP/sm121dis"
  chmod +x "$TMP/sm121dis"
fi

cat > "$TMP/sdis_cli.om" << 'EOF_SDIS'
global t_buf uchar 131072
global t_arg uchar 256
text t_p "--pairs"
text t_d "--dyn"

fn t_arg_eq idx ulong pat view uchar * to bool
  if le ulong argcnt idx
    ret false
  end
  n = argread idx t_arg 0 256
  if ne n long len pat
    ret false
  end
  for i ulong len pat bound 32
    if ne get t_arg i get pat i
      ret false
    end
  end
  ret true
end

fn main to int
  pairs = or t_arg_eq 1 t_p t_arg_eq 2 t_p
  use_dyn = or t_arg_eq 1 t_d t_arg_eq 2 t_d
  tot = ulong 0
  while lt tot 131072 bound 2048
    got = read 0 t_buf tot sub 131072 tot
    if lt got 0
      ret 2
    end
    if eq got 0
      break
    end
    tot = add tot ulong got
  end
  if use_dyn
    sdis_ens_in add tot 1
    for i ulong tot bound 131072
      put sdis_in i get t_buf i
    end
    put sdis_in_len 0 tot
    ret sdis_disasm_in pairs
  end
  ret sdis_disasm_buf view t_buf tot pairs
end
EOF_SDIS

{
  printf 'om2\n'
  cat "$ROOT/gpu/spark/sm121_disasm.om"
  cat "$TMP/sdis_cli.om"
} | "$OMC" > "$TMP/sdis_cli"
chmod +x "$TMP/sdis_cli"

if [ -f "$ROOT/seed/ng/target/chips.tsv" ]; then
  "$OMC" --target sm121 --op rope_f32 < /dev/null > "$TMP/rope.sass"
  "$OMC" --target sm121 --op mxfp4_moe_gemm < /dev/null > "$TMP/moe.sass"
else
  cp "$TMP/vecadd.sass" "$TMP/rope.sass"
fi

# Synthetic 16-byte unknown instruction (0xdeadbeefcafebabe / 0x0123456789abcdef)
printf '\276\272\376\312\357\276\255\336\357\315\253\211\147\105\043\001' > "$TMP/unk.sass"
dd if="$TMP/vecadd.sass" of="$TMP/mis15.sass" bs=1 count=15 2>/dev/null
dd if="$TMP/vecadd.sass" of="$TMP/mis17.sass" bs=1 count=17 2>/dev/null

check_dis_parity() {
  label="$1"
  bin="$2"
  want_rc="$3"

  set +e
  "$TMP/sdis_cli" < "$bin" > "$TMP/new.txt"
  rc_new=$?
  "$TMP/sdis_cli" --dyn < "$bin" > "$TMP/new_d.txt"
  rc_newd=$?
  set -e
  if [ "$rc_new" -ne "$want_rc" ] || [ "$rc_newd" -ne "$want_rc" ]; then
    echo "FAIL: disasm rc mismatch on $label (want=$want_rc new=$rc_new dyn=$rc_newd)" >&2
    exit 1
  fi
  cmp -s "$TMP/new.txt" "$TMP/new_d.txt" || {
    echo "FAIL: disasm buf vs dyn mismatch on $label (default)" >&2
    exit 1
  }
  if [ "$HAVE_DIS_REF" -eq 1 ]; then
    set +e
    "$TMP/sm121dis" "$bin" > "$TMP/ref.txt"
    rc_ref=$?
    set -e
    if [ "$rc_ref" -ne "$want_rc" ]; then
      echo "FAIL: sm121dis ref rc mismatch on $label (want=$want_rc ref=$rc_ref)" >&2
      exit 1
    fi
    cmp -s "$TMP/ref.txt" "$TMP/new.txt" || {
      echo "FAIL: disasm stdout mismatch vs sm121dis on $label (default)" >&2
      diff -u "$TMP/ref.txt" "$TMP/new.txt" | head -n 30 >&2
      exit 1
    }
  fi

  set +e
  "$TMP/sdis_cli" --pairs < "$bin" > "$TMP/new_p.txt"
  rc_newp=$?
  "$TMP/sdis_cli" --pairs --dyn < "$bin" > "$TMP/new_pd.txt"
  rc_newpd=$?
  set -e
  if [ "$rc_newp" -ne "$want_rc" ] || [ "$rc_newpd" -ne "$want_rc" ]; then
    echo "FAIL: disasm --pairs rc mismatch on $label (want=$want_rc new=$rc_newp dyn=$rc_newpd)" >&2
    exit 1
  fi
  cmp -s "$TMP/new_p.txt" "$TMP/new_pd.txt" || {
    echo "FAIL: disasm buf vs dyn mismatch on $label (--pairs)" >&2
    exit 1
  }
  if [ "$HAVE_DIS_REF" -eq 1 ]; then
    set +e
    "$TMP/sm121dis" --pairs "$bin" > "$TMP/ref_p.txt"
    rc_refp=$?
    set -e
    if [ "$rc_refp" -ne "$want_rc" ]; then
      echo "FAIL: sm121dis ref --pairs rc mismatch on $label (want=$want_rc ref=$rc_refp)" >&2
      exit 1
    fi
    cmp -s "$TMP/ref_p.txt" "$TMP/new_p.txt" || {
      echo "FAIL: disasm stdout mismatch vs sm121dis on $label (--pairs)" >&2
      diff -u "$TMP/ref_p.txt" "$TMP/new_p.txt" | head -n 30 >&2
      exit 1
    }
  fi
}

check_dis_parity "vecadd_512b" "$TMP/vecadd.sass" 0
grep -q 'EXIT ;' "$TMP/new.txt" || {
  echo "FAIL: vecadd disassembly missing EXIT" >&2
  exit 1
}
if [ -f "$TMP/moe.sass" ]; then
  check_dis_parity "tile_rope_f32" "$TMP/rope.sass" 0
  check_dis_parity "tile_mxfp4_moe_gemm" "$TMP/moe.sass" 1
fi
check_dis_parity "synthetic_unknown" "$TMP/unk.sass" 1
grep -q '?? 0x0123456789abcdefdeadbeefcafebabe' "$TMP/new.txt" || {
  echo "FAIL: unknown word did not print expected ?? 0x... line" >&2
  exit 1
}

# P2-3 boundary test: 65,552-byte SASS (4,096 NOPs + 1 EXIT at 0x10000) must display fff0 then 10000 (no wrap)
cat > "$TMP/mk_65552.om" << 'EOF_BIG'
om2
global big_buf uchar 65552
fn put32 off ulong v uint to void
  for j ulong 4
    put big_buf add off j uchar and shr v mul j 8 255
  end
end
fn main to int
  for i ulong 4096 bound 4096
    off = mul i 16
    put32 off 31000
    put32 add off 4 0
    put32 add off 8 0
    put32 add off 12 1032192
  end
  put32 65536 31053
  put32 65540 0
  put32 65544 58720256
  put32 65548 1042944
  pos = ulong 0
  while lt pos 65552 bound 64
    w = write 1 big_buf pos sub 65552 pos
    if le w 0
      ret 1
    end
    pos = add pos ulong w
  end
  ret 0
end
EOF_BIG
"$OMC" < "$TMP/mk_65552.om" > "$TMP/mk_65552"
chmod +x "$TMP/mk_65552"
"$TMP/mk_65552" > "$TMP/big65552.sass"
test "$(wc -c < "$TMP/big65552.sass")" -eq 65552

for mode_args in "" "--dyn" "--pairs" "--pairs --dyn"; do
  # shellcheck disable=SC2086
  "$TMP/sdis_cli" $mode_args < "$TMP/big65552.sass" > "$TMP/big.dis"
  tail -n 2 "$TMP/big.dis" > "$TMP/big.tail"
  head -n 1 "$TMP/big.tail" | grep -qE '(^fff0 |/\*fff0\*/)' || {
    echo "FAIL: 65552B disasm missing fff0 at 4095 ($mode_args): $(cat "$TMP/big.tail")" >&2
    exit 1
  }
  tail -n 1 "$TMP/big.tail" | grep -qE '(^10000 |/\*10000\*/).*EXIT ;' || {
    echo "FAIL: 65552B disasm wrapped at 0x10000 ($mode_args): $(cat "$TMP/big.tail")" >&2
    exit 1
  }
done

# Negative controls: empty and misaligned (15B, 17B) on both buf and dyn paths
set +e
"$TMP/sdis_cli" < /dev/null > "$TMP/neg_out" 2> "$TMP/neg_err"
rc_empty=$?
"$TMP/sdis_cli" --dyn < /dev/null > "$TMP/neg_out" 2> "$TMP/neg_err"
rc_dempty=$?
"$TMP/sdis_cli" < "$TMP/mis15.sass" > "$TMP/neg_out" 2> "$TMP/neg_err"
rc_15=$?
"$TMP/sdis_cli" --dyn < "$TMP/mis15.sass" > "$TMP/neg_out" 2> "$TMP/neg_err"
rc_d15=$?
"$TMP/sdis_cli" < "$TMP/mis17.sass" > "$TMP/neg_out" 2> "$TMP/neg_err"
rc_17=$?
set -e
if [ "$rc_empty" -ne 2 ] || [ "$rc_dempty" -ne 2 ] || [ "$rc_15" -ne 2 ] || [ "$rc_d15" -ne 2 ] || [ "$rc_17" -ne 2 ]; then
  echo "FAIL: disasm negative controls failed (empty=$rc_empty dempty=$rc_dempty mis15=$rc_15 dmis15=$rc_d15 mis17=$rc_17)" >&2
  exit 1
fi
echo "PASS [4/6]: sm121_disasm.om parity, 65552B fff0->10000 boundary (buf+dyn+pairs), and negative controls"

echo "=== [5/6] cubin_pack.om typed-param & legacy parity + fail-closed refusals ==="
cat > "$TMP/test_cubin_common.om" << 'EOF_CB_COMMON'
global ce_in uchar 65536

text nm_vec "vecadd"
text nm_rope "rope_f32"
text nm_zero "k_zero_args"
text nm_max "k_max16_params"
text nm_bad1 "123bad"
text nm_bad2 "bad-name"
text nm_empty ""

fn cb_r16 p ulong to ulong
  ret or ulong get cb_out p shl ulong get cb_out add p 1 8
end

fn cb_r32 p ulong to ulong
  lo = cb_r16 p
  hi = cb_r16 add p 2
  ret or lo shl hi 16
end

fn cb_r64 p ulong to ulong
  lo = cb_r32 p
  hi = cb_r32 add p 4
  ret or lo shl hi 32
end

fn check_elf_basic want_cb0 ulong want_nvinfo ulong to int
  note Verify ELF64 magic 7f 45 4c 46, ELFOSABI_NV=0x41 (65), e_machine=190 (0xbe), e_shnum=12
  if or ne get cb_out 0 127 or ne get cb_out 1 69 or ne get cb_out 2 76 ne get cb_out 3 70
    ret 15
  end
  if ne get cb_out 7 65
    ret 16
  end
  if ne cb_r16 18 190
    ret 17
  end
  if ne cb_r16 60 12
    ret 17
  end
  note Section 5 is .nv.constant0.<fn> (shoff + 5*64, sh_size at +32)
  shoff = cb_r64 40
  if ne cb_r64 add add shoff 320 32 want_cb0
    ret 18
  end
  note Section 8 is .nv.info.<fn> (shoff + 8*64, sh_size at +32)
  if ne cb_r64 add add shoff 512 32 want_nvinfo
    ret 19
  end
  ret 0
end

fn check_typed_rope in_loc view uchar 512 to int
  note rope_f32 / mxfp4_moe_gemm layout: 3x8B ptr (0x380,0x388,0x390) + 1x4B scalar (0x398)
  if ne cb_set_name nm_rope len nm_rope 0
    ret 100
  end
  cb_clear_params
  if ne cb_add_param 896 8 1 0
    ret 101
  end
  if ne cb_add_param 904 8 1 0
    ret 102
  end
  if ne cb_add_param 912 8 1 0
    ret 103
  end
  if ne cb_add_param 920 4 0 0
    ret 104
  end
  note cb_set_cfg after cb_add_param must preserve explicit typed params (M7 integration contract)
  cb_set_cfg 64 4096 4
  if ne cb_pack_sm121 in_loc 512 0
    ret 105
  end
  note .nv.constant0 = 896 + 28 = 924 B; .nv.info.<fn> = 48 + 4*16 = 112 B
  rc = check_elf_basic 924 112
  if ne rc 0
    ret rc
  end
  note Inspect all 4 EIATTR_KPARAM_INFO records inside .nv.info.<fn>
  shoff = cb_r64 40
  info_off = cb_r64 add add shoff 512 24
  if ne cb_r32 add info_off 16 or ulong 0 shl ulong 0 16
    ret 106
  end
  if ne cb_r32 add info_off 20 2225408
    ret 107
  end
  if ne cb_r32 add info_off 32 or ulong 1 shl ulong 8 16
    ret 108
  end
  if ne cb_r32 add info_off 36 2225408
    ret 109
  end
  if ne cb_r32 add info_off 48 or ulong 2 shl ulong 16 16
    ret 110
  end
  if ne cb_r32 add info_off 52 2225408
    ret 111
  end
  if ne cb_r32 add info_off 64 or ulong 3 shl ulong 24 16
    ret 112
  end
  if ne cb_r32 add info_off 68 1175552
    ret 113
  end
  note Verify cb_push_param produces identical 924B/112B image
  len_a = get cb_out_len 0
  cb_clear_params
  if ne cb_push_param 8 1 0
    ret 114
  end
  if ne cb_push_param 8 1 0
    ret 115
  end
  if ne cb_push_param 8 1 0
    ret 116
  end
  if ne cb_push_param 4 0 0
    ret 117
  end
  cb_set_res 64 4096
  cb_ens_in 512
  for i ulong 512 bound 512
    put cb_in i get in_loc i
  end
  put cb_in_len 0 512
  if ne cb_pack_in_sm121 0
    ret 118
  end
  if ne get cb_out_len 0 len_a
    ret 119
  end
  rc2 = check_elf_basic 924 112
  if ne rc2 0
    ret rc2
  end

  note Typed-param negative controls (overlap, misalign, ptr!=8, bad size, CB0>1024, latched refusal)
  cb_clear_params
  if ne cb_add_param 896 8 1 0
    ret 120
  end
  if ne cb_add_param 900 4 0 3
    ret 121
  end
  if ne cb_pack_sm121 in_loc 512 3
    ret 122
  end
  cb_clear_params
  if ne cb_add_param 898 4 0 3
    ret 123
  end
  cb_clear_params
  if ne cb_add_param 896 4 1 3
    ret 124
  end
  cb_clear_params
  if ne cb_add_param 896 3 0 3
    ret 125
  end
  cb_clear_params
  if ne cb_add_param 1020 8 0 3
    ret 126
  end
  cb_clear_params
  if ne cb_add_param 1024 4 0 4
    ret 127
  end
  if ne cb_pack_sm121 in_loc 512 4
    ret 128
  end
  cb_clear_params
  ret 0
end

fn check_negatives in_loc view uchar 512 to int
  cb_clear_params
  if ne cb_set_name nm_empty 0 1
    ret 80
  end
  if ne cb_pack_sm121 in_loc 512 1
    ret 81
  end
  if ne get cb_out_len 0 0
    ret 82
  end
  if ne cb_set_name nm_bad1 len nm_bad1 1
    ret 83
  end
  if ne cb_pack_sm121 in_loc 512 1
    ret 84
  end
  if ne cb_set_name nm_bad2 len nm_bad2 1
    ret 85
  end
  if ne cb_set_name nm_vec 65 1
    ret 86
  end

  if ne cb_set_name nm_vec len nm_vec 0
    ret 87
  end
  cb_set_cfg 32 0 3
  if ne cb_pack_sm121 in_loc 0 2
    ret 88
  end
  if ne cb_pack_sm121 in_loc 15 2
    ret 89
  end
  if ne cb_pack_sm121 in_loc 528 2
    ret 90
  end
  put cb_in_len 0 15
  if ne cb_pack_in_sm121 2
    ret 98
  end
  put cb_in_len 0 1000000
  if ne cb_pack_in_sm121 2
    ret 99
  end

  cb_set_cfg 32 0 17
  if ne cb_pack_sm121 in_loc 512 4
    ret 91
  end
  cb_set_cfg 32 0 33
  if ne cb_pack_sm121 in_loc 512 3
    ret 92
  end
  cb_set_cfg 32 0 2305843009213693953
  if ne cb_pack_sm121 in_loc 512 3
    ret 93
  end

  cb_set_cfg 256 0 3
  if ne cb_pack_sm121 in_loc 512 5
    ret 94
  end
  cb_set_cfg 32 3 3
  if ne cb_pack_sm121 in_loc 512 6
    ret 95
  end
  cb_set_cfg 32 200000000 3
  if ne cb_pack_sm121 in_loc 512 7
    ret 96
  end
  if ne get cb_out_len 0 0
    ret 97
  end
  ret 0
end
EOF_CB_COMMON

if [ "$HAVE_CUBIN_REF" -eq 1 ]; then
  cat > "$TMP/test_cubin_main.om" << 'EOF_CB_REF'
fn ce_byte co view ulong 65536 p ulong to uchar
  w = get co shr p 3
  s = shl and p 7 3
  ret uchar and shr w s 255
end

fn check_case_ref nm view uchar * tl ulong gpr ulong smem ulong nparams ulong to int
  ce_m = new ulong 104 0
  ce_nm = new uchar 64 0
  ce_tx = new uchar 65536 0
  ce_o = new ulong 65536 0
  nl = len nm
  for i ulong nl bound 64
    put ce_nm i get nm i
  end
  for i ulong tl bound 65536
    put ce_tx i get ce_in i
  end
  put ce_m 0 nl
  put ce_m 1 tl
  put ce_m 2 nparams
  put ce_m 3 add 896 mul nparams 8
  put ce_m 4 gpr
  put ce_m 5 smem
  put ce_m 6 121
  for pi ulong nparams bound 32
    b = add 8 mul pi 3
    put ce_m b add 896 mul pi 8
    put ce_m add b 1 8
    put ce_m add b 2 1
  end
  ref_len = cubin_elf view ce_m view ce_nm view ce_tx edit ce_o
  if lt ref_len 64
    ret 10
  end
  cb_clear_params
  if ne cb_set_name nm nl 0
    ret 11
  end
  cb_set_cfg gpr smem nparams
  if ne cb_pack_sm121 view ce_tx tl 0
    ret 12
  end
  if ne get cb_out_len 0 ref_len
    ret 13
  end
  for k ulong ref_len bound 1000000
    if ne get cb_out k ce_byte view ce_o k
      ret 14
    end
  end
  cb_ens_in tl
  for ci ulong tl bound 65536
    put cb_in ci get ce_tx ci
  end
  put cb_in_len 0 tl
  if ne cb_pack_in_sm121 0
    ret 18
  end
  if ne get cb_out_len 0 ref_len
    ret 19
  end
  for k2 ulong ref_len bound 1000000
    if ne get cb_out k2 ce_byte view ce_o k2
      ret 14
    end
  end
  ret check_elf_basic add 896 mul nparams 8 add 48 mul nparams 16
end

fn check_typed_ref to int
  ce_m = new ulong 104 0
  ce_nm = new uchar 64 0
  ce_tx = new uchar 65536 0
  ce_o = new ulong 65536 0
  nl = len nm_rope
  for i ulong nl bound 64
    put ce_nm i get nm_rope i
  end
  for i ulong 512 bound 512
    put ce_tx i get ce_in i
  end
  put ce_m 0 nl
  put ce_m 1 512
  put ce_m 2 4
  put ce_m 3 924
  put ce_m 4 64
  put ce_m 5 4096
  put ce_m 6 121
  put ce_m 8 896
  put ce_m 9 8
  put ce_m 10 1
  put ce_m 11 904
  put ce_m 12 8
  put ce_m 13 1
  put ce_m 14 912
  put ce_m 15 8
  put ce_m 16 1
  put ce_m 17 920
  put ce_m 18 4
  put ce_m 19 0
  ref_len = cubin_elf view ce_m view ce_nm view ce_tx edit ce_o
  if lt ref_len 64
    ret 130
  end
  if ne cb_set_name nm_rope nl 0
    ret 131
  end
  cb_clear_params
  z0 = cb_add_param 896 8 1
  z1 = cb_add_param 904 8 1
  z2 = cb_add_param 912 8 1
  z3 = cb_add_param 920 4 0
  if or ne z0 0 or ne z1 0 or ne z2 0 ne z3 0
    ret 132
  end
  cb_set_cfg 64 4096 4
  if ne cb_pack_sm121 view ce_tx 512 0
    ret 133
  end
  if ne get cb_out_len 0 ref_len
    ret 134
  end
  for k ulong ref_len bound 1000000
    if ne get cb_out k ce_byte view ce_o k
      ret 135
    end
  end
  ret 0
end

fn main to int
  tot = ulong 0
  while lt tot 65536 bound 1024
    got = read 0 ce_in tot sub 65536 tot
    if lt got 0
      ret 1
    end
    if eq got 0
      break
    end
    tot = add tot ulong got
  end
  if ne tot 512
    ret 2
  end
  rc = check_case_ref nm_vec 512 16 0 3
  if ne rc 0
    ret rc
  end
  rc = check_case_ref nm_rope 512 64 4096 7
  if ne rc 0
    ret add rc 20
  end
  rc = check_case_ref nm_zero 512 32 0 0
  if ne rc 0
    ret add rc 40
  end
  rc = check_case_ref nm_max 512 128 16384 16
  if ne rc 0
    ret add rc 60
  end
  rc = check_typed_ref
  if ne rc 0
    ret rc
  end
  in_loc = new uchar 512 0
  for bi ulong 512 bound 512
    put in_loc bi get ce_in bi
  end
  rc = check_typed_rope view in_loc
  if ne rc 0
    ret rc
  end
  ret check_negatives view in_loc
end
EOF_CB_REF
  {
    printf 'om2\n'
    sed -e 's/16777216/65536/g' -e 's/134217728/524288/g' "$ROOT/gpu/nvidia/om/cubin/cubin_elf.om"
    cat "$ROOT/gpu/spark/cubin_pack.om"
    cat "$TMP/test_cubin_common.om"
    cat "$TMP/test_cubin_main.om"
  } | "$OMC" > "$TMP/test_cubin"
else
  cat > "$TMP/test_cubin_main.om" << 'EOF_CB_SA'
fn main to int
  tot = ulong 0
  while lt tot 65536 bound 1024
    got = read 0 ce_in tot sub 65536 tot
    if lt got 0
      ret 1
    end
    if eq got 0
      break
    end
    tot = add tot ulong got
  end
  if ne tot 512
    ret 2
  end
  in_loc = new uchar 512 0
  for bi ulong 512 bound 512
    put in_loc bi get ce_in bi
  end
  cb_clear_params
  if ne cb_set_name nm_vec len nm_vec 0
    ret 11
  end
  cb_set_cfg 16 0 3
  if ne cb_pack_sm121 view in_loc 512 0
    ret 12
  end
  rc = check_elf_basic 920 96
  if ne rc 0
    ret rc
  end
  rc = check_typed_rope view in_loc
  if ne rc 0
    ret rc
  end
  ret check_negatives view in_loc
end
EOF_CB_SA
  {
    printf 'om2\n'
    cat "$ROOT/gpu/spark/cubin_pack.om"
    cat "$TMP/test_cubin_common.om"
    cat "$TMP/test_cubin_main.om"
  } | "$OMC" > "$TMP/test_cubin"
fi
chmod +x "$TMP/test_cubin"
"$TMP/test_cubin" < "$TMP/rope.sass"
echo "PASS [5/6]: cubin_pack.om typed-param (3x8B+1x4B) & legacy parity + fail-closed refusals"

echo "=== [6/6] bw_enc_sm121_v2.om compile, emit, audit & mutant negative controls ==="
cat > "$TMP/test_v2_driver.om" << 'EOF_V2'
fn main to int
  v2_begin 0 128 4096
  v2_s2r 0 33
  v2_ldg_pol 4 0 4 0 SZ_128 L2_EL
  v2_wait 3
  v2_f2fp_bf16 8 4 5
  v2_f2fp_e4m3 9 6 7 255
  v2_f2fp_e2m1 10 4 5 255
  v2_hmma_bf16 12 4 8 12 6
  v2_omma_nvfp4 16 4 8 9 10 15
  v2_ldgsts128 20 0 4 L2_EL
  v2_ldsm4 24 20 0 0
  v2_stg_pol 0 12 4 0 SZ_128 L2_EF
  v2_bar
  v2_membar_sys
  v2_exit
  nb = v2_end 27
  if eq nb 0
    ret 1
  end
  if ne v2_audit_slot 0 1 0
    ret 2
  end
  if ne get v2_aud 4 1
    ret 3
  end
  if ne get v2_aud 5 1
    ret 4
  end
  if lt get v2_aud 2 2
    ret 5
  end
  if ne get v2_aud 7 1
    ret 6
  end

  hits = v2_mutant_strip_el 0
  if eq hits 0
    ret 7
  end
  v2_begin 2 128 0
  v2_ldg_pol 4 0 4 0 SZ_128 L2_EL
  v2_exit
  nb2 = v2_end 7
  if eq nb2 0
    ret 8
  end
  if ne v2_audit_slot 2 1 0
    ret 9
  end
  if ne v2_mutant_strip_el 2 1
    ret 10
  end
  if eq and v2_audit_slot 2 1 16 0
    ret 11
  end

  v2_mutant_inject_fp_atomic 2 0
  if eq and v2_audit_slot 2 0 4 0
    ret 12
  end

  v2_begin 1 64 0
  v2_movi 0 42
  nb1 = v2_end 0
  if eq nb1 0
    ret 13
  end
  if eq and v2_audit_slot 1 0 8 0
    ret 14
  end
  ret 0
end
EOF_V2

{
  printf 'om2\n'
  cat "$ROOT/gpu/spark/bw_enc_sm121_v2.om"
  cat "$TMP/test_v2_driver.om"
} | "$OMC" > "$TMP/test_v2"
chmod +x "$TMP/test_v2"
"$TMP/test_v2"
echo "PASS [6/6]: bw_enc_sm121_v2.om compiled, audited, and 3/3 negative-control mutants caught"

if [ "$STANDALONE" -eq 1 ]; then
  echo "PASS: all standalone stages of gpu/spark/test_units.sh verified (host-only, 0 GPU open)"
else
  echo "PASS: all 6 stages of gpu/spark/test_units.sh verified (host-only, 0 GPU open)"
fi
