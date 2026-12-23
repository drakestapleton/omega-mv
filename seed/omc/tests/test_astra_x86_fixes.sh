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

echo "ASTRA_X86_FIXES_TEST pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
