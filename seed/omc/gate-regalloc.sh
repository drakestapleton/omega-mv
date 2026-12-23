#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gate-regalloc.sh [OMC] -- OM-2 dead-local register recycling, expression temp
# reclamation/auto-spilling, and stack-slot spilling regression gate.
set -eu
R=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$R"
OMC=${1:-${OMC:-seed/out/omc}}
[ -x "$OMC" ] || { printf 'FAIL: %s not executable\n' "$OMC" >&2; exit 1; }

OS=$(uname -s)
TARGET_HDR=""
if [ "$OS" = "Darwin" ]; then
  TARGET_HDR="target a64macos"
fi

TMP=$(mktemp -d /tmp/gate-regalloc.XXXXXX)
trap 'rm -rf "$TMP"' EXIT

compile_run() {
  name="$1"
  hdr="$2"
  runner="$3"
  { [ -n "$hdr" ] && printf '%s\n' "$hdr"; cat "$TMP/${name}.body"; } > "$TMP/${name}.om"
  "$OMC" < "$TMP/${name}.om" > "$TMP/${name}.bin" 2> "$TMP/${name}.err" || {
    printf 'FAIL %s compile: %s\n' "$name" "$(head -1 "$TMP/${name}.err")" >&2
    exit 1
  }
  chmod +x "$TMP/${name}.bin"
  if [ "$hdr" = "target a64macos" ]; then
    codesign -s - -f "$TMP/${name}.bin" >/dev/null 2>&1
  fi
  if [ -n "$runner" ]; then
    "$runner" "$TMP/${name}.bin"
  else
    "$TMP/${name}.bin"
  fi
}

# A computed index fills six registers before this automatic loop expands.
# Its first entry should expire. The second is at the threshold and must stay.
cat > "$TMP/loop_arg.body" <<'OMEGA'
om2
global values ulong 128
global base ulong 160
global active ulong 64
fn expire s ulong to void
r = ulong 0
while lt r 64 bound 64
a = get active r
if ne a 0
if lt get values add get base 93 sub add add a get base r get base r 1 s
put active r 0
end
end
r = add r 1
end
end
fn run w ulong to void
expire get values add get base 92 get values add get base 92 w
end
fn main to int
put active 1 2
put active 2 4
put values 0 2
put values 2 4
put values 3 4
run 0
if ne get active 2 4
ret 3
end
ret int get active 1
end
OMEGA
compile_run loop_arg "$TARGET_HDR" ""
printf 'PASS loop_arg (automatic loop with nested argument)\n'

# A short leaf has no loop of its own. Its caller builds the subscript inside
# a loop. An ordinary call must not drop a byte or increment the count twice.
cat > "$TMP/leaf_arg.body" <<'OMEGA'
om2
global bytes uchar 8192
global count ulong 1
global offset ulong 1
text input "ab"
fn append c uchar to void
n = get count 0
if lt n 8191
put bytes n c
put count 0 add n 1
r = get offset 0
k = add or ulong get bytes r shl ulong get bytes add r 1 8 1
put bytes r uchar and k 255
put bytes add r 1 uchar shr k 8
end
end
fn copy t view uchar * to void
for i ulong len t bound 8192
append get t add i get offset 0
end
end
fn main to int
put count 0 2
copy input
if ne get count 0 4
ret 1
end
if or ne get bytes 0 2 ne get bytes 1 0
ret 2
end
if or ne get bytes 2 97 ne get bytes 3 98
ret 3
end
ret 0
end
OMEGA
compile_run leaf_arg "$TARGET_HDR" ""
printf 'PASS leaf_arg (automatic leaf with nested argument)\n'

# Inlining must preserve dynamic bounds checks even when the caller passes
# a literal. Cover automatic leaf, explicit inline and loop with mutation.
cat > "$TMP/guarded_index.body" <<'OMEGA'
om2
global table ulong 2
fn update idx ulong to bool
if ge idx 2
ret false
end
put table idx 77
ret true
end
fn probe idx ulong to ulong inline
if ge idx 2
ret 43
end
ret get table idx
end
fn bump idx ulong sum ulong to ulong
k = ulong 0
while lt k 2 bound 2
sum = add sum k
k = add k 1
end
if ge idx 2
ret sum
end
ret add sum get table idx
end
fn main to int
if update 2
ret 1
end
if not update 1
ret 2
end
if ne probe 2 43
ret 3
end
if ne probe 1 77
ret 4
end
if ne bump 2 10 11
ret 5
end
if ne bump 1 10 88
ret 6
end
ret 0
end
OMEGA
compile_run guarded_index "$TARGET_HDR" ""

cat > "$TMP/dynamic_index.body" <<'OMEGA'
om2
global table ulong 2
fn probe idx ulong to ulong
ret get table idx
end
fn main to int
ret int probe 2
end
OMEGA
rc=0
compile_run dynamic_index "$TARGET_HDR" "" || rc=$?
[ "$rc" = 103 ] || { printf 'FAIL dynamic index exit=%s want=103\n' "$rc" >&2; exit 1; }

cat > "$TMP/literal_index.body" <<'OMEGA'
om2
global table ulong 2
fn main to int
put table 2 77
ret 0
end
OMEGA
{ [ -n "$TARGET_HDR" ] && printf '%s\n' "$TARGET_HDR"; cat "$TMP/literal_index.body"; } > "$TMP/literal_index.om"
rc=0
"$OMC" < "$TMP/literal_index.om" > "$TMP/literal_index.bin" 2> "$TMP/literal_index.err" || rc=$?
[ "$rc" = 21 ] || { printf 'FAIL literal index compiler exit=%s want=21\n' "$rc" >&2; exit 1; }
printf 'PASS guarded_index (literal argument, dynamic trap and static refusal)\n'

# 1. 40 simultaneously live ulong locals + 50 sequential locals + 32 f64/f32 + 12-deep nested expr + spilled host write
cat > "$TMP/regalloc.body" << 'EOF'
om2
fn f_mix a f64 b f64 c f64 to f64
ret add mul a b c
end

fn seq50 x ulong to ulong
a0 = add x 1
a1 = mul a0 3
a2 = xor a1 7
a3 = add a2 11
a4 = mul a3 5
a5 = xor a4 13
a6 = add a5 17
a7 = mul a6 7
a8 = xor a7 19
a9 = add a8 23
a10 = mul a9 3
a11 = xor a10 29
a12 = add a11 31
a13 = mul a12 5
a14 = xor a13 37
a15 = add a14 41
a16 = mul a15 7
a17 = xor a16 43
a18 = add a17 47
a19 = mul a18 3
a20 = xor a19 53
a21 = add a20 59
a22 = mul a21 5
a23 = xor a22 61
a24 = add a23 67
a25 = mul a24 7
a26 = xor a25 71
a27 = add a26 73
a28 = mul a27 3
a29 = xor a28 79
a30 = add a29 83
a31 = mul a30 5
a32 = xor a31 89
a33 = add a32 97
a34 = mul a33 7
a35 = xor a34 101
a36 = add a35 103
a37 = mul a36 3
a38 = xor a37 107
a39 = add a38 109
a40 = mul a39 5
a41 = xor a40 113
a42 = add a41 127
a43 = mul a42 7
a44 = xor a43 131
a45 = add a44 137
a46 = mul a45 3
a47 = xor a46 139
a48 = add a47 149
a49 = xor a48 151
ret a49
end

fn sim40 a ulong to ulong
v0 = add a 1
v1 = add a 2
v2 = add a 3
v3 = add a 4
v4 = add a 5
v5 = add a 6
v6 = add a 7
v7 = add a 8
v8 = add a 9
v9 = add a 10
v10 = add a 11
v11 = add a 12
v12 = add a 13
v13 = add a 14
v14 = add a 15
v15 = add a 16
v16 = add a 17
v17 = add a 18
v18 = add a 19
v19 = add a 20
v20 = add a 21
v21 = add a 22
v22 = add a 23
v23 = add a 24
v24 = add a 25
v25 = add a 26
v26 = add a 27
v27 = add a 28
v28 = add a 29
v29 = add a 30
v30 = add a 31
v31 = add a 32
v32 = add a 33
v33 = add a 34
v34 = add a 35
v35 = add a 36
v36 = add a 37
v37 = add a 38
v38 = add a 39
v39 = add a 40
s = add add add add v0 v1 add v2 v3 add add v4 v5 add v6 v7 add add add v8 v9 add v10 v11 add add v12 v13 add v14 v15
s = add s add add add v16 v17 add v18 v19 add add v20 v21 add v22 v23
s = add s add add add v24 v25 add v26 v27 add add v28 v29 add v30 v31
s = add s add add add v32 v33 add v34 v35 add add v36 v37 add v38 v39
ret s
end

fn sim_floats to ulong
f0 = f64 1.5
f1 = f64 2.5
f2 = f64 3.5
f3 = f64 4.5
f4 = f64 5.5
f5 = f64 6.5
f6 = f64 7.5
f7 = f64 8.5
f8 = f64 9.5
f9 = f64 10.5
f10 = f64 11.5
f11 = f64 12.5
f12 = f64 13.5
f13 = f64 14.5
f14 = f64 15.5
f15 = f64 16.5
s0 = f32 1.0
s1 = f32 2.0
s2 = f32 3.0
s3 = f32 4.0
s4 = f32 5.0
s5 = f32 6.0
s6 = f32 7.0
s7 = f32 8.0
s8 = f32 9.0
s9 = f32 10.0
s10 = f32 11.0
s11 = f32 12.0
m = f_mix f0 f1 f2
acc = add f0 add f1 add f2 add f3 add f4 add f5 add f6 add f7 add f8 add f9 add f10 add f11 add f12 add f13 add f14 f15
acc = add acc add f64 s0 add f64 s1 add f64 s2 add f64 s3 add f64 s4 add f64 s5 add f64 s6 add f64 s7 add f64 s8 add f64 s9 add f64 s10 f64 s11
acc = add acc fabs sub m 7.25f64
ret ulong acc
end

fn spill_host to ulong
b = new uchar 4 79
v0 = ulong 1
v1 = ulong 2
v2 = ulong 3
v3 = ulong 4
v4 = ulong 5
v5 = ulong 6
v6 = ulong 7
v7 = ulong 8
v8 = ulong 9
v9 = ulong 10
v10 = ulong 11
v11 = ulong 12
v12 = ulong 13
v13 = ulong 14
v14 = ulong 15
v15 = ulong 16
off = ulong 0
cnt = ulong 2
fd = int 1
w = write fd b off cnt
ret add add add v0 v1 add v2 v3 add add add v4 v5 add v6 v7 add add add v8 v9 add v10 v11 add add add v12 v13 add v14 v15 ulong w
end

fn main to int
r1 = seq50 7
r2 = sim40 10
r3 = sim_floats
r4 = spill_host
if ne r1 621151105081
ret 1
end
if ne r2 1220
ret 2
end
if ne r3 222
ret 3
end
if ne r4 138
ret 4
end
ret 0
end
EOF

# 2. 100 simultaneously live ulong locals
{
  printf 'om2\nfn sim100 to ulong\n'
  i=0
  while [ $i -lt 100 ]; do
    printf 'v%d = ulong %d\n' "$i" "$((i + 1))"
    i=$((i + 1))
  done
  printf 's = ulong 0\n'
  i=0
  while [ $i -lt 100 ]; do
    printf 's = add s v%d\n' "$i"
    i=$((i + 1))
  done
  printf 'ret s\nend\nfn main to int\nif ne sim100 5050\nret 1\nend\nret 0\nend\n'
} > "$TMP/sim100.body"

# 2b. Small OM-2 function with 4-way f64 literal comparison (x86linux xfbinop matreg budget regression)
cat > "$TMP/f64_cmp_or.body" << 'EOF'
om2
global gW f64 8

fn cur_guard r ulong t ulong to f64
w11 = get gW add mul r 2 t
w00 = get gW add mul r 2 add t 1
w10 = get gW add mul add r 1 2 t
w01 = get gW add mul add r 1 2 add t 1
if or le w11 0.0f64 or le w00 0.0f64 or le w10 0.0f64 le w01 0.0f64
ret neg 999.0f64
end
ret div mul w11 w00 mul w10 w01
end

fn main to int
put gW 0 2.0f64
put gW 1 3.0f64
put gW 2 1.5f64
put gW 3 4.0f64
v1 = cur_guard 0 0
if ne v1 1.0f64
ret 1
end
put gW 3 0.0f64
v2 = cur_guard 0 0
if ne v2 neg 999.0f64
ret 2
end
ret 0
end
EOF

# 3. Negative control: OM-1 must still refuse 17 simultaneously live locals with error 12
{
  [ -n "$TARGET_HDR" ] && printf '%s\n' "$TARGET_HDR"
  printf 'fn main to int\n'
  i=0
  while [ $i -lt 17 ]; do
    printf 'v%d = ulong %d\n' "$i" "$i"
    i=$((i + 1))
  done
  printf 's = ulong 0\n'
  i=0
  while [ $i -lt 17 ]; do
    printf 's = add s v%d\n' "$i"
    i=$((i + 1))
  done
  printf 'ret int s\nend\n'
} > "$TMP/om1_e12.om"

OUT=$(compile_run regalloc "$TARGET_HDR" "")
[ "$OUT" = "OO" ] || { printf 'FAIL regalloc stdout=%s want=OO\n' "$OUT" >&2; exit 1; }
printf 'PASS regalloc native (seq50 + sim40 + sim_floats + 12-deep expr + spilled host write)\n'

compile_run sim100 "$TARGET_HDR" ""
printf 'PASS sim100 native (100 simultaneously live ulong locals, sum=5050)\n'

compile_run f64_cmp_or "$TARGET_HDR" ""
printf 'PASS f64_cmp_or native (small fn 4-way f64 literal compare)\n'

# Always cross-compile f64_cmp_or for target x86linux (catches x86 sp_fin Regime-1 error 12 even without qemu)
{ printf 'target x86linux\n'; cat "$TMP/f64_cmp_or.body"; } | "$OMC" > "$TMP/f64_cmp_or_x86.bin" 2> "$TMP/f64_cmp_or_x86.err" || {
  printf 'FAIL f64_cmp_or x86linux cross-compile: %s\n' "$(head -1 "$TMP/f64_cmp_or_x86.err")" >&2
  exit 1
}
printf 'PASS f64_cmp_or x86linux cross-compile\n'

set +e
"$OMC" < "$TMP/om1_e12.om" > /dev/null 2> "$TMP/om1_e12.err"
RC=$?
set -e
[ "$RC" = 12 ] || { printf 'FAIL neg_om1_e12 rc=%d want=12 (%s)\n' "$RC" "$(head -1 "$TMP/om1_e12.err")" >&2; exit 1; }
printf 'PASS neg_om1_e12 (OM-1 17 live locals still refused with error 12)\n'

if command -v qemu-x86_64 >/dev/null 2>&1; then
  XOUT=$(compile_run regalloc "target x86linux" "qemu-x86_64")
  [ "$XOUT" = "OO" ] || { printf 'FAIL regalloc x86linux stdout=%s want=OO\n' "$XOUT" >&2; exit 1; }
  compile_run sim100 "target x86linux" "qemu-x86_64"
  compile_run loop_arg "target x86linux" "qemu-x86_64"
  compile_run leaf_arg "target x86linux" "qemu-x86_64"
  compile_run f64_cmp_or "target x86linux" "qemu-x86_64"
  printf 'PASS regalloc + sim100 + f64_cmp_or x86linux (qemu-x86_64)\n'
fi

printf 'GATE-REGALLOC PASS\n'
