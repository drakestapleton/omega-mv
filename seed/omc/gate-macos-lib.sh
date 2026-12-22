#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Milestone A8 gate: target a64macos / target macos system library calls & callbacks (libfn, libptr, libcall, libback).
# Usage: sh seed/omc/gate-macos-lib.sh [path/to/omc]
set -eu
OMC="${1:-seed/out/omc}"
T="$(mktemp -d "${TMPDIR:-/tmp}/gate-macos-lib.XXXXXX")"
trap 'rm -rf "$T"' EXIT INT TERM

check_err() {
  name="$1"
  want="$2"
  src="$3"
  printf '%s\n' "$src" > "$T/$name.om"
  rc=0
  "$OMC" < "$T/$name.om" > "$T/$name.bin" 2>"$T/$name.err" || rc=$?
  if [ "$rc" -ne "$want" ]; then
    echo "FAIL $name: got compile rc=$rc expected $want ($(cat "$T/$name.err"))" >&2
    exit 1
  fi
  echo "PASS $name (compile error $rc)"
}

# 1. Positive: without target macos, libfn/libptr/libcall/libback are ordinary identifiers
cat > "$T/pos_a8_libname.om" <<'EOF'
om2
fn libback x ulong to ulong
  ret add x 1
end
fn main to int
  libfn = ulong 10
  libptr = ulong 20
  libcall = add libfn libptr
  if ne libback libcall 31
    ret 1
  end
  ret 0
end
EOF
if [ "$(uname -s)" = "Darwin" ]; then
  { echo "target a64macos"; cat "$T/pos_a8_libname.om"; } > "$T/pos_a8_libname_run.om"
  # Under target a64macos those names ARE keywords, so test ordinary-name freedom on Linux target cross-compile!
  "$OMC" < "$T/pos_a8_libname.om" > "$T/pos_a8_libname.a64"
  [ -s "$T/pos_a8_libname.a64" ]
  echo "PASS pos_a8_libname (compiled ordinary names for default a64linux)"
else
  "$OMC" < "$T/pos_a8_libname.om" > "$T/pos_a8_libname.bin"
  chmod 755 "$T/pos_a8_libname.bin"
  "$T/pos_a8_libname.bin"
  echo "PASS pos_a8_libname (rc=0)"
fi

# 2. Positive: target a64macos accepts libfn/libptr/libcall/libback and emits Mach-O with bind_size=24, while non-lib keeps bind_size=0
cat > "$T/pos_a8_nolib.om" <<'EOF'
target a64macos
om2
fn main to int
  ret 0
end
EOF
"$OMC" < "$T/pos_a8_nolib.om" > "$T/pos_a8_nolib.bin"
# bind_size is uint32 LE at file offset 420
bs0=$(od -An -j 420 -N 4 -tu4 "$T/pos_a8_nolib.bin" | tr -d ' \n')
if [ "$bs0" != "0" ]; then
  echo "FAIL pos_a8_nolib: expected bind_size=0, got $bs0" >&2
  exit 1
fi
echo "PASS pos_a8_nolib (bind_size=0 zero-bind default preserved)"

{ echo "target a64macos"; tail -n +2 seed/ng/a64/tests/macho/lib/libwrite.om; } > "$T/pos_a8_a64macos_write.om"
"$OMC" < "$T/pos_a8_a64macos_write.om" > "$T/pos_a8_a64macos_write.bin"
bs1=$(od -An -j 420 -N 4 -tu4 "$T/pos_a8_a64macos_write.bin" | tr -d ' \n')
if [ "$bs1" != "24" ]; then
  echo "FAIL pos_a8_a64macos_write: expected bind_size=24, got $bs1" >&2
  exit 1
fi
echo "PASS pos_a8_a64macos_write (target a64macos bind_size=24)"

# 3. Negative controls (compile-time refusals on all hosts)
check_err "neg_a8_libptr_view" 20 'target a64macos
om2
fn f b view uchar 64 to long
  ret libptr b 0 64
end
fn main to int
  a = new uchar 64 0
  r = f a
  ret 0
end'

check_err "neg_a8_libptr_type" 7 'target a64macos
om2
fn main to int
  a = new ulong 16 0
  r = libptr a 0 16
  ret 0
end'

check_err "neg_a8_libback_sig_npar" 9 'target macos
om2
fn libback k ulong a ulong b ulong c ulong d ulong to ulong
  ret k
end
fn main to int
  ret 0
end'

check_err "neg_a8_libback_sig_ret" 9 'target macos
om2
fn libback k ulong a ulong b ulong c ulong d ulong e ulong to int
  ret 0
end
fn main to int
  ret 0
end'

check_err "neg_a8_libback_sig_ptype" 9 'target macos
om2
fn libback k int a ulong b ulong c ulong d ulong e ulong to ulong
  ret a
end
fn main to int
  ret 0
end'

check_err "neg_a8_reserved_name" 16 'target macos
om2
fn main to int
  libfn = ulong 1
  ret 0
end'

# 4. Live execution of all 8 NG macOS library & callback fixtures on Apple Silicon macOS
if [ "$(uname -s)" = "Darwin" ] && [ "$(uname -m)" = "arm64" ]; then
  chmod 755 "$T/pos_a8_a64macos_write.bin"
  rc=0
  "$T/pos_a8_a64macos_write.bin" > "$T/pos_a8_a64macos_write.out" || rc=$?
  sha=$(shasum -a 256 "$T/pos_a8_a64macos_write.out" | awk '{print $1}')
  if [ "$rc" != "35" ] || [ "$sha" != "809ccb75a5b49e41403940998f3d6055e3c1617a925160f0d8c3b776ed30ba8f" ]; then
    echo "FAIL live_a64macos_write: got rc=$rc sha=$sha" >&2
    exit 1
  fi
  echo "PASS live_a64macos_write (rc=35 sha=$sha)"

  while read name want_rc want_sha; do
    if [ "$name" = "libback" ] || [ "$name" = "libbackobjc" ] || [ "$name" = "libloop" ]; then
      { head -n 1 "seed/ng/a64/tests/macho/lib/$name.om"; echo "om2"; tail -n +2 "seed/ng/a64/tests/macho/lib/$name.om" | sed 's/[[:<:]]out[[:>:]]/outb/g'; } | "$OMC" > "$T/$name.bin"
    else
      "$OMC" < "seed/ng/a64/tests/macho/lib/$name.om" > "$T/$name.bin"
    fi
    chmod 755 "$T/$name.bin"
    rc=0
    "$T/$name.bin" > "$T/$name.out" || rc=$?
    out_sha=$(shasum -a 256 "$T/$name.out" | awk '{print $1}')
    if [ "$rc" != "$want_rc" ] || [ "$out_sha" != "$want_sha" ]; then
      echo "FAIL live_$name: got rc=$rc sha=$out_sha expected rc=$want_rc sha=$want_sha" >&2
      exit 1
    fi
    echo "PASS live_$name (rc=$rc sha=$out_sha)"
  done < seed/ng/a64/tests/macho/lib/expect.txt
else
  echo "NOTE live macOS dylib execution skipped on $(uname -s)/$(uname -m) (compile + header + negative controls verified)"
fi

echo "GATE-MACOS-LIB PASS"
