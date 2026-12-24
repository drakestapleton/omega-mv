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

# 4. Comprehensive Error Code 12 elimination regression suite (all 9 root causes, native + x86linux)
{
  printf 'om2\n'
  i=0
  while [ $i -lt 12 ]; do printf 'global eg%d ulong 5000\n' "$i"; i=$((i + 1)); done
  printf 'global efv f32 256\nglobal efd f64 64\nglobal epl ulong *\nglobal epb uchar 64\n'
  printf 'layout ehdr 32\nfield tag uint 4 at 0 big\nfield val ulong 2 at 16 big\nend\n'
  printf 'struct EPair a ulong b ulong arr ulong 4 end\n'
  printf 'fn e_rd_pair p view EPair to ulong\nret add get p a add get p b get p arr 2\nend\n'
  printf 'fn e_bump_arr arr edit ulong * v ulong to ulong inline\nput arr 0 add get arr 0 v\nret get arr 0\nend\n'
  printf 'fn e_rd_pair_inl p view EPair to ulong inline\nret add get p a get p b\nend\n'
  printf 'fn e_sum8 p1 ulong p2 ulong p3 ulong p4 ulong p5 ulong p6 ulong p7 ulong p8 ulong to ulong\n'
  printf 'ret add p1 add p2 add p3 add p4 add p5 add p6 add p7 p8\nend\n'
  printf 'fn e_big_inl a ulong b ulong to ulong inline\n'
  printf 't1 = add a 1\nt2 = add b 2\nt3 = add t1 t2\nt4 = add t3 a\nt5 = add t4 b\nt6 = add t5 t1\nt7 = add t6 t2\nt8 = add t7 t3\n'
  printf 'ret add t8 add t4 add t5 add t6 t7\nend\n'
  # (a) R1 unpinned get/put with >4 globals (long lengths)
  printf 'fn e_r1 a ulong b ulong to ulong\n'
  printf 'put eg10 add a 1 add get eg10 a add get eg11 b add get eg10 add a 2 get eg11 add b 2\n'
  printf 'ret add get eg10 add a 1 add get eg10 a get eg11 b\nend\n'
  # (b) 6 nested for loops + 15 live scalars + break/continue/signed/outer-spilled limit
  printf 'fn e_for6 n ulong to ulong\n'
  j=1; while [ $j -le 15 ]; do printf 'k%d = add n %d\n' "$j" "$j"; j=$((j + 1)); done
  printf 's = ulong 0\n'
  printf 'for i0 ulong n bound 8\nfor i1 ulong n bound 8\nfor i2 ulong n bound 8\nfor i3 ulong n bound 8\nfor i4 ulong n bound 8\nfor i5 ulong n bound 8\n'
  printf 's = add s add i0 add i1 add i2 add i3 add i4 i5\n'
  printf 'end\nend\nend\nend\nend\nend\n'
  printf 'for fa ulong 4 bound 8\nfor fb ulong fa bound 8\nif eq fb 1\ncontinue\nend\nfor fc int int 5 bound 8\nif eq fc 3\nbreak\nend\ns = add s add fa add fb ulong fc\nend\nend\nend\n'
  # Unused spilled loop variables (must not be reclaimed by sp_dead into csp!)
  printf 'for iu ulong n bound 8\nfor ju ulong n bound 8\ns = add s 1\nend\nend\n'
  printf 'ret add s add k1 add k2 add k3 add k4 add k5 add k6 add k7 add k8 add k9 add k10 add k11 add k12 add k13 add k14 k15\nend\n'
  # (c) 16 nested while loops (exceeds x86 xlpcan nb<14 AND sp_presc ld>=16)
  printf 'fn e_while16 n ulong to ulong\nacc = ulong 0\n'
  j=0; while [ $j -lt 16 ]; do printf 'w%d = ulong 0\n' "$j"; j=$((j + 1)); done
  j=0; while [ $j -lt 16 ]; do printf 'w%d = ulong 0\nwhile lt w%d n bound 4\n' "$j" "$j"; j=$((j + 1)); done
  printf 'acc = add acc 1\n'
  j=15; while [ $j -ge 0 ]; do printf 'w%d = add w%d 1\nend\n' "$j" "$j"; j=$((j - 1)); done
  printf 'ret acc\nend\n'
  # (d) 24 new arrays + part + inline view/edit + write + 10 live scalars
  printf 'fn e_arr24 a ulong to ulong\n'
  j=1; while [ $j -le 10 ]; do printf 'x%d = add a %d\n' "$j" "$j"; j=$((j + 1)); done
  j=0; while [ $j -lt 24 ]; do printf 'm%d = new ulong 8 %d\n' "$j" "$j"; j=$((j + 1)); done
  printf 'bu = new uchar 16 uchar 65\nput m23 3 77\n'
  printf 'r1 = e_bump_arr part m23 3 4 10\nw = write int 99 bu 0 4\ns = r1\nif lt w 0\ns = add s 1\nend\n'
  j=0; while [ $j -lt 23 ]; do printf 's = add s get m%d 0\n' "$j"; j=$((j + 1)); done
  printf 's = add s get m23 3\n'
  j=1; while [ $j -le 10 ]; do printf 's = add s x%d\n' "$j"; j=$((j + 1)); done
  printf 'ret s\nend\n'
  # (e) 20 new structs + field get/put + struct arg + inline struct
  printf 'fn e_st20 x ulong to ulong\n'
  j=1; while [ $j -le 10 ]; do printf 'k%d = add x %d\n' "$j" "$j"; j=$((j + 1)); done
  j=0; while [ $j -lt 20 ]; do printf 'p%d = new EPair %d %d %d\n' "$j" "$((j + 1))" "$((j + 10))" "$j"; j=$((j + 1)); done
  printf 'put p19 a 500\nput p19 arr 2 77\ns = add e_rd_pair p19 e_rd_pair_inl p18\n'
  j=0; while [ $j -lt 19 ]; do printf 's = add s get p%d a\n' "$j"; j=$((j + 1)); done
  j=1; while [ $j -le 10 ]; do printf 's = add s k%d\n' "$j"; j=$((j + 1)); done
  printf 'ret s\nend\n'
  # (f) 8-arg complex call + explicit inline tight fallback + x86 R2 float cmp
  printf 'fn e_call_inl x ulong to ulong\n'
  j=1; while [ $j -le 12 ]; do printf 'a%d = add x %d\n' "$j" "$j"; j=$((j + 1)); done
  printf 'r = e_sum8 add get eg10 a1 1 add get eg11 a2 2 add get eg10 a3 3 add get eg11 a4 4 add get eg10 a5 5 add get eg11 a6 6 add get eg10 a7 7 add get eg11 a8 8\n'
  printf 'r = add r e_big_inl a9 a10\n'
  printf 'ret add r add a1 add a2 add a3 add a4 add a5 add a6 add a7 add a8 add a9 add a10 add a11 a12\nend\n'
  printf 'fn e_r2_flt r ulong to ulong\n'
  j=0; while [ $j -lt 16 ]; do printf 'f%d = get efd add r %d\n' "$j" "$j"; j=$((j + 1)); done
  printf 'if or le f0 0.0f64 or le f1 0.0f64 or le f2 0.0f64 or le f3 0.0f64 or le f4 0.0f64 or le f5 0.0f64 or le f6 0.0f64 or le f7 0.0f64 or le f8 0.0f64 or le f9 0.0f64 or le f10 0.0f64 or le f11 0.0f64 or le f12 0.0f64 or le f13 0.0f64 or le f14 0.0f64 le f15 0.0f64\nret 99\nend\n'
  printf 'ret ulong int add add add add f0 f1 add f2 f3 add add f4 f5 add f6 f7 add add add f8 f9 add f10 f11 add add f12 f13 add f14 f15\nend\n'
  # (g) 24 live 128-bit v4f32 vectors + 10 scalars (cross-platform)
  printf 'fn e_simd24 x ulong to ulong\n'
  j=1; while [ $j -le 10 ]; do printf 's%d = add x %d\n' "$j" "$j"; j=$((j + 1)); done
  j=0; while [ $j -lt 24 ]; do printf 'v%d = vload v4f32 efv %d\n' "$j" "$((j * 4))"; j=$((j + 1)); done
  printf 'acc = vsplat v4f32 f32 0.0\n'
  j=0; while [ $j -lt 24 ]; do printf 'acc = vadd acc v%d\n' "$j"; j=$((j + 1)); done
  printf 'vstore efv 200 acc\nt = ulong uint vext acc 0\n'
  j=1; while [ $j -le 10 ]; do printf 't = add t s%d\n' "$j"; j=$((j + 1)); done
  printf 'ret t\nend\n'
  # (h) Runtime pool + big-endian layout array field under 18 live locals + 12 globals
  printf 'fn e_pool_lay h edit ehdr n ulong to ulong\n'
  j=1; while [ $j -le 18 ]; do printf 'a%d = add n %d\n' "$j" "$j"; j=$((j + 1)); done
  printf 'put epl add a1 0 add a17 a18\n'
  printf 'put h tag add n 1 uint add a15 a16\n'
  printf 'put h val add n 0 add get epl add a1 0 ulong get h tag add n 1\n'
  printf 'r = add get h val add n 0 get epl add a1 0\n'
  j=1; while [ $j -le 18 ]; do printf 'r = add r a%d\n' "$j"; j=$((j + 1)); done
  printf 'ret r\nend\n'
  # (i) Spilled host calls (pwrite) + sp_alsp slot reservation across RHS temp spills
  printf 'fn e_harray_sp x ulong to long\n'
  j=1; while [ $j -le 16 ]; do printf 'a%d = add x %d\n' "$j" "$j"; j=$((j + 1)); done
  printf 'r = pwrite int 99 epb add get eg10 a1 0 add get eg11 a2 4 long add get eg10 a3 a4\n'
  printf 'w = pwrite int 98 epb add get eg10 a5 0 add get eg11 a6 4 long add get eg10 a7 a8\n'
  printf 'tot = long 0\nif lt r 0\ntot = add tot 100\nend\nif lt w 0\ntot = add tot 10\nend\n'
  j=1; while [ $j -le 16 ]; do printf 'tot = add tot long a%d\n' "$j"; j=$((j + 1)); done
  printf 'ret tot\nend\n'
  printf 'fn main to int\n'
  printf 'en = enlarge epl 32\nif lt en 0\nret 9\nend\n'
  printf 'for i ulong 20\nput eg10 i i\nput eg11 i mul i 10\nend\n'
  printf 'for i ulong 256\nput efv i f32 1.0\nend\n'
  printf 'for i ulong 16\nput efd i 2.0f64\nend\n'
  printf 'if ne e_r1 2 3 118\nret 1\nend\n'
  # e_for6(2): 64*3 = 192; inner fa=0..3: 45; unused iu/ju: 2*2=4; k1..k15(2) = 3..17 = 150 -> 391
  printf 'if ne e_for6 2 391\nret 2\nend\n'
  printf 'if ne e_while16 1 1\nret 3\nend\n'
  # e_arr24(1): r1=87, w<0 (+1), sum(0..22)=253, m23[3]=87, sum(2..11)=65 -> 493
  printf 'if ne e_arr24 1 493\nret 4\nend\n'
  # e_st20(1): rd_pair(p19)=500+29+77=606, rd_pair_inl(p18)=19+28=47, sum(1..19)=190, sum(2..11)=65 -> 908
  printf 'if ne e_st20 1 908\nret 5\nend\n'
  # e_call_inl(1): sum8=296 (Wait: eg10[3]=74 was modified by e_r1 2 3! Reset eg10 first)
  printf 'put eg10 3 3\n'
  # e_big_inl(10,11): t1=11,t2=13,t3=24,t4=34,t5=45,t6=56,t7=69,t8=93 -> 93+34+45+56+69=297; sum8=296; a1..a12=90 -> 683
  printf 'if ne e_call_inl 1 683\nret 6\nend\n'
  printf 'if ne e_r2_flt 0 32\nret 7\nend\n'
  # e_simd24(1): 24 + sum(2..11)=65 -> 89
  printf 'if ne e_simd24 1 89\nret 8\nend\n'
  # e_pool_lay(1): pl[2]=37, h.tag[2]=33, h.val[1]=70, sum(2..19)=189 -> 296
  printf 'lb = new uchar 32 0\nif ne e_pool_lay lb 1 296\nret 10\nend\n'
  # e_harray_sp(0): reset eg10/eg11 first; r<0 (+100), w<0 (+10), sum(1..16)=136 -> 246
  printf 'for i ulong 20\nput eg10 i 0\nput eg11 i 0\nend\n'
  printf 'if ne e_harray_sp 0 246\nret 11\nend\n'
  printf 'ret 0\nend\n'
} > "$TMP/err12_all.body"

# 4b. Spilled AArch64 NEON ops (vfma/vdot8/vdot16/vaddlp/vadalp/vaddwl/vaddwh/vaddv + odd scalar before & scalars after vectors + 8-deep nested vadd)
{
  printf 'om2\nglobal fb f32 128\nglobal bb uchar 128\nglobal hb ushort 128\nglobal ub uint 64\n'
  printf 'fn f x ulong to ulong\n'
  # vreg=reg1, p1..p15=regs2..16, dead_sc=slot0 (live through p18), p17=slot1, p18=slot2 => sp_nxt=3 (odd) when v0=vreg calls sp_alv!
  printf 'vreg = vload v4f32 fb 0\n'
  j=1; while [ $j -le 15 ]; do printf 'p%d = add x %d\n' "$j" "$j"; j=$((j + 1)); done
  printf 'dead_sc = add x 99\n'
  printf 'p17 = add x 17\np18 = add dead_sc 1\n'
  printf 'v0 = vreg\n'
  j=1; while [ $j -lt 18 ]; do printf 'v%d = vload v4f32 fb %d\n' "$j" "$((j * 4))"; j=$((j + 1)); done
  printf 'b0 = vload v16u8 bb 0\nb1 = vload v16u8 bb 16\nh0 = vload v8u16 hb 0\nh1 = vload v8u16 hb 8\nu0 = vload v4u32 ub 0\n'
  j=1; while [ $j -le 8 ]; do printf 's%d = add x %d\n' "$j" "$j"; j=$((j + 1)); done
  printf 'v18 = vfma v16 v17 v15\n'
  printf 'v19 = vadd vload v4f32 fb 0 vadd vload v4f32 fb 4 vadd vload v4f32 fb 8 vadd vload v4f32 fb 12 vadd vload v4f32 fb 16 vadd vload v4f32 fb 20 vadd vload v4f32 fb 24 vadd vload v4f32 fb 28 vsplat v4f32 f32 2.0\n'
  printf 'v0 = v18\nv17 = v0\nv16 = v17\nvstore fb 120 v16\n'
  printf 'd8 = vdot8 u0 b0 b1\nd16 = vdot16 u0 h0 h1\nlp = vadalp vaddlp b0 b1\nwl = vaddwl h0 b0\nwh = vaddwh h1 b1\n'
  printf 'tot = add vaddv d8 add vaddv d16 add vaddv lp add vaddv wl vaddv wh\n'
  printf 'tot = add tot add ulong uint vext v19 0 ulong uint vext v16 0\n'
  printf 'tot = add tot add s1 add s2 add s3 add s4 add s5 add s6 add s7 s8\n'
  printf 'ret add tot add p1 add p2 add p3 add p4 add p5 add p6 add p7 add p8 add p9 add p10 add p11 add p12 add p13 add p14 add p15 add p17 p18\nend\n'
  # p1..p15(x=1) = 2..16 = 135; p17 = 18; p18 = 101 => 254; total = 344 + 254 = 598
  printf 'fn main to int\nfor i ulong 128\nput fb i f32 1.0\nput bb i uchar 2\nput hb i ushort 3\nend\nfor i ulong 64\nput ub i uint 1\nend\nif ne f 1 598\nret 1\nend\nret 0\nend\n'
} > "$TMP/err12_simd_a64.body"

# 4c. Spilled new array OOB trap (103) and spilled for bound trap (104)
{
  printf 'om2\nfn f idx ulong to ulong\n'
  j=1; while [ $j -le 10 ]; do printf 'x%d = add idx %d\n' "$j" "$j"; j=$((j + 1)); done
  j=0; while [ $j -lt 20 ]; do printf 'm%d = new ulong 8 %d\n' "$j" "$j"; j=$((j + 1)); done
  printf 'ret add get m19 idx add x1 add x2 add x3 add x4 add x5 add x6 add x7 add x8 add x9 x10\nend\nfn main to int\nret int f 8\nend\n'
} > "$TMP/err12_trap3.body"
{
  printf 'om2\nfn f n ulong to ulong\ns = ulong 0\n'
  j=1; while [ $j -le 10 ]; do printf 'a%d = add n %d\n' "$j" "$j"; j=$((j + 1)); done
  printf 'for i ulong n bound 5\nfor j ulong n bound 5\nfor k ulong n bound 5\nfor l ulong n bound 5\ns = add s add i add j add k l\nend\nend\nend\nend\n'
  printf 'ret add s add a1 add a2 add a3 add a4 add a5 add a6 add a7 add a8 add a9 a10\nend\nfn main to int\nret int f 10\nend\n'
} > "$TMP/err12_trap4.body"

OUT=$(compile_run regalloc "$TARGET_HDR" "")
[ "$OUT" = "OO" ] || { printf 'FAIL regalloc stdout=%s want=OO\n' "$OUT" >&2; exit 1; }
printf 'PASS regalloc native (seq50 + sim40 + sim_floats + 12-deep expr + spilled host write)\n'

compile_run sim100 "$TARGET_HDR" ""
printf 'PASS sim100 native (100 simultaneously live ulong locals, sum=5050)\n'

compile_run f64_cmp_or "$TARGET_HDR" ""
printf 'PASS f64_cmp_or native (small fn 4-way f64 literal compare)\n'

compile_run err12_all "$TARGET_HDR" ""
printf 'PASS err12_all native (R1 unpinned + for6 + while16 + arr24 + st20 + call8/inl + r2_flt + simd24)\n'

if [ "$TARGET_HDR" != "target x86linux" ]; then
  compile_run err12_simd_a64 "$TARGET_HDR" ""
  printf 'PASS err12_simd_a64 native (all spilled 128-bit NEON ops + scalars after vectors)\n'
fi

set +e
compile_run err12_trap3 "$TARGET_HDR" ""
T3RC=$?
compile_run err12_trap4 "$TARGET_HDR" ""
T4RC=$?
set -e
[ "$T3RC" = 103 ] || { printf 'FAIL err12_trap3 rc=%d want=103\n' "$T3RC" >&2; exit 1; }
[ "$T4RC" = 104 ] || { printf 'FAIL err12_trap4 rc=%d want=104\n' "$T4RC" >&2; exit 1; }
printf 'PASS err12_trap3/4 native (spilled new OOB=103, spilled for bound=104)\n'

# Always cross-compile f64_cmp_or and err12_all for target x86linux
{ printf 'target x86linux\n'; cat "$TMP/f64_cmp_or.body"; } | "$OMC" > "$TMP/f64_cmp_or_x86.bin" 2> "$TMP/f64_cmp_or_x86.err" || {
  printf 'FAIL f64_cmp_or x86linux cross-compile: %s\n' "$(head -1 "$TMP/f64_cmp_or_x86.err")" >&2
  exit 1
}
{ printf 'target x86linux\n'; cat "$TMP/err12_all.body"; } | "$OMC" > "$TMP/err12_all_x86.bin" 2> "$TMP/err12_all_x86.err" || {
  printf 'FAIL err12_all x86linux cross-compile: %s\n' "$(head -1 "$TMP/err12_all_x86.err")" >&2
  exit 1
}
printf 'PASS f64_cmp_or + err12_all x86linux cross-compile\n'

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
  compile_run err12_all "target x86linux" "qemu-x86_64"
  set +e
  compile_run err12_trap3 "target x86linux" "qemu-x86_64"
  XT3RC=$?
  compile_run err12_trap4 "target x86linux" "qemu-x86_64"
  XT4RC=$?
  set -e
  [ "$XT3RC" = 103 ] || { printf 'FAIL err12_trap3 x86 rc=%d want=103\n' "$XT3RC" >&2; exit 1; }
  [ "$XT4RC" = 104 ] || { printf 'FAIL err12_trap4 x86 rc=%d want=104\n' "$XT4RC" >&2; exit 1; }
  printf 'PASS regalloc + sim100 + f64_cmp_or + err12_all + traps x86linux (qemu-x86_64)\n'
fi

printf 'GATE-REGALLOC PASS\n'
