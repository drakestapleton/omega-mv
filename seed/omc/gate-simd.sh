#!/bin/sh
# Milestone A6 gate: 128-bit SIMD (AArch64 NEON + x86-64 SSE2 parity) and vectorized array fill.
# Usage: sh seed/omc/gate-simd.sh [path/to/omc] [x86linux|a64macos]
set -eu
OMC="${1:-seed/out/omc}"
TGT="${2:-}"
T="$(mktemp -d "${TMPDIR:-/tmp}/gate-simd.XXXXXX")"
trap 'rm -rf "$T"' EXIT INT TERM

HDR=""
RUN_PFX=""
if [ "$TGT" = "x86linux" ]; then
  HDR="target x86linux"
  RUN_PFX="qemu-x86_64"
elif [ "$TGT" = "a64macos" ]; then
  HDR="target a64macos"
fi

run_case() {
  name="$1"
  want="$2"
  src="$3"
  { [ -n "$HDR" ] && printf '%s\n' "$HDR"; printf '%s\n' "$src"; } > "$T/$name.om"
  "$OMC" < "$T/$name.om" > "$T/$name.bin"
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

# 1. Positive: 128-bit float vectors (v4f32, v2f64) + call-clobber preservation across BL
run_case "pos_a6_float_vec" 0 'om2
global fa f32 8
global fb f32 8
global fc f32 8
global da f64 4
global db f64 4
global dc f64 4

fn clobber x ulong to ulong
  t = new uchar 64 1
  ret add x ulong get t 0
end

fn main to int
  put fa 0 f32 1
  put fa 1 f32 2
  put fa 2 f32 3
  put fa 3 f32 4
  put fb 0 f32 10
  put fb 1 f32 20
  put fb 2 f32 30
  put fb 3 f32 40
  va = vload v4f32 fa 0
  vb = vload v4f32 fb 0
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
  if ne get fc 3 f32 44
    ret 3
  end
  if ne vext vd 2 f32 27
    ret 4
  end
  if ne vext vm 3 f32 160
    ret 5
  end
  vp = vsplat v4f32 f32 5
  vr = vadd va vp
  if ne vext vr 1 f32 7
    ret 6
  end
  put da 0 f64 1.5f64
  put da 1 f64 2.5f64
  put db 0 f64 4.0f64
  put db 1 f64 8.0f64
  xa = vload v2f64 da 0
  xb = vload v2f64 db 0
  xm = vmul xa xb
  z2 = clobber 9
  if ne z2 10
    ret 7
  end
  vstore dc 0 xm
  if ne get dc 0 f64 6.0f64
    ret 8
  end
  if ne get dc 1 f64 20.0f64
    ret 9
  end
  ret 0
end'

# 2. Positive (AArch64): vfma on v4f32 and v2f64 including dst == a and dst == b aliasing; x86 refuses with error 9
if [ "$TGT" = "x86linux" ]; then
  refuse_case "neg_a6_x86_float_vfma" 9 'om2
global fa f32 4
fn main to int
  a = vload v4f32 fa 0
  b = vsplat v4f32 f32 2
  c = vsplat v4f32 f32 1
  r = vfma a b c
  ret int vext r 0
end'
else
  run_case "pos_a6_float_vfma" 0 'om2
global fa f32 4
global da f64 2
fn main to int
  put fa 0 f32 2
  put fa 1 f32 3
  put fa 2 f32 4
  put fa 3 f32 5
  a = vload v4f32 fa 0
  b = vsplat v4f32 f32 10
  c = vsplat v4f32 f32 1
  a = vfma a b c
  if ne vext a 0 f32 21
    ret 1
  end
  if ne vext a 3 f32 51
    ret 2
  end
  b = vfma a b c
  if ne vext b 0 f32 211
    ret 3
  end
  put da 0 f64 3.0f64
  put da 1 f64 7.0f64
  x = vload v2f64 da 0
  y = vsplat v2f64 f64 4.0f64
  z = vsplat v2f64 f64 2.0f64
  x = vfma x y z
  if ne vext x 0 f64 14.0f64
    ret 4
  end
  if ne vext x 1 f64 30.0f64
    ret 5
  end
  ret 0
end'
fi

# 3. Positive: 128-bit int/byte SIMD (v16u8, v8u16, v4u32, vaddlp, vadalp, vaddwl, vaddwh, vdot8, vaddv, int vfma, unsized view/edit, fast fill, Adler-32 parity)
run_case "pos_a6_int_vec" 0 'om2
global buf uchar 4096
global wts uchar 16

fn copy_vec src view uchar * dst edit uchar * to ulong
  v = vload v16u8 src 0
  vstore dst 0 v
  ret vaddv v
end

fn main to int
  outb = new uchar 32 0
  loc = new uchar 512 7
  for i ulong 512
    if ne get loc i 7
      ret 1
    end
  end
  locu = new ulong 64 123456789
  if ne get locu 63 123456789
    ret 2
  end
  for i ulong 16
    put wts i uchar sub 16 i
  end
  for i ulong 4096
    put buf i uchar and add mul i 37 13 255
  end
  a = vload v16u8 buf 0
  w = vload v16u8 wts 0
  s8 = vaddv a
  ref8 = ulong 0
  for i ulong 16
    ref8 = add ref8 ulong get buf i
  end
  if ne s8 ref8
    ret 3
  end
  acc = vsplat v4u32 0
  acc = vdot8 acc a w
  dsum = vaddv acc
  refw = ulong 0
  for i ulong 16
    refw = add refw mul ulong get buf i sub 16 i
  end
  if ne dsum refw
    ret 4
  end
  u16a = vaddlp a
  if ne vaddv u16a ref8
    ret 5
  end
  u32a = vsplat v4u32 0
  u32a = vadalp u32a u16a
  if ne vaddv u32a ref8
    ret 6
  end
  clo = vsplat v8u16 0
  chi = vsplat v8u16 0
  clo = vaddwl clo a
  chi = vaddwh chi a
  if ne add vaddv clo vaddv chi ref8
    ret 7
  end
  m1 = vsplat v4u32 uint 3
  m2 = vsplat v4u32 uint 5
  m3 = vsplat v4u32 uint 2
  m3 = vfma m1 m2 m3
  if ne ulong vext m3 2 17
    ret 8
  end
  csum = copy_vec buf outb
  if ne csum ref8
    ret 9
  end
  if ne get outb 15 get buf 15
    ret 10
  end
  ret 0
end'

# 4. Negative: runtime vload OOB by 1 byte MUST trap 103
run_case "neg_a6_vload_oob_rt" 103 'om2
global buf uchar 64
fn main to int
  idx = ulong 49
  v = vload v16u8 buf idx
  ret int vaddv v
end'

# 5. Negative: unsized view shorter than 16 bytes MUST trap 103 (no unsigned underflow)
run_case "neg_a6_unsz_short" 103 'om2
global small uchar 15
fn rd src view uchar * to ulong
  v = vload v16u8 src 0
  ret vaddv v
end
fn main to int
  ret int rd small
end'

# 6. Negative: constant vload OOB MUST fail compile error 21
refuse_case "neg_a6_vload_oob_const" 21 'om2
global fa f32 16
fn main to int
  v = vload v4f32 fa 13
  ret int vext v 0
end'

# 7. Negative: vstore into read-only view MUST fail compile error 20
refuse_case "neg_a6_vstore_view" 20 'om2
global buf uchar 32
fn bad src view uchar * to void
  v = vsplat v16u8 uchar 1
  vstore src 0 v
end
fn main to int
  bad buf
  ret 0
end'

# 8. Negative: vadd type mismatch MUST fail compile error 7
refuse_case "neg_a6_type_mismatch" 7 'om2
fn main to int
  a = vsplat v4f32 f32 1
  b = vsplat v2f64 f64 1.0f64
  c = vadd a b
  ret int vext c 0
end'

# 9. Negative: vext out-of-range lane MUST fail compile error 8
refuse_case "neg_a6_lane_oob" 8 'om2
fn main to int
  a = vsplat v4f32 f32 1
  ret int vext a 4
end'

# 10. Negative: scalar add on vector MUST fail compile error 7
refuse_case "neg_a6_scalar_on_vec" 7 'om2
fn main to int
  a = vsplat v4u32 uint 1
  b = add a a
  ret int b
end'

echo "GATE-SIMD PASS"
