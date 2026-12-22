#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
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

# 11. F1 Positive: callee-saved Q8..Q15 preservation across calls & high-slot float arg
run_case "f1_callee_saved_fp_vec_call" 0 'om2
fn clobber x f64 to f64
  a0 = add x f64 1.0
  a1 = add a0 f64 1.0
  a2 = add a1 f64 1.0
  a3 = add a2 f64 1.0
  a4 = add a3 f64 1.0
  a5 = add a4 f64 1.0
  a6 = add a5 f64 1.0
  a7 = add a6 f64 1.0
  a8 = add a7 f64 1.0
  a9 = add a8 f64 1.0
  b0 = add a9 f64 1.0
  b1 = add b0 f64 1.0
  b2 = add b1 f64 1.0
  b3 = add b2 f64 1.0
  b4 = add b3 f64 1.0
  b5 = add b4 f64 1.0
  b6 = add b5 f64 1.0
  b7 = add b6 f64 1.0
  ret add add add a0 a5 b0 b7
end
global vv f64 4
fn main to int
  put vv 0 f64 11.0
  put vv 1 f64 22.0
  put vv 2 f64 33.0
  put vv 3 f64 44.0
  f0 = f64 1.0
  f1 = f64 2.0
  f2 = f64 3.0
  f3 = f64 4.0
  f4 = f64 5.0
  f5 = f64 6.0
  f6 = f64 7.0
  f7 = f64 8.0
  f8 = f64 9.0
  f9 = f64 10.0
  g0 = f64 11.0
  g1 = f64 12.0
  g2 = f64 13.0
  g3 = f64 14.0
  g4 = f64 15.0
  g5 = f64 16.0
  v0 = vload v2f64 vv 0
  v1 = vload v2f64 vv 2
  hi = f64 100.0
  r = clobber hi
  if ne int r 436
    ret 1
  end
  if ne int vext v0 0 11
    ret 2
  end
  if ne int vext v0 1 22
    ret 3
  end
  if ne int vext v1 0 33
    ret 4
  end
  if ne int vext v1 1 44
    ret 5
  end
  s = add add add f0 f5 g0 g5
  if ne int s 34
    ret 6
  end
  ret 0
end'

# 12. F1 Positive: for-loop affine step BCE on vload/vstore
run_case "f1_for_step_vec_bce" 0 'om2
global arr f64 1600
fn fill_row base ulong to void
  requires le base 800
  va = vsplat v2f64 f64 3.0
  p = ulong 0
  for j ulong 200
    vstore arr add base p va
    vstore arr add base add p 2 va
    p = add p 4
  end
end
fn main to int
  fill_row 800
  if ne int get arr 800 3
    ret 1
  end
  if ne int get arr 1599 3
    ret 2
  end
  ret 0
end'

# 13. F1 Negative: 1-off OOB on for-loop affine step MUST trap 103
run_case "neg_f1_for_step_oob_1" 103 'om2
global arr f64 1600
fn bad_row base ulong to void
  requires le base 800
  va = vsplat v2f64 f64 3.0
  p = ulong 0
  for j ulong 200
    vstore arr add base add p 4 va
    p = add p 4
  end
end
fn main to int
  bad_row 800
  ret 0
end'

# 14. F1 Negative: double increment in for-loop MUST NOT erase bounds check (traps 103)
run_case "neg_f1_for_double_step_oob" 103 'om2
global arr f64 1600
fn bad2 base ulong to void
  requires le base 800
  va = vsplat v2f64 f64 3.0
  p = ulong 0
  for j ulong 200
    vstore arr add base p va
    p = add p 4
    p = add p 4
  end
end
fn main to int
  bad2 800
  ret 0
end'

# 15. G3 Positive: auto-NEON 4x-unrolled f64 AXPY (both 2-line and 1-line forms, odd len 13, strict IEEE-754)
run_case "pos_g3_auto_axpy" 0 'om2
global ga f64 32
global gb f64 32
fn main to int
  for i ulong 32
    put ga i f64 add i 1
    put gb i f64 add mul i 2 1
  end
  bc = ulong 3
  bb = ulong 2
  s = f64 2.5
  for j ulong 13
    ci = add bc j
    put ga ci add get ga ci mul s get gb add bb j
  end
  if ne int get ga 2 3
    ret 1
  end
  if ne int get ga 3 16
    ret 2
  end
  if ne int get ga 15 88
    ret 3
  end
  if ne int get ga 16 17
    ret 4
  end
  for j ulong 13
    put ga add bc j add get ga add bc j mul s get gb add bb j
  end
  if ne int get ga 3 29
    ret 5
  end
  a = bitcast f64 ulong 4607182418800017409
  b = bitcast f64 ulong 4607182418800017406
  for k ulong 8
    put ga k -1.0f64
    put gb k b
  end
  z0 = ulong 0
  for k ulong 8
    ci = add z0 k
    put ga ci add get ga ci mul a get gb add z0 k
  end
  if ne bitcast ulong get ga 0 0
    ret 6
  end
  ret 0
end'

# 16. G3 Negative: aliasing same array (ga == ga) MUST stay scalar and preserve sequential recurrence
run_case "neg_g3_axpy_alias" 0 'om2
global ga f64 32
fn main to int
  for i ulong 32
    put ga i f64 1.0
  end
  bc = ulong 1
  bb = ulong 0
  s = f64 1.0
  for j ulong 12
    ci = add bc j
    put ga ci add get ga ci mul s get ga add bb j
  end
  if ne int get ga 12 13
    ret 1
  end
  ret 0
end'

# 17. G3 Negative: auto-NEON AXPY destination OOB base MUST trap 103
run_case "neg_g3_axpy_oob_c_103" 103 'om2
global ga f64 16
global gb f64 16
fn run_oob bc ulong bb ulong to void
  s = f64 2.0
  for j ulong 8
    ci = add bc j
    put ga ci add get ga ci mul s get gb add bb j
  end
end
fn main to int
  run_oob 9 0
  ret 0
end'

# 18. G3 Negative: auto-NEON AXPY source OOB base MUST trap 103
run_case "neg_g3_axpy_oob_b_103" 103 'om2
global ga f64 16
global gb f64 16
fn run_oob bc ulong bb ulong to void
  s = f64 2.0
  for j ulong 8
    ci = add bc j
    put ga ci add get ga ci mul s get gb add bb j
  end
end
fn main to int
  run_oob 0 9
  ret 0
end'

echo "GATE-SIMD PASS"
