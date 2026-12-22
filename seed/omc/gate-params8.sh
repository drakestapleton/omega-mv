#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gate-params8.sh [OMC] -- OM-2 8-parameter-slot ABI gate across a64macos, a64linux, and x86linux.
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

TMP=$(mktemp -d /tmp/gate-params8.XXXXXX)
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

expect_fail() {
  name="$1"
  want_rc="$2"
  hdr="$3"
  { [ -n "$hdr" ] && printf '%s\n' "$hdr"; cat "$TMP/${name}.body"; } > "$TMP/${name}.om"
  set +e
  "$OMC" < "$TMP/${name}.om" > /dev/null 2> "$TMP/${name}.err"
  rc=$?
  set -e
  if [ "$rc" != "$want_rc" ]; then
    printf 'FAIL %s: got rc=%d want=%d (%s)\n' "$name" "$rc" "$want_rc" "$(head -1 "$TMP/${name}.err")" >&2
    exit 1
  fi
}

cat > "$TMP/params8.body" << 'EOF'
om2

fn sum7 a ulong b ulong c ulong d ulong e ulong f ulong g ulong to ulong
ret add add add a b add c d add add e f g
end

fn sum8 a ulong b ulong c ulong d ulong e ulong f ulong g ulong h ulong to ulong
ret add add add a b add c d add add e f add g h
end

note Nested call inside an 8-param fn verifies save/restore preserves slot 7 (X8 / x86 slot 8).
fn nested8 a ulong b ulong c ulong d ulong e ulong f ulong g ulong h ulong to ulong
mid = sum8 h g f e d c b a
ret add add mid mul g 10 mul h 100
end

note 3 unsized views (6 slots) + 2 scalars = 8 slots, with 3rd view straddling slots 6 & 7 (X6/X8)!
fn views_straddle x ulong a view uchar * b view uchar * c view uchar * y ulong to ulong
ret add add add x y add len a add len b len c add add ulong get a 0 ulong get b 0 ulong get c 0
end

note 2 unsized views + 1 unsized edit + 2 scalars = 8 slots, mutating the edit slice.
fn views_edit a view ulong * b view ulong * dst edit ulong * s0 ulong s1 ulong to ulong
for i ulong len dst
put dst i add add get a i get b i add s0 s1
end
ret add len a add len b len dst
end

note Mixed float + int across all 8 slots.
fn mix8f a f64 b f64 c f64 d f64 e f64 f f64 g f64 h ulong to ulong
s = add add add a b add c d add add e f g
ret add ulong s h
end

note 8-slot inline function.
fn inl8 a ulong b ulong c ulong d ulong e ulong f ulong g ulong h ulong to ulong inline
ret add add mul a 2 mul b 3 add add c d add add e f add g mul h 5
end

note 8 params combined with 20 simultaneously live locals (tests interaction with OM-2 regalloc spilling).
fn spill_p8 a ulong b ulong c ulong d ulong e ulong f ulong g ulong h ulong to ulong
v0 = add a 1
v1 = add b 2
v2 = add c 3
v3 = add d 4
v4 = add e 5
v5 = add f 6
v6 = add g 7
v7 = add h 8
v8 = add v0 v1
v9 = add v2 v3
v10 = add v4 v5
v11 = add v6 v7
v12 = add v8 v9
v13 = add v10 v11
v14 = add v12 v13
v15 = add v14 a
v16 = add v15 h
ret add add v0 v7 add v15 v16
end

fn main to int
if ne sum7 1 2 3 4 5 6 7 28
ret 1
end
if ne sum8 10 20 30 40 50 60 70 80 360
ret 2
end
if ne nested8 1 2 3 4 5 6 7 8 906
ret 3
end
ba = new uchar 5 11
bb = new uchar 7 22
bc = new uchar 9 33
if ne views_straddle 100 ba bb bc 200 387
ret 4
end
ua = new ulong 4 10
ub = new ulong 4 20
ud = new ulong 4 0
rc = views_edit ua ub ud 3 4
if ne rc 12
ret 5
end
if ne get ud 3 37
ret 6
end
if ne mix8f f64 1.0 f64 2.0 f64 3.0 f64 4.0 f64 5.0 f64 6.0 f64 7.0 100 128
ret 7
end
if ne inl8 1 2 3 4 5 6 7 8 73
ret 8
end
if ne spill_p8 1 2 3 4 5 6 7 8 172
ret 9
end
ret 0
end
EOF

# Negative controls
cat > "$TMP/neg_9scal.body" << 'EOF'
om2
fn bad9 a ulong b ulong c ulong d ulong e ulong f ulong g ulong h ulong k ulong to ulong
ret add a k
end
fn main to int
ret int bad9 1 2 3 4 5 6 7 8 9
end
EOF

cat > "$TMP/neg_9unsz.body" << 'EOF'
om2
fn bad9u a ulong b ulong c ulong d ulong e ulong f ulong g ulong v view uchar * to ulong
ret add a len v
end
fn main to int
b = new uchar 4 1
ret int bad9u 1 2 3 4 5 6 7 b
end
EOF

cat > "$TMP/neg_om1_7.body" << 'EOF'
fn bad7 a ulong b ulong c ulong d ulong e ulong f ulong g ulong to ulong
ret add a g
end
fn main to int
ret int bad7 1 2 3 4 5 6 7
end
EOF

cat > "$TMP/neg_fnmode_7.body" << 'EOF'
om2
fn bad7fm a ulong b ulong c ulong d ulong e ulong f ulong g ulong to ulong
ret add a g
end
EOF

compile_run params8 "$TARGET_HDR" ""
printf 'PASS params8 native (7/8 scalars, nested save/restore, 3 unsized views + 2 scalars straddling X6/X8, edit, f64, inline, spilled locals)\n'

expect_fail neg_9scal 9 "$TARGET_HDR"
expect_fail neg_9unsz 9 "$TARGET_HDR"
expect_fail neg_om1_7 9 "$TARGET_HDR"
expect_fail neg_fnmode_7 9 ""
printf 'PASS neg controls (9 scalars -> e9, 7+unsized -> e9, OM-1 7 params -> e9, OM-2 fn-mode 7 params -> e9)\n'

# Verify OMC_DIAGNOSTICS=2 names offending token and max_8sl hint on 9-slot error 9
set +e
DIAG=$(OMC_DIAGNOSTICS=2 "$OMC" < "$TMP/neg_9scal.om" 2>&1 >/dev/null | head -n 1)
set -e
case "$DIAG" in
  *"tok=k"*"hint=max_8sl"*) printf 'PASS diag-v2 9-slot hint (%s)\n' "$DIAG" ;;
  *) printf 'FAIL diag-v2 9-slot hint: %s\n' "$DIAG" >&2; exit 1 ;;
esac

if command -v qemu-x86_64 >/dev/null 2>&1; then
  compile_run params8 "target x86linux" "qemu-x86_64"
  expect_fail neg_9scal 9 "target x86linux"
  expect_fail neg_9unsz 9 "target x86linux"
  printf 'PASS params8 + neg controls x86linux (qemu-x86_64)\n'
fi

printf 'GATE-PARAMS8 PASS\n'
