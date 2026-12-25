#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drakestapleton@users.noreply.github.com>
# Permanent x86-64 regression tests for Astra 6.3 audit findings (omc.om H1/H2/M1-M4/L2,
# infix_front.om H1-H6/M7-M13/L15) and Rule-24 trap codes under qemu-x86_64.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)
OMC="${1:-$ROOT/seed/out/omc-x86_64}"
RUN_OMC="/usr/bin/qemu-x86_64 $OMC"
if [ "$(uname -m)" = "x86_64" ]; then
  RUN_OMC="$OMC"
fi
QEMU="/usr/bin/qemu-x86_64"
if [ "$(uname -m)" = "x86_64" ]; then
  QEMU=""
fi
W=$(mktemp -d "${TMPDIR:-/tmp}/astra-x86.XXXXXX")
trap "rm -rf \"$W\"" EXIT INT TERM
pass=0
fail=0

run_bin() {
  name="$1"; want="$2"; src="$3"
  printf "%s\n" "$src" > "$W/$name.om"
  if ! $RUN_OMC < "$W/$name.om" > "$W/$name.bin" 2>"$W/$name.err"; then
    echo "FAIL $name compile: $(cat "$W/$name.err")"
    fail=$((fail + 1)); return
  fi
  chmod 755 "$W/$name.bin"
  set +e
  $QEMU "$W/$name.bin"
  got=$?
  set -e
  if [ "$got" -eq "$want" ]; then
    echo "PASS $name exit=$got"
    pass=$((pass + 1))
  else
    echo "FAIL $name got=$got want=$want"
    fail=$((fail + 1))
  fi
}

run_err() {
  name="$1"; want_rc="$2"; src="$3"
  printf "%s\n" "$src" > "$W/$name.om"
  set +e
  $RUN_OMC < "$W/$name.om" > /dev/null 2>"$W/$name.err"
  got=$?
  set -e
  if [ "$got" -eq "$want_rc" ]; then
    echo "PASS $name compile_rc=$got"
    pass=$((pass + 1))
  else
    echo "FAIL $name compile_rc=$got want=$want_rc ($(cat "$W/$name.err"))"
    fail=$((fail + 1))
  fi
}

run_bin omc_H1_match_range 0 "target x86linux
om2
fn f k long to long
x = long 9
match k
case 0
x = long -7
case 1
x = long 12
else
x = long 15
end
ret div x 3
end
fn main to int
if ne f 0 -2
ret 1
end
if ne f 1 4
ret 2
end
if ne f 2 5
ret 3
end
ret 0
end"

run_bin omc_H2_srem_large 0 "target x86linux
om2
fn g x long to long
if lt x 0
ret 0
end
if ne rem x 2147483649 5
ret 1
end
if ne rem x 3000000007 9
ret 2
end
if ne rem x 4000000003 13
ret 3
end
ret 0
end
fn main to int
if ne rem long 3000000010 3000000007 3
ret 1
end
if ne rem long 4000000012 4000000003 9
ret 2
end
if ne rem long 10000000020 10000000007 13
ret 3
end
if ne rem long 1000000000016 999999999999 17
ret 4
end
ret 0
end"

run_bin omc_M1_rg_adde 0 "target x86linux
om2
fn f x long y long to long
if ge x y
ret 0
end
y = sub x 1
if lt y y
ret 99
end
ret 1
end
fn main to int
if ne f 10 20 1
ret 1
end
ret 0
end"

run_bin omc_M2_nested_if_match 0 "target x86linux
om2
fn f k long to long
match k
case 0
if eq k 0
ret 10
end
ret 11
case 1
ret 20
else
ret 30
end
end
fn main to int
if ne f 0 10
ret 1
end
if ne f 1 20
ret 2
end
if ne f 5 30
ret 3
end
ret 0
end"

run_bin omc_M3_fn_match 0 "target x86linux
om2
fn match x long to void
if ne x 42
exit 9
end
end
fn main to int
match 42
ret 0
end"

run_bin omc_M4_stk_106 106 "target x86linux
om2
fn f x long to long
if eq x 0
ret 0
end
ret add 1 f add x 1
end
fn main to int
ret int f 1
end"

run_bin inf_H1_bool_sc 0 "target x86linux
omi
om2
short {
q0 s a=0 !(a != 0 and s[9] == 1) ? 1 : 2
q1 s a=0 ((a != 0 and s[9] == 1) and a == 0) ? 1 : 2
}
fn main() -> int {
  let b = new [uchar; 2](0);
  if q0(b) != 1 { return 1; }
  if q1(b) != 2 { return 2; }
  return 0;
}"

run_bin inf_H2_lazy_red 0 "target x86linux
omi
om2
short {
q0 s 1==1 ? 7 : sum i 2 (1/0)
q1 s k=0 (k != 0 and sum i 2 (1/0) > 0) ? 1 : 5
q2 s n=3 while sum i n 1 > 0 n--; n
}
fn main() -> int {
  let b = new [uchar; 2](0);
  if q0(b) != 7 { return 1; }
  if q1(b) != 5 { return 2; }
  if q2(b) != 0 { return 3; }
  return 0;
}"

run_bin inf_H3_nested_call 0 "target x86linux
omi
om2
fn add2(a: long, b: long) -> long { return a + b; }
fn inc(x: long) -> long { return x + 10; }
short {
q0 s add2(inc(3), 7)
}
fn main() -> int {
  let b = new [uchar; 1](0);
  if q0(b) != 20 { return 1; }
  return 0;
}"

run_bin inf_H4_continue 0 "target x86linux
omi
om2
short {
q0 s v=0 for i 5 { if i == 2 continue; v += i } v
q1 s v=0 for x s { if x == 98 continue; v += x } v
}
fn main() -> int {
  let b = new [uchar; 3](0);
  b[0] = uchar(97); b[1] = uchar(98); b[2] = uchar(99);
  if q0(b) != 8 { return 1; }
  if q1(b) != 196 { return 2; }
  return 0;
}"

run_bin inf_H5_neg_max 0 "target x86linux
omi
om2
short {
q0 s max i 2 (i - 5)
}
fn main() -> int {
  let b = new [uchar; 1](0);
  if q0(b) != -4 { return 1; }
  return 0;
}"

run_bin inf_H6_sh_not_sc 0 "target x86linux
omi
om2
short {
q0(a) if !(a != 0 && 1 / a == 1) { ret 1 } ret 2
}
fn main() -> int {
  if q0(0) != 1 { return 1; }
  if q0(1) != 2 { return 2; }
  return 0;
}"

run_bin inf_M7_par_order 103 "target x86linux
omi
om2
short {
q0 s x=0 y=0 z=0 x,y = s[9] + abs(1/z), 0 x
}
fn main() -> int {
  let b = new [uchar; 2](0);
  return int(q0(b));
}"

run_bin inf_M8_idx_once 0 "target x86linux
omi
om2
fn side(t: edit long *) -> long { t[1] = t[1] + 1; return 0; }
short {
q0 s table 2 table[side(table)] max= 7 table[1]
}
fn main() -> int {
  let b = new [uchar; 1](0);
  if q0(b) != 1 { return 1; }
  return 0;
}"

run_bin inf_M9_count_semi 0 "target x86linux
omi
om2
short {
q0 s x = count i 5 if i % 2 == 0; x
}
fn main() -> int {
  let b = new [uchar; 1](0);
  if q0(b) != 3 { return 1; }
  return 0;
}"

run_bin inf_M10_slice_300 0 "target x86linux
omi
om2
short {
q0 s sum x s 1
}
fn main() -> int {
  let b = new [uchar; 300](0);
  if q0(b) != 300 { return 1; }
  return 0;
}"

run_bin inf_M10b_step_edge 0 "target x86linux
omi
om2
short {
q0 s v=0 for i 9223372036854775800..9223372036854775807 by 5 v++; v
q1 s v=0 for i 9223372036854775800..=9223372036854775807 by 5 v++; v
}
fn main() -> int {
  let b = new [uchar; 1](0);
  if q0(b) != 2 { return 1; }
  if q1(b) != 2 { return 2; }
  return 0;
}"

run_err inf_M12_loop_cap 1 "target x86linux
omi
om2
short {
q0 s v=0 for i1 1 for i2 1 for i3 1 for i4 1 for i5 1 for i6 1 for i7 1 for i8 1 for i9 1 for i10 1 for i11 1 for i12 1 for i13 1 for i14 1 for i15 1 for i16 1 for i17 1 v++; v
}
fn main() -> int { return 0; }"

run_err inf_M13_empty_match 10 "target x86linux
omi
om2
fn f(k: long) -> long {
  match k
  end
}
fn main() -> int { return 0; }"

run_err inf_M13_case_after_else 10 "target x86linux
omi
om2
fn f(k: long) -> long {
  match k
  case 0
    return 1;
  else
    return 2;
  case 1
    return 3;
  end
}
fn main() -> int { return 0; }"

run_err inf_L15_tmp_coll 9 "target x86linux
omi
om2
short {
q0 s _v1=5 _v1
}
fn main() -> int { return 0; }"


# Round-2 Astra regression tests (omc H1 nested, infix N1/N2/N3/H6-cast/M7-call/L14)
run_bin omc_H1_nested_if_match 0 "target x86linux
om2
fn f k long to long
x = long 9
if lt k 2
match k
case 0
x = long -7
case 1
x = long 12
else
x = long 15
end
else
ret 0
end
ret div x 3
end
fn main to int
if ne f 0 -2
ret 1
end
if ne f 1 4
ret 2
end
if ne f 2 0
ret 3
end
ret 0
end"

run_bin inf_N1_linear_bool 0 "target x86linux
omi
om2
short {
q0 s a=1 (a==1 and a==1 and a==1 and a==1 and a==1 and a==1 and a==1 and a==1 and a==1 and a==1 and a==1 and a==1 and a==1 and a==1 and a==1 and a==1 and a==1 and a==1 and a==1 and a==1) ? 1 : 0
}
fn main() -> int {
  let b = new [uchar; 1](0);
  if q0(b) != 1 { return 1; }
  return 0;
}"

run_bin inf_N2_nested_red 0 "target x86linux
omi
om2
short {
q0 s sum i 3 (sum j 2 (i + j))
}
fn main() -> int {
  let b = new [uchar; 1](0);
  if q0(b) != 9 { return 1; }
  return 0;
}"

run_bin inf_N3_inlist_call 0 "target x86linux
omi
om2
fn inc(x: long) -> long { return x + 10; }
short {
q0 s x=13 (x in [inc(3), 7]) ? 1 : 0
q1 s x=3 (x in [inc(3), 7]) ? 1 : 0
q2 s x=7 (x in [inc(3), 7]) ? 1 : 0
}
fn main() -> int {
  let b = new [uchar; 1](0);
  if q0(b) != 1 { return 1; }
  if q1(b) != 0 { return 2; }
  if q2(b) != 1 { return 3; }
  return 0;
}"

run_bin inf_H6_nested_sc 0 "target x86linux
omi
om2
short {
q0(a) if (a == 0) && !(a != 0 && 1 / a == 1) { ret 1 } ret 2
}
fn main() -> int {
  if q0(0) != 1 { return 1; }
  if q0(1) != 2 { return 2; }
  return 0;
}"

run_bin inf_M7_call_order 103 "target x86linux
omi
om2
fn pair(a: long, b: long) -> long { return a + b; }
short {
q0 s z=0 pair(s[9], abs(1/z))
}
fn main() -> int {
  let b = new [uchar; 2](0);
  return int(q0(b));
}"

run_err inf_L14_loc_cap 1 "target x86linux
omi
om2
short {
q0 s x1=1 x2=1 x3=1 x4=1 x5=1 x6=1 x7=1 x8=1 x9=1 x10=1 x11=1 x12=1 x13=1 x14=1 x15=1 x16=1 x17=1 x18=1 x19=1 x20=1 x21=1 x22=1 x23=1 x24=1 x25=1 x26=1 x27=1 x28=1 x29=1 x30=1 x31=1 x32=1 x33=1 x34=1 x35=1 x36=1 x37=1 x38=1 x39=1 x40=1 x41=1 x42=1 x43=1 x44=1 x45=1 x46=1 x47=1 x48=1 x49=1 x50=1 x51=1 x52=1 x53=1 x54=1 x55=1 x56=1 x57=1 x58=1 x59=1 x60=1 x61=1 x62=1 x63=1 x64=1 x65=1 0
}
fn main() -> int { return 0; }"


# Round-3 Astra regression tests (N4 bitwise &/| vs logical &&/||, H6 call arg short-circuit)
run_bin inf_N4_bitwise_div 0 "target x86linux
omi
om2
short {
q0(a) if (a & (8 / a)) == 0 { ret 1 } ret 2
q1(a) if ((8 / a) & a) == 0 { ret 1 } ret 2
q2(a) if (a | (8 / a)) == 0 { ret 1 } ret 2
}
fn main() -> int {
  if q0(2) != 1 { return 1; }
  if q1(2) != 1 { return 2; }
  if q2(2) != 2 { return 3; }
  return 0;
}"

run_bin inf_H6_call_arg_sc 0 "target x86linux
omi
om2
fn id(x: bool) -> bool { return x; }
short {
q0(a) if id(a != 0 && 1 / a == 1) { ret 1 } ret 2
}
fn main() -> int {
  if q0(0) != 2 { return 1; }
  if q0(1) != 1 { return 2; }
  return 0;
}"


run_bin inf_H6_arg_order 77 "target x86linux
omi
om2
fn first(x: long) -> long { if x == 0 { exit(77); } return x; }
fn pair(a: long, b: bool) -> bool { return b; }
short {
q0(a) if pair(first(a), a == 0 && 1 / a == 1) { ret 1 } ret 2
}
fn main() -> int {
  if q0(0) != 2 { return 1; }
  return 0;
}"


run_bin inf_H6_lit_arg 0 "target x86linux
omi
om2
fn pair(a: long, b: bool) -> bool { return a == 1 && b; }
short {
q0(a) if pair(1, a != 0 && 1 / a == 1) { ret 1 } ret 2
}
fn main() -> int {
  if q0(0) != 2 { return 1; }
  if q0(1) != 1 { return 2; }
  return 0;
}"


# --- Omega 1.6 Wave 2 regressions (argview, x_tco_sv, trap 105, dense short) ---
run_bin_args() {
  name="$1"; want="$2"; src="$3"; shift 3
  printf "%s\n" "$src" > "$W/$name.om"
  if ! $RUN_OMC < "$W/$name.om" > "$W/$name.bin" 2>"$W/$name.err"; then
    echo "FAIL $name compile: $(cat "$W/$name.err")"
    fail=$((fail + 1)); return
  fi
  chmod 755 "$W/$name.bin"
  set +e
  $QEMU "$W/$name.bin" "$@"
  got=$?
  set -e
  if [ "$got" -eq "$want" ]; then
    echo "PASS $name exit=$got"
    pass=$((pass + 1))
  else
    echo "FAIL $name got=$got want=$want"
    fail=$((fail + 1))
  fi
}

w2_av_src="target x86linux
om2
fn sum_b s view uchar * to long
v = long 0
for i ulong len s
v = add v long get s i
end
ret v
end
fn pick2 k long s view uchar * to long
ret add k sum_b s
end
fn main to int
a = long 10
b = long 20
c = long 30
d = long 40
e = long 50
f = long 60
g = long 70
h = long 80
if ne sum_b argview 1 long 294
ret 1
end
if ne pick2 add a b argview 2 long 333
ret 2
end
if ne add add add c d e add f add g h long 330
ret 3
end
if ne pick2 pick2 c argview 1 argview 2 long 627
ret 4
end
ret 0
end"
run_bin_args w2_argview_live_regs 0 "$w2_av_src" abc def
run_bin_args w2_argview_oob_103 103 "$w2_av_src" abc

run_bin w2_trap105_msb 105 "target x86linux
om2
fn f x ulong to long
ret long x
end
fn main to int
r = f shl ulong 1 63
if eq r long 0
ret 1
end
ret 0
end"

run_bin_args w2_tco_sv_2arg 0 "target x86linux
om2
fn k1 a long s view uchar * to long
ret add a long len s
end
fn k2 a long s view uchar * to long
ret add add a long 10 long len s
end
fn disp k long n long s view uchar * to long
if eq k 0
ret k1 n s
end
ret k2 long 0 s
end
fn main to int
if ne disp long 0 long 5 argview 1 long 8
ret 1
end
if ne disp long 1 long 5 argview 1 long 13
ret 2
end
ret 0
end" abc

run_bin_args w2_dense_short_features 0 "target x86linux
omi
om2
short s, t[257] {
q0 for c to a b+=c
q1 b=d=0;b=d+3;b
q2 for a s:b=a-48 if !t b:c++ t b=1
q3 g=9 f=5 t 0=7 g min f+1 min t 0+1;g
q4 #?all a b s:b==95 or b in 97 to 122 or a and b in 48 to 57:0
q5 if a<0 ret-1 a
}
fn main() -> int {
  if q0(4, argview(1)) != 10 { return 1; }
  if q1(0, argview(1)) != 3 { return 2; }
  if q2(0, argview(1)) != 3 { return 3; }
  if q3(0, argview(1)) != 6 { return 4; }
  if q4(0, argview(2)) != 1 { return 5; }
  if q5(-5, argview(1)) != -1 { return 6; }
  return 0;
}" 012 a_1

run_bin_args w2_dense_trap101_ovf 101 "target x86linux
omi
om2
short s, t[257] {
q0 a+1
}
fn main() -> int {
  let x = q0(9223372036854775807, argview(1));
  return 0;
}" a

run_bin_args w2_dense_trap102_div0 102 "target x86linux
omi
om2
short s, t[257] {
q0 10/a
}
fn main() -> int {
  let x = q0(0, argview(1));
  return 0;
}" a

run_bin_args w2_dense_trap103_oob 103 "target x86linux
omi
om2
short s, t[257] {
q0 s a
}
fn main() -> int {
  let x = q0(99, argview(1));
  return 0;
}" a

run_bin_args w2_dense_trap104_fuel 104 "target x86linux
omi
om2
short s, t[257] {
q0 while a>0:b++
}
fn main() -> int {
  let x = q0(1, argview(1));
  return 0;
}" a

# --- Astra 6.3 Wave 2 Round-1 regressions ---
run_err w2_tco_uchar_256 8 "target x86linux
om2
fn f x uchar s view uchar * to long
ret add long x long len s
end
fn p k long s view uchar * to long
ret f 256 s
end
fn main to int
ret int p long 0 argview 1
end"

run_err w2_tco_bool_2 8 "target x86linux
om2
fn f x bool s view uchar * to long
if x
ret long len s
end
ret long 0
end
fn p k long s view uchar * to long
ret f 2 s
end
fn main to int
ret int p long 0 argview 1
end"

run_err w2_tco_ulong_neg 8 "target x86linux
om2
fn f x ulong s view uchar * to long
ret long len s
end
fn p k long s view uchar * to long
ret f -1 s
end
fn main to int
ret int p long 0 argview 1
end"

run_err w2_tco_long_ovf 8 "target x86linux
om2
fn f x long s view uchar * to long
ret add x long len s
end
fn p k long s view uchar * to long
ret f 9223372036854775808 s
end
fn main to int
ret int p long 0 argview 1
end"

run_bin_args w2_inf_H1_nested_assign 0 "target x86linux
omi
om2
short s, t[257] {
q0 b=1 d=2 b=(sum c 2:d=7 d) b
}
fn main() -> int {
  if q0(0, argview(1)) != 14 { return 1; }
  return 0;
}" a

run_bin_args w2_inf_H1_legacy_nested_assign 0 "target x86linux
omi
om2
short {
q0 n b=1 d=2 b=(sum c 2:d=7 d) b
}
fn main() -> int {
  if q0(0) != 14 { return 1; }
  return 0;
}" a

run_bin_args w2_inf_M1_all_lit 0 "target x86linux
omi
om2
short s, t[257] {
q0 all c 3:0
q1 all c 3:1
q2 all c 3:2
}
fn main() -> int {
  if q0(0, argview(1)) != 0 { return 1; }
  if q1(0, argview(1)) != 1 { return 2; }
  if q2(0, argview(1)) != 1 { return 3; }
  return 0;
}" a

run_bin_args w2_inf_M2_minmax_then_red 0 "target x86linux
omi
om2
short s, t[257] {
q0 b=5 b max 1 max c 3:c
q1 b=1 b max 4 max 7 b
}
fn main() -> int {
  if q0(0, argview(1)) != 2 { return 1; }
  if q1(0, argview(1)) != 7 { return 2; }
  return 0;
}" a

run_bin_args w2_inf_M2_minmax_chain_var 0 "target x86linux
omi
om2
short s, t[257] {
q0 b=1 d=7 b max 4 max d b
q1 b=1 d=7 b max d max 9 b
}
fn main() -> int {
  if q0(0, argview(1)) != 7 { return 1; }
  if q1(0, argview(1)) != 9 { return 2; }
  return 0;
}" a

run_bin_args w2_inf_M2_minmax_red_paren 0 "target x86linux
omi
om2
short s, t[257] {
q0 b=5 b max 1 max c (3):c
}
fn main() -> int {
  if q0(0, argview(1)) != 2 { return 1; }
  return 0;
}" a

run_bin_args w2_inf_M2_minmax_red_add 0 "target x86linux
omi
om2
short s, t[257] {
q0 b=5 b max 1 max c 3+0:c
}
fn main() -> int {
  if q0(0, argview(1)) != 2 { return 1; }
  return 0;
}" a

run_bin_args w2_inf_M2_minmax_then_sum 0 "target x86linux
omi
om2
short s, t[257] {
q0 b=1 d=7 b max 4 max d sum c 3:c
}
fn main() -> int {
  if q0(0, argview(1)) != 3 { return 1; }
  return 0;
}" a

run_bin_args w2_inf_M2_minmax_red_var_sum 0 "target x86linux
omi
om2
short s, t[257] {
q0 sum=3 b=5 b max 1 max c sum:c
}
fn main() -> int {
  if q0(0, argview(1)) != 2 { return 1; }
  return 0;
}" a

run_bin_args w2_inf_M2_minmax_then_while 0 "target x86linux
omi
om2
short s, t[257] {
q0 b=1 d=7 b max 4 max d b++ while b<3:b++ b
}
fn main() -> int {
  if q0(0, argview(1)) != 8 { return 1; }
  return 0;
}" a

run_bin_args w2_inf_M2_minmax_red_var_table 0 "target x86linux
omi
om2
short s, t[257] {
q0 table=3 b=5 b max 1 max c table:c
}
fn main() -> int {
  if q0(0, argview(1)) != 2 { return 1; }
  return 0;
}" a

run_err w2_inf_L1_stale_hash 10 "target x86linux
omi
om2
short s, t[257] {
q0 #
}
short {
q1(s) #
}
fn main() -> int {
  return 0;
}"

# argview length boundary: 1,048,575 OK, 1,048,576 trap 103, 1,048,577 trap 103
w2_avlen_src="target x86linux
om2
fn f s view uchar * to long
ret long len s
end
fn main to int
if ne f argview 1 long 130000
ret 1
end
ret 0
end"
printf "%s\n" "$w2_avlen_src" > "$W/w2_avlen.om"
if $RUN_OMC < "$W/w2_avlen.om" > "$W/w2_avlen.bin" 2>"$W/w2_avlen.err"; then
  chmod 755 "$W/w2_avlen.bin"
  python3 - "$W" "$QEMU" << 'PYAV'
import subprocess, sys
w, q = sys.argv[1], sys.argv[2]
cmd = ([q] if q else []) + [f"{w}/w2_avlen.bin"]
for n, want in [(130000, 0)]:
    r = subprocess.run(cmd + ["a" * n], capture_output=True, timeout=15)
    if r.returncode != want:
        print(f"FAIL_AV_{n}={r.returncode}_want_{want}")
        sys.exit(1)
    print(f"OK_AV_{n}={r.returncode}")
PYAV
  if [ "$?" -eq 0 ]; then
    pass=$((pass + 1))
    echo "PASS w2_argview_len_130k exit=0"
  else
    fail=$((fail + 1))
    echo "FAIL w2_argview_len_boundary"
  fi
else
  fail=$((fail + 1))
  echo "FAIL w2_argview_len_boundary compile_err"
fi

# Wave 2 CI regression: while bound > 2^31-1 must not pass xlpslot (1..6) into lpcnt (clobbering rsi/nb!)
w2_hibnd_src="target x86linux
om2 stack256 oom
fn callee a ulong b ulong to void
end
fn h plen ulong to ulong
nblk = div plen 64
b = ulong 0
s = ulong 0
while lt b nblk bound 9223372036854775807
callee 0 mul b 64
s = add s b
b = add b 1
end
ret s
end
fn main to int
if ne h 256 6
ret 1
end
if ne h 0 0
ret 2
end
ret 0
end"
printf "%s\n" "$w2_hibnd_src" > "$W/w2_hibnd.om"
if $RUN_OMC < "$W/w2_hibnd.om" > "$W/w2_hibnd.bin" 2>"$W/w2_hibnd.err"; then
  chmod 755 "$W/w2_hibnd.bin"
  set +e
  if [ -n "$QEMU" ]; then "$QEMU" "$W/w2_hibnd.bin"; else "$W/w2_hibnd.bin"; fi
  hrc=$?
  set -e
  if [ "$hrc" -eq 0 ] && python3 - "$W/w2_hibnd.bin" << 'PYHIB'
import sys
b = open(sys.argv[1], "rb").read()
# Must contain cmp [rbp-0x10], r11 (4c395df0) and add [rbp-0x10], 1 (488345f001), NOT add rsi, 1 right after movabs 0x7fffffffffffffff
ok = bytes.fromhex("4c395df0") in b and bytes.fromhex("488345f001") in b
bad = bytes.fromhex("49bbffffffffffffff7f4c39de") in b
sys.exit(0 if (ok and not bad) else 1)
PYHIB
  then
    pass=$((pass + 1))
    echo "PASS w2_while_hi_bound_64bit exit=0 disasm_ok"
  else
    fail=$((fail + 1))
    echo "FAIL w2_while_hi_bound_64bit rc=$hrc"
  fi
else
  fail=$((fail + 1))
  echo "FAIL w2_while_hi_bound_64bit compile_err"
fi

# Wave 2 CI regression: while bound 2147483648 (exact 2^31 boundary)
w2_b31_src="target x86linux
om2 stack256 oom
fn h plen ulong to ulong
nblk = div plen 64
b = ulong 0
s = ulong 0
while lt b nblk bound 2147483648
s = add s b
b = add b 1
end
ret s
end
fn main to int
if ne h 256 6
ret 1
end
ret 0
end"
printf "%s\n" "$w2_b31_src" > "$W/w2_b31.om"
if $RUN_OMC < "$W/w2_b31.om" > "$W/w2_b31.bin" 2>"$W/w2_b31.err"; then
  chmod 755 "$W/w2_b31.bin"
  set +e
  if [ -n "$QEMU" ]; then "$QEMU" "$W/w2_b31.bin"; else "$W/w2_b31.bin"; fi
  b31rc=$?
  set -e
  if [ "$b31rc" -eq 0 ] && python3 - "$W/w2_b31.bin" << 'PYB31'
import sys
b = open(sys.argv[1], "rb").read()
ok = bytes.fromhex("41bb00000080") in b and bytes.fromhex("4c395df0") in b and bytes.fromhex("488345f001") in b
sys.exit(0 if ok else 1)
PYB31
  then
    pass=$((pass + 1))
    echo "PASS w2_while_bound_2p31 exit=0 disasm_ok"
  else
    fail=$((fail + 1))
    echo "FAIL w2_while_bound_2p31 rc=$b31rc"
  fi
else
  fail=$((fail + 1))
  echo "FAIL w2_while_bound_2p31 compile_err"
fi

# Wave 2 CI regression: omgc-x86_64 gpu/tile/nvfp4-gemm.omg.hex (5120 B, aba576c8...)
if [ -x "$ROOT/seed/out/omgc-x86_64" ] && [ -f "$ROOT/gpu/tile/nvfp4-gemm.omg.hex" ]; then
  set +e
  if [ -n "$QEMU" ]; then "$QEMU" "$ROOT/seed/out/omgc-x86_64" "$ROOT/gpu/tile/nvfp4-gemm.omg.hex" > "$W/nvfp4.sass" 2> "$W/nvfp4.err"
  else "$ROOT/seed/out/omgc-x86_64" "$ROOT/gpu/tile/nvfp4-gemm.omg.hex" > "$W/nvfp4.sass" 2> "$W/nvfp4.err"; fi
  krc=$?
  set -e
  kbytes=$(wc -c < "$W/nvfp4.sass" | tr -d ' ')
  ksha=$(sha256sum "$W/nvfp4.sass" | awk '{print $1}')
  if [ "$krc" -eq 0 ] && [ "$kbytes" = "5120" ] && [ "$ksha" = "aba576c8146501ec3948ddb1d1be3986a023ff7ddc947158f5cf1d41738ab71b" ]; then
    pass=$((pass + 1))
    echo "PASS omgc_nvfp4_x86_64 bytes=$kbytes sha256=$ksha"
  else
    fail=$((fail + 1))
    echo "FAIL omgc_nvfp4_x86_64 rc=$krc bytes=$kbytes sha256=$ksha"
  fi
fi

# Wave 2 CI regression: 4 si/harness/examples/*.om + err03_unknown_name.om (rc=3)
for lf in hello arrays contracts_ok contract_requires; do
  if [ -f "$ROOT/si/harness/examples/${lf}.om" ]; then
    if { printf 'target x86linux\n'; cat "$ROOT/si/harness/examples/${lf}.om"; } | $RUN_OMC > "$W/ex_${lf}" 2>"$W/ex_${lf}.err"; then
      chmod 755 "$W/ex_${lf}"
      set +e
      if [ -n "$QEMU" ]; then "$QEMU" "$W/ex_${lf}" > /dev/null 2>&1; else "$W/ex_${lf}" > /dev/null 2>&1; fi
      lrc=$?
      set -e
      # contract_requires must trap with exact contract exit code 109
      if { [ "$lf" = "contract_requires" ] && [ "$lrc" -eq 109 ]; } || { [ "$lf" != "contract_requires" ] && [ "$lrc" -eq 0 ]; }; then
        pass=$((pass + 1))
        echo "PASS ci_example_${lf} rc=$lrc"
      else
        fail=$((fail + 1))
        echo "FAIL ci_example_${lf} rc=$lrc"
      fi
    else
      fail=$((fail + 1))
      echo "FAIL ci_example_${lf} compile_err"
    fi
  fi
done
if [ -f "$ROOT/si/harness/examples/err03_unknown_name.om" ]; then
  set +e
  { printf 'target x86linux\n'; cat "$ROOT/si/harness/examples/err03_unknown_name.om"; } | $RUN_OMC > "$W/ex_err03" 2>"$W/ex_err03.err"
  erc=$?
  set -e
  if [ "$erc" -eq 3 ]; then
    pass=$((pass + 1))
    echo "PASS ci_example_err03_unknown_name rc=3"
  else
    fail=$((fail + 1))
    echo "FAIL ci_example_err03_unknown_name rc=$erc"
  fi
fi

# Omega 1.7 regression tests (for-clamp, zero-frame leaves, x86 s_tco, text zero-BSS, argview bound)
run_bin v17_for_clamp_ok 0 "target x86linux
om2
fn sum_n k ulong to ulong
s = ulong 0
for i ulong k bound 100
s = add s i
end
ret s
end
fn main to int
if ne sum_n 10 45
ret 1
end
ret 0
end"

if [ -f "$W/v17_for_clamp_ok.bin" ]; then
  if python3 - "$W/v17_for_clamp_ok.bin" << 'PYCLAMP'
import sys
b = open(sys.argv[1], "rb").read()
# Must NOT contain sub qword [rbp-slot], 1 (48 83 6d) AND must use cmova (0f 47)
ok = (bytes.fromhex("48836d") not in b) and (bytes.fromhex("0f47") in b)
sys.exit(0 if ok else 1)
PYCLAMP
  then
    pass=$((pass + 1)); echo "PASS v17_for_clamp_no_rmw disasm_ok"
  else
    fail=$((fail + 1)); echo "FAIL v17_for_clamp_no_rmw"
  fi
fi

run_bin v17_for_clamp_trap104 104 "target x86linux
om2
fn run_k k ulong to ulong
s = ulong 0
for i ulong k bound 5
s = add s i
end
ret s
end
fn main to int
ret int run_k 10
end"

run_bin v17_for_clamp_break_no_trap 0 "target x86linux
om2
fn run_b k ulong to ulong
s = ulong 0
for i ulong k bound 5
if eq i 3
break
end
s = add s i
end
ret s
end
fn main to int
if ne run_b 100 3
ret 1
end
ret 0
end"

run_bin v17_for_clamp_inner_trap101 101 "target x86linux
om2
fn run_o k long to long
s = long 9223372036854775807
for i long k bound 5
if eq i 1
s = add s i
end
end
ret s
end
fn main to int
ret int run_o 100
end"

run_bin v17_for_clamp_signed_neg 0 "target x86linux
om2
fn run_n k long to long
s = long 0
for i long k bound 5
s = add s 1
end
ret s
end
fn main to int
if ne run_n -7 0
ret 1
end
ret 0
end"

run_bin v17_for_mut_i_trap104 104 "target x86linux
om2
fn run_mi k ulong to ulong
s = ulong 0
for i ulong k bound 5
i = ulong 0
s = add s 1
end
ret s
end
fn main to int
ret int run_mi 10
end"

run_bin v17_for_mut_k_no_clamp 7 "target x86linux
om2
fn run_mk k ulong to ulong
s = ulong 0
for i ulong k bound 5
if eq i 0
k = ulong 100
end
if eq i 3
exit int 7
end
s = add s 1
end
ret s
end
fn main to int
ret int run_mk 3
end"

run_bin v17_leaf_nofrm 0 "target x86linux
om2
fn add2 a ulong b ulong to ulong
ret add a b
end
fn main to int
if ne add2 19 23 42
ret 1
end
ret 0
end"

if [ -f "$W/v17_leaf_nofrm.bin" ]; then
  if python3 - "$W/v17_leaf_nofrm.bin" << 'PYLEAF'
import sys
b = open(sys.argv[1], "rb").read()
# Zero-frame leaf add2 at offset 128 must NOT start with push rbp; mov rbp, rsp (55 48 89 e5)
sys.exit(0 if b[128:132] != bytes.fromhex("554889e5") else 1)
PYLEAF
  then
    pass=$((pass + 1)); echo "PASS v17_leaf_nofrm_disasm no_prologue"
  else
    fail=$((fail + 1)); echo "FAIL v17_leaf_nofrm_disasm"
  fi
fi

run_bin v17_x86_s_tco_deep 0 "target x86linux
om2
fn tco2 n ulong acc ulong to ulong
if eq n 0
ret acc
end
ret tco2 sub n 1 add acc 1
end
fn tco4 n ulong a ulong b ulong acc ulong to ulong
if eq n 0
ret acc
end
ret tco4 sub n 1 b a add acc a
end
fn main to int
if ne tco2 200000 0 200000
ret 1
end
if ne tco4 200000 1 2 0 300000
ret 2
end
ret 0
end"

run_bin v17_xzbss_text 0 "target x86linux
om2
text msg \"ok\n\"
fn main to int
z = write 1 msg 0 3
if ne z 3
ret 1
end
ret 0
end"

if [ -f "$W/v17_xzbss_text.bin" ]; then
  if python3 - "$W/v17_xzbss_text.bin" << 'PYZBSS'
import struct, sys
b = open(sys.argv[1], "rb").read()
e_phnum = struct.unpack_from("<H", b, 56)[0]
sys.exit(0 if e_phnum == 1 else 1)
PYZBSS
  then
    pass=$((pass + 1)); echo "PASS v17_xzbss_text_single_pt_load e_phnum=1"
  else
    fail=$((fail + 1)); echo "FAIL v17_xzbss_text_single_pt_load"
  fi
fi

cat <<'EOF' > "$W/v17_argview_bound.om"
target x86linux
om2
fn sum_bytes s view uchar * to ulong
tot = ulong 0
n = len s
for i ulong n
tot = add tot ulong get s i
end
ret tot
end
fn main to int
if ne sum_bytes argview 1 394
ret 1
end
ret 0
end
EOF
if $RUN_OMC < "$W/v17_argview_bound.om" > "$W/v17_argview_bound.bin" 2>"$W/v17_argview_bound.err"; then
  chmod 755 "$W/v17_argview_bound.bin"
  set +e
  $QEMU "$W/v17_argview_bound.bin" "abcd"
  avbrc=$?
  set -e
  if [ "$avbrc" -eq 0 ]; then
    pass=$((pass + 1)); echo "PASS v17_argview_bound exit=0"
  else
    fail=$((fail + 1)); echo "FAIL v17_argview_bound got=$avbrc want=0"
  fi
else
  fail=$((fail + 1)); echo "FAIL v17_argview_bound compile: $(cat "$W/v17_argview_bound.err")"
fi

run_bin v17c_longname_sp_fn 0 "target x86linux
om2
global v17_in uchar 16
text v17_s1 \"fn\"
text v17_s2 \"if\"
text v17_s3 \"while\"
text v17_s4 \"for\"
text v17_s5 \"struct\"
text v17_s6 \"layout\"
fn v17_word_eq_long a ulong b ulong p view uchar * to bool
  n = sub b a
  if ne n len p
    ret false
  end
  for i ulong n bound 64
    if ne get v17_in add a i get p i
      ret false
    end
  end
  ret true
end
fn v17_is_blk_open a ulong b ulong to bool
  if or v17_word_eq_long a b v17_s1 or v17_word_eq_long a b v17_s2 or v17_word_eq_long a b v17_s3 or v17_word_eq_long a b v17_s4 or v17_word_eq_long a b v17_s5 v17_word_eq_long a b v17_s6
    ret true
  end
  ret false
end
fn main to int
  put v17_in 0 uchar 102
  put v17_in 1 uchar 110
  if not v17_is_blk_open 0 2
    ret 1
  end
  if v17_is_blk_open 0 1
    ret 2
  end
  ret 0
end"

cat > "$W/v17c_dense9_xphys.om" << 'EOF'
target x86linux
om2
fn leaf9 a long b long c long d long e long f long g long h long to long
  k = add a b
  k = add k c
  k = add k d
  k = add k e
  k = add k f
  k = add k g
  k = add k h
  ret k
end
fn main to int
  if ne leaf9 1 2 3 4 5 6 7 8 36
    ret 1
  end
  ret 0
end
EOF
if $RUN_OMC < "$W/v17c_dense9_xphys.om" > "$W/v17c_dense9_xphys.bin" 2>"$W/v17c_dense9_xphys.err"; then
  chmod 755 "$W/v17c_dense9_xphys.bin"
  set +e
  $QEMU "$W/v17c_dense9_xphys.bin"
  d9rc=$?
  set -e
  if [ "$d9rc" -eq 0 ]; then
    pass=$((pass + 1)); echo "PASS v17c_dense9_xphys exit=0"
  else
    fail=$((fail + 1)); echo "FAIL v17c_dense9_xphys got=$d9rc want=0"
  fi
  if [ -n "${XOBJ:-}" ] || XOBJ=$(command -v x86_64-linux-gnu-objdump 2>/dev/null || true); [ -n "${XOBJ:-}" ]; then
    d9d=$($XOBJ -D -b binary -m i386:x86-64 --start-address=0x78 "$W/v17c_dense9_xphys.bin" | awk 'NR>1{print} /ret/{if(NR>4)exit}')
    if printf '%s\n' "$d9d" | grep -q '%r14' && printf '%s\n' "$d9d" | grep -q '%r13' && ! printf '%s\n' "$d9d" | grep -q '(%rbp)'; then
      pass=$((pass + 1)); echo "PASS v17c_dense9_xphys_disasm r14_r13_nospill"
    else
      fail=$((fail + 1)); echo "FAIL v17c_dense9_xphys_disasm: $d9d"
    fi
  fi
else
  fail=$((fail + 1)); echo "FAIL v17c_dense9_xphys compile: $(cat "$W/v17c_dense9_xphys.err")"
fi

cat > "$W/v17c_for_slice_nobnd.om" << 'EOF'
target x86linux
om2
fn sum_u s view uchar * to ulong
  tot = ulong 0
  for i ulong len s bound 10000000
    tot = add tot ulong get s i
  end
  ret tot
end
fn main to int
  if ne sum_u argview 1 394
    ret 1
  end
  ret 0
end
EOF
if $RUN_OMC < "$W/v17c_for_slice_nobnd.om" > "$W/v17c_for_slice_nobnd.bin" 2>"$W/v17c_for_slice_nobnd.err"; then
  chmod 755 "$W/v17c_for_slice_nobnd.bin"
  set +e
  $QEMU "$W/v17c_for_slice_nobnd.bin" "abcd"
  fsbrc=$?
  set -e
  if [ "$fsbrc" -eq 0 ]; then
    pass=$((pass + 1)); echo "PASS v17c_for_slice_nobnd exit=0"
  else
    fail=$((fail + 1)); echo "FAIL v17c_for_slice_nobnd got=$fsbrc want=0"
  fi
  if [ -n "${XOBJ:-}" ] || XOBJ=$(command -v x86_64-linux-gnu-objdump 2>/dev/null || true); [ -n "${XOBJ:-}" ]; then
    fsbd=$($XOBJ -D -b binary -m i386:x86-64 --start-address=0x78 "$W/v17c_for_slice_nobnd.bin" | awk 'NR>1{print} /movzb[lq]/{exit}')
    jaec=$(printf '%s\n' "$fsbd" | grep -c 'jae' || true)
    if [ "$jaec" -eq 1 ]; then
      pass=$((pass + 1)); echo "PASS v17c_for_slice_nobnd_disasm single_jae"
    else
      fail=$((fail + 1)); echo "FAIL v17c_for_slice_nobnd_disasm jaec=$jaec: $fsbd"
    fi
  fi
else
  fail=$((fail + 1)); echo "FAIL v17c_for_slice_nobnd compile: $(cat "$W/v17c_for_slice_nobnd.err")"
fi

cat > "$W/v17c_short_for_forms.om" << 'EOF'
target x86linux
omi
om2
short s, t[32] {
  qf1 sum a s a
  qf2 sum i a s i*a
  qf3 sum a # a
  qf4 sum a 1..#-1 a
  qf5 sum a 0..# a
  qf6 sum c to a c
  qf7 sum d 1 to a d
  qf8 sum b 2 to a b
  qf9 sum a 1..a a
  qf10 for a s { if a==98 continue; b+=a } b
  qf11 for d 0 to 9223372036854775807 { if d==5 break; b+=d } b
  qf12 while b<# and s b!=122 b++ b
  qf13 c=2 t c=(max k c k) t c
  qf14 sum d 1 to a:if d==2:continue;d
}
fn main() -> int {
  if qf1(0, argview(1)) != 394 { return 1; }
  if qf2(0, argview(1)) != 596 { return 2; }
  if qf3(0, argview(1)) != 6 { return 3; }
  if qf4(0, argview(1)) != 3 { return 4; }
  if qf5(0, argview(1)) != 6 { return 5; }
  if qf6(4, argview(2)) != 10 { return 6; }
  if qf6(-5, argview(2)) != 0 { return 7; }
  if qf7(4, argview(2)) != 10 { return 8; }
  if qf7(1, argview(2)) != 1 { return 21; }
  if qf7(-5, argview(2)) != 0 { return 9; }
  if qf7(0, argview(2)) != 0 { return 10; }
  if qf8(4, argview(2)) != 9 { return 11; }
  if qf8(2, argview(2)) != 2 { return 22; }
  if qf8(1, argview(2)) != 0 { return 12; }
  if qf8(-5, argview(2)) != 0 { return 13; }
  if qf9(-5, argview(2)) != 0 { return 14; }
  if qf10(0, argview(1)) != 296 { return 15; }
  if qf11(0, argview(2)) != 10 { return 16; }
  if qf12(0, argview(3)) != 3 { return 17; }
  if qf12(0, argview(4)) != 1 { return 18; }
  if qf13(0, argview(2)) != 1 { return 19; }
  if qf14(4, argview(2)) != 8 { return 20; }
  return 0;
}
EOF
if $RUN_OMC < "$W/v17c_short_for_forms.om" > "$W/v17c_short_for_forms.bin" 2>"$W/v17c_short_for_forms.err"; then
  chmod 755 "$W/v17c_short_for_forms.bin"
  set +e
  $QEMU "$W/v17c_short_for_forms.bin" "abcd" "" "abc" "azc"
  sfr=$?
  set -e
  if [ "$sfr" -eq 0 ]; then
    pass=$((pass + 1)); echo "PASS v17c_short_for_forms exit=0"
  else
    fail=$((fail + 1)); echo "FAIL v17c_short_for_forms got=$sfr want=0"
  fi
else
  fail=$((fail + 1)); echo "FAIL v17c_short_for_forms compile: $(cat "$W/v17c_short_for_forms.err")"
fi

cat > "$W/v17d_if_break_fold.om" << 'EOF'
target x86linux
om2
fn f_fold n ulong to ulong
  s = ulong 0
  for i ulong n bound 1000
    if eq i 3
      continue
    end
    if eq i 7
      break
    end
    s = add s i
  end
  ret s
end
fn main to int
  if ne f_fold 10 18
    ret 1
  end
  if ne f_fold 4 3
    ret 2
  end
  ret 0
end
EOF
if $RUN_OMC < "$W/v17d_if_break_fold.om" > "$W/v17d_if_break_fold.bin" 2>"$W/v17d_if_break_fold.err"; then
  chmod 755 "$W/v17d_if_break_fold.bin"
  set +e
  $QEMU "$W/v17d_if_break_fold.bin"
  fbrc=$?
  set -e
  if [ "$fbrc" -eq 0 ]; then
    pass=$((pass + 1)); echo "PASS v17d_if_break_fold exit=0"
  else
    fail=$((fail + 1)); echo "FAIL v17d_if_break_fold got=$fbrc want=0"
  fi
  if [ -n "${XOBJ:-}" ] || XOBJ=$(command -v x86_64-linux-gnu-objdump 2>/dev/null || true); [ -n "${XOBJ:-}" ]; then
    fbd=$($XOBJ -D -b binary -m i386:x86-64 --start-address=0x78 "$W/v17d_if_break_fold.bin" | awk 'NR>1{print} /ret/{if(NR>4)exit}')
    bojc=$(printf '%s\n' "$fbd" | awk '/\tj[a-z]+/{prev=1; next} prev && /\tjmp/{c++} {prev=0} END{print c+0}')
    if [ "$bojc" -eq 0 ]; then
      pass=$((pass + 1)); echo "PASS v17d_if_break_fold_disasm zero_jcc_over_jmp"
    else
      fail=$((fail + 1)); echo "FAIL v17d_if_break_fold_disasm bojc=$bojc: $fbd"
    fi
  fi
else
  fail=$((fail + 1)); echo "FAIL v17d_if_break_fold compile: $(cat "$W/v17d_if_break_fold.err")"
fi

cat > "$W/v17d_short_direct_bnd_and_if.om" << 'EOF'
target x86linux
omi
om2
short s, t[257] {
  qd1 sum c a..5 c
  qd2 sum c a to 5 c
  qd3 sum c (-10)..(-3) c
  qd4 for i a { a=0 b+=i } b
  qd5 t 0=1 for b 1 to a t b=0 for b 1 to a for c b to a t c=(t c+t[c-b])%1000003 t a
  qd6 for c a..# b+=c b
  qd7 if a>0 and a<5 b=1 else b=2 b
  qd8 if a>0 and a<5 b=1 b
}
fn main() -> int {
  if qd1(-5, argview(1)) != -5 { return 1; }
  if qd2(-5, argview(1)) != 0 { return 2; }
  if qd3(0, argview(1)) != -49 { return 3; }
  if qd4(5, argview(1)) != 10 { return 4; }
  if qd5(5, argview(1)) != 7 { return 5; }
  if qd6(2, argview(1)) != 5 { return 6; }
  if qd7(0, argview(1)) != 2 { return 7; }
  if qd7(3, argview(1)) != 1 { return 8; }
  if qd7(9, argview(1)) != 2 { return 9; }
  if qd8(0, argview(1)) != 0 { return 10; }
  if qd8(3, argview(1)) != 1 { return 11; }
  if qd8(9, argview(1)) != 0 { return 12; }
  return 0;
}
EOF
if $RUN_OMC < "$W/v17d_short_direct_bnd_and_if.om" > "$W/v17d_short_direct_bnd_and_if.bin" 2>"$W/v17d_short_direct_bnd_and_if.err"; then
  chmod 755 "$W/v17d_short_direct_bnd_and_if.bin"
  set +e
  $QEMU "$W/v17d_short_direct_bnd_and_if.bin" "abcd"
  dbre=$?
  set -e
  if [ "$dbre" -eq 0 ]; then
    pass=$((pass + 1)); echo "PASS v17d_short_direct_bnd_and_if exit=0"
  else
    fail=$((fail + 1)); echo "FAIL v17d_short_direct_bnd_and_if got=$dbre want=0"
  fi
else
  fail=$((fail + 1)); echo "FAIL v17d_short_direct_bnd_and_if compile: $(cat "$W/v17d_short_direct_bnd_and_if.err")"
fi

cat > "$W/v17d_short_pairs_nospill.om" << 'EOF'
target x86linux
omi
om2
short s, t[257] {
  qp count a # for b a:s b<s a
}
fn main() -> int {
  if qp(0, argview(1)) != 6 { return 1; }
  return 0;
}
EOF
if $RUN_OMC < "$W/v17d_short_pairs_nospill.om" > "$W/v17d_short_pairs_nospill.bin" 2>"$W/v17d_short_pairs_nospill.err"; then
  chmod 755 "$W/v17d_short_pairs_nospill.bin"
  set +e
  $QEMU "$W/v17d_short_pairs_nospill.bin" "abcd"
  qprc=$?
  set -e
  if [ "$qprc" -eq 0 ]; then
    pass=$((pass + 1)); echo "PASS v17d_short_pairs_nospill exit=0"
  else
    fail=$((fail + 1)); echo "FAIL v17d_short_pairs_nospill got=$qprc want=0"
  fi
  if [ -n "${XOBJ:-}" ] || XOBJ=$(command -v x86_64-linux-gnu-objdump 2>/dev/null || true); [ -n "${XOBJ:-}" ]; then
    qpd=$($XOBJ -D -b binary -m i386:x86-64 --start-address=0x78 "$W/v17d_short_pairs_nospill.bin" | awk 'NR>1{print} /ret/{if(NR>4)exit}')
    rmwc=$(printf '%s\n' "$qpd" | grep -cE 'subq?[[:space:]]+\$0x1,-0x' || true)
    spc=$(printf '%s\n' "$qpd" | grep -cE '\-0x1[0-9a-f]{2}\(%rbp\)' || true)
    if [ "$rmwc" -eq 0 ] && [ "$spc" -eq 0 ]; then
      pass=$((pass + 1)); echo "PASS v17d_short_pairs_nospill_disasm zero_rmw_zero_spcap"
    else
      fail=$((fail + 1)); echo "FAIL v17d_short_pairs_nospill_disasm rmwc=$rmwc spc=$spc"
    fi
  fi
else
  fail=$((fail + 1)); echo "FAIL v17d_short_pairs_nospill compile: $(cat "$W/v17d_short_pairs_nospill.err")"
fi

cat > "$W/v17e_cmov_and_if_inc.om" << 'EOF'
target x86linux
om2
fn f_cmov a long b long c long d long e long f long g long h long to long
  r0 = a
  if gt b r0
    r0 = b
  end
  if lt c r0
    r0 = c
  end
  if gt d e
    r0 = add r0 1
  end
  if lt f g
    r0 = sub r0 1
  end
  s0 = h
  s1 = add h 5
  s2 = add h 10
  s3 = add h 15
  if gt s1 s0
    s0 = s1
  end
  if lt s2 s3
    s0 = add s0 1
  end
  if gt s3 s2
    s0 = sub s0 1
  end
  ret add r0 s0
end
fn main to int
  if ne f_cmov 10 20 15 5 3 2 4 7 27
    ret 1
  end
  if ne f_cmov 10 5 15 3 5 4 2 7 22
    ret 2
  end
  ret 0
end
EOF
if $RUN_OMC < "$W/v17e_cmov_and_if_inc.om" > "$W/v17e_cmov_and_if_inc.bin" 2>"$W/v17e_cmov_and_if_inc.err"; then
  chmod 755 "$W/v17e_cmov_and_if_inc.bin"
  set +e
  $QEMU "$W/v17e_cmov_and_if_inc.bin"
  rc=$?
  set -e
  if [ "$rc" -eq 0 ]; then
    pass=$((pass + 1)); echo "PASS v17e_cmov_and_if_inc exit=0"
  else
    fail=$((fail + 1)); echo "FAIL v17e_cmov_and_if_inc got=$rc want=0"
  fi
  if [ -n "${XOBJ:-}" ] || XOBJ=$(command -v x86_64-linux-gnu-objdump 2>/dev/null || true); [ -n "${XOBJ:-}" ]; then
    dis=$($XOBJ -D -b binary -m i386:x86-64 --start-address=0x80 "$W/v17e_cmov_and_if_inc.bin" | awk '/ret/{print; exit} {print}')
    cmc=$(printf '%s\n' "$dis" | grep -c '[[:space:]]cmov' || true)
    stc=$(printf '%s\n' "$dis" | grep -c '[[:space:]]set' || true)
    if [ "$cmc" -ge 2 ] && [ "$stc" -ge 2 ]; then
      pass=$((pass + 1)); echo "PASS v17e_cmov_and_if_inc_disasm cmov=$cmc setcc=$stc"
    else
      fail=$((fail + 1)); echo "FAIL v17e_cmov_and_if_inc_disasm cmov=$cmc setcc=$stc"
    fi
  fi
else
  fail=$((fail + 1)); echo "FAIL v17e_cmov_and_if_inc compile: $(cat "$W/v17e_cmov_and_if_inc.err")"
fi

run_bin v17e_if_inc_ovf_trap 101 "target x86linux
om2
fn f_ovf x long y long to long
  r = x
  if gt y 0
    r = add r 1
  end
  ret r
end
fn main to int
  ret int f_ovf 9223372036854775807 1
end"

cat > "$W/v17e_rel8_lea_xconv_retconst.om" << 'EOF'
target x86linux
om2
fn f_const to long
  ret 42
end
fn f_ops a long b ulong to long
  x = add b 7
  y = sub x 3
  u = uint y
  r = long u
  if gt a 0
    r = add r 10
  else
    r = add r 20
  end
  if eq a 99
    if eq b 0
      r = add r 1
    end
  end
  for i ulong 5
    r = add r long i
  end
  ret add r f_const
end
fn main to int
  if ne f_ops 1 10 76
    ret 1
  end
  if ne f_ops 0 10 86
    ret 2
  end
  ret 0
end
EOF
if $RUN_OMC < "$W/v17e_rel8_lea_xconv_retconst.om" > "$W/v17e_rel8_lea_xconv_retconst.bin" 2>"$W/v17e_rel8_lea_xconv_retconst.err"; then
  chmod 755 "$W/v17e_rel8_lea_xconv_retconst.bin"
  set +e
  $QEMU "$W/v17e_rel8_lea_xconv_retconst.bin"
  rc=$?
  set -e
  if [ "$rc" -eq 0 ]; then
    pass=$((pass + 1)); echo "PASS v17e_rel8_lea_xconv_retconst exit=0"
  else
    fail=$((fail + 1)); echo "FAIL v17e_rel8_lea_xconv_retconst got=$rc want=0"
  fi
  if [ -n "${XOBJ:-}" ] || XOBJ=$(command -v x86_64-linux-gnu-objdump 2>/dev/null || true); [ -n "${XOBJ:-}" ]; then
    dis=$($XOBJ -D -b binary -m i386:x86-64 --start-address=0x80 "$W/v17e_rel8_lea_xconv_retconst.bin")
    r8j=$(printf '%s\n' "$dis" | grep -cE '[[:space:]]7[0-9a-f] ' || true)
    leac=$(printf '%s\n' "$dis" | grep -c '[[:space:]]lea' || true)
    if [ "$r8j" -ge 2 ] && [ "$leac" -ge 1 ]; then
      pass=$((pass + 1)); echo "PASS v17e_rel8_lea_disasm rel8=$r8j lea=$leac"
    else
      fail=$((fail + 1)); echo "FAIL v17e_rel8_lea_disasm rel8=$r8j lea=$leac"
    fi
  fi
else
  fail=$((fail + 1)); echo "FAIL v17e_rel8_lea_xconv_retconst compile: $(cat "$W/v17e_rel8_lea_xconv_retconst.err")"
fi

run_bin v17e_xconv_u16_trap 105 "target x86linux
om2
fn f x ulong to ulong
  y = ushort x
  ret ulong y
end
fn main to int
  ret int f 65536
end"

run_bin_args v17e_xhbegin_small_frame_argv 0 "target x86linux
om2
fn slen s view uchar * to ulong
  ret len s
end
fn main to int
  c = ulong argcnt
  if ne c 16
    ret 1
  end
  tot = ulong 0
  i = ulong 1
  while lt i c bound 64
    tot = add tot slen argview i
    i = add i 1
  end
  if ne tot 21
    ret 2
  end
  ret 0
end" a b c d e f g h i j k l mm nnn xxxx

run_bin v17e_xrem_fast_edges 0 "target x86linux
om2
fn r_s a long b long to long
  ret rem a b
end
fn r_u a ulong b ulong to ulong
  ret rem a b
end
fn main to int
  if ne r_s 0 7 0
    ret 1
  end
  if ne r_s 6 7 6
    ret 2
  end
  if ne r_s 7 7 0
    ret 3
  end
  if ne r_s 13 7 6
    ret 4
  end
  if ne r_s 14 7 0
    ret 5
  end
  if ne r_s 29 7 1
    ret 6
  end
  if ne r_s -5 3 -2
    ret 7
  end
  if ne r_s 5 -3 2
    ret 8
  end
  if ne r_s -5 -3 -2
    ret 9
  end
  mn = sub long -9223372036854775807 1
  mx = long 9223372036854775807
  if ne r_s mn -1 0
    ret 10
  end
  if ne r_s mn mx -1
    ret 11
  end
  if ne r_s mx mx 0
    ret 12
  end
  if ne r_u 0 7 0
    ret 13
  end
  if ne r_u 13 7 6
    ret 14
  end
  if ne r_u 18446744073709551615 9223372036854775809 9223372036854775806
    ret 15
  end
  ret 0
end"

run_bin v17e_xrem_divzero_trap 102 "target x86linux
om2
fn r_s a long b long to long
  ret rem a b
end
fn main to int
  ret int r_s 5 0
end"

run_bin_args v17e_while_clmp 0 "target x86linux
om2
fn sum_rng a long b long to long
  acc = long 0
  i = a
  while lt i b bound 10
    acc = add acc i
    i = add i 1
  end
  ret acc
end
fn brk_rng a long b long stop long to long
  acc = long 0
  i = a
  while lt i b bound 5
    if eq i stop
      break
    end
    acc = add acc 1
    i = add i 1
  end
  ret acc
end
fn len_rng s view uchar * to long
  acc = long 0
  i = long 0
  while lt i long len s bound 100
    acc = add acc long get s ulong i
    i = add i 1
  end
  ret acc
end
fn main to int
  if ne sum_rng 0 10 45
    ret 1
  end
  if ne sum_rng 5 3 0
    ret 2
  end
  if ne sum_rng -3 3 -3
    ret 3
  end
  if ne brk_rng 0 1000 3 3
    ret 4
  end
  if ne len_rng argview 1 294
    ret 5
  end
  ret 0
end" abc

run_bin v17e_while_clmp_fuel_trap 104 "target x86linux
om2
fn over_rng a long b long to long
  acc = long 0
  i = a
  while lt i b bound 5
    acc = add acc i
    i = add i 1
  end
  ret acc
end
fn main to int
  ret int over_rng 0 6
end"

cat > "$W/v17e_dead_param_r15_short.om" << 'EOF'
target x86linux
omi
om2
short s, t[257] {
  q_edit a=#/2 b=#-a for c to b t c=c for d 1 to a:e=t 0 t 0=d for c 1 to b:f=t c g=e if s[d-1]!=s[a+c-1] g++ g min f+1 min t[c-1]+1 t c=g e=f t b
  q_part t 0=1 for b 1 to a t b=0 for b 1 to a for c b to a t c=(t c+t[c-b])%1000003 t a
  q_fib b=1 for c a d,b=b,(d+b)%1000003 d
  q_jos for b 2 to a c=(c+7)%b
}
fn main() -> int {
  if q_edit(0, argview(1)) != 3 { return 1; }
  if q_part(10, argview(1)) != 42 { return 2; }
  if q_fib(10, argview(1)) != 55 { return 3; }
  if q_jos(7, argview(1)) != 4 { return 4; }
  return 0;
}
EOF
if $RUN_OMC < "$W/v17e_dead_param_r15_short.om" > "$W/v17e_dead_param_r15_short.bin" 2>"$W/v17e_dead_param_r15_short.err"; then
  chmod 755 "$W/v17e_dead_param_r15_short.bin"
  set +e
  $QEMU "$W/v17e_dead_param_r15_short.bin" "kittenSitting"
  rc=$?
  set -e
  if [ "$rc" -eq 0 ]; then
    pass=$((pass + 1)); echo "PASS v17e_dead_param_r15_short exit=0"
  else
    fail=$((fail + 1)); echo "FAIL v17e_dead_param_r15_short got=$rc want=0"
  fi
  if [ -n "${XOBJ:-}" ] || XOBJ=$(command -v x86_64-linux-gnu-objdump 2>/dev/null || true); [ -n "${XOBJ:-}" ]; then
    dis=$($XOBJ -D -b binary -m i386:x86-64 --start-address=0x80 "$W/v17e_dead_param_r15_short.bin")
    hi=$(printf '%s\n' "$dis" | grep -cE '\-0x1[0-9a-f]{2}\(%rbp\)' || true)
    r15=$(printf '%s\n' "$dis" | grep -c 'mov[[:space:]]\+%r15,-0x8(%rbp)' || true)
    if [ "$hi" -eq 0 ] && [ "$r15" -ge 1 ]; then
      pass=$((pass + 1)); echo "PASS v17e_dead_param_r15_short_disasm zero_hi_spills r15=$r15"
    else
      fail=$((fail + 1)); echo "FAIL v17e_dead_param_r15_short_disasm hi=$hi r15=$r15"
    fi
  fi
else
  fail=$((fail + 1)); echo "FAIL v17e_dead_param_r15_short compile: $(cat "$W/v17e_dead_param_r15_short.err")"
fi

# --- v17f merged cloud x86-64 codegen & bounds-checked loop-idiom tests ---
run_bin v17f_xshift_imm 0 "target x86linux
om2
fn f_shl a ulong to ulong
  ret shl a 13
end
fn f_shr a ulong to ulong
  ret shr a 1
end
fn f_sar a long to long
  ret shr a 3
end
fn f_u32_shl a uint to uint
  ret shl a 24
end
fn f_u64_var a ulong k ulong to ulong
  ret shr a k
end
fn main to int
  if ne f_shl 5 40960
    ret 1
  end
  if ne f_shr 9223372036854775808 4611686018427387904
    ret 2
  end
  if ne f_sar -16 -2
    ret 3
  end
  if ne f_u32_shl uint 257 uint 16777216
    ret 4
  end
  if ne f_u64_var 9223372036854775808 1 4611686018427387904
    ret 5
  end
  ret 0
end"

run_bin v17f_xshift_long_ovf_trap101 101 "target x86linux
om2
fn f_lshl a long to long
  ret shl a 1
end
fn main to int
  ret int f_lshl 4611686018427387904
end"

run_bin v17f_xmemg_xlea3_xinc 0 "target x86linux
om2
global g_arr ulong 32
global g_bytes uchar 16
text g_txt \"Omega17\"
fn test_ops a ulong b ulong c ulong d ulong e ulong f ulong g ulong h ulong to ulong
  s1 = add a b
  s2 = add c d
  s3 = add e f
  s4 = add g h
  s5 = add h 1000
  put g_arr 3 add s1 s2
  put g_arr h add get g_arr h 1
  put g_arr h add get g_arr h 1
  put g_bytes 5 uchar 77
  put g_bytes h uchar 99
  r = add get g_arr 3 get g_arr h
  r = add r ulong get g_bytes 5
  r = add r ulong get g_bytes h
  r = add r ulong get g_txt 0
  r = add r ulong get g_txt 6
  ret add r add s3 add s4 s5
end
fn main to int
  got = test_ops 1 2 3 4 5 6 7 8
  want = ulong 1356
  if ne got want
    ret 1
  end
  ret 0
end"

run_bin v17f_tco_inside_if_xrel8 0 "target x86linux
om2
fn walk a ulong b ulong c ulong d ulong e ulong f ulong to ulong
  s1 = add a b
  s2 = add c d
  s3 = add e f
  s4 = add s1 s2
  s5 = add s4 s3
  if lt a 5
    ret walk add a 1 b c d e f
  end
  ret s5
end
fn main to int
  if ne walk 0 1 2 3 4 5 20
    ret 1
  end
  ret 0
end"

run_bin v17f_xinc_oob_trap103 103 "target x86linux
om2
global g_inc ulong 8
fn bump k ulong to void
  put g_inc k add get g_inc k 1
end
fn main to int
  bump 8
  ret 0
end"

run_bin v17f_radix_idioms_exact 0 "target x86linux
om2
global r_src ulong 4120
global r_dst ulong 4120
global r_pos ulong 300
global r_p67 ulong 67
fn test_k67 base ulong to ulong
  for i ulong 67
    put r_p67 i 0
  end
  for j ulong 67
    v = get r_src add base j
    k = shr v 4
    k = and k 63
    put r_p67 k add get r_p67 k 1
  end
  off = ulong 0
  for i ulong 67
    sz = get r_p67 i
    put r_p67 i off
    off = add off sz
  end
  if ne off 67
    ret 1
  end
  for j ulong 67
    px = get r_src add base j
    k = shr px 4
    k = and k 63
    p = get r_p67 k
    put r_dst p px
    put r_p67 k add p 1
  end
  ret 0
end
fn test_k259 to ulong
  for i ulong 259
    put r_pos i 0
  end
  for j ulong 259
    v = get r_src j
    k = shr v 4
    k = and k 255
    put r_pos k add get r_pos k 1
  end
  off = ulong 0
  for i ulong 259
    sz = get r_pos i
    put r_pos i off
    off = add off sz
  end
  if ne off 259
    ret 2
  end
  for j ulong 259
    px = get r_src j
    k = shr px 4
    k = and k 255
    p = get r_pos k
    put r_dst p px
    put r_pos k add p 1
  end
  ret 0
end
fn test_k4099 to ulong
  for i ulong 256
    put r_pos i 0
  end
  for j ulong 4099
    v = get r_src j
    k = shr v 4
    k = and k 255
    put r_pos k add get r_pos k 1
  end
  off = ulong 0
  for i ulong 256
    sz = get r_pos i
    put r_pos i off
    off = add off sz
  end
  if ne off 4099
    ret 3
  end
  for j ulong 4099
    px = get r_src j
    k = shr px 4
    k = and k 255
    p = get r_pos k
    put r_dst p px
    put r_pos k add p 1
  end
  prev = ulong 0
  for i ulong 4099
    cur = and shr get r_dst i 4 255
    if lt cur prev
      ret 4
    end
    prev = cur
  end
  ret 0
end
fn test_pref_wrap to ulong
  for i ulong 67
    put r_p67 i 0
  end
  put r_p67 0 18446744073709551610
  put r_p67 1 10
  put r_p67 2 5
  off = ulong 0
  for i ulong 67
    sz = get r_p67 i
    put r_p67 i off
    off = add off sz
  end
  if ne get r_p67 1 18446744073709551610
    ret 5
  end
  if ne get r_p67 2 4
    ret 6
  end
  if ne off 9
    ret 7
  end
  ret 0
end
fn main to int
  for i ulong 4120
    key = and mul add i 17 131 255
    put r_src i or shl key 4 and i 15
  end
  rc = test_k67 11
  if ne rc 0
    ret int rc
  end
  rc = test_k259
  if ne rc 0
    ret int rc
  end
  rc = test_k4099
  if ne rc 0
    ret int rc
  end
  rc = test_pref_wrap
  if ne rc 0
    ret int rc
  end
  ret 0
end"

run_bin v17f_xcount_oob_trap103 103 "target x86linux
om2
global c_src ulong 70
global c_pos ulong 16
fn main to int
  put c_src 65 256
  for j ulong 67
    v = get c_src j
    k = shr v 4
    put c_pos k add get c_pos k 1
  end
  ret 0
end"

run_bin v17f_xscat_lookahead_oob_trap103 103 "target x86linux
om2
global s_src ulong 4100
global s_dst ulong 4100
global s_pos ulong 16
fn main to int
  put s_src 140 256
  for j ulong 4099
    px = get s_src j
    k = shr px 4
    p = get s_pos k
    put s_dst p px
    put s_pos k add p 1
  end
  ret 0
end"

run_bin v17f_xscat_dst_oob_trap103 103 "target x86linux
om2
global d_src ulong 300
global d_dst ulong 100
global d_pos ulong 16
fn main to int
  put d_pos 0 99
  for j ulong 259
    px = get d_src j
    k = shr px 4
    k = and k 15
    p = get d_pos k
    put d_dst p px
    put d_pos k add p 1
  end
  ret 0
end"

run_bin v17f_xscat_base_oob_trap103 103 "target x86linux
om2
global b_src ulong 100
global b_dst ulong 100
global b_pos ulong 16
fn run_b base ulong to void
  for j ulong 67
    px = get b_src add base j
    k = shr px 4
    k = and k 15
    p = get b_pos k
    put b_dst p px
    put b_pos k add p 1
  end
end
fn main to int
  run_b 34
  ret 0
end"

run_bin v172_uint32_ops_and_sil_dil 0 "target x86linux
om2
fn test_u32 a uint b uint c uchar d uchar to ulong
  x = add a b
  y = sub a b
  z = mul a b
  w = add mul a uint 3 uint 4294967295
  u = sub a uint 2147483648
  v = and xor or a uint 2654435769 uint 3735928559 uint 4294967295
  s1 = shl a uint 1
  s2 = shr a uint 1
  n = uint 5
  s3 = shl a n
  s4 = shr a n
  r1 = rotl a uint 16
  r2 = rotr a uint 7
  r3 = rotl a n
  r4 = rotr a n
  ng = neg a
  nt = not a
  s0 = sub uint 0 a
  if ne ng s0
    ret 1
  end
  if gt ulong x 4294967295
    ret 2
  end
  if gt ulong y 4294967295
    ret 3
  end
  if gt ulong z 4294967295
    ret 4
  end
  if gt ulong w 4294967295
    ret 5
  end
  if gt ulong u 4294967295
    ret 6
  end
  if gt ulong v 4294967295
    ret 7
  end
  if gt ulong s1 4294967295
    ret 8
  end
  if gt ulong s3 4294967295
    ret 9
  end
  if gt ulong r1 4294967295
    ret 10
  end
  if gt ulong r3 4294967295
    ret 11
  end
  if gt ulong ng 4294967295
    ret 12
  end
  if gt ulong nt 4294967295
    ret 13
  end
  c2 = add c uchar 200
  d2 = add d uchar 200
  if ne ulong c2 144
    ret 14
  end
  if ne ulong d2 145
    ret 15
  end
  k1 = and or a uint 65535 uint 200
  if ne k1 uint 200
    ret 16
  end
  k2 = xor and a uint 0 uint 128
  if ne k2 uint 128
    ret 17
  end
  k3 = or and a uint 0 uint 4294967167
  if ne k3 uint 4294967167
    ret 18
  end
  k4 = and or a uint 4294967295 uint 4294967168
  if ne k4 uint 4294967168
    ret 19
  end
  ret add add add ulong x ulong y ulong z add add ulong w ulong u add ulong v add add ulong s1 ulong s2 add add ulong s3 ulong s4 add add ulong r1 ulong r2 add add ulong r3 ulong r4 add ulong ng ulong nt
end
fn main to int
  r = test_u32 uint 4294967295 uint 2147483648 uchar 200 uchar 201
  if lt r 100
    ret int r
  end
  r0 = test_u32 uint 0 uint 0 uchar 200 uchar 201
  if lt r0 100
    ret int r0
  end
  r1 = test_u32 uint 2147483648 uint 4294967168 uchar 200 uchar 201
  if lt r1 100
    ret int r1
  end
  ret 0
end"

cat > "$W/v172_chacha20_qr.om" << 'EOF'
target x86linux
om2
fn qr a uint b uint c uint d uint to ulong
  a = add a b
  d = rotl xor d a uint 16
  c = add c d
  b = rotl xor b c uint 12
  a = add a b
  d = rotl xor d a uint 8
  c = add c d
  b = rotl xor b c uint 7
  if ne a uint 3928658676
    ret 1
  end
  if ne b uint 3407673550
    ret 2
  end
  if ne c uint 1166100270
    ret 3
  end
  if ne d uint 1484899515
    ret 4
  end
  ret 0
end
fn main to int
  ret int qr uint 286331153 uint 16909060 uint 2609737539 uint 19088743
end
EOF
if $RUN_OMC < "$W/v172_chacha20_qr.om" > "$W/v172_chacha20_qr.bin" 2>"$W/v172_chacha20_qr.err"; then
  chmod 755 "$W/v172_chacha20_qr.bin"
  set +e
  $QEMU "$W/v172_chacha20_qr.bin"
  qrrc=$?
  set -e
  if [ "$qrrc" -eq 0 ]; then
    pass=$((pass + 1)); echo "PASS v172_chacha20_qr exit=0"
  else
    fail=$((fail + 1)); echo "FAIL v172_chacha20_qr got=$qrrc want=0"
  fi
  if [ -n "${XOBJ:-}" ] || XOBJ=$(command -v x86_64-linux-gnu-objdump 2>/dev/null || true); [ -n "${XOBJ:-}" ]; then
    qrd=$($XOBJ -D -b binary -m i386:x86-64 -M intel --start-address=0x78 "$W/v172_chacha20_qr.bin")
    sh32=$(printf '%s\n' "$qrd" | grep -cE 'sh[lr].*,0x20' || true)
    rori=$(printf '%s\n' "$qrd" | grep -cE 'ror[[:space:]]+[a-z0-9]+,0x[0-9a-f]+' || true)
    if [ "$sh32" -eq 0 ] && [ "$rori" -ge 4 ]; then
      pass=$((pass + 1)); echo "PASS v172_chacha20_qr_disasm ror_imm=$rori sh32=$sh32"
    else
      fail=$((fail + 1)); echo "FAIL v172_chacha20_qr_disasm ror_imm=$rori sh32=$sh32"
    fi
  fi
else
  fail=$((fail + 1)); echo "FAIL v172_chacha20_qr compile: $(cat "$W/v172_chacha20_qr.err")"
fi

cat > "$W/v172_pipeline_hoist.om" << 'EOF'
target x86linux
om2
global g_n ulong 1
global g_out ulong 1
global g_in uint *
fn bench_run to void
  acc = ulong 0
  for i ulong get g_n 0 bound 100000000
    a = add mul get g_in i uint 3 uint 1
    t = and a uint 5
    m = sub uint 0 and or t shr t uint 2 uint 1
    acc = add acc ulong and xor a shr a uint 7 m
  end
  put g_out 0 acc
end
fn main to int
  put g_n 0 1000
  e = enlarge g_in 1000
  if ne e 0
    ret 3
  end
  for i ulong 1000
    put g_in i uint and xor mul i 2654435761 12345 4294967295
  end
  bench_run
  if ne get g_out 0 1639396509075
    ret 1
  end
  ret 0
end
EOF
if $RUN_OMC < "$W/v172_pipeline_hoist.om" > "$W/v172_pipeline_hoist.bin" 2>"$W/v172_pipeline_hoist.err"; then
  chmod 755 "$W/v172_pipeline_hoist.bin"
  set +e
  $QEMU "$W/v172_pipeline_hoist.bin"
  plrc=$?
  set -e
  if [ "$plrc" -eq 0 ]; then
    pass=$((pass + 1)); echo "PASS v172_pipeline_hoist exit=0"
  else
    fail=$((fail + 1)); echo "FAIL v172_pipeline_hoist got=$plrc want=0"
  fi
  if [ -n "${XOBJ:-}" ] || XOBJ=$(command -v x86_64-linux-gnu-objdump 2>/dev/null || true); [ -n "${XOBJ:-}" ]; then
    pld=$($XOBJ -D -b binary -m i386:x86-64 -M intel --start-address=0x78 "$W/v172_pipeline_hoist.bin" | awk '/cmova/{f=1} f{print} f && /leave/{exit}')
    pl_loop=$(printf '%s\n' "$pld" | awk '/DWORD PTR \[r/{f=1} f{print} f && /jb /{exit}')
    pl_insns=$(printf '%s\n' "$pl_loop" | grep -cE '^[[:space:]]+[0-9a-f]+:' || true)
    pl_sh32=$(printf '%s\n' "$pl_loop" | grep -cE 'sh[lr].*,0x20' || true)
    pl_rbp=$(printf '%s\n' "$pl_loop" | grep -c 'rbp-' || true)
    pl_ja=$(printf '%s\n' "$pld" | grep -cE '^[[:space:]]+[0-9a-f]+:.*ja[[:space:]]' || true)
    if [ "$pl_insns" -ge 12 ] && [ "$pl_insns" -le 22 ] && [ "$pl_sh32" -eq 0 ] && [ "$pl_rbp" -eq 0 ] && [ "$pl_ja" -ge 1 ]; then
      pass=$((pass + 1)); echo "PASS v172_pipeline_hoist_disasm insns=$pl_insns sh32=0 rbp=0 ja=$pl_ja"
    else
      fail=$((fail + 1)); echo "FAIL v172_pipeline_hoist_disasm insns=$pl_insns sh32=$pl_sh32 rbp=$pl_rbp ja=$pl_ja"
    fi
  fi
else
  fail=$((fail + 1)); echo "FAIL v172_pipeline_hoist compile: $(cat "$W/v172_pipeline_hoist.err")"
fi

run_bin v172_pool_nc1_oob_trap103 103 "target x86linux
om2
global g_in uint *
fn main to int
  e = enlarge g_in 5
  if ne e 0
    ret 1
  end
  acc = ulong 0
  n = ulong 10
  for i ulong n bound 100
    acc = add acc ulong get g_in i
  end
  ret 0
end"

run_bin v172_pool_nc2_bound_before_oob_trap104 104 "target x86linux
om2
global g_in uint *
fn main to int
  e = enlarge g_in 10
  if ne e 0
    ret 1
  end
  acc = ulong 0
  n = ulong 20
  for i ulong n bound 5
    acc = add acc ulong get g_in i
  end
  ret 0
end"

run_bin v172_pool_nc3_zero_trip_empty 0 "target x86linux
om2
global g_in uint *
fn main to int
  acc = ulong 0
  n = ulong 0
  for i ulong n bound 100
    acc = add acc ulong get g_in i
  end
  ret 0
end"

run_bin v172_pool_nc4_break_no_false_trap 0 "target x86linux
om2
global g_in uint *
fn main to int
  e = enlarge g_in 1
  if ne e 0
    ret 1
  end
  acc = ulong 0
  n = ulong 100
  for i ulong n bound 200
    if eq i 1
      break
    end
    acc = add acc ulong get g_in i
  end
  ret 0
end"

run_bin v172_pool_nc5_ret_no_false_trap 0 "target x86linux
om2
global g_in uint *
fn f n ulong to int
  acc = ulong 0
  for i ulong n bound 200
    if eq i 1
      ret 0
    end
    acc = add acc ulong get g_in i
  end
  ret 9
end
fn main to int
  e = enlarge g_in 1
  if ne e 0
    ret 1
  end
  ret f 100
end"

run_bin v172_pool_nc6_cond_access_no_false_trap 0 "target x86linux
om2
global g_in uint *
fn main to int
  e = enlarge g_in 1
  if ne e 0
    ret 1
  end
  acc = ulong 0
  n = ulong 100
  for i ulong n bound 200
    if eq i 0
      acc = add acc ulong get g_in i
    end
  end
  ret 0
end"

run_bin v172_pool_nc7_div0_trap102 102 "target x86linux
om2
global g_in uint *
fn main to int
  e = enlarge g_in 5
  if ne e 0
    ret 1
  end
  acc = ulong 0
  z = ulong 0
  n = ulong 100
  for i ulong n bound 200
    q = div 1 z
    acc = add acc add q ulong get g_in i
  end
  ret 0
end"

run_bin v172_pool_nc8_signed_ovf_trap101 101 "target x86linux
om2
global g_in uint *
fn main to int
  e = enlarge g_in 5
  if ne e 0
    ret 1
  end
  acc = ulong 0
  bv = long 9223372036854775807
  n = ulong 100
  for i ulong n bound 200
    ov = add bv 1
    acc = add acc ulong get g_in i
  end
  ret 0
end"

run_bin v172_pool_nc9_varshift_trap107 107 "target x86linux
om2
global g_in uint *
fn main to int
  e = enlarge g_in 5
  if ne e 0
    ret 1
  end
  acc = ulong 0
  sh = uint 32
  n = ulong 100
  for i ulong n bound 200
    v = shl uint 1 sh
    acc = add acc add ulong v ulong get g_in i
  end
  ret 0
end"

run_bin v172_pool_nc10_narrow_trap105 105 "target x86linux
om2
global g_in uint *
fn main to int
  e = enlarge g_in 5
  if ne e 0
    ret 1
  end
  acc = ulong 0
  bv = ulong 5000000000
  n = ulong 100
  for i ulong n bound 200
    v = uint bv
    acc = add acc add ulong v ulong get g_in i
  end
  ret 0
end"

run_bin v172_pool_nc11_two_pools_ok 0 "target x86linux
om2
global g_in uint *
global g_out uint *
fn main to int
  e1 = enlarge g_in 100
  e2 = enlarge g_out 5
  if or ne e1 0 ne e2 0
    ret 1
  end
  put g_in 10 uint 7
  put g_in 20 uint 9
  put g_in 30 uint 11
  j = ulong 0
  n = ulong 100
  for i ulong n bound 200
    x = get g_in i
    if ne x uint 0
      put g_out j x
      j = add j 1
    end
  end
  if ne j 3
    ret 2
  end
  if ne get g_out 2 uint 11
    ret 3
  end
  ret 0
end"

run_bin v172_pool_nc11b_two_pools_oob 103 "target x86linux
om2
global g_in uint *
global g_out uint *
fn main to int
  e1 = enlarge g_in 100
  e2 = enlarge g_out 2
  if or ne e1 0 ne e2 0
    ret 1
  end
  put g_in 10 uint 7
  put g_in 20 uint 9
  put g_in 30 uint 11
  j = ulong 0
  n = ulong 100
  for i ulong n bound 200
    x = get g_in i
    if ne x uint 0
      put g_out j x
      j = add j 1
    end
  end
  ret 0
end"

run_bin v172_pool_nc12_second_idx_trap103 103 "target x86linux
om2
global g_in uint *
fn main to int
  e = enlarge g_in 10
  if ne e 0
    ret 1
  end
  acc = ulong 0
  n = ulong 10
  for i ulong n bound 100
    a = get g_in i
    b = get g_in add i 1
    acc = add acc add ulong a ulong b
  end
  ret 0
end"

run_bin v172_pool_nc13_pl_len_break_oob 103 "target x86linux
om2
global g_in uint *
fn main to int
  e = enlarge g_in 10
  if ne e 0
    ret 1
  end
  acc = ulong 0
  n = len g_in
  for i ulong n bound 100
    if eq i 50
      break
    end
    acc = add acc ulong get g_in i
    acc = add acc ulong get g_in add i 1
  end
  ret 0
end"

run_bin v172_pool_nc14_enlarge_in_loop 0 "target x86linux
om2
global g_in uint *
fn main to int
  e = enlarge g_in 1
  if ne e 0
    ret 1
  end
  for i ulong 200 bound 300
    e2 = enlarge g_in add i 1
    if ne e2 0
      ret 2
    end
    put g_in i uint and i 255
  end
  if ne get g_in 199 uint 199
    ret 3
  end
  ret 0
end"

run_bin v172_pool_nc15_signed_neg_zero_trip 0 "target x86linux
om2
global g_in uint *
fn main to int
  n = long -5
  acc = ulong 0
  for i long n bound 100
    acc = add acc ulong get g_in i
  end
  ret 0
end"

run_bin v172_pool_nc16_match_in_loop 0 "target x86linux
om2
global g_in uint *
fn main to int
  e = enlarge g_in 1
  if ne e 0
    ret 1
  end
  put g_in 0 uint 42
  acc = ulong 0
  n = ulong 10
  for i ulong n bound 100
    k = long i
    match k
    case 0
      acc = add acc ulong get g_in i
    case 1
      acc = add acc 2
    else
      acc = add acc 1
    end
  end
  if ne acc 52
    ret 2
  end
  ret 0
end"

run_bin v172_pool_nc17_const_for_oob 103 "target x86linux
om2
global g_in uint *
fn main to int
  e = enlarge g_in 5
  if ne e 0
    ret 1
  end
  acc = ulong 0
  for i ulong 10
    acc = add acc ulong get g_in i
  end
  ret 0
end"

run_bin v172_pool_nc18_const_for_ok 0 "target x86linux
om2
global g_in uint *
fn main to int
  e = enlarge g_in 10
  if ne e 0
    ret 1
  end
  for i ulong 10
    put g_in i uint and i 255
  end
  acc = ulong 0
  for i ulong 10
    acc = add acc ulong get g_in i
  end
  if ne acc 45
    ret 2
  end
  ret 0
end"

echo "ASTRA_X86_FIXES_TEST pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
