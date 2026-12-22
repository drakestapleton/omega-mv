#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/omc/gate-uni-m1.sh -- Fail-closed verification gate for Unified Rung-6 omc (Milestone 1).
# Works on both Darwin (arm64) and Linux (aarch64) with zero Python/Perl scaffolding.
#
# Usage:
#   sh seed/omc/gate-uni-m1.sh [path/to/omc] [--self-host]
#
# Verifies:
#   1. Plain OM-1 & OM-2 compilation + execution parity (including multi-chunk >64 KiB a_rdin
#      forwarding, om2 diag positive/negative records, and om2 fmt canonical idempotence).
#   2. .omi infix piped straight into $OMC via `omi\n` header AND via `--mode omi`, verifying
#      compiled binary runs with exact exit code, plus fail-closed negative controls (invalid
#      operator `**` and chained comparison precedence error -> nonzero exit & empty stdout).
#   3. CLI flags: `--target a64macos`, `--target a64linux`, `--target x86linux`, `--out <tmp>`,
#      plus fail-closed negative controls (`--bogus-flag`, invalid `--target`, `--out` not created
#      on frontend error).
#   4. `om-mod` / `OMMD01` bundle, key, seal, verify directly through `$OMC`, plus negative
#      controls (1-bit artifact tamper, 1-bit manifest hash tamper, 1-bit magic tamper, source
#      drift, and binary `OMMD01` stdin verify + 1-bit tamper).
#   5. Rung-6 self-host fixpoint via `omc_compose` (runs automatically when `omc_compose.om` and
#      `omc-uni.units` exist, or fails closed if `--self-host` is explicitly requested and missing):
#      compiling the composed unified omc twice produces byte-identical binaries.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OS=$(uname -s)
ARCH=$(uname -m)

OMC=""
REQUIRE_SELF_HOST=0
for arg in "$@"; do
  case "$arg" in
    --self-host) REQUIRE_SELF_HOST=1 ;;
    -*)
      echo "GATE_UNI_M1 FAIL unknown argument: $arg" >&2
      exit 2
      ;;
    *)
      if [ -z "$OMC" ]; then
        OMC="$arg"
      else
        echo "GATE_UNI_M1 FAIL unexpected extra argument: $arg" >&2
        exit 2
      fi
      ;;
  esac
done

if [ -z "$OMC" ]; then
  if [ "$OS" = "Darwin" ] && [ -x "$ROOT/seed/out/omc-macos" ]; then
    OMC="$ROOT/seed/out/omc-macos"
  else
    OMC="$ROOT/seed/out/omc"
  fi
fi

case "$OMC" in
  /*) ;;
  *) OMC="$PWD/$OMC" ;;
esac

if [ ! -x "$OMC" ]; then
  echo "GATE_UNI_M1 FAIL missing executable compiler: $OMC" >&2
  exit 2
fi

if [ "$OS" = "Darwin" ]; then
  HOST_TGT="a64macos"
  HOST_HDR="target a64macos
"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
  HOST_TGT="a64linux"
  HOST_HDR=""
else
  echo "GATE_UNI_M1 NOT_RUN unsupported host $OS-$ARCH (requires Darwin arm64 or Linux aarch64)" >&2
  exit 3
fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/gate-uni-m1.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM
cd "$ROOT"

CHECKS=0

fail() {
  echo "GATE_UNI_M1 FAIL $*" >&2
  exit 1
}

pass() {
  CHECKS=$((CHECKS + 1))
  echo "PASS [uni-m1] $*"
}

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

hex_slice() {
  od -An -j "$2" -N "$3" -tx1 "$1" | tr -d ' \t\n\r' | tr 'A-F' 'a-f'
}

flip_bit_at() {
  fb_src="$1"
  fb_dst="$2"
  fb_off="$3"
  fb_orig=$(od -An -j "$fb_off" -N 1 -tu1 "$fb_src" | tr -d ' \t\n\r')
  fb_new=$((fb_orig ^ 1))
  fb_oct=$(printf '%03o' "$fb_new")
  {
    if [ "$fb_off" -gt 0 ]; then
      dd if="$fb_src" bs=1 count="$fb_off" 2>/dev/null
    fi
    printf "\\$fb_oct"
    dd if="$fb_src" bs=1 skip=$((fb_off + 1)) 2>/dev/null
  } > "$fb_dst"
}

run_expect_rc() {
  re_bin="$1"
  re_want="$2"
  re_label="$3"
  re_out="${4:-/dev/null}"
  re_rc=0
  "$re_bin" > "$re_out" 2>"$TMP/run.err" || re_rc=$?
  if [ "$re_rc" -ne "$re_want" ]; then
    fail "$re_label: got exit=$re_rc expected $re_want (stderr: $(cat "$TMP/run.err"))"
  fi
}

# ---------------------------------------------------------------------------
# 1. Plain OM-1 & OM-2 compilation + execution parity (including om2 diag, om2 fmt,
#    and >64 KiB multi-chunk a_rdin forwarding)
# ---------------------------------------------------------------------------
{
  printf '%s' "$HOST_HDR"
  cat <<'EOF'
fn add3 a ulong b ulong c ulong to ulong
ret add add a b c
end
fn main to int
ret int add3 10 15 17
end
EOF
} > "$TMP/p1_om1.om"

"$OMC" < "$TMP/p1_om1.om" > "$TMP/p1_om1.bin" 2>"$TMP/p1_om1.err" \
  || fail "1a plain OM-1 compile failed: $(cat "$TMP/p1_om1.err")"
chmod 755 "$TMP/p1_om1.bin"
run_expect_rc "$TMP/p1_om1.bin" 42 "1a plain OM-1 run"
pass "1a plain OM-1 zero-arg stdin->stdout compile & run (rc=42)"

{
  printf '%s' "$HOST_HDR"
  cat <<'EOF'
om2
text msg "uni-om2-ok\n"
fn main to int
a = new ulong 8 0
for i ulong 8
put a i add mul i 2 1
end
s = ulong 0
for i ulong 8
s = add s get a i
end
w = write 1 msg 0 len msg
ret int add s ulong w
end
EOF
} > "$TMP/p1_om2.om"

"$OMC" < "$TMP/p1_om2.om" > "$TMP/p1_om2.bin" 2>"$TMP/p1_om2.err" \
  || fail "1b plain OM-2 compile failed: $(cat "$TMP/p1_om2.err")"
chmod 755 "$TMP/p1_om2.bin"
# sum_{i=0..7} (2*i+1) = 64, len("uni-om2-ok\n") = 11 -> 75
run_expect_rc "$TMP/p1_om2.bin" 75 "1b plain OM-2 run" "$TMP/p1_om2.out"
[ "$(cat "$TMP/p1_om2.out")" = "uni-om2-ok" ] \
  || fail "1b plain OM-2 stdout mismatch: got '$(cat "$TMP/p1_om2.out")'"
pass "1b plain OM-2 zero-arg compile & run (rc=75, stdout=uni-om2-ok)"

# 1c. Multi-chunk (>70 KiB) stdin forwarding through unified a_rdin
{
  printf '%s' "$HOST_HDR"
  printf 'om2\n'
  awk 'BEGIN { for (i = 0; i < 1200; i++) printf "note padding_line_%04d_0123456789abcdef0123456789abcdef0123456789\n", i }'
  cat <<'EOF'
fn main to int
ret 61
end
EOF
} > "$TMP/p1_big.om"
BIG_SZ=$(wc -c < "$TMP/p1_big.om" | tr -d ' ')
[ "$BIG_SZ" -gt 70000 ] || fail "1c test input too small ($BIG_SZ bytes)"
"$OMC" < "$TMP/p1_big.om" > "$TMP/p1_big.bin" 2>"$TMP/p1_big.err" \
  || fail "1c multi-chunk (>64 KiB) OM-2 compile failed: $(cat "$TMP/p1_big.err")"
chmod 755 "$TMP/p1_big.bin"
run_expect_rc "$TMP/p1_big.bin" 61 "1c multi-chunk OM-2 run"
pass "1c multi-chunk a_rdin forwarding (${BIG_SZ}B input, rc=61)"

# 1d. om2 diag positive (emits omc-site and runs) + negative (omc-diag code=3, rc=3, empty stdout)
{
  printf '%s' "$HOST_HDR"
  cat <<'EOF'
om2 diag
fn main to int
a = new ulong 4 0
i = ulong 2
put a i 37
ret int get a i
end
EOF
} > "$TMP/p1_diag_ok.om"
"$OMC" < "$TMP/p1_diag_ok.om" > "$TMP/p1_diag_ok.bin" 2>"$TMP/p1_diag_ok.err" \
  || fail "1d om2 diag positive compile failed: $(cat "$TMP/p1_diag_ok.err")"
grep -q '^omc-site ' "$TMP/p1_diag_ok.err" \
  || fail "1d om2 diag positive missing omc-site record on stderr: $(cat "$TMP/p1_diag_ok.err")"
chmod 755 "$TMP/p1_diag_ok.bin"
run_expect_rc "$TMP/p1_diag_ok.bin" 37 "1d om2 diag positive run"
pass "1d om2 diag positive (omc-site emitted, rc=37)"

diag_neg_rc=0
"$OMC" < seed/omc/om2/s1/diag-unknown.om > "$TMP/p1_diag_neg.out" 2>"$TMP/p1_diag_neg.err" || diag_neg_rc=$?
[ "$diag_neg_rc" -eq 3 ] \
  || fail "1e om2 diag negative expected rc=3, got $diag_neg_rc"
[ ! -s "$TMP/p1_diag_neg.out" ] \
  || fail "1e om2 diag negative wrote non-empty stdout"
grep -q '^omc-diag 1 code=3 ' "$TMP/p1_diag_neg.err" \
  || fail "1e om2 diag negative missing omc-diag code=3: $(cat "$TMP/p1_diag_neg.err")"
pass "1e om2 diag negative (rc=3, omc-diag code=3, empty stdout)"

# 1f. om2 fmt canonical output + idempotence
"$OMC" < seed/omc/om2/s1/fmt-in.om > "$TMP/p1_fmt1.om" 2>"$TMP/p1_fmt1.err" \
  || fail "1f om2 fmt pass 1 failed: $(cat "$TMP/p1_fmt1.err")"
[ -s "$TMP/p1_fmt1.om" ] || fail "1f om2 fmt produced empty output"
{ printf 'om2 fmt\n'; cat "$TMP/p1_fmt1.om"; } | "$OMC" > "$TMP/p1_fmt2.om" 2>"$TMP/p1_fmt2.err" \
  || fail "1f om2 fmt pass 2 failed: $(cat "$TMP/p1_fmt2.err")"
cmp -s "$TMP/p1_fmt1.om" "$TMP/p1_fmt2.om" \
  || fail "1f om2 fmt is not idempotent"
pass "1f om2 fmt canonical output & idempotence"

# ---------------------------------------------------------------------------
# 2. .omi infix piped straight into $OMC via `omi\n` header and `--mode omi`
#    + fail-closed negative controls (invalid operator & precedence error)
# ---------------------------------------------------------------------------
{
  printf '%s' "$HOST_HDR"
  cat <<'EOF'
omi
fn calc(a: ulong, b: ulong) -> ulong {
  let x = a * 3 + b
  if x > 20 {
    return x - 5
  } else {
    return x + 1
  }
}
fn main() -> int {
  return int(calc(10, 7) + calc(2, 3))
}
EOF
} > "$TMP/p2_omi_hdr.omi"

"$OMC" < "$TMP/p2_omi_hdr.omi" > "$TMP/p2_omi_hdr.bin" 2>"$TMP/p2_omi_hdr.err" \
  || fail "2a omi header compile failed: $(cat "$TMP/p2_omi_hdr.err")"
chmod 755 "$TMP/p2_omi_hdr.bin"
run_expect_rc "$TMP/p2_omi_hdr.bin" 42 "2a omi header run"
pass "2a .omi infix via omi header (compile & run rc=42)"

cat <<'EOF' > "$TMP/p2_omi_mode.omi"
fn calc(a: ulong, b: ulong) -> ulong {
  let x = a * 3 + b
  if x > 20 {
    return x - 5
  } else {
    return x + 1
  }
}
fn main() -> int {
  return int(calc(10, 7) + calc(2, 3))
}
EOF

"$OMC" --target "$HOST_TGT" --mode omi < "$TMP/p2_omi_mode.omi" > "$TMP/p2_omi_mode.bin" 2>"$TMP/p2_omi_mode.err" \
  || fail "2b --mode omi compile failed: $(cat "$TMP/p2_omi_mode.err")"
chmod 755 "$TMP/p2_omi_mode.bin"
run_expect_rc "$TMP/p2_omi_mode.bin" 42 "2b --mode omi run"
pass "2b .omi infix via --mode omi (compile & run rc=42)"

# Negative control 2c: invalid infix operator `**` via `omi\n` header
cat <<'EOF' > "$TMP/p2_neg_op.omi"
omi
fn main() -> int {
  let x = ulong(2) ** 3
  return int(x)
}
EOF
neg_rc=0
"$OMC" < "$TMP/p2_neg_op.omi" > "$TMP/p2_neg_op.out" 2>"$TMP/p2_neg_op.err" || neg_rc=$?
[ "$neg_rc" -ne 0 ] || fail "2c invalid infix operator ** MUST fail closed nonzero"
[ ! -s "$TMP/p2_neg_op.out" ] || fail "2c invalid infix operator ** wrote non-empty stdout"
[ -s "$TMP/p2_neg_op.err" ] || fail "2c invalid infix operator ** produced empty stderr"
pass "2c negative control invalid infix op ** refused (rc=$neg_rc, empty stdout)"

# Negative control 2d: chained comparison precedence error via `--mode omi`
cat <<'EOF' > "$TMP/p2_neg_prec.omi"
fn main() -> int {
  let x = ulong(5)
  if 1 < x < 10 { return 1 }
  return 0
}
EOF
neg_rc=0
"$OMC" --mode omi < "$TMP/p2_neg_prec.omi" > "$TMP/p2_neg_prec.out" 2>"$TMP/p2_neg_prec.err" || neg_rc=$?
[ "$neg_rc" -ne 0 ] || fail "2d chained comparison 1 < x < 10 MUST fail closed nonzero"
[ ! -s "$TMP/p2_neg_prec.out" ] || fail "2d chained comparison wrote non-empty stdout"
[ -s "$TMP/p2_neg_prec.err" ] || fail "2d chained comparison produced empty stderr"
pass "2d negative control infix precedence error refused (rc=$neg_rc, empty stdout)"

# ---------------------------------------------------------------------------
# 3. CLI flags: --target a64macos / a64linux / x86linux + --out <tmp>
#    + negative controls (--bogus-flag, bad target, --out not written on error)
# ---------------------------------------------------------------------------
cat <<'EOF' > "$TMP/p3_ret55.om"
om2
fn main to int
ret 55
end
EOF

# 3a. --target a64macos --out
"$OMC" --target a64macos --out "$TMP/p3_mac.bin" < "$TMP/p3_ret55.om" > "$TMP/p3_mac.stdout" 2>"$TMP/p3_mac.err" \
  || fail "3a --target a64macos --out failed: $(cat "$TMP/p3_mac.err")"
[ ! -s "$TMP/p3_mac.stdout" ] || fail "3a --out wrote unexpected bytes to stdout"
[ -s "$TMP/p3_mac.bin" ] || fail "3a --out file is empty"
MAC_HDR=$(hex_slice "$TMP/p3_mac.bin" 0 8)
[ "$MAC_HDR" = "cffaedfe0c000001" ] \
  || fail "3a --target a64macos expected Mach-O arm64 header cffaedfe0c000001, got $MAC_HDR"
if [ "$OS" = "Darwin" ]; then
  chmod 755 "$TMP/p3_mac.bin"
  codesign --verify "$TMP/p3_mac.bin" 2>"$TMP/p3_cs.err" \
    || fail "3a Mach-O codesign --verify failed: $(cat "$TMP/p3_cs.err")"
  run_expect_rc "$TMP/p3_mac.bin" 55 "3a --target a64macos run"
  pass "3a --target a64macos --out (Mach-O header + codesign + run rc=55)"
else
  pass "3a --target a64macos --out (Mach-O arm64 header cffaedfe0c000001)"
fi

# 3b. --target a64linux --out
"$OMC" --target a64linux --out "$TMP/p3_a64.bin" < "$TMP/p3_ret55.om" > "$TMP/p3_a64.stdout" 2>"$TMP/p3_a64.err" \
  || fail "3b --target a64linux --out failed: $(cat "$TMP/p3_a64.err")"
[ ! -s "$TMP/p3_a64.stdout" ] || fail "3b --out wrote unexpected bytes to stdout"
[ -s "$TMP/p3_a64.bin" ] || fail "3b --out file is empty"
A64_MAG=$(hex_slice "$TMP/p3_a64.bin" 0 8)
A64_EM=$(hex_slice "$TMP/p3_a64.bin" 18 2)
[ "$A64_MAG" = "7f454c4602010100" ] && [ "$A64_EM" = "b700" ] \
  || fail "3b --target a64linux expected ELF64/EM_AARCH64 (7f454c4602010100/b700), got $A64_MAG/$A64_EM"
if [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
  chmod 755 "$TMP/p3_a64.bin"
  run_expect_rc "$TMP/p3_a64.bin" 55 "3b --target a64linux run"
  pass "3b --target a64linux --out (ELF64 AArch64 + run rc=55)"
else
  pass "3b --target a64linux --out (ELF64 EM_AARCH64 header verified)"
fi

# 3c. --target x86linux --out
"$OMC" --target x86linux --out "$TMP/p3_x86.bin" < "$TMP/p3_ret55.om" > "$TMP/p3_x86.stdout" 2>"$TMP/p3_x86.err" \
  || fail "3c --target x86linux --out failed: $(cat "$TMP/p3_x86.err")"
[ ! -s "$TMP/p3_x86.stdout" ] || fail "3c --out wrote unexpected bytes to stdout"
[ -s "$TMP/p3_x86.bin" ] || fail "3c --out file is empty"
X86_MAG=$(hex_slice "$TMP/p3_x86.bin" 0 8)
X86_EM=$(hex_slice "$TMP/p3_x86.bin" 18 2)
[ "$X86_MAG" = "7f454c4602010100" ] && [ "$X86_EM" = "3e00" ] \
  || fail "3c --target x86linux expected ELF64/EM_X86_64 (7f454c4602010100/3e00), got $X86_MAG/$X86_EM"
pass "3c --target x86linux --out (ELF64 EM_X86_64 header verified)"

# 3d. Negative control: unknown --bogus-flag refused nonzero
neg_rc=0
"$OMC" --bogus-flag < "$TMP/p3_ret55.om" > "$TMP/p3_bogus.out" 2>"$TMP/p3_bogus.err" || neg_rc=$?
[ "$neg_rc" -ne 0 ] || fail "3d unknown --bogus-flag MUST fail closed nonzero"
[ ! -s "$TMP/p3_bogus.out" ] || fail "3d --bogus-flag wrote non-empty stdout"
[ -s "$TMP/p3_bogus.err" ] || fail "3d --bogus-flag produced empty stderr"
pass "3d negative control --bogus-flag refused (rc=$neg_rc, empty stdout)"

# 3e. Negative control: unknown target refused nonzero
neg_rc=0
"$OMC" --target bogus99 < "$TMP/p3_ret55.om" > "$TMP/p3_btgt.out" 2>"$TMP/p3_btgt.err" || neg_rc=$?
[ "$neg_rc" -ne 0 ] || fail "3e invalid --target bogus99 MUST fail closed nonzero"
[ ! -s "$TMP/p3_btgt.out" ] || fail "3e invalid --target wrote non-empty stdout"
pass "3e negative control --target bogus99 refused (rc=$neg_rc)"

# 3f. Negative control: --out file is NOT created when frontend fails
neg_rc=0
"$OMC" --mode omi --out "$TMP/p3_nocl.bin" < "$TMP/p2_neg_op.omi" >/dev/null 2>"$TMP/p3_nocl.err" || neg_rc=$?
[ "$neg_rc" -ne 0 ] || fail "3f failed --mode omi --out MUST exit nonzero"
[ ! -e "$TMP/p3_nocl.bin" ] || fail "3f failed frontend unexpectedly created --out file"
pass "3f negative control --out untouched on frontend failure (rc=$neg_rc)"

# ---------------------------------------------------------------------------
# 4. om-mod / OMMD01 bundle, key, seal, verify directly through $OMC
#    + negative controls (1-bit artifact tamper, 1-bit manifest tamper,
#      1-bit magic tamper, source drift, binary OMMD01 stdin verify & tamper)
# ---------------------------------------------------------------------------
cat <<'EOF' > "$TMP/m1.omi"
om2
fn helper(a: ulong, b: ulong) -> ulong {
  return a * 3 + b
}
EOF

cat <<'EOF' > "$TMP/m2.om"
om2
fn main to int
  ret int helper 10 12
end
EOF

cat <<'EOF' > "$TMP/m2_drift.om"
om2
fn main to int
  ret int helper 10 13
end
EOF

# 4a. om-mod bundle -> compile -> run (10*3 + 12 = 42)
"$OMC" om-mod bundle "$TMP/m1.omi" "$TMP/m2.om" > "$TMP/p4_bnd.om" 2>"$TMP/p4_bnd.err" \
  || fail "4a om-mod bundle failed: $(cat "$TMP/p4_bnd.err")"
[ -s "$TMP/p4_bnd.om" ] || fail "4a om-mod bundle produced empty output"
"$OMC" --target "$HOST_TGT" --out "$TMP/p4_bnd.bin" < "$TMP/p4_bnd.om" 2>"$TMP/p4_bndc.err" \
  || fail "4a bundled om-mod output failed to compile: $(cat "$TMP/p4_bndc.err")"
chmod 755 "$TMP/p4_bnd.bin"
run_expect_rc "$TMP/p4_bnd.bin" 42 "4a om-mod bundled binary run"
pass "4a om-mod bundle (.omi + .om) compiles & runs (rc=42)"

# 4b. om-mod key (64-hex SHA-256)
"$OMC" om-mod key omc-m1 "$HOST_TGT" sem-m1 "$TMP/m1.omi" "$TMP/m2.om" > "$TMP/p4.key" 2>"$TMP/p4_key.err" \
  || fail "4b om-mod key failed: $(cat "$TMP/p4_key.err")"
MOD_KEY=$(tr -d '\r\n' < "$TMP/p4.key")
case "$MOD_KEY" in
  [0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]*)
    [ "${#MOD_KEY}" -eq 64 ] || fail "4b om-mod key expected 64 hex chars, got ${#MOD_KEY}: $MOD_KEY"
    ;;
  *) fail "4b om-mod key not hex: $MOD_KEY" ;;
esac
pass "4b om-mod key generated 64-hex key ($MOD_KEY)"

# 4c. om-mod seal -> 80-byte OMMD01 manifest -> positive verify (CACHE_HIT)
"$OMC" om-mod seal omc-m1 "$HOST_TGT" sem-m1 "$TMP/p4_bnd.bin" "$TMP/p4.ommd01" "$TMP/m1.omi" "$TMP/m2.om" \
  2>"$TMP/p4_seal.err" || fail "4c om-mod seal failed: $(cat "$TMP/p4_seal.err")"
MAN_SZ=$(wc -c < "$TMP/p4.ommd01" | tr -d ' ')
[ "$MAN_SZ" -eq 80 ] || fail "4c OMMD01 manifest expected 80 bytes, got $MAN_SZ"
MAN_MAG=$(hex_slice "$TMP/p4.ommd01" 0 6)
[ "$MAN_MAG" = "4f4d4d443031" ] || fail "4c OMMD01 magic mismatch: got $MAN_MAG"

"$OMC" om-mod verify omc-m1 "$HOST_TGT" sem-m1 "$TMP/p4_bnd.bin" "$TMP/p4.ommd01" "$TMP/m1.omi" "$TMP/m2.om" \
  > "$TMP/p4_ver_ok.out" 2>"$TMP/p4_ver_ok.err" \
  || fail "4c om-mod verify positive failed: $(cat "$TMP/p4_ver_ok.err")"
[ "$(tr -d '\r\n' < "$TMP/p4_ver_ok.out")" = "CACHE_HIT" ] \
  || fail "4c om-mod verify expected CACHE_HIT, got '$(cat "$TMP/p4_ver_ok.out")'"
pass "4c om-mod seal & verify OMMD01 (80B manifest, CACHE_HIT)"

# 4d. Negative control: 1-bit tamper in artifact MUST fail closed
flip_bit_at "$TMP/p4_bnd.bin" "$TMP/p4_bnd_tamper.bin" 16
neg_rc=0
"$OMC" om-mod verify omc-m1 "$HOST_TGT" sem-m1 "$TMP/p4_bnd_tamper.bin" "$TMP/p4.ommd01" "$TMP/m1.omi" "$TMP/m2.om" \
  > "$TMP/p4_tamper_art.out" 2>"$TMP/p4_tamper_art.err" || neg_rc=$?
[ "$neg_rc" -ne 0 ] || fail "4d 1-bit artifact tamper MUST fail closed nonzero"
pass "4d negative control 1-bit artifact tamper refused (rc=$neg_rc)"

# 4e. Negative control: 1-bit tamper in OMMD01 manifest digest (byte 50) MUST fail closed
flip_bit_at "$TMP/p4.ommd01" "$TMP/p4_man_tamper.ommd01" 50
neg_rc=0
"$OMC" om-mod verify omc-m1 "$HOST_TGT" sem-m1 "$TMP/p4_bnd.bin" "$TMP/p4_man_tamper.ommd01" "$TMP/m1.omi" "$TMP/m2.om" \
  > "$TMP/p4_tamper_man.out" 2>"$TMP/p4_tamper_man.err" || neg_rc=$?
[ "$neg_rc" -ne 0 ] || fail "4e 1-bit OMMD01 manifest tamper MUST fail closed nonzero"
pass "4e negative control 1-bit OMMD01 manifest tamper refused (rc=$neg_rc)"

# 4f. Negative control: 1-bit tamper in OMMD01 magic (byte 0) MUST fail closed
flip_bit_at "$TMP/p4.ommd01" "$TMP/p4_man_badmag.ommd01" 0
neg_rc=0
"$OMC" om-mod verify omc-m1 "$HOST_TGT" sem-m1 "$TMP/p4_bnd.bin" "$TMP/p4_man_badmag.ommd01" "$TMP/m1.omi" "$TMP/m2.om" \
  > "$TMP/p4_tamper_mag.out" 2>"$TMP/p4_tamper_mag.err" || neg_rc=$?
[ "$neg_rc" -ne 0 ] || fail "4f 1-bit OMMD01 magic tamper MUST fail closed nonzero"
pass "4f negative control 1-bit OMMD01 magic tamper refused (rc=$neg_rc)"

# 4g. Negative control: source drift MUST invalidate OMMD01 cache
neg_rc=0
"$OMC" om-mod verify omc-m1 "$HOST_TGT" sem-m1 "$TMP/p4_bnd.bin" "$TMP/p4.ommd01" "$TMP/m1.omi" "$TMP/m2_drift.om" \
  > "$TMP/p4_drift.out" 2>"$TMP/p4_drift.err" || neg_rc=$?
[ "$neg_rc" -ne 0 ] || fail "4g source drift MUST invalidate OMMD01 cache"
pass "4g negative control source drift invalidates OMMD01 (rc=$neg_rc)"

# 4h. Binary OMMD01 stdin auto-detect (positive + 1-bit tamper)
cat "$TMP/p4.ommd01" "$TMP/p4_bnd.bin" > "$TMP/p4_stdin_ok.bin"
"$OMC" < "$TMP/p4_stdin_ok.bin" > "$TMP/p4_stdin_ok.out" 2>"$TMP/p4_stdin_ok.err" \
  || fail "4h binary OMMD01 stdin verify positive failed: $(cat "$TMP/p4_stdin_ok.err")"
[ "$(tr -d '\r\n' < "$TMP/p4_stdin_ok.out")" = "CACHE_HIT" ] \
  || fail "4h binary OMMD01 stdin expected CACHE_HIT, got '$(cat "$TMP/p4_stdin_ok.out")'"
cat "$TMP/p4.ommd01" "$TMP/p4_bnd_tamper.bin" > "$TMP/p4_stdin_bad.bin"
neg_rc=0
"$OMC" < "$TMP/p4_stdin_bad.bin" > "$TMP/p4_stdin_bad.out" 2>"$TMP/p4_stdin_bad.err" || neg_rc=$?
[ "$neg_rc" -ne 0 ] || fail "4h binary OMMD01 stdin 1-bit payload tamper MUST fail closed nonzero"
pass "4h binary OMMD01 stdin auto-detect (CACHE_HIT + 1-bit tamper rc=$neg_rc)"

# ---------------------------------------------------------------------------
# 5. Rung-6 self-host fixpoint check via omc_compose
# ---------------------------------------------------------------------------
if [ -f seed/omc/uni/omc_compose.om ] && [ -f seed/omc/uni/omc-uni.units ]; then
  "$OMC" --target "$HOST_TGT" --out "$TMP/omc_compose" < seed/omc/uni/omc_compose.om \
    2>"$TMP/p5_comp_build.err" \
    || fail "5a compiling omc_compose.om failed: $(cat "$TMP/p5_comp_build.err")"
  chmod 755 "$TMP/omc_compose"

  "$TMP/omc_compose" --manifest seed/omc/uni/omc-uni.units --target "$HOST_TGT" --out "$TMP/uni.om" \
    2>"$TMP/p5_comp_run.err" \
    || fail "5a omc_compose failed: $(cat "$TMP/p5_comp_run.err")"
  [ -s "$TMP/uni.om" ] || fail "5a omc_compose produced empty uni.om"

  "$OMC" < "$TMP/uni.om" > "$TMP/uni_s1" 2>"$TMP/p5_s1.err" \
    || fail "5b uni_s1 compile failed: $(cat "$TMP/p5_s1.err")"
  chmod 755 "$TMP/uni_s1"

  "$TMP/uni_s1" < "$TMP/uni.om" > "$TMP/uni_s2" 2>"$TMP/p5_s2.err" \
    || fail "5b uni_s2 compile failed: $(cat "$TMP/p5_s2.err")"
  chmod 755 "$TMP/uni_s2"

  "$TMP/uni_s2" < "$TMP/uni.om" > "$TMP/uni_s3" 2>"$TMP/p5_s3.err" \
    || fail "5b uni_s3 compile failed: $(cat "$TMP/p5_s3.err")"
  chmod 755 "$TMP/uni_s3"

  cmp -s "$TMP/uni_s2" "$TMP/uni_s3" \
    || fail "5c Rung-6 self-host fixpoint mismatch: uni_s2 != uni_s3"
  U2_SHA=$(sha256_file "$TMP/uni_s2")
  U3_SHA=$(sha256_file "$TMP/uni_s3")
  [ "$U2_SHA" = "$U3_SHA" ] \
    || fail "5c Rung-6 self-host sha256 mismatch: $U2_SHA != $U3_SHA"
  if [ "$OS" = "Darwin" ]; then
    codesign --verify "$TMP/uni_s3" 2>"$TMP/p5_cs.err" \
      || fail "5c uni_s3 codesign --verify failed: $(cat "$TMP/p5_cs.err")"
  fi

  # Smoke-test the self-hosted Rung-6 binary on .omi infix input
  "$TMP/uni_s3" < "$TMP/p2_omi_hdr.omi" > "$TMP/p5_smoke.bin" 2>"$TMP/p5_smoke.err" \
    || fail "5d self-hosted uni_s3 failed to compile .omi: $(cat "$TMP/p5_smoke.err")"
  chmod 755 "$TMP/p5_smoke.bin"
  run_expect_rc "$TMP/p5_smoke.bin" 42 "5d self-hosted uni_s3 .omi smoke run"
  pass "5 Rung-6 self-host fixpoint bit-exact (sha256=$U3_SHA, .omi smoke rc=42)"
elif [ "$REQUIRE_SELF_HOST" -eq 1 ]; then
  fail "5 --self-host requested but seed/omc/uni/omc_compose.om or omc-uni.units missing"
else
  echo "SKIP [uni-m1] 5 self-host fixpoint (seed/omc/uni/omc_compose.om not yet present)"
fi

echo "GATE_UNI_M1 PASS checks=$CHECKS host=$OS-$ARCH omc=$OMC"
