#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gate-range.sh -- Positive and negative qualification gate for OM-2 solver-free local range propagation.
# Tests both native AArch64 and cross-compiled x86linux (qemu-x86_64) for:
#   1. rule=range-proved contract erasure receipts (om2 diag)
#   2. Safe trap erasure (for/while bounds, dominating array checks, div/shift guards, dead-then narrowing)
#   3. Strict fail-closed negative controls (1-off bounds, monotone-break mutation, INT64_MAX/MIN ovf,
#      div-by-0, INT64_MIN/-1, shift>=width, runtime pool bounds, broken requires, om2 release non-assumption)
set -eu
OMC="${1:-seed/out/omc}"
T=$(mktemp -d "${TMPDIR:-/tmp}/gate-range.XXXXXX")
trap 'rm -rf "$T"' EXIT INT TERM

run_case() {
  name="$1"
  exp="$2"
  src="$3"
  printf '%s\n' "$src" > "$T/$name.om"
  "$OMC" < "$T/$name.om" > "$T/$name.a64"
  chmod +x "$T/$name.a64"
  rc=0
  "$T/$name.a64" >/dev/null 2>&1 || rc=$?
  if [ "$rc" -ne "$exp" ]; then
    echo "FAIL $name (a64): got rc=$rc expected $exp" >&2
    exit 1
  fi
  if command -v qemu-x86_64 >/dev/null 2>&1; then
    { echo "target x86linux"; cat "$T/$name.om"; } | "$OMC" > "$T/$name.x86"
    chmod +x "$T/$name.x86"
    rc=0
    qemu-x86_64 "$T/$name.x86" >/dev/null 2>&1 || rc=$?
    if [ "$rc" -ne "$exp" ]; then
      echo "FAIL $name (x86): got rc=$rc expected $exp" >&2
      exit 1
    fi
  fi
  echo "PASS $name (rc=$exp)"
}

# 1. Positive: rule=range-proved receipt emitted on proved ensures + requires-narrowed body
cat << 'EOF' > "$T/diag_range.om"
om2 diag
fn clamp_sum x long to long
  requires ge x 0
  requires le x 100
  ensures ge result 10
  ensures le result 110
  y = add x 10
  ret y
end
fn main to int
  ret int sub clamp_sum 5 15
end
EOF
"$OMC" < "$T/diag_range.om" > "$T/diag_range.bin" 2> "$T/diag_range.err"
chmod +x "$T/diag_range.bin"
"$T/diag_range.bin"
if ! grep -q "omc-check 1 erased line=5 rule=range-proved kind=ensures" "$T/diag_range.err"; then
  echo "FAIL diag_range: missing rule=range-proved on line 5" >&2
  cat "$T/diag_range.err" >&2
  exit 1
fi
if ! grep -q "omc-check 1 erased line=6 rule=range-proved kind=ensures" "$T/diag_range.err"; then
  echo "FAIL diag_range: missing rule=range-proved on line 6" >&2
  cat "$T/diag_range.err" >&2
  exit 1
fi
echo "PASS diag_range (omc-check rule=range-proved on ensures + runtime rc=0)"

# 2. Positive: loop bounds, dead-then narrowing, div non-zero, bounded shift, dominating array check
run_case "pos_all" 0 'om2
fn work a view long * n long s long to long
  if lt n 1
    ret 0
  end
  if gt n 64
    ret 0
  end
  if lt s 0
    ret 0
  end
  if ge s 64
    ret 0
  end
  buf = new long 64 0
  i = long 0
  while lt i n
    put buf i add i 1
    i = add i 1
  end
  acc = long 0
  for j long 64
    v = get buf j
    acc = add acc shr v s
  end
  ret div acc n
end
fn main to int
  a = new long 4 1
  r = work a 10 0
  if ne r 5
    ret 1
  end
  ret 0
end'

# 3. Negative: 1-off array bound (idx == len) MUST still trap 103
run_case "neg_oob_oneoff" 103 'om2
fn f i long to long
  requires ge i 0
  requires le i 8
  a = new long 8 0
  ret get a i
end
fn main to int
  ret int f 8
end'

# 4. Negative: negative index MUST still trap 103
run_case "neg_oob_minus1" 103 'om2
fn f i long to long
  requires ge i neg long 1
  requires lt i 8
  a = new long 8 0
  ret get a i
end
fn main to int
  ret int f neg long 1
end'

# 5. Negative: signed add overflow at INT64_MAX MUST still trap 101
run_case "neg_add_ovf" 101 'om2
fn main to int
  x = long 9223372036854775807
  y = long 0
  while true bound 5
    y = add x 1
    x = y
  end
  ret int x
end'

# 6. Negative: 0 - INT64_MIN MUST still trap 101
run_case "neg_sub_min" 101 'om2
fn main to int
  mn = sub sub long 0 long 9223372036854775807 1
  z = sub long 0 mn
  ret int z
end'

# 7. Negative: non-monotone loop mutation (sub inside while) MUST NOT keep lo >= 0 -> traps 103
run_case "neg_nonmono_loop" 103 'om2
fn main to int
  a = new long 16 0
  i = long 1
  while lt i 10
    i = sub i 2
    v = get a i
    i = add i v
  end
  ret 0
end'

# 8. Negative: div by zero when range [-1, 1] includes 0 MUST trap 102
run_case "neg_div_zero" 102 'om2
fn f d long to long
  requires ge d neg long 1
  requires le d 1
  ret div long 10 d
end
fn main to int
  ret int f 0
end'

# 9. Negative: INT64_MIN / -1 when range [-1, 1] includes -1 MUST trap 101
run_case "neg_div_min_m1" 101 'om2
fn f a long d long to long
  requires ge d neg long 1
  requires le d neg long 1
  ret div a d
end
fn main to int
  mn = sub sub long 0 long 9223372036854775807 1
  ret int f mn neg long 1
end'

# 10. Negative: shift amount == 64 when range is [0, 64] MUST trap 107
run_case "neg_shift_64" 107 'om2
fn f s long to long
  requires ge s 0
  requires le s 64
  ret shl long 1 s
end
fn main to int
  ret int f 64
end'

# 11. Negative: broken requires MUST still trap 109
run_case "neg_req_trap" 109 'om2
fn f x long to long
  requires ge x 10
  ret x
end
fn main to int
  ret int f 9
end'

# 12. Negative: om2 release erases requires by policy, so it MUST NOT assume requires to erase bounds trap 103
run_case "neg_release_no_assume" 103 'om2 release
fn f i long to long
  requires ge i 0
  requires lt i 8
  a = new long 8 0
  ret get a i
end
fn main to int
  ret int f neg long 1
end'

# 13. Negative: runtime pool bounds MUST NEVER be erased (traps 103)
run_case "neg_pool_bounds" 103 'om2
global P long *
fn main to int
  r = enlarge P 4
  if ne r 0
    ret 1
  end
  i = long 4
  ret int get P i
end'

# 14. Positive: while +4 stride on exact multiple (64) allows i+3 in bounds without trap
run_case "pos_stride_4" 0 'om2
fn main to int
  a = new ulong 64 1
  i = ulong 0
  s = ulong 0
  while lt i 64 bound 64
    s = add s add get a i add get a add i 1 add get a add i 2 get a add i 3
    i = add i 4
  end
  if ne s 64
    ret 1
  end
  ret 0
end'

# 15. Negative: while +4 stride on non-multiple (63) MUST NOT erase i+3 bounds check -> traps 103
run_case "neg_stride_4_oob" 103 'om2
fn main to int
  a = new ulong 63 1
  i = ulong 0
  s = ulong 0
  while lt i 63 bound 64
    s = add s get a add i 3
    i = add i 4
  end
  ret int s
end'

# 16. Positive: AArch64/x86 fast const div/rem (d=1,p2,3,7,10,31,65521,1000000007) exact parity vs variable div/rem
run_case "pos_fast_div_rem" 0 'om2
fn chk_u x ulong d ulong q ulong r ulong to ulong
  vq = div x d
  vr = rem x d
  if or ne q vq ne r vr
    ret 1
  end
  ret 0
end
fn chk_s x long d long q long r long to ulong
  vq = div x d
  vr = rem x d
  if or ne q vq ne r vr
    ret 1
  end
  ret 0
end
fn test_u x ulong to ulong
  e = ulong 0
  e = add e chk_u x 1 div x 1 rem x 1
  e = add e chk_u x 2 div x 2 rem x 2
  e = add e chk_u x 3 div x 3 rem x 3
  e = add e chk_u x 4 div x 4 rem x 4
  e = add e chk_u x 7 div x 7 rem x 7
  e = add e chk_u x 10 div x 10 rem x 10
  e = add e chk_u x 31 div x 31 rem x 31
  e = add e chk_u x 65521 div x 65521 rem x 65521
  e = add e chk_u x 65536 div x 65536 rem x 65536
  e = add e chk_u x 1000000007 div x 1000000007 rem x 1000000007
  ret e
end
fn test_s x long to ulong
  e = ulong 0
  e = add e chk_s x 1 div x 1 rem x 1
  e = add e chk_s x 2 div x 2 rem x 2
  e = add e chk_s x 3 div x 3 rem x 3
  e = add e chk_s x 4 div x 4 rem x 4
  e = add e chk_s x 7 div x 7 rem x 7
  e = add e chk_s x 10 div x 10 rem x 10
  e = add e chk_s x 31 div x 31 rem x 31
  e = add e chk_s x 65521 div x 65521 rem x 65521
  e = add e chk_s x 65536 div x 65536 rem x 65536
  e = add e chk_s x 1000000007 div x 1000000007 rem x 1000000007
  ret e
end
fn main to int
  e = ulong 0
  e = add e test_u 0
  e = add e test_u 1
  e = add e test_u 30
  e = add e test_u 31
  e = add e test_u 65520
  e = add e test_u 65521
  e = add e test_u 9223372036854775807
  e = add e test_u 9223372036854775808
  e = add e test_u 18446744073709551615
  e = add e test_s 0
  e = add e test_s 1
  e = add e test_s neg long 1
  e = add e test_s neg long 31
  e = add e test_s neg long 65522
  e = add e test_s 9223372036854775807
  mn = sub sub long 0 long 9223372036854775807 1
  e = add e test_s mn
  if ne e 0
    ret 1
  end
  ret 0
end'

# 17. Negative: bounded rem at exact 2*d MUST NOT emit single-sub CSEL -> 20 % 10 == 0
run_case "neg_bounded_rem_2d" 0 'om2
fn f a long to long
  requires ge a 0
  requires le a 20
  ret rem a 10
end
fn g a long n long to long
  requires gt n 0
  requires ge a 0
  requires lt a n
  s = add a a
  ret rem s n
end
fn main to int
  if ne f 20 0
    ret 1
  end
  if ne f 19 9
    ret 2
  end
  if ne g 7 10 4
    ret 3
  end
  if ne g 4 10 8
    ret 4
  end
  ret 0
end'

# 18. Positive: bounded signed mul erases overflow trap and preserves non-negativity
run_case "pos_mul_noovf" 0 'om2
fn f x long y long to long
  requires ge x 0
  requires le x 1000000
  requires ge y 0
  requires le y 1000000
  ensures ge result 0
  ret mul x y
end
fn main to int
  if ne f 12345 6789 83810205
    ret 1
  end
  ret 0
end'

# 19. Negative: signed mul overflow (INT64_MAX * 2) MUST still trap 101
run_case "neg_mul_ovf" 101 'om2
fn f x long to long
  requires ge x 0
  ret mul x 2
end
fn main to int
  ret int f 9223372036854775807
end'

# 20. Positive: while bound erasure on exact iteration count + callee-saved preservation across calls
run_case "pos_a2_cs_wbnd" 0 'om2
global gbuf uchar 65536
fn leaf x ulong to ulong
  ret add x 7
end
fn work n ulong to ulong
  a0 = add n 1
  a1 = add n 2
  a2 = add n 3
  a3 = add n 4
  a4 = add n 5
  a5 = add n 6
  a6 = add n 7
  a7 = add n 8
  a8 = add n 9
  a9 = add n 10
  a10 = add n 11
  a11 = add n 12
  a12 = add n 13
  a13 = add n 14
  a14 = add n 15
  a15 = add n 16
  a16 = add n 17
  a17 = add n 18
  c = leaf a17
  s = add a0 add a1 add a2 add a3 add a4 add a5 add a6 add a7 a8
  s = add s add a9 add a10 add a11 add a12 add a13 add a14 add a15 add a16 add a17 c
  ret s
end
fn main to int
  i = ulong 0
  while lt i 65536 bound 16384
    put gbuf i 1
    i = add i 4
  end
  if ne work 10 386
    ret 1
  end
  ret 0
end'

# 21. Negative: while bound 1 below exact iteration count (16383 < 16384) MUST still trap 104
run_case "neg_a2_wbnd_104" 104 'om2
fn main to int
  i = ulong 0
  s = ulong 0
  while lt i 65536 bound 16383
    s = add s 1
    i = add i 4
  end
  ret int s
end'

# 22. Negative: for bound 1024 on array of size 512 MUST still trap 103 at j=512
run_case "neg_a2_for_bnd_oob" 103 'om2
global small ulong 512
fn run n ulong to ulong
  s = ulong 0
  for j ulong n bound 1024
    s = add s get small j
  end
  ret s
end
fn main to int
  ret int run 600
end'

# 23. Positive: A3 auto-inlined leaf with contracts specializes constants & propagates ranges
run_case "pos_a3_auto_inline" 0 'om2
fn advance i long stride long n long to long
  requires ge i 0
  requires lt i n
  requires ge stride 0
  requires lt stride n
  requires le n 1000000
  ensures ge result 0
  ensures lt result n
  ret rem add i stride n
end
fn stepv idx long acc long to long
  requires ge idx 0
  requires lt idx 1009
  requires ge acc 0
  requires lt acc 1000000007
  ensures ge result 0
  ensures lt result 1000000007
  mix = rem add mul idx 2654435761 17 65536
  ret rem add add acc mix rem idx 31 1000000007
end
fn main to int
  idx = long 0
  acc = long 0
  for it ulong 1000
    nidx = advance idx 32 1009
    acc = stepv idx acc
    idx = nidx
  end
  if ne acc 32863635
    ret 1
  end
  ret 0
end'

# 24. Negative: A3 auto-inlined leaf with violated requires MUST still trap 109 (runtime & const)
run_case "neg_a3_inl_req_trap" 109 'om2
fn chk x long n long to long
  requires ge x 0
  requires lt x n
  ret add x 1
end
fn main to int
  a = long 10
  b = long 10
  ret int chk a b
end'

# 25. Negative: A3 auto-inlined leaf with violated ensures MUST still trap 110
run_case "neg_a3_inl_ens_trap" 110 'om2
fn bad x long to long
  ensures ge result 100
  ret add x 1
end
fn main to int
  a = long 5
  ret int bad a
end'

# 26. Negative: A3 multi-ret auto-inlined leaf MUST NOT falsely assume single-branch range (traps 103)
run_case "neg_a3_multiret_oob" 103 'om2
fn pick x long to long
  if eq x 0
    ret 0
  end
  ret 10
end
fn main to int
  arr = new long 8 0
  v = pick 1
  ret int get arr v
end'

# 27. Positive: A4 portable clz/ctz (0, 1, 2^63, UINT64_MAX, mid bits, constant fold, and [0,64] range prop)
run_case "pos_a4_clz_ctz" 0 'om2
fn f_clz x ulong to ulong inline
  ret clz x
end
fn f_ctz x ulong to ulong inline
  ret ctz x
end
fn main to int
  if ne f_clz 0 64
    ret 1
  end
  if ne f_ctz 0 64
    ret 2
  end
  if ne f_clz 1 63
    ret 3
  end
  if ne f_ctz 1 0
    ret 4
  end
  if ne f_clz 9223372036854775808 0
    ret 5
  end
  if ne f_ctz 9223372036854775808 63
    ret 6
  end
  if ne f_clz 18446744073709551615 0
    ret 7
  end
  if ne f_ctz 18446744073709551615 0
    ret 8
  end
  v = ulong 0
  if ne clz v 64
    ret 9
  end
  if ne ctz v 64
    ret 10
  end
  v = ulong 4096
  if ne clz v 51
    ret 11
  end
  if ne ctz v 12
    ret 12
  end
  v = ulong 9223372036854775808
  if ne clz v 0
    ret 13
  end
  if ne ctz v 63
    ret 14
  end
  lut = new ulong 65 7
  c = clz v
  if ne get lut c 7
    ret 15
  end
  ret 0
end'

# 28. Negative: clz/ctz range [0, 64] on 64-element array MUST still trap 103 when x == 0 (clz 0 == 64)
run_case "neg_a4_clz_oob" 103 'om2
fn main to int
  lut = new ulong 64 0
  v = ulong 0
  ret int get lut clz v
end'

# 29. Negative: clz on signed long MUST be refused at compile time with error 7
cat << 'EOF' > "$T/neg_clz_type.om"
om2
fn main to int
  x = long 5
  ret int clz x
end
EOF
rc=0
"$OMC" < "$T/neg_clz_type.om" > "$T/neg_clz_type.bin" 2>/dev/null || rc=$?
if [ "$rc" -ne 7 ]; then
  echo "FAIL neg_a4_clz_type: got rc=$rc expected 7" >&2
  exit 1
fi
echo "PASS neg_a4_clz_type (compile error 7)"

# 30. Positive: A5 CCMP chained-and (signed+unsigned all 10 ops), branchless CSINC/CSEL, and for-bound erasure
run_case "pos_a5_ccmp_csel" 0 'om2
fn f_fbnd n ulong to ulong
  requires le n 16
  s = ulong 0
  for i ulong n bound 16
    s = add s i
  end
  ret s
end
fn main to int
  a = ulong 5
  b = ulong 10
  c = ulong 10
  x = ulong 0
  if and ne a b and ge b a le b c
    x = add x 1
  end
  if ne x 1
    ret 1
  end
  if and eq b c and gt b a lt a b
    x = add x 1
  end
  if ne x 2
    ret 2
  end
  if and eq b c and lt b a ge c a
    x = add x 1
  end
  if ne x 2
    ret 3
  end
  if lt a b
    x = sub x 1
  end
  if ne x 1
    ret 4
  end
  if gt a b
    x = ulong 99
  end
  if ne x 1
    ret 5
  end
  if le a b
    x = b
  end
  if ne x 10
    ret 6
  end
  sa = long -5
  sb = long 3
  sc = long -5
  sx = ulong 0
  if and lt sa sb and le sa sc and gt sb sa ge sb sc
    sx = add sx 1
  end
  if ne sx 1
    ret 7
  end
  if and eq sa sc and ne sa sb lt sb sa
    sx = add sx 1
  end
  if ne sx 1
    ret 8
  end
  if ne f_fbnd 16 120
    ret 10
  end
  ret 0
end'

# 31. Negative: A5 strict-and with trapping RHS MUST fall back from CCMP and trap 102 even when LHS is false
run_case "neg_a5_and_trap_div0" 102 'om2
fn main to int
  d = ulong 0
  if and ne d 0 eq div 10 d 2
    ret 1
  end
  ret 0
end'

# 32. Negative: A5 signed long add in single-assign if MUST NOT become non-trapping CSINC (traps 101)
run_case "neg_a5_signed_ovf" 101 'om2
fn main to int
  a = ulong 1
  b = ulong 2
  x = long 9223372036854775807
  if lt a b
    x = add x 1
  end
  ret int x
end'

# 33. Negative: A5 for-bound without proven bound MUST still trap 104
run_case "neg_a5_for_bound" 104 'om2
fn main to int
  n = ulong 10
  s = ulong 0
  for i ulong n bound 8
    s = add s i
  end
  ret int s
end'

# 34. Negative: A5 for-bound guarded by requires MUST trap 109 on contract violation
run_case "neg_a5_for_req_fail" 109 'om2
fn f_fbnd n ulong to ulong
  requires le n 8
  s = ulong 0
  for i ulong n bound 8
    s = add s i
  end
  ret s
end
fn main to int
  ret int f_fbnd 9
end'

# 35. Positive: A7 rg_nz div-zero erasure, shr geometric bound erasure, AND imm, rotated while (w/ break+continue), for-limit hoist, and single-loop constant-arg specialization
run_case "pos_a7_loop_opt" 0 'om2
fn mp base ulong exp ulong m ulong to ulong
  requires gt m 0
  requires lt base m
  acc = ulong 1
  while gt exp 0 bound 64
    if eq and exp 1 1
      acc = rem mul acc base m
    end
    base = rem mul base base m
    exp = shr exp 1
  end
  ret acc
end

fn main to int
  b = ulong 7
  e = ulong 13
  r = mp b e 1000000007
  if ne b 7
    ret 1
  end
  if ne e 13
    ret 2
  end
  if ne r 889009735
    ret 3
  end
  x = ulong 9223372036854775808
  cnt = ulong 0
  while gt x 0 bound 64
    cnt = add cnt 1
    x = shr x 1
  end
  if ne cnt 64
    ret 4
  end
  y = ulong 18446744073709551615
  c2 = ulong 0
  while ne y 0 bound 32
    c2 = add c2 1
    y = shr y 2
  end
  if ne c2 32
    ret 5
  end
  k = ulong 0
  s = ulong 0
  while lt k 10 bound 20
    k = add k 1
    if eq and k 1 0
      continue
    end
    if eq k 9
      break
    end
    s = add s k
  end
  if ne s 16
    ret 6
  end
  t = ulong 0
  for i ulong 5000
    t = add t and i 7
  end
  if ne t 17500
    ret 7
  end
  d = ulong 18446744073709551615
  if gt d 0
    if ne div d d 1
      ret 8
    end
  end
  ret 0
end'

# 36. Negative: A7 shr geometric bound 63 on 2^63 (needs 64 passes) MUST trap 104
run_case "neg_a7_shr_bound_63" 104 'om2
fn main to int
  x = ulong 9223372036854775808
  while gt x 0 bound 63
    x = shr x 1
  end
  ret 0
end'

# 37. Negative: A7 shr inside conditional if (dep > 1) MUST NOT erase loop bound (traps 104)
run_case "neg_a7_shr_in_if" 104 'om2
fn main to int
  x = ulong 1
  c = ulong 0
  while gt x 0 bound 64
    if eq c 1
      x = shr x 1
    end
  end
  ret 0
end'

# 38. Negative: A7 rg_nz on ulong gt 0 MUST NOT falsely assume < 2^63 (long cast traps 105)
run_case "neg_a7_nz_cast_trap" 105 'om2
fn main to int
  x = ulong 18446744073709551615
  if gt x 0
    z = long x
    ret int z
  end
  ret 0
end'

# 39. Negative: A7 specialized single-loop function MUST still trap 109 on requires violation
run_case "neg_a7_spec_req_trap" 109 'om2
fn mp base ulong exp ulong m ulong to ulong
  requires gt m 0
  acc = ulong 1
  while gt exp 0 bound 64
    acc = rem mul acc base m
    exp = shr exp 1
  end
  ret acc
end
fn main to int
  ret int mp 2 3 0
end'

# 40. F2 Positive: direct self-tail-call elimination (gcd + param swap + deep depth on a64)
run_case "pos_f2_tco" 0 'om2
fn gcd a ulong b ulong to ulong
  if eq b 0
    ret a
  end
  ret gcd b rem a b
end
fn sum_down n ulong acc ulong to ulong
  if eq n 0
    ret acc
  end
  ret sum_down sub n 1 add acc 1
end
fn swap_rec n ulong a ulong b ulong to ulong
  if eq n 0
    ret a
  end
  ret swap_rec sub n 1 b a
end
fn main to int
  if ne gcd 1071 462 21
    ret 1
  end
  if ne sum_down 200 0 200
    ret 2
  end
  if ne swap_rec 101 11 22 22
    ret 3
  end
  ret 0
end'

# 40b. F2 Positive (AArch64): 2M tail-call depth proves O(1) stack TCO (would trap 106 without TCO)
cat << 'EOF' > "$T/pos_f2_tco_deep.om"
om2
fn sum_down n ulong acc ulong to ulong
  if eq n 0
    ret acc
  end
  ret sum_down sub n 1 add acc 1
end
fn main to int
  if ne sum_down 2000000 0 2000000
    ret 1
  end
  ret 0
end
EOF
"$OMC" < "$T/pos_f2_tco_deep.om" > "$T/pos_f2_tco_deep.bin"
chmod +x "$T/pos_f2_tco_deep.bin"
rc=0
"$T/pos_f2_tco_deep.bin" || rc=$?
if [ "$rc" -ne 0 ]; then
  echo "FAIL pos_f2_tco_deep (a64): got rc=$rc expected 0" >&2
  exit 1
fi
echo "PASS pos_f2_tco_deep (a64 2M tail calls, rc=0)"

# 41. F2 Positive: associative-accumulator binary self-recursion (ulong, signed long incl negative, const base)
run_case "pos_f2_arec" 0 'om2
fn fib_u n ulong to ulong
  if lt n 2
    ret n
  end
  ret add fib_u sub n 1 fib_u sub n 2
end
fn fib_s n long to long
  if lt n 2
    ret n
  end
  ret add fib_s sub n 1 fib_s sub n 2
end
fn ways n ulong to ulong
  if lt n 2
    ret 1
  end
  ret add ways sub n 1 ways sub n 2
end
fn main to int
  if ne fib_u 0 0
    ret 1
  end
  if ne fib_u 1 1
    ret 2
  end
  if ne fib_u 20 6765
    ret 3
  end
  if ne fib_s 20 6765
    ret 4
  end
  if ne fib_s neg long 5 neg long 5
    ret 5
  end
  if ne ways 10 89
    ret 6
  end
  ret 0
end'

# 42. F2 Negative: associative-accumulator self-recursion MUST preserve signed long overflow trap 101
run_case "neg_f2_arec_ovf_101" 101 'om2
fn ovf_rec n long to long
  if lt n 2
    ret 5000000000000000000
  end
  ret add ovf_rec sub n 1 ovf_rec sub n 2
end
fn main to int
  ret int ovf_rec 4
end'

# 43. F2 Negative: associative-accumulator self-recursion MUST preserve stack-floor trap 106
run_case "neg_f2_arec_stk_106" 106 'om2
fn deep n ulong to ulong
  if lt n 1
    ret 0
  end
  ret add deep sub n 1 deep sub n 1
end
fn main to int
  ret int deep 300000
end'

# 44. F3 Positive: hoisted global * pool (base, len) + enlarge postcondition BCE + variable-step while bound
run_case "pos_f3_pool_hoist_bce" 0 'om2
global gp uchar *
fn main to int
  n = ulong 1000
  er = enlarge gp 1001
  if ne er 0
    ret 1
  end
  i = ulong 2
  while le i 10 bound 10
    j = mul i i
    while le j n bound 501
      put gp j 1
      j = add j i
    end
    i = add i 1
  end
  c = ulong 0
  for k ulong 1001
    if eq get gp k 1
      c = add c 1
    end
  end
  if eq c 0
    ret 2
  end
  ret 0
end'

# 45. F3 Negative: loop containing enlarge MUST NOT hoist stale (base, len)
run_case "neg_f3_enlarge_in_loop" 0 'om2
global gp uchar *
fn main to int
  er = enlarge gp 16
  if ne er 0
    ret 1
  end
  sz = ulong 16
  for step ulong 4
    sz = mul sz 4
    er2 = enlarge gp sz
    if ne er2 0
      ret 2
    end
    put gp sub sz 1 uchar 7
  end
  if ne get gp 4095 7
    ret 3
  end
  ret 0
end'

# 46. F3 Negative: 1-off OOB after checked enlarge MUST still trap 103
run_case "neg_f3_enlarge_oob_103" 103 'om2
global gp uchar *
fn main to int
  n = ulong 100
  er = enlarge gp 100
  if ne er 0
    ret 1
  end
  j = ulong 0
  while le j n bound 101
    put gp j 1
    j = add j 1
  end
  ret 0
end'

# 47. F3 Negative: overwriting er = 0 without checking MUST NOT promote en_ok (traps 103)
run_case "neg_f3_er_overwrite_103" 103 'om2
global gp uchar *
fn main to int
  er = enlarge gp 100
  er = long 0
  if ne er 0
    ret 1
  end
  put gp 100 1
  ret 0
end'

# 48. F3 Negative: variable-step while with step == 0 MUST NOT erase bound (traps 104)
run_case "neg_f3_varstep_zero_104" 104 'om2
fn main to int
  step = ulong 0
  j = ulong 0
  while le j 10 bound 5
    j = add j step
  end
  ret 0
end'

# 49. F4 Positive: dense jump-table dispatch (5-case + default, signed negative -> default, no-default, nested if, while true + break)
run_case "pos_f4_jump_table" 0 'om2
fn sw_u x ulong to ulong
  r = ulong 0
  if eq x 0
    r = ulong 10
  else
    if eq x 1
      r = ulong 20
    else
      if eq x 2
        if gt x 1
          r = ulong 30
        else
          r = ulong 999
        end
      else
        if eq x 3
          r = ulong 40
        else
          if eq x 4
            r = ulong 50
          else
            r = ulong 99
          end
        end
      end
    end
  end
  ret r
end
fn sw_s x long to long
  if eq x 0
    ret 1
  else
    if eq x 1
      ret 2
    else
      if eq x 2
        ret 3
      else
        ret 77
      end
    end
  end
end
fn sw_nodef x ulong to ulong
  r = ulong 5
  if eq x 0
    r = ulong 11
  else
    if eq x 1
      r = ulong 22
    else
      if eq x 2
        r = ulong 33
      end
    end
  end
  ret r
end
fn main to int
  if ne add add add add sw_u 0 sw_u 1 sw_u 2 sw_u 3 sw_u 4 150
    ret 1
  end
  if ne sw_u 5 99
    ret 2
  end
  if ne sw_u 999999 99
    ret 3
  end
  if ne sw_s neg long 1 77
    ret 4
  end
  if ne sw_s 2 3
    ret 5
  end
  if ne add sw_nodef 2 sw_nodef 9 38
    ret 6
  end
  i = ulong 0
  s = ulong 0
  while true bound 20
    if eq i 5
      break
    end
    s = add s sw_u i
    i = add i 1
  end
  if ne s 150
    ret 7
  end
  ret 0
end'

# 50. F4 Negative: out-of-range / negative signed index into jump table MUST hit default trap 103
run_case "neg_f4_jtab_neg_default" 103 'om2
fn f x long to int
  if eq x 0
    ret 0
  else
    if eq x 1
      ret 1
    else
      if eq x 2
        ret 2
      else
        trap 3
      end
    end
  end
end
fn main to int
  ret f neg long 1
end'

# 51. F4 Negative: while true with zero-branch cond MUST still enforce bound (traps 104)
run_case "neg_f4_while_true_104" 104 'om2
fn main to int
  x = ulong 0
  while true bound 5
    x = add x 1
  end
  ret int x
end'

# 52. G1 Positive: shrink-wrapped early leaf exit with cs_n > 0 preserves caller X19..X26 across fast & slow paths
run_case "pos_g1_shrinkwrap" 0 'om2
fn swp_rec n ulong to ulong
  if le n 1
    ret add n 10
  end
  v0 = add n 1
  v1 = add v0 2
  v2 = add v1 3
  v3 = add v2 4
  v4 = add v3 5
  v5 = add v4 6
  v6 = add v5 7
  v7 = add v6 8
  v8 = add v7 9
  v9 = add v8 10
  v10 = add v9 11
  v11 = add v10 12
  v12 = add v11 13
  v13 = add v12 14
  v14 = add v13 15
  v15 = add v14 16
  v16 = add v15 17
  v17 = add v16 18
  subr = swp_rec sub n 1
  ret add subr sub v17 v0
end
fn main to int
  c0 = ulong 101
  c1 = ulong 202
  c2 = ulong 303
  c3 = ulong 404
  c4 = ulong 505
  c5 = ulong 606
  c6 = ulong 707
  c7 = ulong 808
  c8 = ulong 909
  c9 = ulong 1010
  c10 = ulong 1111
  c11 = ulong 1212
  c12 = ulong 1313
  c13 = ulong 1414
  c14 = ulong 1515
  c15 = ulong 1616
  c16 = ulong 1717
  c17 = ulong 1818
  a = swp_rec 0
  b = swp_rec 1
  c = swp_rec 4
  if ne a 10
    ret 1
  end
  if ne b 11
    ret 2
  end
  if ne c 521
    ret 3
  end
  chk = add add add add c0 c1 c2 c3 add add add add c4 c5 c6 c7 add add add add c8 c9 c10 c11 add add add add c12 c13 c14 c15 add c16 c17
  if ne chk 17271
    ret 4
  end
  ret 0
end'

# 53. G1 Positive: register-direct call args with swapped/overlapping slots (sv_clob fallback) + float arg
run_case "pos_g1_call_swap" 0 'om2
fn mix4 a ulong b ulong c ulong d ulong to ulong
  ret add add mul a 1000 mul b 100 add mul c 10 d
end
fn fmix x f64 y ulong to ulong
  ret add ulong x y
end
fn main to int
  a = ulong 1
  b = ulong 2
  c = ulong 3
  d = ulong 4
  r1 = mix4 d c b a
  if ne r1 4321
    ret 1
  end
  r2 = mix4 b a d c
  if ne r2 2143
    ret 2
  end
  r3 = mix4 a b c d
  if ne r3 1234
    ret 3
  end
  fx = f64 42.0
  r4 = fmix fx 7
  if ne r4 49
    ret 4
  end
  ret 0
end'

# 54. G1 Negative: shrink-wrapped recursive fn without base hit MUST still trap 106 on stack overflow
run_case "neg_g1_swp_stk_106" 106 'om2
fn boom n ulong to ulong
  if eq n 0
    ret 0
  end
  v0 = add n 1
  v1 = add v0 1
  v2 = add v1 1
  v3 = add v2 1
  v4 = add v3 1
  v5 = add v4 1
  v6 = add v5 1
  v7 = add v6 1
  v8 = add v7 1
  v9 = add v8 1
  v10 = add v9 1
  v11 = add v10 1
  v12 = add v11 1
  v13 = add v12 1
  v14 = add v13 1
  v15 = add v14 1
  v16 = add v15 1
  v17 = add v16 1
  ret add boom add n 1 sub v17 v0
end
fn main to int
  ret int boom 1
end'

# 55. G2 Positive: replicated per-case BR X16 dispatch inside while true hits all 4 cases + default exit
run_case "pos_g2_rep_dispatch" 0 'om2
global g2_op uchar 8
fn run_g2 to ulong
  ip = ulong 0
  acc = ulong 1
  while true bound 50
    op = get g2_op ip
    if eq op 0
      acc = add acc 3
      ip = add ip 1
    else
      if eq op 1
        acc = mul acc 2
        ip = add ip 1
      else
        if eq op 2
          acc = xor acc 7
          ip = add ip 1
        else
          if eq op 3
            acc = add acc 11
            ip = add ip 1
          else
            ret acc
          end
        end
      end
    end
  end
  ret 0
end
fn main to int
  put g2_op 0 0
  put g2_op 1 1
  put g2_op 2 2
  put g2_op 3 3
  put g2_op 4 9
  r = run_g2
  if ne r 26
    ret 1
  end
  ret 0
end'

# 56. G2 Negative: replicated per-case BR X16 dispatch MUST still enforce while true bound (trap 104)
run_case "neg_g2_rep_bound_104" 104 'om2
global g2_loop uchar 4
fn main to int
  put g2_loop 0 0
  put g2_loop 1 1
  put g2_loop 2 2
  put g2_loop 3 3
  ip = ulong 0
  while true bound 12
    op = get g2_loop ip
    if eq op 0
      ip = ulong 1
    else
      if eq op 1
        ip = ulong 2
      else
        if eq op 2
          ip = ulong 3
        else
          if eq op 3
            ip = ulong 0
          else
            ret 0
          end
        end
      end
    end
  end
  ret 0
end'

# 57. H1 Positive: range-proved narrowing cast erasure, pow2 mul -> LSL, rg_umulok BCE, inline caller-range preservation, and loop-local register recycling
run_case "pos_h1_cast_mul_inl" 0 'om2
global h1_buf uchar 256
fn h1_mix x ulong to ulong inline
  z = mul xor x shr x 13 0x9e3779b97f4a7c15
  ret xor z shr z 17
end
fn main to int
  acc = ulong 0
  for wi ulong 31
    v = h1_mix add wi 1
    bo = mul wi 8
    put h1_buf bo uchar and v 255
    put h1_buf add bo 7 uchar and shr v 56 255
    t1 = and v 15
    t2 = add t1 3
    t3 = mul 256 t2
    acc = add acc add t3 ulong get h1_buf bo
  end
  if eq acc 0
    ret 1
  end
  ret 0
end'

# A rotate can reuse a register, but its old numeric range no longer applies.
run_case "rotr_narrow" 105 'om2
fn main to int
ret int rotr uint 3 1
end'

run_case "rotl_narrow" 105 'om2
fn main to int
ret int rotl uint 1073741824 1
end'

run_case "rotate_ok" 3 'om2
fn main to int
ret int rotr uint 6 1
end'

run_case "rotate_count" 107 'om2
fn main to int
ret int rotr uint 6 32
end'

# 58. H1 Negative: out-of-range narrowing cast MUST still trap 105
run_case "neg_h1_cast_105" 105 'om2
fn main to int
  x = ulong 256
  b = uchar x
  ret int b
end'

# 59. H1 Negative: ulong pow2 mul bounds MUST still trap 103 when index reaches len
run_case "neg_h1_mul_oob_103" 103 'om2
global h1_arr uchar 256
fn main to int
  for wi ulong 33
    bo = mul wi 8
    put h1_arr bo 1
  end
  ret 0
end'

# 60. H1 Negative: signed long pow2 mul overflow MUST still trap 101
run_case "neg_h1_signed_mul_101" 101 'om2
fn main to int
  x = long 4611686018427387904
  y = mul x 2
  ret int and ulong y 1
end'

# 61. H2 Positive: nested if/else-if CSEL (all 4 truth-table cases), if/else CSEL, ORN/BIC, shifted-reg EOR/ADD/SUB, ORR/EOR imm, and MSB CMP shortcut
run_case "pos_h2_csel_alu_peep" 0 'om2
fn h2_step ph ulong mh ulong sc ulong to ulong
  if ne and shr ph 63 1 0
    sc = add sc 1
  else
    if ne and shr mh 63 1 0
      sc = sub sc 1
    end
  end
  ret sc
end
fn h2_else a ulong b ulong x ulong y ulong to ulong
  r = x
  if lt a b
    r = add r y
  else
    r = xor r y
  end
  ret r
end
fn main to int
  msb = ulong 9223372036854775808
  if ne h2_step msb msb 64 65
    ret 1
  end
  if ne h2_step msb 0 64 65
    ret 2
  end
  if ne h2_step 0 msb 64 63
    ret 3
  end
  if ne h2_step 0 0 64 64
    ret 4
  end
  if ne h2_else 1 2 10 5 15
    ret 5
  end
  if ne h2_else 2 1 10 5 15
    ret 6
  end
  if ne h2_else 2 1 10 3 9
    ret 7
  end
  a = ulong 0x123456789abcdef0
  b = ulong 0x0fedcba987654321
  if ne or a not b or a xor b 18446744073709551615
    ret 8
  end
  if ne and a not b and a xor b 18446744073709551615
    ret 9
  end
  u1 = uint 0x12345678
  u2 = uint 0x9abcdef0
  if ne and not u1 u2 and xor u1 4294967295 u2
    ret 10
  end
  c = xor xor shl a 5 a shr b 4
  d = sub add a shr b 2 shl and b 255 3
  if or eq c 0 eq d 0
    ret 11
  end
  if ne or shl a 1 1 add shl a 1 1
    ret 12
  end
  ret 0
end'

# 62. H2 Negative: else-if with trapping div-by-zero in c2 MUST NOT speculate when c1 is true, and MUST trap 102 when c1 is false
run_case "neg_h2_elseif_div0_102" 102 'om2
fn main to int
  sc = ulong 10
  d = ulong 0
  if eq d 1
    sc = add sc 1
  else
    if eq div 10 d 0
      sc = sub sc 1
    end
  end
  ret int sc
end'

# 63. H2 Negative: else-if with variable shift >= 64 in c2 MUST refuse branchless and trap 107 when c1 is false
run_case "neg_h2_elseif_sh107" 107 'om2
fn main to int
  sc = ulong 10
  s = ulong 64
  if eq s 0
    sc = add sc 1
  else
    if ne shr sc s 0
      sc = sub sc 1
    end
  end
  ret int sc
end'

# 64. H3 Positive: guarded-break replicated dispatch + fn_inl==3 const-fold + wlmark rotated while + STRB mask + lc_hoist + recl_rw
run_case "pos_h3_vm_rep_lc_recl" 0 'om2
global h3_raw uchar 64
global h3_op uchar 16
global h3_im uchar 16

fn h3_mix x ulong to ulong inline
  z = mul xor x shr x 30 ulong 0xbf58476d1ce4e5b9
  z = mul xor z shr z 27 ulong 0x94d049bb133111eb
  ret xor z shr z 31
end

fn h3_bits bp ulong nb ulong to ulong inline
  b = shr bp 3
  o = and bp 7
  w = or or ulong get h3_raw b shl ulong get h3_raw add b 1 8 shl ulong get h3_raw add b 2 16
  ret and shr w o sub shl ulong 1 nb 1
end

fn h3_vm n ulong to ulong
  pc = ulong 0
  acc = ulong 7
  steps = ulong 0
  while true bound 64
    if ge steps n
      break
    end
    steps = add steps 1
    op = ulong get h3_op and pc 15
    im = ulong get h3_im and pc 15
    pc = add pc 1
    if eq op 0
      acc = add acc im
    else
      if eq op 1
        acc = xor acc im
      else
        if eq op 2
          acc = add acc mul im 3
        else
          if eq op 3
            break
          end
        end
      end
    end
  end
  ret acc
end

fn main to int
  rng = ulong 0x4149454e43525543
  for i ulong 8
    rng = add rng ulong 0x9e3779b97f4a7c15
    v = h3_mix rng
    off = shl i 3
    put h3_raw off uchar and v 255
    put h3_raw add off 1 uchar and shr v 8 255
    put h3_raw add off 2 uchar and shr v 16 255
    put h3_raw add off 3 uchar and shr v 24 255
    put h3_raw add off 4 uchar and shr v 32 255
    put h3_raw add off 5 uchar and shr v 40 255
    put h3_raw add off 6 uchar and shr v 48 255
    put h3_raw add off 7 uchar and shr v 56 255
  end
  b0 = h3_bits 0 1
  b1 = h3_bits 1 4
  b2 = h3_bits 5 4
  exp_w = or or ulong get h3_raw 0 shl ulong get h3_raw 1 8 shl ulong get h3_raw 2 16
  if ne b0 and exp_w 1
    ret 1
  end
  if ne b1 and shr exp_w 1 15
    ret 2
  end
  if ne b2 and shr exp_w 5 15
    ret 3
  end
  put h3_op 0 uchar 0
  put h3_im 0 uchar 5
  put h3_op 1 uchar 2
  put h3_im 1 uchar 4
  put h3_op 2 uchar 1
  put h3_im 2 uchar 3
  put h3_op 3 uchar 3
  put h3_im 3 uchar 9
  if ne h3_vm 10 xor add add ulong 7 5 12 3
    ret 4
  end
  if ne h3_vm 2 add add ulong 7 5 12
    ret 5
  end
  ret 0
end'

# 65. H3 Negative: guarded-break replicated dispatch MUST still trap 104 when bound is exceeded before steps limit
run_case "neg_h3_rep_brk_bound_104" 104 'om2
global h3n_op uchar 4
fn main to int
  put h3n_op 0 uchar 0
  put h3n_op 1 uchar 1
  pc = ulong 0
  acc = ulong 1
  steps = ulong 0
  while true bound 5
    if ge steps 100
      break
    end
    steps = add steps 1
    op = ulong get h3n_op and pc 3
    pc = add pc 1
    if eq op 0
      acc = add acc 1
    else
      if eq op 1
        acc = xor acc 3
      else
        if eq op 2
          acc = add acc 7
        else
          if eq op 3
            break
          end
        end
      end
    end
  end
  ret int acc
end'

# 66. H3 Negative: fn_inl==3 read-only-param explicit inline MUST still trap 103 on runtime OOB global read
run_case "neg_h3_inl3_trap_103" 103 'om2
global h3o_raw uchar 8
fn h3_id x ulong to ulong
  ret x
end
fn h3_oob b ulong to ulong inline
  ret or ulong get h3o_raw b shl ulong get h3o_raw add b 2 8
end
fn main to int
  ret int h3_oob h3_id 7
end'

# 67. H5 Regression (H2 bo_peep_not): or/xor ulong with not uint MUST NOT zero upper 32 bits
run_case "pos_h5_bo_peep_not_64" 0 'om2
fn h5_or a ulong b uint to ulong
  ret or a ulong not b
end
fn h5_xor a ulong b uint to ulong
  ret xor a ulong not b
end
fn h5_and a ulong b uint to ulong
  ret and a ulong not b
end
fn main to int
  a = ulong 0x100000000
  b = uint 0
  if ne h5_or a b ulong 0x1ffffffff
    ret 1
  end
  if ne h5_xor a b ulong 0x1ffffffff
    ret 2
  end
  if ne h5_and ulong 0x1ffffffff uint 0xff00 ulong 0xffff00ff
    ret 3
  end
  ret 0
end'

# 68. H5 Regression (A1 rg_divrv): unbounded ulong rem >= 2^63 must NOT be capped to < 2^63
run_case "pos_h5_rg_divrv_u64" 0 'om2
fn h5_rem u ulong v ulong to int
  r = rem u v
  if lt r ulong 0x8000000000000000
    ret 1
  end
  ret 0
end
fn main to int
  ret h5_rem ulong 0x8000000000000005 ulong 0x8000000000000006
end'

# 69. Regression: sp_need 8-reg headroom & canail 10-reg headroom (ev2 / omega-realizer)
run_case "pos_ail_regpool_headroom" 0 'om2
global rp1 ulong 8
global rp2 ulong 8
global rp3 ulong 8
global rp4 ulong 8
global rp5 ulong 8
global rp6 ulong 8
global rp7 ulong 8
global rp8 ulong 8
global rp_n ulong 1
global rp_st ulong 4
global rp_seen uchar 16
global rp_arr uint 16
fn rp_touch to ulong
  a = add add get rp1 0 get rp2 0 add get rp3 0 get rp4 0
  b = add add get rp5 0 get rp6 0 add get rp7 0 get rp8 0
  ret add a b
end
fn rp_decl di ulong to void
  if ge di get rp_n 0
    put rp_st 3 1
    ret
  end
  if ne get rp_seen di uchar get rp_st 2
    put rp_seen di uchar get rp_st 2
    put rp_arr get rp_st 0 uint di
    put rp_st 0 add get rp_st 0 1
  end
end
fn rp_blk x ulong to ulong
  a = add x 1
  b = add a 1
  for m ulong 2 bound 8
    rp_decl add b m
    c = ulong 0
    while lt c 2 bound 8
      rp_decl add m c
      c = add c 1
    end
  end
  ret get rp_st 0
end
fn rp_mk a ulong b ulong c ulong d ulong to ulong
  ret add add a b add c d
end
fn rp_spill a ulong b ulong c ulong d ulong to ulong
  v0 = add a 1
  v1 = add b 2
  v2 = add c 3
  v3 = add d 4
  v4 = add v0 5
  v5 = add v1 6
  v6 = add v2 7
  v7 = add v3 8
  v8 = add v4 9
  v9 = add v5 10
  a0 = rp_mk v0 v1 v2 v3
  b0 = rp_mk v4 v5 v6 v7
  a1 = rp_mk v8 v9 v0 v1
  b1 = rp_mk v2 v3 v4 v5
  if or eq a0 9999 or eq b0 9999 or eq a1 9999 eq b1 9999
    ret 0
  end
  ret add add a0 b0 add a1 b1
end
fn main to int
  put rp_n 0 16
  put rp_st 2 1
  if ne rp_touch 0
    ret 1
  end
  if eq rp_blk 0 0
    ret 2
  end
  if ne rp_spill 1 2 3 4 139
    ret 3
  end
  ret 0
end'

# 70. M1 BUG-1 Regression: rg_dbl leak across if-no-else, if-into-else (ulong & long), else-after-end, sequential mul-7, and while-endk
run_case "pos_m1_rg_dbl_noelse" 0 'om2
fn f a ulong b ulong n ulong cond ulong to ulong
  requires gt n 0
  x = mul n 5
  r = ulong 0
  if lt a n
    if lt b n
      if ne cond 0
        x = add a b
        r = 1
      end
    end
  end
  if eq r 999
    ret 99
  end
  ret rem x n
end
fn main to int
  if ne f 8 7 10 1 5
    ret 1
  end
  if ne f 8 7 10 0 0
    ret 2
  end
  if ne f 9 9 10 1 8
    ret 3
  end
  if ne f 9 9 10 0 0
    ret 4
  end
  ret 0
end'

run_case "pos_m1_rg_dbl_ifelse_u" 0 'om2
fn f a ulong b ulong n ulong cond ulong to ulong
  requires gt n 0
  x = mul n 5
  r = ulong 0
  if lt a n
    if lt b n
      if ne cond 0
        x = add a b
      else
        r = rem x n
        ret r
      end
    end
  end
  ret rem x n
end
fn main to int
  if ne f 8 7 10 1 5
    ret 1
  end
  if ne f 8 7 10 0 0
    ret 2
  end
  if ne f 1 2 10 1 3
    ret 3
  end
  if ne f 1 2 10 0 0
    ret 4
  end
  ret 0
end'

run_case "pos_m1_rg_dbl_ifelse_s" 0 'om2
fn f a long b long n long cond long to long
  requires gt n 0
  requires ge a 0
  requires ge b 0
  x = mul n 5
  r = long 0
  if lt a n
    if lt b n
      if ne cond 0
        x = add a b
      else
        r = rem x n
        ret r
      end
    end
  end
  ret rem x n
end
fn main to int
  if ne f 8 7 10 1 5
    ret 1
  end
  if ne f 8 7 10 0 0
    ret 2
  end
  if ne f 9 6 10 1 5
    ret 3
  end
  if ne f 9 6 10 0 0
    ret 4
  end
  ret 0
end'

run_case "pos_m1_rg_dbl_else_after" 0 'om2
fn f a ulong b ulong n ulong cond ulong to ulong
  requires gt n 0
  x = mul n 5
  r = ulong 0
  if lt a n
    if lt b n
      if ne cond 0
        x = add a b
      else
        r = 2
      end
    end
  end
  if eq r 999
    ret 99
  end
  ret rem x n
end
fn main to int
  if ne f 8 7 10 1 5
    ret 1
  end
  if ne f 8 7 10 0 0
    ret 2
  end
  ret 0
end'

run_case "pos_m1_rg_dbl_seq_mul7" 0 'om2
fn f a ulong b ulong n ulong cond ulong to ulong
  requires gt n 0
  x = mul n 7
  r = ulong 0
  if lt a n
    if lt b n
      if ne cond 0
        x = add a b
      else
        r = 1
      end
    end
  end
  if eq r 999
    ret 99
  end
  ret rem x n
end
fn main to int
  if ne f 8 7 10 1 5
    ret 1
  end
  if ne f 8 7 10 0 0
    ret 2
  end
  ret 0
end'

run_case "pos_m1_rg_dbl_loop_endk" 0 'om2
fn f a ulong b ulong n ulong k ulong to ulong
  requires gt n 0
  if lt a n
    if lt b n
      x = add a b
      m = n
      i = ulong 0
      while lt i k bound 16
        m = sub m 1
        i = add i 1
      end
      if gt m 0
        ret rem x m
      end
    end
  end
  ret 0
end
fn f2 a ulong b ulong n ulong k ulong to ulong
  requires gt n 0
  x = mul n 5
  if lt a n
    if lt b n
      i = ulong 0
      while lt i k bound 16
        x = add a b
        i = add i 1
      end
    end
  end
  ret rem x n
end
fn main to int
  if ne f 8 7 10 4 3
    ret 1
  end
  if ne f 8 7 10 0 5
    ret 2
  end
  if ne f2 8 7 10 0 0
    ret 3
  end
  if ne f2 8 7 10 2 5
    ret 4
  end
  ret 0
end'

# 71. M1 BUG-2 Regression: swp_try early-return shrink-wrapping edge cases
run_case "pos_m1_swp_early_ret" 0 'om2
text t_slow "slow-path"
global g_swp ulong 4
fn swp_basic x ulong to ulong
  note before if
  if eq x 0
    note before ret
    ret 11
  end
  note slow path
  ret add x 7
end
fn swp_void x ulong to void
  note void early return
  if eq x 0
    put g_swp 0 42
    ret
  end
  note nested if with text
  if gt x 10
    put g_swp 0 add len t_slow x
    ret
  end
  put g_swp 0 x
end
fn swp_nested a ulong b ulong to ulong
  note nested fast path
  if eq a 0
    if eq b 0
      ret 3
    end
    ret add b 5
  end
  if gt a 50
    ret len t_slow
  end
  ret add a b
end
fn swp_text x ulong to ulong
  note text literal inside slow path
  if eq x 0
    ret 1
  end
  ret add ulong get t_slow 0 x
end
fn swp_eof x ulong to ulong
  if lt x 2
    ret 1
  end
  ret mul x 3
end
fn main to int
  if ne swp_basic 0 11
    ret 1
  end
  if ne swp_basic 5 12
    ret 2
  end
  swp_void 0
  if ne get g_swp 0 42
    ret 3
  end
  swp_void 12
  if ne get g_swp 0 21
    ret 4
  end
  swp_void 7
  if ne get g_swp 0 7
    ret 5
  end
  if ne swp_nested 0 0 3
    ret 6
  end
  if ne swp_nested 0 4 9
    ret 7
  end
  if ne swp_nested 99 1 9
    ret 8
  end
  if ne swp_nested 4 6 10
    ret 9
  end
  if ne swp_text 0 1
    ret 10
  end
  if ne swp_text 4 119
    ret 11
  end
  if ne swp_eof 1 1
    ret 12
  end
  if ne swp_eof 4 12
    ret 13
  end
  ret 0
end'

# 72. M1 O-3 Positive: AArch64 logical immediates (0xff00, ~0xfff, 0x5555..., 0x8000..., rotated, replicated, invalid)
run_case "pos_m1_logi_imms" 0 'om2
fn chk x ulong m ulong ra ulong ro ulong rx ulong to ulong
  if ne and x m ra
    ret 1
  end
  if ne or x m ro
    ret 2
  end
  if ne xor x m rx
    ret 3
  end
  ret 0
end
fn test_one x ulong to ulong
  e = ulong 0
  e = add e chk x 0xff00 and x 0xff00 or x 0xff00 xor x 0xff00
  e = add e chk x 0xfffffffffffff000 and x 0xfffffffffffff000 or x 0xfffffffffffff000 xor x 0xfffffffffffff000
  e = add e chk x 0x5555555555555555 and x 0x5555555555555555 or x 0x5555555555555555 xor x 0x5555555555555555
  e = add e chk x 0x8000000000000000 and x 0x8000000000000000 or x 0x8000000000000000 xor x 0x8000000000000000
  e = add e chk x 0xf00000000000000f and x 0xf00000000000000f or x 0xf00000000000000f xor x 0xf00000000000000f
  e = add e chk x 0xc000000000000003 and x 0xc000000000000003 or x 0xc000000000000003 xor x 0xc000000000000003
  e = add e chk x 0x00ff00ff00ff00ff and x 0x00ff00ff00ff00ff or x 0x00ff00ff00ff00ff xor x 0x00ff00ff00ff00ff
  e = add e chk x 0x3333333333333333 and x 0x3333333333333333 or x 0x3333333333333333 xor x 0x3333333333333333
  e = add e chk x 0x0000ff000000ff00 and x 0x0000ff000000ff00 or x 0x0000ff000000ff00 xor x 0x0000ff000000ff00
  e = add e chk x 0x00f000f000f000f0 and x 0x00f000f000f000f0 or x 0x00f000f000f000f0 xor x 0x00f000f000f000f0
  e = add e chk x 0x12345 and x 0x12345 or x 0x12345 xor x 0x12345
  e = add e chk x 0x0f0f00ff and x 0x0f0f00ff or x 0x0f0f00ff xor x 0x0f0f00ff
  e = add e chk x 0 and x 0 or x 0 xor x 0
  e = add e chk x 0xffffffffffffffff and x 0xffffffffffffffff or x 0xffffffffffffffff xor x 0xffffffffffffffff
  ret e
end
fn main to int
  e = ulong 0
  e = add e test_one 0
  e = add e test_one 0x0123456789abcdef
  e = add e test_one 0xfedcba9876543210
  e = add e test_one 0xffffffffffffffff
  if ne e 0
    ret 1
  end
  ret 0
end'

# 73. M1 O-4 Positive: narrow/uint pow2 mul/div/rem wrap semantics (uchar, ushort, uint)
run_case "pos_m1_narrow_pow2" 0 'om2
fn chk_b x uchar d uchar pm uchar pd uchar pr uchar to ulong
  if ne pm mul x d
    ret 1
  end
  if ne pd div x d
    ret 2
  end
  if ne pr rem x d
    ret 3
  end
  ret 0
end
fn chk_h x ushort d ushort pm ushort pd ushort pr ushort to ulong
  if ne pm mul x d
    ret 1
  end
  if ne pd div x d
    ret 2
  end
  if ne pr rem x d
    ret 3
  end
  ret 0
end
fn chk_w x uint d uint pm uint pd uint pr uint to ulong
  if ne pm mul x d
    ret 1
  end
  if ne pd div x d
    ret 2
  end
  if ne pr rem x d
    ret 3
  end
  ret 0
end
fn tb x uchar to ulong
  e = ulong 0
  e = add e chk_b x 1 mul x 1 div x 1 rem x 1
  e = add e chk_b x 2 mul x 2 div x 2 rem x 2
  e = add e chk_b x 8 mul x 8 div x 8 rem x 8
  e = add e chk_b x 16 mul x 16 div x 16 rem x 16
  e = add e chk_b x 128 mul x 128 div x 128 rem x 128
  ret e
end
fn th x ushort to ulong
  e = ulong 0
  e = add e chk_h x 1 mul x 1 div x 1 rem x 1
  e = add e chk_h x 2 mul x 2 div x 2 rem x 2
  e = add e chk_h x 8 mul x 8 div x 8 rem x 8
  e = add e chk_h x 16 mul x 16 div x 16 rem x 16
  e = add e chk_h x 128 mul x 128 div x 128 rem x 128
  ret e
end
fn tw x uint to ulong
  e = ulong 0
  e = add e chk_w x 1 mul x 1 div x 1 rem x 1
  e = add e chk_w x 2 mul x 2 div x 2 rem x 2
  e = add e chk_w x 8 mul x 8 div x 8 rem x 8
  e = add e chk_w x 16 mul x 16 div x 16 rem x 16
  e = add e chk_w x 128 mul x 128 div x 128 rem x 128
  e = add e chk_w x 2147483648 mul x 2147483648 div x 2147483648 rem x 2147483648
  ret e
end
fn main to int
  e = ulong 0
  e = add e tb 0
  e = add e tb 1
  e = add e tb 5
  e = add e tb 131
  e = add e tb 200
  e = add e tb 255
  e = add e th 0
  e = add e th 1025
  e = add e th 40000
  e = add e th 65535
  e = add e tw 0
  e = add e tw 3
  e = add e tw 4
  e = add e tw 0x80000001
  e = add e tw 0x80000005
  e = add e tw 0xffffffff
  if ne e 0
    ret 1
  end
  b = uchar 200
  if ne mul b 2 144
    ret 2
  end
  h = ushort 40000
  if ne mul h 2 14464
    ret 3
  end
  w = uint 0x80000001
  if ne mul w 2 2
    ret 4
  end
  w = uint 3
  if ne mul w 2147483648 2147483648
    ret 5
  end
  w = uint 0xffffffff
  if ne div w 2147483648 1
    ret 6
  end
  if ne rem w 2147483648 0x7fffffff
    ret 7
  end
  ret 0
end'

# 74. M1 O-6 Positive: neg & LSL#12 ADD/SUB imm parity (ulong & long)
run_case "pos_m1_add_sub_imm" 0 'om2
fn chk_u x ulong d ulong pa ulong ps ulong to ulong
  if ne pa add x d
    ret 1
  end
  if ne ps sub x d
    ret 2
  end
  ret 0
end
fn chk_s x long d long pa long ps long to ulong
  if ne pa add x d
    ret 1
  end
  if ne ps sub x d
    ret 2
  end
  ret 0
end
fn tu x ulong to ulong
  e = ulong 0
  e = add e chk_u x 4096 add x 4096 sub x 4096
  e = add e chk_u x 8192 add x 8192 sub x 8192
  e = add e chk_u x 16773120 add x 16773120 sub x 16773120
  ret e
end
fn ts x long to ulong
  e = ulong 0
  e = add e chk_s x 4096 add x 4096 sub x 4096
  e = add e chk_s x 8192 add x 8192 sub x 8192
  e = add e chk_s x 16773120 add x 16773120 sub x 16773120
  e = add e chk_s x -1 add x -1 sub x -1
  e = add e chk_s x -5 add x -5 sub x -5
  e = add e chk_s x -4095 add x -4095 sub x -4095
  ret e
end
fn main to int
  e = ulong 0
  e = add e tu 0
  e = add e tu 16773120
  e = add e tu 18446744073709551615
  e = add e ts 0
  e = add e ts 5000
  e = add e ts -5000
  if ne e 0
    ret 1
  end
  ret 0
end'

# 75. M1 O-6 Negative: signed long overflow traps 101 for +1, -1, +4096, -4096, and neg-flipped imm
run_case "neg_m1_add_ovf_max_1" 101 'om2
fn f x long to long
  ret add x 1
end
fn main to int
  ret int f 9223372036854775807
end'

run_case "neg_m1_sub_ovf_min_1" 101 'om2
fn f x long to long
  ret sub x 1
end
fn main to int
  mn = sub sub long 0 9223372036854775807 1
  ret int f mn
end'

run_case "neg_m1_add_ovf_lsl12" 101 'om2
fn f x long to long
  ret add x 4096
end
fn main to int
  ret int f 9223372036854775807
end'

run_case "neg_m1_sub_ovf_lsl12" 101 'om2
fn f x long to long
  ret sub x 4096
end
fn main to int
  mn = sub sub long 0 9223372036854775807 1
  ret int f mn
end'

run_case "neg_m1_sub_ovf_neg1" 101 'om2
fn f x long to long
  ret sub x -1
end
fn main to int
  ret int f 9223372036854775807
end'

run_case "neg_m1_add_ovf_neg1" 101 'om2
fn f x long to long
  ret add x -1
end
fn main to int
  mn = sub sub long 0 9223372036854775807 1
  ret int f mn
end'

run_case "pos_vfill_128_tail" 0 'om2
fn main to int
  a = new ulong 16 18446744073709551615
  b = new ulong 31 0x55aa55aa55aa55aa
  c = new ulong 128 0x123456789abcdef0
  for i ulong 16
    if ne get a i 18446744073709551615
      ret 1
    end
  end
  for i ulong 31
    if ne get b i 0x55aa55aa55aa55aa
      ret 2
    end
  end
  for i ulong 128
    if ne get c i 0x123456789abcdef0
      ret 3
    end
  end
  ret 0
end'

run_case "pos_cmn_neg1" 0 'om2
global gx ulong 2
global gs long 2
fn main to int
  put gx 0 18446744073709551615
  put gx 1 1
  put gs 0 -1
  put gs 1 1
  a = get gx 0
  b = get gx 1
  if ne a 18446744073709551615
    ret 1
  end
  if eq b 18446744073709551615
    ret 2
  end
  sa = get gs 0
  sb = get gs 1
  if ne sa -1
    ret 3
  end
  if eq sb -1
    ret 4
  end
  ret 0
end'

run_case "pos_elemaddr_lsl12" 0 'om2
global gbig ulong 4096
global gidx ulong 1
fn main to int
  put gidx 0 4095
  put gbig get gidx 0 77
  if ne get gbig get gidx 0 77
    ret 1
  end
  ret 0
end'

run_case "neg_elemaddr_lsl12_oob" 103 'om2
global gbig ulong 4096
global gi ulong 1
fn main to int
  put gi 0 4096
  ret int get gbig get gi 0
end'

run_case "neg_varstep_forb_oob_103" 103 'om2
fn run step ulong to int
  arr = new ulong 10 0
  i = ulong 2
  if gt step 0
    i = ulong 5
  end
  j = ulong 0
  while lt j 100 bound 3
    put arr j 1
    j = add j i
  end
  ret 0
end
fn main to int
  ret run 1
end'

run_case "pos_canail_rv_s_inline" 0 'om2
fn v3_rv_s u_imm ulong u_rs2 ulong u_rs1 ulong u_f3 ulong to ulong
  ret or or shl and shr u_imm 5 127 25 shl and u_rs2 31 20 or or shl and u_rs1 31 15 shl and u_f3 7 12 or shl and u_imm 31 7 0x23
end
fn main to int
  a = ulong 0
  b = ulong 1
  c = ulong 2
  d = ulong 3
  e = ulong 4
  f = ulong 5
  g = ulong 6
  h = ulong 7
  w = v3_rv_s add a 8 add b 1 add c 1 3
  if eq w 0
    ret 1
  end
  s = add add add a b c d
  s = add s add add e f add g h
  if ne s 28
    ret 2
  end
  ret 0
end'


# 76. A4 Positive: overflow-safe interval propagation through shl/shr/and (ensures erased + index bounds)
cat << 'EOF' > "$T/diag_a4_shl_shr_and.om"
om2 diag
fn shl_idx b ulong i ulong to ulong
  requires le b 15
  requires le i 15
  ensures le result 1020
  ret add shl b 6 shl i 2
end
fn shr_tight x ulong to ulong
  requires ge x 64
  requires le x 1023
  ensures ge result 1
  ensures le result 15
  ret shr x 6
end
fn and_tight x ulong to ulong
  requires ge x 10
  requires le x 20
  ensures ge result 10
  ensures le result 20
  ret and x 255
end
fn and_cap x ulong to ulong
  requires ge x 10
  requires le x 20
  ensures le result 12
  ret and x 12
end
fn and_reg x ulong m ulong to ulong
  requires le x 20
  requires le m 7
  ensures le result 7
  ret and x m
end
fn shl_var x ulong k ulong to ulong
  requires ge x 2
  requires le x 15
  requires ge k 1
  requires le k 3
  ensures ge result 4
  ensures le result 120
  ret shl x k
end
fn shr_var x ulong k ulong to ulong
  requires ge x 64
  requires le x 1024
  requires ge k 1
  requires le k 2
  ensures ge result 16
  ensures le result 512
  ret shr x k
end
fn shr_signed_nonneg x long to long
  requires ge x 8
  requires le x 31
  ensures ge result 2
  ensures le result 7
  ret shr x 2
end
fn main to int
  if ne shl_idx 15 15 1020
    ret 1
  end
  if ne shr_tight 64 1
    ret 2
  end
  if ne shr_tight 1023 15
    ret 3
  end
  if ne and_tight 17 17
    ret 4
  end
  if ne and_cap 15 12
    ret 5
  end
  if ne and_reg 20 7 4
    ret 6
  end
  if ne shl_var 15 3 120
    ret 7
  end
  if ne shr_var 1024 1 512
    ret 8
  end
  if ne shr_var 64 2 16
    ret 9
  end
  if ne shr_signed_nonneg 31 7
    ret 10
  end
  ret 0
end
EOF
"$OMC" < "$T/diag_a4_shl_shr_and.om" > "$T/diag_a4_shl_shr_and.bin" 2> "$T/diag_a4_shl_shr_and.err"
chmod +x "$T/diag_a4_shl_shr_and.bin"
"$T/diag_a4_shl_shr_and.bin"
for ln in 5 11 12 18 19 25 31 39 40 48 49 55 56; do
  if ! grep -q "omc-check 1 erased line=$ln rule=range-proved kind=ensures" "$T/diag_a4_shl_shr_and.err"; then
    echo "FAIL diag_a4_shl_shr_and: missing rule=range-proved on line $ln" >&2
    cat "$T/diag_a4_shl_shr_and.err" >&2
    exit 1
  fi
done
echo "PASS diag_a4_shl_shr_and (13 ensures range-proved + runtime rc=0)"

# 76b. A4 Positive: non-inlined shl/shr/and bounds check erasure (exact runtime parity + zero cmp on hot index)
run_case "pos_a4_shl_bce_loop" 0 'om2
fn main to int
  buf = new uchar 1024 0
  for b ulong 16
    base = shl b 6
    for i ulong 16
      o = add base shl i 2
      put buf o uchar and add b i 255
    end
  end
  s = ulong 0
  for b ulong 16
    base = shl b 6
    for i ulong 16
      o = add base shl i 2
      s = add s ulong get buf o
    end
  end
  if ne s 3840
    ret 1
  end
  ret 0
end'

# 77. A4 Negative: soundness guards on shl overflow, narrow wrap, signed shr, and negative/sign-bit and
run_case "neg_a4_shl_u64_msb_oob" 103 'om2
fn f x ulong to ulong
  requires le x 2
  y = shl x 62
  a = new ulong 4 0
  ret get a y
end
fn main to int
  ret int f 2
end'

run_case "neg_a4_shl_u64_hi_ovf_ens" 110 'om2
fn f x ulong to ulong
  requires le x 2
  ensures le result 10
  ret shl x 62
end
fn main to int
  ret int f 2
end'

run_case "neg_a4_shl_u64_wrap_zero_oob" 103 'om2
fn f x ulong to ulong
  requires le x 4
  y = shl x 62
  a = new ulong 4 0
  ret get a y
end
fn main to int
  ret int f 2
end'

run_case "neg_a4_shl_u64_wrap_zero_ens" 110 'om2
fn f x ulong to ulong
  requires le x 4
  ensures eq result 0
  ret shl x 62
end
fn main to int
  ret int f 2
end'

run_case "neg_a4_shl_u8_wrap_lo_ens" 110 'om2
fn f x uchar to uchar
  requires ge x 16
  requires le x 17
  ensures ge result 100
  ret shl x 4
end
fn main to int
  ret int f 16
end'

run_case "neg_a4_shl_u32_wrap_lo_ens" 110 'om2
fn f x uint to uint
  requires ge x 65536
  requires le x 65537
  ensures ge result 100
  ret shl x 16
end
fn main to int
  ret int f 65536
end'

run_case "neg_a4_shl_u8_wrap" 0 'om2
fn f x uchar to uchar
  requires le x 16
  ensures le result 255
  ret shl x 4
end
fn main to int
  if ne f 16 uchar 0
    ret 1
  end
  if ne f 15 uchar 240
    ret 2
  end
  ret 0
end'

run_case "neg_a4_shl_u8_wrap_oob" 103 'om2
fn f x uchar to uchar
  requires le x 16
  y = shl x 4
  a = new uchar 240 0
  ret get a y
end
fn main to int
  ret int f 15
end'

run_case "neg_a4_shl_i8_ovf" 101 'om2
fn f x byte to byte
  requires ge x 0
  requires le x 16
  ret shl x 3
end
fn main to int
  ret int f 16
end'

run_case "neg_a4_shr_signed_neg_ens" 110 'om2
fn f x long to long
  requires ge x -10
  requires le x -1
  ensures ge result 0
  ret shr x 1
end
fn main to int
  ret int f -1
end'

run_case "neg_a4_shr_signed_neg_oob" 103 'om2
fn f x long to long
  requires ge x -4
  requires le x 15
  y = shr x 1
  a = new long 16 0
  ret get a y
end
fn main to int
  ret int f -1
end'

run_case "neg_a4_and_signed_neg_mask" 110 'om2
fn f x long to long
  requires ge x -10
  requires le x -1
  ensures ge result 0
  ret and x -1
end
fn main to int
  ret int f -1
end'

run_case "neg_a4_and_signed_reg_neg" 110 'om2
fn f x long m long to long
  requires ge x -10
  requires le x -1
  ensures ge result 0
  ret and x m
end
fn main to int
  ret int f -1 -1
end'

run_case "neg_a4_and_signed_reg_span" 110 'om2
fn f x long m long to long
  requires ge x 10
  requires le x 20
  requires ge m -10
  requires le m 5
  ensures le result 5
  ret and x m
end
fn main to int
  ret int f 12 -1
end'

run_case "neg_a4_and_u8_wide_mask" 0 'om2
fn f x uchar to uchar
  requires ge x 5
  requires le x 20
  ensures ge result 5
  ensures le result 20
  ret uchar and uint x 65535
end
fn g x uchar m ulong to ulong
  requires ge x 5
  requires le x 20
  ensures le result 20
  ret and ulong x m
end
fn main to int
  if ne f 19 uchar 19
    ret 1
  end
  if ne g 19 65535 19
    ret 2
  end
  if ne g 19 18446744073709551615 19
    ret 3
  end
  ret 0
end'


echo "GATE-RANGE PASS"
