#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gate-global-view.sh [OMC] -- OM-2 read-only global view/part arguments, view+view aliasing,
# diagnostics-v2 context, and a64macos host-word parity gate.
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

TMP=$(mktemp -d /tmp/gate-global-view.XXXXXX)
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

cat > "$TMP/gview.body" << 'EOF'
om2
global gb uchar 16
global gu ulong 8
global gf f64 4

fn sum_sized v view ulong 8 to ulong
s = ulong 0
for i ulong 8
s = add s get v i
end
ret s
end

fn sum_unsz v view ulong * to ulong
s = ulong 0
for i ulong len v
s = add s get v i
end
ret s
end

fn sum_f64 v view f64 * to ulong
s = f64 0.0
for i ulong len v
s = add s get v i
end
ret ulong s
end

fn dot_views a view ulong * b view ulong * to ulong
s = ulong 0
for i ulong len a
s = add s mul get a i get b i
end
ret s
end

fn inl_gview v view uchar 16 u view uchar * to ulong inline
ret add add ulong get v 0 ulong get v 15 add len u ulong get u 0
end

fn main to int
for i ulong 16
put gb i uchar add i 1
end
for i ulong 8
put gu i add i 1
end
put gf 0 f64 1.5
put gf 1 f64 2.5
put gf 2 f64 3.5
put gf 3 f64 4.5

if ne sum_sized gu 36
ret 1
end
if ne sum_unsz gu 36
ret 2
end
if ne sum_unsz part gu 2 4 18
ret 3
end
if ne sum_f64 gf 12
ret 4
end
if ne sum_f64 part gf 1 2 6
ret 5
end
if ne dot_views gu gu 204
ret 6
end
if ne dot_views part gu 0 4 part gu 4 4 70
ret 7
end
if ne inl_gview gb part gb 4 6 28
ret 8
end
ret 0
end
EOF

# Runtime trap-3 control: out-of-range part on global must still trap 3 (exit 103)
cat > "$TMP/gpart_oob.body" << 'EOF'
om2
global gu ulong 8
fn take v view ulong * to ulong
ret len v
end
fn main to int
ret int take part gu 6 4
end
EOF

# Negative controls (must refuse with error 19)
cat > "$TMP/neg_g_edit_sized.body" << 'EOF'
om2
global gu ulong 8
fn mut v edit ulong 8 to void
put v 0 1
end
fn main to int
mut gu
ret 0
end
EOF

cat > "$TMP/neg_g_edit_unsz.body" << 'EOF'
om2
global gu ulong 8
fn mut v edit ulong * to void
put v 0 1
end
fn main to int
mut gu
ret 0
end
EOF

cat > "$TMP/neg_g_part_edit.body" << 'EOF'
om2
global gu ulong 8
fn mut v edit ulong * to void
put v 0 1
end
fn main to int
mut part gu 0 4
ret 0
end
EOF

cat > "$TMP/neg_pool_view.body" << 'EOF'
om2
global gp ulong *
fn rd v view ulong * to ulong
ret len v
end
fn main to int
r = enlarge gp ulong 4
ret int rd gp
end
EOF

cat > "$TMP/neg_alias_ev.body" << 'EOF'
om2
fn f a edit ulong * b view ulong * to ulong
put a 0 get b 0
ret len a
end
fn main to int
x = new ulong 4 1
ret int f x x
end
EOF

cat > "$TMP/neg_alias_ve.body" << 'EOF'
om2
fn f a view ulong * b edit ulong * to ulong
put b 0 get a 0
ret len b
end
fn main to int
x = new ulong 4 1
ret int f part x 0 2 x
end
EOF

cat > "$TMP/neg_om1_gview.body" << 'EOF'
global gu ulong 8
fn rd v view ulong 8 to ulong
ret get v 0
end
fn main to int
ret int rd gu
end
EOF

compile_run gview "$TARGET_HDR" ""
printf 'PASS gview native (sized/unsized global view, f64 global, part global, view+view alias, inline global view)\n'

set +e
compile_run gpart_oob "$TARGET_HDR" ""
OOB_RC=$?
set -e
[ "$OOB_RC" = 103 ] || { printf 'FAIL gpart_oob rc=%d want=103\n' "$OOB_RC" >&2; exit 1; }
printf 'PASS gpart_oob traps 3 (rc=103)\n'

expect_fail neg_g_edit_sized 19 "$TARGET_HDR"
expect_fail neg_g_edit_unsz 19 "$TARGET_HDR"
expect_fail neg_g_part_edit 19 "$TARGET_HDR"
expect_fail neg_pool_view 19 "$TARGET_HDR"
expect_fail neg_alias_ev 19 "$TARGET_HDR"
expect_fail neg_alias_ve 19 "$TARGET_HDR"
expect_fail neg_om1_gview 19 "$TARGET_HDR"
printf 'PASS all 7 negative controls (global->edit, part global->edit, pool->view, edit+view/view+edit alias, OM-1 global->view -> e19)\n'

# Verify OMC_DIAGNOSTICS=2 rich context on e16/e7/e11/e19 + bare stderr parity
check_diag() {
  lbl="$1"; src="$2"; pat="$3"; want_rc="$4"
  set +e
  printf '%b' "$src" | "$OMC" >/dev/null 2> "$TMP/diag_p.err"
  prc=$?
  printf '%b' "$src" | OMC_DIAGNOSTICS=2 "$OMC" >/dev/null 2> "$TMP/diag_r.err"
  rrc=$?
  set -e
  plain=$(head -n 1 "$TMP/diag_p.err")
  rich=$(head -n 1 "$TMP/diag_r.err")
  [ "$prc" = "$want_rc" ] && [ "$rrc" = "$want_rc" ] || { printf 'FAIL diag %s rc=%d/%d want=%d\n' "$lbl" "$prc" "$rrc" "$want_rc" >&2; exit 1; }
  case "$plain" in *"tok="*|*"hint="*) printf 'FAIL diag %s leaked rich text into plain stderr: %s\n' "$lbl" "$plain" >&2; exit 1 ;; esac
  case "$rich" in $pat) ;; *) printf 'FAIL diag %s rich=%s want=%s\n' "$lbl" "$rich" "$pat" >&2; exit 1 ;; esac
}
check_diag e16_res "${TARGET_HDR}\nom2\nfn main to int\nout = ulong 1\nret 0\nend\n" "*tok=out*hint=reserved*" 16
check_diag e16_host "${TARGET_HDR}\nom2\ntext m \"a\"\nfn main to int\nwrite 1 m 0 1\nret 0\nend\n" "*tok=write*hint=bind_ret*" 16
check_diag e7_bin "${TARGET_HDR}\nom2\nfn main to int\nx = add int 1 ulong 2\nret 0\nend\n" "*got=int want=ulong*" 7
check_diag e7_stmt "${TARGET_HDR}\nom2\nfn f to int\nret 1\nend\nfn main to int\nf\nret 0\nend\n" "*tok=f*got=int want=void*hint=bind_ret*" 7
check_diag e11_bare "${TARGET_HDR}\nom2\nfn main to int\nx = 0\nret 0\nend\n" "*tok=0*hint=add_type*" 11
check_diag e19_gl "${TARGET_HDR}\nom2\nglobal g uchar 4\nfn f a edit uchar 4 to void\nend\nfn main to int\nf g\nret 0\nend\n" "*tok=g*hint=edit_gl*" 19
check_diag e25_mac "target a64macos\nom2\nfn main to int\nx = fork\nret 0\nend\n" "*tok=fork*tgt=a64macos*" 25
printf 'PASS diagnostics-v2 rich context + plain stderr parity (e16/e7/e11/e19/e25)\n'

if [ "$OS" = "Darwin" ]; then
  cat > "$TMP/mac_host.body" << 'EOF'
om2
fn main to int
t0 = realns
if lt t0 1700000000000000000
ret 1
end
m0 = monons
sr = sleepns 3000000
if ne sr 0
ret 2
end
m1 = monons
if lt sub m1 m0 2000000
ret 3
end
b = new uchar 300 0
rn = random b 0 300 0
if ne rn 300
ret 4
end
nz = ulong 0
for i ulong 300
if ne get b i 0
nz = add nz 1
end
end
if lt nz 100
ret 5
end
if le getpid 0
ret 6
end
ret 0
end
EOF
  compile_run mac_host "target a64macos" ""
  printf 'PASS a64macos host-word parity (realns, monons, sleepns, random 300B, getpid)\n'
fi

if command -v qemu-x86_64 >/dev/null 2>&1; then
  compile_run gview "target x86linux" "qemu-x86_64"
  set +e
  compile_run gpart_oob "target x86linux" "qemu-x86_64"
  XOOB=$?
  set -e
  [ "$XOOB" = 103 ] || { printf 'FAIL gpart_oob x86linux rc=%d want=103\n' "$XOOB" >&2; exit 1; }
  expect_fail neg_g_edit_sized 19 "target x86linux"
  expect_fail neg_g_part_edit 19 "target x86linux"
  expect_fail neg_alias_ev 19 "target x86linux"
  printf 'PASS gview + gpart_oob + neg controls x86linux (qemu-x86_64)\n'
fi

printf 'GATE-GLOBAL-VIEW PASS\n'
