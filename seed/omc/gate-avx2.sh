#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Milestone 0 gate: 256-bit SIMD (x86-64 AVX2 + FMA3 and bit-exact AArch64 paired-NEON) + vdot16.
# Usage: sh seed/omc/gate-avx2.sh [path/to/omc] [x86linux|a64macos]
set -eu
OMC="${1:-seed/out/omc}"
TGT="${2:-}"
T="$(mktemp -d "${TMPDIR:-/tmp}/gate-avx2.XXXXXX")"
trap 'rm -rf "$T"' EXIT INT TERM

HDR=""
RUN_PFX=""
if [ "$TGT" = "x86linux" ]; then
  HDR="target x86linux"
  RUN_PFX="qemu-x86_64 -cpu Haswell"
elif [ "$TGT" = "a64macos" ]; then
  HDR="target a64macos"
fi

run_case() {
  name="$1"
  want="$2"
  src="$3"
  { [ -n "$HDR" ] && printf '%s\n' "$HDR"; printf '%s\n' "$src"; } > "$T/$name.om"
  "$OMC" < "$T/$name.om" > "$T/$name.bin"
  if [ "$TGT" = "a64macos" ]; then
    codesign -s - -f "$T/$name.bin" >/dev/null 2>&1 || true
  fi
  chmod 755 "$T/$name.bin"
  rc=0
  if [ -n "$RUN_PFX" ]; then
    $RUN_PFX "$T/$name.bin" || rc=$?
  else
    "$T/$name.bin" || rc=$?
  fi
  if [ "$rc" -ne "$want" ]; then
    echo "FAIL $name: got rc=$rc expected $want" >&2
    exit 1
  fi
  echo "PASS $name (rc=$rc)"
}

refuse_case() {
  name="$1"
  want="$2"
  src="$3"
  { [ -n "$HDR" ] && printf '%s\n' "$HDR"; printf '%s\n' "$src"; } > "$T/$name.om"
  rc=0
  "$OMC" < "$T/$name.om" > "$T/$name.bin" 2>/dev/null || rc=$?
  if [ "$rc" -ne "$want" ]; then
    echo "FAIL $name: got compile rc=$rc expected $want" >&2
    exit 1
  fi
  echo "PASS $name (compile error $rc)"
}

# 1. Positive: 256-bit float vectors (v8f32, v4f64): vload/vstore/vsplat/vext/vadd/vsub/vmul/vfma + single-rounding FMA + call-clobber
run_case "pos_avx2_float" 0 'om2
global fa f32 16
global fb f32 16
global fc f32 16
global da f64 8
global db f64 8
global dc f64 8

fn clobber x ulong to ulong
  t = new uchar 64 1
  ret add x ulong get t 0
end

fn main to int
  for i ulong 8
    put fa i f32 add i 1
    put fb i f32 mul add i 1 10
  end
  va = vload v8f32 fa 0
  vb = vload v8f32 fb 0
  vs = vadd va vb
  vd = vsub vb va
  vm = vmul va vb
  z = clobber 7
  if ne z 8
    ret 1
  end
  vstore fc 0 vs
  if ne get fc 0 f32 11
    ret 2
  end
  if ne get fc 7 f32 88
    ret 3
  end
  if ne vext vd 6 f32 63
    ret 4
  end
  if ne vext vm 7 f32 640
    ret 5
  end
  vp = vsplat v8f32 f32 5
  vr = vadd va vp
  if ne vext vr 5 f32 11
    ret 6
  end
  vc = vsplat v8f32 f32 1
  vf = vfma va vb vc
  if ne vext vf 0 f32 11
    ret 7
  end
  if ne vext vf 7 f32 641
    ret 8
  end
  va = vfma va vb vc
  if ne vext va 4 f32 251
    ret 9
  end
  fa0 = vsplat v8f32 bitcast f32 uint 1065353217
  fb0 = vsplat v8f32 bitcast f32 uint 1065353214
  fc0 = vsplat v8f32 bitcast f32 uint 3212836864
  fr0 = vfma fa0 fb0 fc0
  if ne bitcast uint vext fr0 0 uint 2826960896
    ret 10
  end
  if ne bitcast uint vext fr0 7 uint 2826960896
    ret 11
  end
  for i ulong 4
    put da i f64 add i 1
    put db i f64 mul add i 1 4
  end
  xa = vload v4f64 da 0
  xb = vload v4f64 db 0
  xs = vadd xa xb
  xd = vsub xb xa
  xm = vmul xa xb
  z2 = clobber 9
  if ne z2 10
    ret 12
  end
  vstore dc 0 xs
  if ne get dc 0 f64 5.0f64
    ret 13
  end
  if ne get dc 3 f64 20.0f64
    ret 14
  end
  if ne vext xd 2 f64 9.0f64
    ret 15
  end
  if ne vext xm 3 f64 64.0f64
    ret 16
  end
  xp = vsplat v4f64 f64 2.5f64
  xf = vfma xa xb xp
  if ne vext xf 3 f64 66.5f64
    ret 17
  end
  xa = vfma xa xb xp
  if ne vext xa 2 f64 38.5f64
    ret 18
  end
  da0 = vsplat v4f64 bitcast f64 ulong 4607182418800017409
  db0 = vsplat v4f64 bitcast f64 ulong 4607182418800017406
  dc0 = vsplat v4f64 bitcast f64 ulong 13830554455654793216
  dr0 = vfma da0 db0 dc0
  if ne bitcast ulong vext dr0 0 ulong 13362180094408261632
    ret 19
  end
  if ne bitcast ulong vext dr0 3 ulong 13362180094408261632
    ret 20
  end
  ret 0
end'

# 2. Positive: 256-bit int/byte SIMD (v32u8, v16u16, v8u32): vload/vstore/vsplat/vext/vadd/vsub/vmul/vfma/vdot8/vaddv + unsized view/edit
run_case "pos_avx2_int" 0 'om2
global ba uchar 64
global bb uchar 64
global wa ushort 32
global wb ushort 32
global ua uint 16
global ub uint 16

fn copy_vec32 src view uchar * dst edit uchar * to ulong
  v = vload v32u8 src 0
  vstore dst 0 v
  ret vaddv v
end

fn main to int
  outb = new uchar 64 0
  ref_b = ulong 0
  for i ulong 32
    put ba i uchar and add mul i 13 5 255
    put bb i uchar and add mul i 7 3 255
    ref_b = add ref_b ulong get ba i
  end
  va = vload v32u8 ba 0
  vb = vload v32u8 bb 0
  if ne vaddv va ref_b
    ret 1
  end
  if ne copy_vec32 ba outb ref_b
    ret 2
  end
  if ne get outb 31 get ba 31
    ret 3
  end
  badd = vadd va vb
  bsub = vsub va vb
  bmul = vmul va vb
  bfma = vfma va vb vsplat v32u8 uchar 3
  if ne ulong vext badd 31 and add ulong get ba 31 ulong get bb 31 255
    ret 4
  end
  if ne ulong vext bsub 19 and sub add 256 ulong get ba 19 ulong get bb 19 255
    ret 5
  end
  if ne ulong vext bmul 17 and mul ulong get ba 17 ulong get bb 17 255
    ret 6
  end
  if ne ulong vext bfma 29 and add mul ulong get ba 29 ulong get bb 29 3 255
    ret 7
  end
  d8 = vsplat v8u32 uint 10
  d8 = vdot8 d8 va vb
  ref_d8 = ulong 80
  for i ulong 32
    ref_d8 = add ref_d8 mul ulong get ba i ulong get bb i
  end
  if ne vaddv d8 ref_d8
    ret 8
  end
  ref_d8_lane7 = ulong 10
  for j ulong 4
    k = add 28 j
    ref_d8_lane7 = add ref_d8_lane7 mul ulong get ba k ulong get bb k
  end
  if ne ulong vext d8 7 ref_d8_lane7
    ret 9
  end
  ref_w = ulong 0
  for i ulong 16
    put wa i ushort add mul i 101 7
    put wb i ushort add mul i 53 3
    ref_w = add ref_w ulong get wa i
  end
  w1 = vload v16u16 wa 0
  w2 = vload v16u16 wb 0
  if ne vaddv w1 ref_w
    ret 10
  end
  wadd = vadd w1 w2
  wsub = vsub w1 w2
  wmul = vmul w1 w2
  wfma = vfma w1 w2 vsplat v16u16 ushort 9
  if ne ulong vext wadd 15 and add ulong get wa 15 ulong get wb 15 65535
    ret 11
  end
  if ne ulong vext wsub 0 and sub add 65536 ulong get wa 0 ulong get wb 0 65535
    ret 12
  end
  if ne ulong vext wmul 12 and mul ulong get wa 12 ulong get wb 12 65535
    ret 13
  end
  if ne ulong vext wfma 11 and add mul ulong get wa 11 ulong get wb 11 9 65535
    ret 14
  end
  ref_u = ulong 0
  for i ulong 8
    put ua i uint add mul i 1000 17
    put ub i uint add mul i 7 3
    ref_u = add ref_u ulong get ua i
  end
  u1 = vload v8u32 ua 0
  u2 = vload v8u32 ub 0
  if ne vaddv u1 ref_u
    ret 15
  end
  uadd = vadd u1 u2
  usub = vsub u1 u2
  umul = vmul u1 u2
  ufma = vfma u1 u2 vsplat v8u32 uint 5
  if ne ulong vext uadd 7 add ulong get ua 7 ulong get ub 7
    ret 16
  end
  if ne ulong vext usub 5 sub ulong get ua 5 ulong get ub 5
    ret 17
  end
  if ne ulong vext umul 6 mul ulong get ua 6 ulong get ub 6
    ret 18
  end
  if ne ulong vext ufma 4 add mul ulong get ua 4 ulong get ub 4 5
    ret 19
  end
  ret 0
end'

# 3. Positive: signed vdot16 on BOTH 128-bit (v8u16 -> v4u32) and 256-bit (v16u16 -> v8u32), incl. negative & -32768 edge cases
run_case "pos_vdot16" 0 'om2
global sa ushort 16
global sb ushort 16

fn main to int
  put sa 0 ushort 10
  put sb 0 ushort 3
  put sa 1 ushort 65534
  put sb 1 ushort 7
  put sa 2 ushort 65535
  put sb 2 ushort 65535
  put sa 3 ushort 32768
  put sb 3 ushort 2
  put sa 4 ushort 32768
  put sb 4 ushort 32768
  put sa 5 ushort 1
  put sb 5 ushort 1
  put sa 6 ushort 100
  put sb 6 ushort 65531
  put sa 7 ushort 20
  put sb 7 ushort 4
  put sa 8 ushort 65530
  put sb 8 ushort 65526
  put sa 9 ushort 32767
  put sb 9 ushort 65535
  put sa 10 ushort 123
  put sb 10 ushort 4
  put sa 11 ushort 65436
  put sb 11 ushort 2
  put sa 12 ushort 500
  put sb 12 ushort 65526
  put sa 13 ushort 1000
  put sb 13 ushort 5
  put sa 14 ushort 32768
  put sb 14 ushort 65535
  put sa 15 ushort 32768
  put sb 15 ushort 1

  a128 = vload v8u16 sa 0
  b128 = vload v8u16 sb 0
  c128 = vsplat v4u32 uint 100
  r128 = vdot16 c128 a128 b128
  if ne ulong vext r128 0 116
    ret 1
  end
  if ne ulong vext r128 1 4294901861
    ret 2
  end
  if ne ulong vext r128 2 1073741925
    ret 3
  end
  if ne ulong vext r128 3 4294966976
    ret 4
  end

  a256 = vload v16u16 sa 0
  b256 = vload v16u16 sb 0
  c256 = vsplat v8u32 uint 100
  r256 = vdot16 c256 a256 b256
  if ne ulong vext r256 0 116
    ret 5
  end
  if ne ulong vext r256 1 4294901861
    ret 6
  end
  if ne ulong vext r256 2 1073741925
    ret 7
  end
  if ne ulong vext r256 3 4294966976
    ret 8
  end
  if ne ulong vext r256 4 4294934689
    ret 9
  end
  if ne ulong vext r256 5 392
    ret 10
  end
  if ne ulong vext r256 6 100
    ret 11
  end
  if ne ulong vext r256 7 100
    ret 12
  end
  ret 0
end'

# 4. On x86linux, verify emitted ELF actually contains AVX2 + FMA3 + vzeroupper instructions
if [ "$TGT" = "x86linux" ] && command -v x86_64-linux-gnu-objdump >/dev/null 2>&1; then
  DIS="$(x86_64-linux-gnu-objdump -b binary -m i386:x86-64 -D --start-address=0x40 "$T/pos_avx2_float.bin" "$T/pos_avx2_int.bin" "$T/pos_vdot16.bin" 2>/dev/null || true)"
  for ins in vmovdqu vfmadd231ps vfmadd231pd vpmaddwd vphaddd vzeroupper; do
    if ! printf '%s\n' "$DIS" | grep -qw "$ins"; then
      echo "FAIL objdump: missing expected AVX2/FMA3 instruction $ins" >&2
      exit 1
    fi
  done
  echo "PASS objdump AVX2/FMA3 check (vmovdqu vfmadd231ps vfmadd231pd vpmaddwd vphaddd vzeroupper)"
fi

# 5. Negative: runtime OOB by 1 element on vload v8f32 MUST trap 103
run_case "neg_avx2_v8f32_oob_rt" 103 'om2
global fa f32 16
fn main to int
  idx = ulong 9
  v = vload v8f32 fa idx
  ret int vext v 0
end'

# 6. Negative: runtime OOB by 1 byte on vload v32u8 MUST trap 103
run_case "neg_avx2_v32u8_oob_rt" 103 'om2
global ba uchar 64
fn main to int
  idx = ulong 33
  v = vload v32u8 ba idx
  ret int vaddv v
end'

# 7. Negative: unsized view of 31 bytes MUST trap 103
run_case "neg_avx2_unsz_31" 103 'om2
global small uchar 31
fn rd src view uchar * to ulong
  v = vload v32u8 src 0
  ret vaddv v
end
fn main to int
  ret int rd small
end'

# 8. Negative: constant OOB on vload v8f32 MUST fail compile error 21
refuse_case "neg_avx2_vload_oob_const" 21 'om2
global fa f32 16
fn main to int
  v = vload v8f32 fa 9
  ret int vext v 0
end'

# 9. Negative: vstore into read-only view MUST fail compile error 20
refuse_case "neg_avx2_vstore_view" 20 'om2
global ba uchar 64
fn bad src view uchar * to void
  v = vsplat v32u8 uchar 1
  vstore src 0 v
end
fn main to int
  bad ba
  ret 0
end'

# 10. Negative: type mismatch (vadd v8f32 and v4f32) MUST fail compile error 7
refuse_case "neg_avx2_type_mismatch" 7 'om2
fn main to int
  a = vsplat v8f32 f32 1
  b = vsplat v4f32 f32 1
  c = vadd a b
  ret int vext c 0
end'

# 11. Negative: lane OOB (vext lane 8 on v8f32) MUST fail compile error 8
refuse_case "neg_avx2_lane_oob" 8 'om2
fn main to int
  a = vsplat v8f32 f32 1
  ret int vext a 8
end'

echo "GATE-AVX2 PASS"
