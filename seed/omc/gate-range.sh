#!/bin/sh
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

echo "GATE-RANGE PASS"
