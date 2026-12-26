#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/challenge/test-seed-x86.sh -- x86-64 verification for standalone releases and the monorepo.
# Minimal POSIX /bin/sh, standard POSIX coreutils, and native Omega binaries.
# Works natively on Linux/x86_64 (scope=NATIVE_X86_64_VERIFIED) and on Linux/aarch64 via
# /usr/bin/qemu-x86_64 + kernel binfmt_misc (scope=EMULATOR_VERIFIED).
#
# Usage:
#   sh seed/challenge/test-seed-x86.sh [OPTIONS]
#
# Options:
#   --only <section>   Run one section: seed0 | challenges | convergence | negatives | all (default: all)
#   --fast             Run 1x per challenge (mixing relative and absolute --out) and skip OVMF boot
#   --skip-ovmf        Skip optional QEMU OVMF UEFI boot check (still builds and verifies PE32+ EFI)
#   --help, -h         Show usage and exit 0
#
# Exit codes:
#   0 = SEED_X86 PASS
#   1 = SEED_X86 FAIL
#   2 = usage error
#   3 = SEED_X86 NOT_RUN (unsupported host or missing x86-64 execution support)
set -eu

usage() {
  cat <<'EOF'
usage: sh seed/challenge/test-seed-x86.sh [--only seed0|challenges|convergence|negatives|all] [--fast] [--skip-ovmf] [--help]
EOF
}

ONLY="all"
FAST=0
SKIP_OVMF=0

while [ $# -gt 0 ]; do
  case "$1" in
    --only)
      [ $# -ge 2 ] || { usage >&2; exit 2; }
      ONLY="$2"
      shift 2
      ;;
    --fast)
      FAST=1
      SKIP_OVMF=1
      shift
      ;;
    --skip-ovmf)
      SKIP_OVMF=1
      shift
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      printf 'SEED_X86 FAIL unknown argument: %s\n' "$1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

case "$ONLY" in
  all|seed0|challenges|convergence|negatives) ;;
  *)
    printf 'SEED_X86 FAIL invalid --only section: %s\n' "$ONLY" >&2
    usage >&2
    exit 2
    ;;
esac

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
HOST_OS=$(uname -s)
HOST_ARCH=$(uname -m)
ORIG_PATH=$PATH
REAL_UNAME=$(command -v uname)
START_EPOCH=$(date +%s)

if [ "$HOST_OS" != "Linux" ]; then
  printf 'SEED_X86 NOT_RUN: requires Linux host (got %s/%s)\n' "$HOST_OS" "$HOST_ARCH"
  exit 3
fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/test-seed-x86.XXXXXX")
HAD_BUILD=0
HAD_BUILD_SEED=0
if [ -d "$ROOT/build" ]; then
  HAD_BUILD=1
fi
if [ -d "$ROOT/build/seed" ]; then
  HAD_BUILD_SEED=1
fi
REL_BUILD_DIR="$ROOT/build/seed/test-seed-x86-rel.$$"

cleanup() {
  rm -rf "$TMP" "$REL_BUILD_DIR"
  if [ "$HAD_BUILD_SEED" -eq 0 ]; then
    rmdir "$ROOT/build/seed" 2>/dev/null || true
  fi
  if [ "$HAD_BUILD" -eq 0 ]; then
    rmdir "$ROOT/build" 2>/dev/null || true
  fi
}
trap 'cleanup' EXIT
trap 'cleanup; trap - EXIT INT; exit 130' INT
trap 'cleanup; trap - EXIT TERM; exit 143' TERM

PASS_CNT=0
NEG_CNT=0
EFI_OVMF_STATUS="NOT_RUN"
COLD_OMC_X86=""
CHALLENGE_VERIFIER=""
EFI_REF_BIN=""

fail() {
  printf 'SEED_X86 FAIL %s\n' "$*" >&2
  exit 1
}

pass() {
  PASS_CNT=$((PASS_CNT + 1))
  printf 'PASS [seed-x86] %s\n' "$*"
}

pass_neg() {
  NEG_CNT=$((NEG_CNT + 1))
  PASS_CNT=$((PASS_CNT + 1))
  printf 'PASS [seed-x86:neg] %s\n' "$*"
}

sha_file() {
  sha256sum "$1" | awk '{print $1}'
}

size_file() {
  wc -c < "$1" | tr -d ' '
}

read_current_tsv() {
  awk -F '\t' -v k="$1" '$1 == k { if (++seen > 1 || NF != 2) exit 1; print $2 }' "$ROOT/si/release/CURRENT.tsv" \
    || fail "malformed or duplicate $1 in CURRENT.tsv"
}

read_expect_field() {
  awk -v k="$1" -v n="$2" '$1 == k && $2 == n { print $3 " " $4; exit }' "$3"
}

read_expect_key() {
  awk -v k="$1" '$1 == k { print $2; exit }' "$2"
}

hex_bytes() {
  od -An -tx1 -j "$2" -N "$3" "$1" | tr -s ' \t\n' ' ' | sed 's/^ //; s/ $//'
}

[ -r "$ROOT/si/release/CURRENT.tsv" ] || fail "missing si/release/CURRENT.tsv"
LAYOUT=$(read_current_tsv release_layout)
case "$LAYOUT" in
  '')
    [ ! -f "$ROOT/seed/build-hosts.sh" ] || fail "missing standalone release_layout in CURRENT.tsv"
    LAYOUT=monorepo
    ;;
  standalone)
    [ -f "$ROOT/seed/build-hosts.sh" ] || fail "standalone layout requires seed/build-hosts.sh"
    ;;
  *) fail "unsupported release_layout in CURRENT.tsv" ;;
esac

# Resolve live compiler pins from si/release/CURRENT.tsv.
PIN_REL_VER=$(read_current_tsv release_version)
printf '%s\n' "$PIN_REL_VER" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' || fail "invalid release_version in CURRENT.tsv"
PIN_A64_SHA=$(read_current_tsv omc_a64_sha256)
PIN_A64_BYTES=$(read_current_tsv omc_a64_bytes)
PIN_MAC_SHA=$(read_current_tsv omc_macos_sha256)
PIN_MAC_BYTES=$(read_current_tsv omc_macos_bytes)
PIN_X86_SHA=$(read_current_tsv omc_x86_sha256)
PIN_X86_BYTES=$(read_current_tsv omc_x86_bytes)

for _sha in "$PIN_A64_SHA" "$PIN_MAC_SHA" "$PIN_X86_SHA"; do
  printf '%s\n' "$_sha" | grep -Eq '^[0-9a-f]{64}$' || fail "invalid compiler digest in CURRENT.tsv"
done
for _bytes in "$PIN_A64_BYTES" "$PIN_MAC_BYTES" "$PIN_X86_BYTES"; do
  printf '%s\n' "$_bytes" | grep -Eq '^[1-9][0-9]*$' || fail "invalid compiler size in CURRENT.tsv"
done

# Detect if a versioned expected table matches live CURRENT.tsv + live seed/omc/omc.om.
LIVE_X86_EXP=""
if [ -n "$PIN_REL_VER" ] && [ -r "$ROOT/seed/challenge/expected-x86_64-v${PIN_REL_VER}.txt" ]; then
  _cand_exp="$ROOT/seed/challenge/expected-x86_64-v${PIN_REL_VER}.txt"
  _cand_uni=$(read_expect_field rung omc_uni "$_cand_exp")
  _cand_src=$(read_expect_field input seed/omc/omc.om "$_cand_exp")
  [ -r "$ROOT/seed/omc/omc.om" ] || fail "missing seed/omc/omc.om"
  _live_src="$(sha_file "$ROOT/seed/omc/omc.om") $(size_file "$ROOT/seed/omc/omc.om")"
  if [ "$_cand_uni" = "$PIN_X86_SHA $PIN_X86_BYTES" ] && [ "$_cand_src" = "$_live_src" ]; then
    LIVE_X86_EXP="$_cand_exp"
  fi
fi

if [ "$LAYOUT" = standalone ]; then
  [ -n "$LIVE_X86_EXP" ] || fail "no matching standalone expected table for CURRENT.tsv and seed/omc/omc.om"
  [ "$(sha_file "$LIVE_X86_EXP")" = "$(read_current_tsv expected_x86_sha256)" ] \
    || fail "standalone x86 table digest differs from CURRENT.tsv"
  for _input in seed/rung0/load0.sh seed/substrate/m2_multi_isa/seed0_x86_64.hex; do
    [ -f "$ROOT/$_input" ] && [ "$(sha_file "$ROOT/$_input") $(size_file "$ROOT/$_input")" = "$(read_expect_field input "$_input" "$LIVE_X86_EXP")" ] \
      || fail "standalone input mismatch: $_input"
  done
fi

# Configure native vs emulated x86-64 execution.
QEMU_X86=""
X86_RUNNER=""
RUN_SH_PATH="$ORIG_PATH"
SCOPE=""
RUNNER_DESC=""

case "$HOST_ARCH" in
  x86_64)
    SCOPE="NATIVE_X86_64_VERIFIED"
    X86_RUNNER=""
    RUN_SH_PATH="$ORIG_PATH"
    RUNNER_DESC="native"
    ;;
  aarch64)
    SCOPE="EMULATOR_VERIFIED"
    if [ -x /usr/bin/qemu-x86_64 ]; then
      QEMU_X86="/usr/bin/qemu-x86_64"
    else
      QEMU_X86=$(command -v qemu-x86_64 2>/dev/null || true)
    fi
    if [ -z "$QEMU_X86" ] || [ ! -x "$QEMU_X86" ]; then
      printf 'SEED_X86 NOT_RUN: qemu-x86_64 not found on Linux/aarch64 host\n'
      exit 3
    fi
    # Unmodified seed/challenge/run.sh executes generated x86-64 ELFs directly via binfmt_misc.
    # Probe kernel execution capability only; never conflate tampered repo inputs with NOT_RUN (rc=3).
    # Source archives have no seed/out or committed seed0 binary. Only
    # execute the decoded probe after verifying the published rung digest.
    _probe="$ROOT/seed/substrate/m2_multi_isa/seed0_x86_64.bin"
    if [ "$LAYOUT" = standalone ]; then
      _probe="$TMP/probe"
      _probe_hex="$ROOT/seed/substrate/m2_multi_isa/seed0_x86_64.hex"
      timeout 15s sh "$ROOT/seed/rung0/load0.sh" "$_probe_hex" "$_probe" || fail "cannot decode x86 probe"
      [ "$(sha_file "$_probe") $(size_file "$_probe")" = "$(read_expect_field rung seed0 "$LIVE_X86_EXP")" ] \
        || fail "decoded x86 probe does not match seed0"
      chmod 755 "$_probe"
    fi
    probe_rc=0
    timeout --kill-after=10s 15s "$_probe" < /dev/null >/dev/null 2>"$TMP/binfmt_probe.err" || probe_rc=$?
    if [ "$probe_rc" -ne 0 ] && [ "$LAYOUT" != standalone ]; then
      probe_rc=0
      timeout --kill-after=10s 15s "$ROOT/seed/out/omc-x86_64" --help \
        >/dev/null 2>"$TMP/binfmt_probe2.err" || probe_rc=$?
    fi
    if [ "$probe_rc" -ne 0 ]; then
      printf 'SEED_X86 NOT_RUN: kernel binfmt_misc x86_64 execution unavailable on Linux/aarch64 (rc=%s)\n' "$probe_rc"
      exit 3
    fi
    mkdir -p "$TMP/emubin"
    cat > "$TMP/emubin/uname" <<EOF
#!/bin/sh
case "\${1:-}" in
  -m) printf 'x86_64\n' ;;
  -s) "$REAL_UNAME" -s ;;
  -srm) printf '%s %s x86_64\n' "\$("$REAL_UNAME" -s)" "\$("$REAL_UNAME" -r)" ;;
  *) "$REAL_UNAME" "\$@" | sed 's/aarch64/x86_64/g' ;;
esac
EOF
    chmod 755 "$TMP/emubin/uname"
    X86_RUNNER="$QEMU_X86"
    RUN_SH_PATH="$TMP/emubin:$ORIG_PATH"
    RUNNER_DESC="$QEMU_X86 + binfmt_misc"
    ;;
  *)
    printf 'SEED_X86 NOT_RUN: unsupported host architecture %s/%s\n' "$HOST_OS" "$HOST_ARCH"
    exit 3
    ;;
esac

run_x86() {
  _t="$1"
  shift
  if [ -n "$X86_RUNNER" ]; then
    timeout --kill-after=10s "$_t" "$X86_RUNNER" "$@"
  else
    timeout --kill-after=10s "$_t" "$@"
  fi
}

run_native() {
  _t="$1"
  shift
  timeout --kill-after=10s "$_t" "$@"
}

# Verify ELF64 LE ET_EXEC EM_X86_64 single PT_LOAD with strict W^X (p_flags=5, no PF_W).
check_seed0_wx() {
  _bin="$1"
  [ -f "$_bin" ] || return 1
  [ "$(size_file "$_bin")" = "328" ] || return 1
  [ "$(hex_bytes "$_bin" 0 6)" = "7f 45 4c 46 02 01" ] || return 1
  [ "$(hex_bytes "$_bin" 16 4)" = "02 00 3e 00" ] || return 1
  [ "$(hex_bytes "$_bin" 32 8)" = "40 00 00 00 00 00 00 00" ] || return 1
  [ "$(hex_bytes "$_bin" 54 4)" = "38 00 01 00" ] || return 1
  [ "$(hex_bytes "$_bin" 64 8)" = "01 00 00 00 05 00 00 00" ] || return 1
  [ "$(hex_bytes "$_bin" 96 16)" = "48 01 00 00 00 00 00 00 48 01 00 00 00 00 00 00" ] || return 1
  return 0
}

# Verify PE32+ EFI Application image headers (MZ, PE\0\0, Machine AMD64, Magic 0x020b, Subsystem 10).
check_pe32plus_efi() {
  _efi="$1"
  [ -f "$_efi" ] || return 1
  _sz=$(size_file "$_efi")
  [ "$_sz" -ge 1024 ] || return 1
  [ "$(hex_bytes "$_efi" 0 2)" = "4d 5a" ] || return 1
  [ "$(hex_bytes "$_efi" 60 4)" = "40 00 00 00" ] || return 1
  [ "$(hex_bytes "$_efi" 64 6)" = "50 45 00 00 64 86" ] || return 1
  [ "$(hex_bytes "$_efi" 88 2)" = "0b 02" ] || return 1
  [ "$(hex_bytes "$_efi" 156 2)" = "0a 00" ] || return 1
  return 0
}


printf '=== OMEGA SEED-X86 VERIFICATION GATE ===\n'
printf 'scope=%s host=%s/%s runner=%s only=%s fast=%s\n' \
  "$SCOPE" "$HOST_OS" "$HOST_ARCH" "$RUNNER_DESC" "$ONLY" "$FAST"

# Standalone archives carry hashes instead of built compilers. Check every
# local binary and sidecar that is present. Both are required in the monorepo.
verify_release_file() {
  _file="$ROOT/seed/out/$1"
  if [ "$LAYOUT" != standalone ] || [ -e "$_file" ] || [ -L "$_file" ]; then
    [ -f "$_file" ] && [ "$(sha_file "$_file") $(size_file "$_file")" = "$2 $3" ] \
      || fail "seed/out/$1 does not match CURRENT.tsv"
  fi
  if [ "$LAYOUT" != standalone ] || [ -e "$_file.sha256" ] || [ -L "$_file.sha256" ]; then
    [ -f "$_file.sha256" ] && [ "$(awk '{print $1; exit}' "$_file.sha256")" = "$2" ] \
      || fail "seed/out/$1.sha256 mismatch"
  fi
}

compare_release_file() {
  if [ "$LAYOUT" = standalone ] && [ ! -e "$2" ]; then return 0; fi
  cmp -s "$1" "$2"
}

verify_live_pins() {
  verify_release_file omc "$PIN_A64_SHA" "$PIN_A64_BYTES"
  verify_release_file omc-macos "$PIN_MAC_SHA" "$PIN_MAC_BYTES"
  verify_release_file omc-x86_64 "$PIN_X86_SHA" "$PIN_X86_BYTES"
  pass "release v$PIN_REL_VER layout=$LAYOUT x86_64=$PIN_X86_SHA $PIN_X86_BYTES B"
}

assert_files_differ() {
  _afd_a="$1"
  _afd_b="$2"
  _afd_msg="$3"
  [ -f "$_afd_a" ] && [ -f "$_afd_b" ] || fail "$_afd_msg (missing cmp operand)"
  _afd_rc=0
  cmp -s "$_afd_a" "$_afd_b" || _afd_rc=$?
  [ "$_afd_rc" -eq 1 ] || fail "$_afd_msg (cmp_rc=$_afd_rc want=1)"
}

# ============================================================================
# Section 1: Seed 0 W^X, self-reproduction, and m2_efi_seed_check.om (x86efi)
# ============================================================================
run_section_seed0() {
  printf '\n=== [1/4] SEED 0 W^X, SELF-REPRODUCTION & X86EFI ===\n'
  _s0dir="$TMP/seed0"
  mkdir -p "$_s0dir"
  _s0hex="$ROOT/seed/substrate/m2_multi_isa/seed0_x86_64.hex"
  _s0bin="$ROOT/seed/substrate/m2_multi_isa/seed0_x86_64.bin"

  run_native 30s sh "$ROOT/seed/rung0/load0.sh" "$_s0hex" "$_s0dir/seed0" \
    || fail "load0.sh failed decoding seed0_x86_64.hex"
  chmod 755 "$_s0dir/seed0"
  _s0_sz=$(size_file "$_s0dir/seed0")
  _s0_sha=$(sha_file "$_s0dir/seed0")
  [ "$_s0_sz" = "328" ] || fail "seed0 decoded size=$_s0_sz want=328"
  if [ "$LAYOUT" = standalone ]; then
    [ "$_s0_sha $_s0_sz" = "$(read_expect_field rung seed0 "$LIVE_X86_EXP")" ] || fail "seed0 release pin mismatch"
  else
    check_seed0_wx "$_s0bin" || fail "committed seed0_x86_64.bin W^X audit failed"
    cmp -s "$_s0dir/seed0" "$_s0bin" || fail "seed0 decoded bytes differ from committed seed0_x86_64.bin"
  fi
  check_seed0_wx "$_s0dir/seed0" || fail "seed0 ELF64 / W^X (p_flags=5, e_phnum=1) audit failed"
  pass "seed0_x86_64.hex decodes to verified 328 B, strict W^X p_flags=5 (sha256=$_s0_sha)"

  # Negative self-check on check_seed0_wx: mutate p_flags 5 -> 7 (RWX) and ensure check_seed0_wx rejects it.
  sed 's/^00000005  # p_flags/00000007  # p_flags/' "$_s0hex" > "$_s0dir/seed0_rwx.hex"
  assert_files_differ "$_s0hex" "$_s0dir/seed0_rwx.hex" "failed to create RWX control hex"
  run_native 30s sh "$ROOT/seed/rung0/load0.sh" "$_s0dir/seed0_rwx.hex" "$_s0dir/seed0_rwx" \
    || fail "load0.sh failed on RWX control hex"
  if check_seed0_wx "$_s0dir/seed0_rwx"; then
    fail "check_seed0_wx failed to reject RWX p_flags=7 mutant"
  fi
  pass "seed0 W^X audit rejects RWX (p_flags=7) mutant"

  # Self-reproduction: seed0 < seed0_x86_64.hex == seed0 (bit-exact).
  run_x86 30s "$_s0dir/seed0" < "$_s0hex" > "$_s0dir/seed0.self" 2>"$_s0dir/self.err" \
    || fail "seed0 self-reproduction exited non-zero: $(cat "$_s0dir/self.err")"
  cmp -s "$_s0dir/seed0" "$_s0dir/seed0.self" || fail "seed0 self-reproduction bytes differ"
  pass "seed0_x86_64 reproduces itself bit-for-bit (328 B)"

  # Rung-1 parity: seed0 < hex1_x86_64.hex == hex1_x86_64.bin (888 B).
  run_x86 30s "$_s0dir/seed0" < "$ROOT/seed/x86_64/hex1_x86_64.hex" > "$_s0dir/hex1" 2>"$_s0dir/hex1.err" \
    || fail "seed0 failed decoding hex1_x86_64.hex"
  cmp -s "$_s0dir/hex1" "$ROOT/seed/x86_64/hex1_x86_64.bin" || fail "hex1_x86_64 parity mismatch"
  pass "seed0_x86_64 builds committed hex1_x86_64.bin bit-for-bit (888 B)"

  # Seed 0 input-refusal controls (bad hex char -> rc=4, partial word -> rc=1).
  _rc=0
  printf '7f454c46!' | run_x86 15s "$_s0dir/seed0" > "$_s0dir/badc.out" 2>/dev/null || _rc=$?
  [ "$_rc" -eq 4 ] || fail "seed0 bad-char expected rc=4 got rc=$_rc"
  _rc=0
  printf '1234567' | run_x86 15s "$_s0dir/seed0" > "$_s0dir/part.out" 2>/dev/null || _rc=$?
  [ "$_rc" -eq 1 ] || fail "seed0 partial-word expected rc=1 got rc=$_rc"
  pass "seed0_x86_64 input controls (bad-char rc=4, partial-word rc=1)"

  if [ "$LAYOUT" = standalone ]; then
    printf 'NOT_RUN monorepo EFI fixture and OVMF (standalone source package)\n'
    return 0
  fi

  # Build and verify m2_efi_seed_check.om (target x86efi) in temp dir.
  _efidir="$TMP/efi"
  mkdir -p "$_efidir"
  {
    printf 'target x86efi\n'
    cat "$ROOT/si/directives/om2.om" \
        "$ROOT/seed/ng/sha256.om" \
        "$ROOT/seed/substrate/m2_multi_isa/m2_efi_seed_check.om"
  } > "$_efidir/m2_efi.om"

  _efi_omc="$ROOT/seed/out/omc-x86_64"
  if [ -n "$COLD_OMC_X86" ]; then
    _efi_omc="$COLD_OMC_X86"
  fi

  run_x86 60s "$_efi_omc" < "$_efidir/m2_efi.om" > "$_efidir/BOOTX64_1.EFI" 2>"$_efidir/efi1.err" \
    || fail "m2_efi_seed_check.om compile 1 failed: $(cat "$_efidir/efi1.err")"
  run_x86 60s "$_efi_omc" < "$_efidir/m2_efi.om" > "$_efidir/BOOTX64_2.EFI" 2>"$_efidir/efi2.err" \
    || fail "m2_efi_seed_check.om compile 2 failed: $(cat "$_efidir/efi2.err")"
  cmp -s "$_efidir/BOOTX64_1.EFI" "$_efidir/BOOTX64_2.EFI" \
    || fail "m2_efi_seed_check.om 2x build not deterministic"
  check_pe32plus_efi "$_efidir/BOOTX64_1.EFI" \
    || fail "m2_efi_seed_check.om output failed PE32+ EFI Application header audit"

  _efi_sha=$(sha_file "$_efidir/BOOTX64_1.EFI")
  _efi_sz=$(size_file "$_efidir/BOOTX64_1.EFI")
  EFI_REF_BIN="$_efidir/BOOTX64_1.EFI"

  if [ "$HOST_ARCH" = "aarch64" ]; then
    run_native 60s "$ROOT/seed/out/omc" < "$_efidir/m2_efi.om" > "$_efidir/BOOTX64_a64.EFI" 2>"$_efidir/efia.err" \
      || fail "host aarch64 omc failed compiling m2_efi_seed_check.om"
    cmp -s "$_efidir/BOOTX64_1.EFI" "$_efidir/BOOTX64_a64.EFI" \
      || fail "m2_efi_seed_check.om diverged between x86-64 and aarch64 omc"
  fi
  pass "m2_efi_seed_check.om (target x86efi) PE32+ deterministic build (${_efi_sz} B, sha256=$_efi_sha)"

  # Optional live OVMF boot verification when qemu-system-x86_64, OVMF, and mtools are available.
  if [ "$SKIP_OVMF" -eq 1 ]; then
    EFI_OVMF_STATUS="NOT_RUN(skipped)"
    printf 'NOT_RUN [seed-x86:efi-ovmf] OVMF UEFI boot skipped via flag\n'
    return 0
  fi

  _ovmf_code="${OVMF_CODE:-}"
  _ovmf_vars="${OVMF_VARS:-}"
  for _d in /usr/share/OVMF /usr/share/edk2/ovmf /usr/share/qemu; do
    if [ -z "$_ovmf_code" ] && [ -f "$_d/OVMF_CODE_4M.fd" ] && [ -f "$_d/OVMF_VARS_4M.fd" ]; then
      _ovmf_code="$_d/OVMF_CODE_4M.fd"
      _ovmf_vars="$_d/OVMF_VARS_4M.fd"
    fi
    if [ -z "$_ovmf_code" ] && [ -f "$_d/OVMF_CODE.fd" ] && [ -f "$_d/OVMF_VARS.fd" ]; then
      _ovmf_code="$_d/OVMF_CODE.fd"
      _ovmf_vars="$_d/OVMF_VARS.fd"
    fi
  done

  if ! command -v qemu-system-x86_64 >/dev/null 2>&1 \
     || ! command -v mformat >/dev/null 2>&1 \
     || ! command -v mmd >/dev/null 2>&1 \
     || ! command -v mcopy >/dev/null 2>&1 \
     || ! command -v mtype >/dev/null 2>&1 \
     || [ -z "$_ovmf_code" ] || [ ! -f "$_ovmf_code" ] || [ ! -f "$_ovmf_vars" ]; then
    EFI_OVMF_STATUS="NOT_RUN(missing_ovmf_or_mtools)"
    printf 'NOT_RUN [seed-x86:efi-ovmf] qemu-system-x86_64/OVMF/mtools absent; PE32+ build verified\n'
    return 0
  fi

  cp "$_ovmf_vars" "$_efidir/vars.fd"
  run_native 30s dd if=/dev/zero of="$_efidir/disk.img" bs=1048576 count=16 2>/dev/null \
    || fail "dd failed creating UEFI FAT image"
  run_native 30s mformat -i "$_efidir/disk.img" :: \
    && run_native 30s mmd -i "$_efidir/disk.img" ::/EFI ::/EFI/BOOT \
    && run_native 30s mcopy -i "$_efidir/disk.img" "$_efidir/BOOTX64_1.EFI" ::/EFI/BOOT/BOOTX64.EFI \
    || fail "mtools failed staging BOOTX64.EFI"

  _efi_wait="${EFI_TIMEOUT:-25}"
  _q_rc=0
  timeout --kill-after=5s "${_efi_wait}s" qemu-system-x86_64 \
    -machine q35 -cpu max -m 512 -display none \
    -drive "if=pflash,format=raw,readonly=on,file=$_ovmf_code" \
    -drive "if=pflash,format=raw,file=$_efidir/vars.fd" \
    -device qemu-xhci,id=xhci \
    -drive "if=none,id=stick,format=raw,file=$_efidir/disk.img" \
    -device usb-storage,bus=xhci.0,drive=stick \
    -net none -serial "file:$_efidir/serial.log" -no-reboot \
    >/dev/null 2>"$_efidir/qemu.err" || _q_rc=$?
  # OVMF remains in UiApp after BOOTX64.EFI returns cleanly, so rc=0 or timeout rc=124 is expected.
  if [ "$_q_rc" -ne 0 ] && [ "$_q_rc" -ne 124 ]; then
    fail "qemu-system-x86_64 OVMF boot failed rc=$_q_rc: $(head -c 200 "$_efidir/qemu.err")"
  fi
  tr -d '\r' < "$_efidir/serial.log" > "$_efidir/serial.txt"
  grep -F -q '[1/3] Rung-0 hex parser KAT (comments/case/LE pack): PASS' "$_efidir/serial.txt" \
    || fail "OVMF serial missing [1/3] PASS"
  grep -F -q '[2/3] SHA-256 KAT (abc -> ba7816bf...): PASS sha256=ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad' "$_efidir/serial.txt" \
    || fail "OVMF serial missing [2/3] SHA-256 PASS"
  grep -F -q '[3/3] Negative controls (bad char=4, partial=1): PASS' "$_efidir/serial.txt" \
    || fail "OVMF serial missing [3/3] negative controls PASS"
  grep -F -q 'M2_X64_EFI_PASS' "$_efidir/serial.txt" \
    || fail "OVMF serial missing M2_X64_EFI_PASS"
  grep -F -q 'RECEIPT_SAVED: \M2_X64_RECEIPT.TXT on USB drive' "$_efidir/serial.txt" \
    || fail "OVMF serial missing RECEIPT_SAVED"
  run_native 15s mtype -i "$_efidir/disk.img" ::/M2_X64_RECEIPT.TXT > "$_efidir/receipt.txt" \
    || fail "mtype failed reading M2_X64_RECEIPT.TXT from FAT image"
  grep -F -q 'M2_X64_EFI_PASS' "$_efidir/receipt.txt" \
    || fail "M2_X64_RECEIPT.TXT missing M2_X64_EFI_PASS"
  EFI_OVMF_STATUS="PASS"
  pass "m2_efi_seed_check.om OVMF UEFI boot PASS (3/3 KATs + M2_X64_EFI_PASS + USB receipt)"
}

# ============================================================================
# Section 2: All 3 x86-64 seed challenges + --tree . (relative & absolute --out)
# ============================================================================
CHAL_LOGS="$TMP/challenge_logs.tsv"
: > "$CHAL_LOGS"

run_one_challenge() {
  _tag="$1"
  _mode="$2"
  _exp="$3"
  _tree_mode="$4"
  _expect_v2="$5"

  _exp_check="$_exp"
  [ -n "$_exp_check" ] || _exp_check="${LIVE_X86_EXP:-$ROOT/seed/challenge/expected-x86_64-v2.0.0.txt}"
  _want_uni=$(read_expect_field rung omc_uni "$_exp_check")
  [ -n "$_want_uni" ] || fail "missing rung omc_uni in $_exp_check"

  _out_resolved=""
  _cleanup_rel_in_repo=0
  _rc=0

  if [ "$_mode" = "rel" ]; then
    if [ "$_tree_mode" = "tree" ] && [ -w "$ROOT" ]; then
      _rel_arg="build/seed/test-seed-x86-rel.$$/$_tag"
      _out_resolved="$ROOT/$_rel_arg"
      _cleanup_rel_in_repo=1
      (
        cd "$ROOT"
        PATH="$RUN_SH_PATH" timeout --kill-after=10s 180s \
          sh seed/challenge/run.sh --expect "$_exp_check" --tree . --out "$_rel_arg"
      ) > "$TMP/run_${_tag}_${_mode}.out" 2>&1 || _rc=$?
    else
      mkdir -p "$TMP/relcwd"
      _rel_arg="rel/$_tag/out"
      _out_resolved="$TMP/relcwd/$_rel_arg"
      if [ "$_tree_mode" = "tree" ]; then
        (
          cd "$TMP/relcwd"
          PATH="$RUN_SH_PATH" timeout --kill-after=10s 180s \
            sh "$ROOT/seed/challenge/run.sh" --expect "$_exp_check" --tree "$ROOT" --out "$_rel_arg"
        ) > "$TMP/run_${_tag}_${_mode}.out" 2>&1 || _rc=$?
      else
        (
          cd "$TMP/relcwd"
          PATH="$RUN_SH_PATH" timeout --kill-after=10s 180s \
            sh "$ROOT/seed/challenge/run.sh" --expect "$_exp" --out "$_rel_arg"
        ) > "$TMP/run_${_tag}_${_mode}.out" 2>&1 || _rc=$?
      fi
    fi
  else
    _out_resolved="$TMP/abs/$_tag"
    if [ "$_tree_mode" = "tree" ]; then
      (
        cd "$ROOT"
        PATH="$RUN_SH_PATH" timeout --kill-after=10s 180s \
          sh seed/challenge/run.sh --expect "$_exp_check" --tree . --out "$_out_resolved"
      ) > "$TMP/run_${_tag}_${_mode}.out" 2>&1 || _rc=$?
    else
      (
        cd "$ROOT"
        PATH="$RUN_SH_PATH" timeout --kill-after=10s 180s \
          sh seed/challenge/run.sh --expect "$_exp" --out "$_out_resolved"
      ) > "$TMP/run_${_tag}_${_mode}.out" 2>&1 || _rc=$?
    fi
  fi

  if [ "$_rc" -ne 0 ]; then
    tail -n 30 "$TMP/run_${_tag}_${_mode}.out" >&2 || true
    fail "challenge $_tag ($_mode --out) failed rc=$_rc"
  fi

  _clog="$_out_resolved/challenge.log"
  _uni="$_out_resolved/b/uni_stage2"
  [ -f "$_clog" ] || fail "missing challenge.log for $_tag ($_mode)"
  [ -f "$_uni" ] || fail "missing uni_stage2 for $_tag ($_mode)"
  grep -q '^CHALLENGE PASS ' "$_clog" || fail "missing CHALLENGE PASS for $_tag ($_mode)"
  grep -q '^PASS seed0 rebuilds itself$' "$_clog" || fail "missing seed0 self-rebuild PASS for $_tag ($_mode)"
  grep -q '^PASS hex1 rebuilds itself$' "$_clog" || fail "missing hex1 self-rebuild PASS for $_tag ($_mode)"
  grep -q '^PASS omc_uni self-rebuilds identically$' "$_clog" || fail "missing omc_uni fixpoint PASS for $_tag ($_mode)"
  grep -q '^PASS stage3 compiles r5b_fwd\.om; it runs and exits 7$' "$_clog" \
    || fail "missing r5b_fwd exit 7 probe PASS for $_tag ($_mode)"

  _got_uni="$(sha_file "$_uni") $(size_file "$_uni")"
  [ "$_got_uni" = "$_want_uni" ] \
    || fail "challenge $_tag ($_mode) uni_stage2 got=[$_got_uni] want=[$_want_uni]"

  if [ "$_expect_v2" = "1" ]; then
    compare_release_file "$_uni" "$ROOT/seed/out/omc-x86_64" \
      || fail "challenge $_tag ($_mode) uni_stage2 differs from seed/out/omc-x86_64"
  fi

  mkdir -p "$TMP/saved_logs" "$TMP/saved_uni"
  cp "$_clog" "$TMP/saved_logs/${_tag}_${_mode}.log"
  printf '%s\t%s\t%s\n' "${_tag}_${_mode}" "$_exp_check" "$TMP/saved_logs/${_tag}_${_mode}.log" >> "$CHAL_LOGS"

  if [ "$_tag" = "tree" ] && [ "$_mode" = "abs" ]; then
    cp "$_uni" "$TMP/cold_omc_x86_64"
    chmod 755 "$TMP/cold_omc_x86_64"
    COLD_OMC_X86="$TMP/cold_omc_x86_64"
  fi
  if [ "$_cleanup_rel_in_repo" -eq 1 ]; then
    cp "$_uni" "$TMP/saved_uni/${_tag}_${_mode}"
    rm -rf "$REL_BUILD_DIR"
    if [ "$HAD_BUILD_SEED" -eq 0 ]; then
      rmdir "$ROOT/build/seed" 2>/dev/null || true
    fi
    if [ "$HAD_BUILD" -eq 0 ]; then
      rmdir "$ROOT/build" 2>/dev/null || true
    fi
  else
    cp "$_uni" "$TMP/saved_uni/${_tag}_${_mode}"
  fi

  _ms=$(awk '$1 == "chain_ms" { print $2; exit }' "$TMP/saved_logs/${_tag}_${_mode}.log")
  pass "challenge $_tag (${_mode} --out): omc_uni=$_got_uni (${_ms:-?}ms)"
}

# Cold-bootstrap live working tree from 328 B seed0_x86_64.hex when CURRENT.tsv is ahead of frozen v2.0.0 table.
run_live_tree_bootstrap() {
  _mode="$1"
  _base_exp="$ROOT/seed/challenge/expected-x86_64-v2.0.0.txt"
  _bdir="$TMP/live_tree_${_mode}"
  rm -rf "$_bdir"
  mkdir -p "$_bdir"

  _s0hex="$ROOT/seed/substrate/m2_multi_isa/seed0_x86_64.hex"
  _xdir="$ROOT/seed/x86_64"
  _tgt="$ROOT/si/directives/target-x86linux.om"

  run_native 30s sh "$ROOT/seed/rung0/load0.sh" "$_s0hex" "$_bdir/seed0" \
    || fail "live tree ($_mode) load0.sh failed"
  chmod 755 "$_bdir/seed0"
  [ "$(sha_file "$_bdir/seed0") $(size_file "$_bdir/seed0")" = "$(read_expect_field rung seed0 "$_base_exp")" ] \
    || fail "live tree ($_mode) seed0 mismatch"
  run_x86 30s "$_bdir/seed0" < "$_s0hex" > "$_bdir/seed0.self" || fail "live tree ($_mode) seed0.self failed"
  cmp -s "$_bdir/seed0" "$_bdir/seed0.self" || fail "live tree ($_mode) seed0 self-rebuild failed"

  run_x86 30s "$_bdir/seed0" < "$_xdir/hex1_x86_64.hex" > "$_bdir/hex1" || fail "live tree ($_mode) hex1 failed"
  chmod 755 "$_bdir/hex1"
  [ "$(sha_file "$_bdir/hex1") $(size_file "$_bdir/hex1")" = "$(read_expect_field rung hex1 "$_base_exp")" ] \
    || fail "live tree ($_mode) hex1 mismatch"
  run_x86 30s "$_bdir/hex1" < "$_xdir/hex1_x86_64.hex1" > "$_bdir/hex1.self" || fail "live tree ($_mode) hex1.self failed"
  cmp -s "$_bdir/hex1" "$_bdir/hex1.self" || fail "live tree ($_mode) hex1 self-rebuild failed"

  run_x86 30s "$_bdir/hex1" < "$_xdir/asm2_x86_64.hex1" > "$_bdir/asm2" || fail "live tree ($_mode) asm2 failed"
  chmod 755 "$_bdir/asm2"
  [ "$(sha_file "$_bdir/asm2") $(size_file "$_bdir/asm2")" = "$(read_expect_field rung asm2 "$_base_exp")" ] \
    || fail "live tree ($_mode) asm2 mismatch"

  cat "$_xdir/table_x86_64.s2" "$_xdir/om4_x86_64.s" > "$_bdir/om4.in"
  run_x86 60s "$_bdir/asm2" < "$_bdir/om4.in" > "$_bdir/om4" || fail "live tree ($_mode) om4 failed"
  chmod 755 "$_bdir/om4"
  [ "$(sha_file "$_bdir/om4") $(size_file "$_bdir/om4")" = "$(read_expect_field rung om4 "$_base_exp")" ] \
    || fail "live tree ($_mode) om4 mismatch"

  run_x86 120s "$_bdir/om4" < "$ROOT/seed/omc/omc.om" > "$_bdir/stage1" || fail "live tree ($_mode) omc stage1 failed"
  chmod 755 "$_bdir/stage1"
  cat "$_tgt" "$ROOT/seed/omc/omc.om" > "$_bdir/omc_x86.in"
  run_x86 120s "$_bdir/stage1" < "$_bdir/omc_x86.in" > "$_bdir/stage2" || fail "live tree ($_mode) omc stage2 failed"
  chmod 755 "$_bdir/stage2"
  run_x86 120s "$_bdir/stage2" < "$_bdir/omc_x86.in" > "$_bdir/stage3" || fail "live tree ($_mode) omc stage3 failed"
  chmod 755 "$_bdir/stage3"
  cmp -s "$_bdir/stage2" "$_bdir/stage3" || fail "live tree ($_mode) omc stage2 != stage3"

  cat "$_tgt" "$ROOT/seed/rung4/tests/r5b_fwd.om" > "$_bdir/fwd.in"
  run_x86 60s "$_bdir/stage3" < "$_bdir/fwd.in" > "$_bdir/fwd" || fail "live tree ($_mode) r5b_fwd compile failed"
  chmod 755 "$_bdir/fwd"
  _frc=0
  run_x86 15s "$_bdir/fwd" >/dev/null 2>&1 || _frc=$?
  [ "$_frc" -eq 7 ] || fail "live tree ($_mode) r5b_fwd exited $_frc want 7"

  cat "$_tgt" "$ROOT/seed/omc/uni/omc_compose.om" > "$_bdir/compose.in"
  run_x86 60s "$_bdir/stage3" < "$_bdir/compose.in" > "$_bdir/omc_compose" || fail "live tree ($_mode) omc_compose failed"
  chmod 755 "$_bdir/omc_compose"
  (
    cd "$ROOT"
    run_x86 60s "$_bdir/omc_compose" --manifest seed/omc/uni/omc-uni.units --target x86linux > "$_bdir/omc_uni.om"
  ) || fail "live tree ($_mode) omc_compose --target x86linux failed"

  run_x86 180s "$_bdir/stage3" < "$_bdir/omc_uni.om" > "$_bdir/uni_stage1" || fail "live tree ($_mode) uni_stage1 failed"
  chmod 755 "$_bdir/uni_stage1"
  run_x86 180s "$_bdir/uni_stage1" < "$_bdir/omc_uni.om" > "$_bdir/uni_stage2" || fail "live tree ($_mode) uni_stage2 failed"
  chmod 755 "$_bdir/uni_stage2"
  cmp -s "$_bdir/uni_stage1" "$_bdir/uni_stage2" || fail "live tree ($_mode) omc_uni stage1 != stage2"

  _got_uni="$(sha_file "$_bdir/uni_stage2") $(size_file "$_bdir/uni_stage2")"
  [ "$_got_uni" = "$PIN_X86_SHA $PIN_X86_BYTES" ] \
    || fail "live tree ($_mode) uni_stage2 got=[$_got_uni] != CURRENT.tsv [$PIN_X86_SHA $PIN_X86_BYTES]"
  cmp -s "$_bdir/uni_stage2" "$ROOT/seed/out/omc-x86_64" \
    || fail "live tree ($_mode) uni_stage2 differs from seed/out/omc-x86_64"

  mkdir -p "$TMP/saved_uni"
  cp "$_bdir/uni_stage2" "$TMP/saved_uni/tree_${_mode}"
  if [ "$_mode" = "abs" ]; then
    cp "$_bdir/uni_stage2" "$TMP/cold_omc_x86_64"
    chmod 755 "$TMP/cold_omc_x86_64"
    COLD_OMC_X86="$TMP/cold_omc_x86_64"
  fi
  pass "live --tree . cold bootstrap (${_mode}, v${PIN_REL_VER}): omc_uni=$_got_uni (matches CURRENT.tsv & seed/out/omc-x86_64)"
}

run_section_challenges() {
  printf '\n=== [2/4] X86-64 SEED CHALLENGES (REL + ABS --out) ===\n'
  if [ "$LAYOUT" = standalone ]; then
    run_one_challenge tree abs "$LIVE_X86_EXP" tree 1
    if [ "$FAST" -eq 0 ]; then
      run_one_challenge tree rel "$LIVE_X86_EXP" tree 1
      cmp -s "$TMP/saved_uni/tree_rel" "$TMP/saved_uni/tree_abs" || fail "tree rel != abs uni_stage2"
      pass "standalone relative and absolute outputs are identical"
    fi
    printf 'NOT_RUN monorepo historical Git pins and SI log verifier (standalone source package)\n'
    return 0
  fi
  _e_orig="$ROOT/seed/challenge/expected-x86_64.txt"
  _e_g16="$ROOT/seed/challenge/expected-x86_64-guard16.txt"
  _e_v2="$ROOT/seed/challenge/expected-x86_64-v2.0.0.txt"

  # Sanity-check historical expected table pin prefixes (decoupled from live CURRENT.tsv when newer).
  case "$(read_expect_key pin "$_e_orig")" in
    1a04800f71*) ;;
    *) fail "expected-x86_64.txt pin mismatch" ;;
  esac
  case "$(read_expect_key pin "$_e_g16")" in
    ae4b521251*) ;;
    *) fail "expected-x86_64-guard16.txt pin mismatch" ;;
  esac
  case "$(read_expect_key pin "$_e_v2")" in
    0ed6a73bcb7e*) ;;
    *) fail "expected-x86_64-v2.0.0.txt pin mismatch" ;;
  esac
  _v2_uni_line=$(read_expect_field rung omc_uni "$_e_v2")
  _v2_is_live="0"
  if [ "$_v2_uni_line" = "$PIN_X86_SHA $PIN_X86_BYTES" ]; then
    _v2_is_live="1"
  fi

  if [ "$FAST" -eq 1 ]; then
    run_one_challenge "orig"    "abs" "$_e_orig" "pin"  "0"
    run_one_challenge "guard16" "rel" "$_e_g16"  "pin"  "0"
    run_one_challenge "v2.0.0"  "rel" "$_e_v2"   "pin"  "$_v2_is_live"
    if [ -n "$LIVE_X86_EXP" ]; then
      run_one_challenge "tree"  "abs" "$LIVE_X86_EXP" "tree" "1"
    else
      run_live_tree_bootstrap "abs"
    fi
  else
    run_one_challenge "orig"    "rel" "$_e_orig" "pin"  "0"
    run_one_challenge "orig"    "abs" "$_e_orig" "pin"  "0"
    cmp -s "$TMP/saved_uni/orig_rel" "$TMP/saved_uni/orig_abs" || fail "orig rel != abs uni_stage2"

    run_one_challenge "guard16" "rel" "$_e_g16"  "pin"  "0"
    run_one_challenge "guard16" "abs" "$_e_g16"  "pin"  "0"
    cmp -s "$TMP/saved_uni/guard16_rel" "$TMP/saved_uni/guard16_abs" || fail "guard16 rel != abs uni_stage2"

    run_one_challenge "v2.0.0"  "rel" "$_e_v2"   "pin"  "$_v2_is_live"
    run_one_challenge "v2.0.0"  "abs" "$_e_v2"   "pin"  "$_v2_is_live"
    cmp -s "$TMP/saved_uni/v2.0.0_rel" "$TMP/saved_uni/v2.0.0_abs" || fail "v2.0.0 rel != abs uni_stage2"

    if [ -n "$LIVE_X86_EXP" ]; then
      run_one_challenge "tree"  "rel" "$LIVE_X86_EXP" "tree" "1"
      run_one_challenge "tree"  "abs" "$LIVE_X86_EXP" "tree" "1"
    else
      run_live_tree_bootstrap "rel"
      run_live_tree_bootstrap "abs"
    fi
    cmp -s "$TMP/saved_uni/tree_rel" "$TMP/saved_uni/tree_abs" || fail "tree rel != abs uni_stage2"
    pass "all 4 challenge pairs (orig, guard16, v2.0.0, --tree .) rel == abs bit-identical"
  fi

  # Compile pure-Omega log verifier si/seed-challenge/challenge.om with cold-born omc-x86_64 and audit every log.
  [ -x "$COLD_OMC_X86" ] || fail "cold-born omc-x86_64 missing after --tree ."
  {
    printf 'target x86linux\n'
    cat "$ROOT/si/seed-challenge/challenge.om"
  } > "$TMP/challenge_ver.om"
  run_x86 60s "$COLD_OMC_X86" < "$TMP/challenge_ver.om" > "$TMP/challenge_ver" 2>"$TMP/chver.err" \
    || fail "cold-born omc-x86_64 failed compiling si/seed-challenge/challenge.om: $(cat "$TMP/chver.err")"
  chmod 755 "$TMP/challenge_ver"
  CHALLENGE_VERIFIER="$TMP/challenge_ver"

  _v_cnt=0
  while IFS='	' read -r _label _ef _lf; do
    [ -n "$_label" ] || continue
    _vout=$(run_x86 30s "$CHALLENGE_VERIFIER" "$_ef" "$_lf" 2>&1) \
      || fail "si/seed-challenge/challenge.om refused $_label: $_vout"
    case "$_vout" in
      *"RESULT ACCEPTED"*) ;;
      *) fail "si/seed-challenge/challenge.om unexpected output on $_label: $_vout" ;;
    esac
    _v_cnt=$((_v_cnt + 1))
  done < "$CHAL_LOGS"
  pass "si/seed-challenge/challenge.om (cold-born x86-64) accepted $_v_cnt/$_v_cnt challenge logs"
}

ensure_cold_omc() {
  if [ -n "$COLD_OMC_X86" ] && [ -x "$COLD_OMC_X86" ]; then
    return 0
  fi
  if [ -n "$LIVE_X86_EXP" ]; then
    run_one_challenge "tree" "abs" "$LIVE_X86_EXP" "tree" "1"
  else
    run_live_tree_bootstrap "abs"
  fi
}

# ============================================================================
# Section 3: Bidirectional Cross-ISA Convergence from cold-born omc-x86_64
# ============================================================================
run_section_convergence() {
  printf '\n=== [3/4] BIDIRECTIONAL CROSS-ISA CONVERGENCE ===\n'
  ensure_cold_omc
  _cdir="$TMP/conv"
  mkdir -p "$_cdir"

  # Build omc_compose using cold-born omc-x86_64 (canonical Rung-6 recipe).
  {
    printf 'target x86linux\n'
    cat "$ROOT/seed/omc/uni/omc_compose.om"
  } > "$_cdir/omc_compose.om"
  run_x86 60s "$COLD_OMC_X86" < "$_cdir/omc_compose.om" > "$_cdir/omc_compose_x86" 2>"$_cdir/comp.err" \
    || fail "cold-born omc-x86_64 failed compiling omc_compose.om: $(cat "$_cdir/comp.err")"
  chmod 755 "$_cdir/omc_compose_x86"

  for _tgt in a64linux a64macos x86linux; do
    (
      cd "$ROOT"
      run_x86 60s "$_cdir/omc_compose_x86" \
        --manifest seed/omc/uni/omc-uni.units \
        --target "$_tgt" \
        --out "$_cdir/uni_${_tgt}.om"
    ) 2>"$_cdir/comp_${_tgt}.err" \
      || fail "cold-born omc_compose failed for target $_tgt: $(cat "$_cdir/comp_${_tgt}.err")"
    [ -s "$_cdir/uni_${_tgt}.om" ] || fail "empty composed source for $_tgt"
  done
  pass "cold-born omc_compose generated Rung-6 sources for a64linux, a64macos, x86linux"

  # 3a. Cold-born omc-x86_64 -> AArch64 omc == seed/out/omc
  run_x86 180s "$COLD_OMC_X86" < "$_cdir/uni_a64linux.om" > "$_cdir/omc_a64" 2>"$_cdir/a64.err" \
    || fail "cold-born omc-x86_64 failed cross-compiling a64linux: $(cat "$_cdir/a64.err")"
  chmod 755 "$_cdir/omc_a64"
  compare_release_file "$_cdir/omc_a64" "$ROOT/seed/out/omc" \
    || fail "cold-born omc-x86_64 -> a64linux differs from seed/out/omc"
  _h=$(sha_file "$_cdir/omc_a64")
  _b=$(size_file "$_cdir/omc_a64")
  [ "$_h" = "$PIN_A64_SHA" ] && [ "$_b" = "$PIN_A64_BYTES" ] \
    || fail "cold-born -> a64linux digest mismatch got=$_h ($_b B)"
  pass "cold_x86 -> a64linux matches CURRENT.tsv ($_h, $_b B)"

  # 3b. Cold-born omc-x86_64 -> Apple Silicon macOS omc-macos == seed/out/omc-macos
  run_x86 180s "$COLD_OMC_X86" < "$_cdir/uni_a64macos.om" > "$_cdir/omc_macos" 2>"$_cdir/mac.err" \
    || fail "cold-born omc-x86_64 failed cross-compiling a64macos: $(cat "$_cdir/mac.err")"
  compare_release_file "$_cdir/omc_macos" "$ROOT/seed/out/omc-macos" \
    || fail "cold-born omc-x86_64 -> a64macos differs from seed/out/omc-macos"
  _h=$(sha_file "$_cdir/omc_macos")
  _b=$(size_file "$_cdir/omc_macos")
  [ "$_h" = "$PIN_MAC_SHA" ] && [ "$_b" = "$PIN_MAC_BYTES" ] \
    || fail "cold-born -> a64macos digest mismatch got=$_h ($_b B)"
  pass "cold_x86 -> a64macos matches CURRENT.tsv ($_h, $_b B)"

  # 3c. Cold-born omc-x86_64 self-rebuild -> x86linux == seed/out/omc-x86_64
  run_x86 180s "$COLD_OMC_X86" < "$_cdir/uni_x86linux.om" > "$_cdir/omc_x86" 2>"$_cdir/x86.err" \
    || fail "cold-born omc-x86_64 failed self-rebuilding x86linux: $(cat "$_cdir/x86.err")"
  compare_release_file "$_cdir/omc_x86" "$ROOT/seed/out/omc-x86_64" \
    || fail "cold-born omc-x86_64 self-rebuild differs from seed/out/omc-x86_64"
  cmp -s "$_cdir/omc_x86" "$COLD_OMC_X86" \
    || fail "cold-born omc-x86_64 self-rebuild failed fixpoint against itself"
  _h=$(sha_file "$_cdir/omc_x86")
  _b=$(size_file "$_cdir/omc_x86")
  [ "$_h" = "$PIN_X86_SHA" ] && [ "$_b" = "$PIN_X86_BYTES" ] \
    || fail "cold-born -> x86linux digest mismatch got=$_h ($_b B)"
  pass "cold_x86 -> x86linux self-rebuild and CURRENT.tsv match ($_h, $_b B)"

  # 3d. Bidirectional on AArch64 host: host seed/out/omc -> x86linux AND round-trip cold_x86 -> a64 -> x86linux.
  if [ "$HOST_ARCH" = "aarch64" ] && { [ "$LAYOUT" != standalone ] || [ -x "$ROOT/seed/out/omc" ]; }; then
    run_native 120s "$ROOT/seed/out/omc" < "$_cdir/uni_x86linux.om" > "$_cdir/host_a64_to_x86" 2>"$_cdir/h2x.err" \
      || fail "host aarch64 seed/out/omc failed cross-compiling x86linux: $(cat "$_cdir/h2x.err")"
    compare_release_file "$_cdir/host_a64_to_x86" "$ROOT/seed/out/omc-x86_64" \
      || fail "host aarch64 seed/out/omc -> x86linux differs from seed/out/omc-x86_64"
    cmp -s "$_cdir/host_a64_to_x86" "$COLD_OMC_X86" \
      || fail "host aarch64 seed/out/omc -> x86linux differs from cold-born omc-x86_64"
    pass "host_a64 (seed/out/omc) -> x86linux == cold_x86 bit-for-bit"
  fi
  if [ "$HOST_ARCH" = "aarch64" ]; then
    run_native 120s "$_cdir/omc_a64" < "$_cdir/uni_x86linux.om" > "$_cdir/roundtrip_x86" 2>"$_cdir/rt.err" \
      || fail "cross-ISA round-trip (cold_x86 -> a64 -> x86) failed: $(cat "$_cdir/rt.err")"
    cmp -s "$_cdir/roundtrip_x86" "$COLD_OMC_X86" \
      || fail "cross-ISA round-trip (cold_x86 -> a64 -> x86) diverged from cold_x86"
    pass "cross-ISA round-trip (cold_x86 -> a64linux -> x86linux) == cold_x86 bit-for-bit"
  fi

  if [ "$LAYOUT" = standalone ]; then
    printf 'NOT_RUN monorepo EFI parity (standalone source package)\n'
    return 0
  fi
  # 3e. Cold-born omc-x86_64 compiles m2_efi_seed_check.om bit-identically.
  {
    printf 'target x86efi\n'
    cat "$ROOT/si/directives/om2.om" \
        "$ROOT/seed/ng/sha256.om" \
        "$ROOT/seed/substrate/m2_multi_isa/m2_efi_seed_check.om"
  } > "$_cdir/m2_efi.om"
  run_x86 60s "$COLD_OMC_X86" < "$_cdir/m2_efi.om" > "$_cdir/cold_BOOTX64.EFI" 2>"$_cdir/cefi.err" \
    || fail "cold-born omc-x86_64 failed compiling m2_efi_seed_check.om"
  check_pe32plus_efi "$_cdir/cold_BOOTX64.EFI" \
    || fail "cold-born BOOTX64.EFI failed PE32+ EFI header audit"
  if [ -n "$EFI_REF_BIN" ] && [ -f "$EFI_REF_BIN" ]; then
    cmp -s "$_cdir/cold_BOOTX64.EFI" "$EFI_REF_BIN" \
      || fail "cold-born BOOTX64.EFI differs from Section 1 BOOTX64.EFI"
  fi
  pass "cold_x86 -> m2_efi_seed_check.om PE32+ parity bit-for-bit ($(sha_file "$_cdir/cold_BOOTX64.EFI"))"
}

# ============================================================================
# Section 4: All 5 Mandatory Negative Controls (strictly on isolated $TMP copies)
# ============================================================================
make_shadow_tree() {
  _dst="$1"
  rm -rf "$_dst"
  mkdir -p "$_dst/seed/substrate" "$_dst/seed/rung4" "$_dst/si"

  # Symlink all top-level entries except seed and si (read-only references).
  for _ent in "$ROOT"/*; do
    _base=$(basename "$_ent")
    case "$_base" in
      seed|si|build) continue ;;
    esac
    ln -s "$_ent" "$_dst/$_base"
  done

  # Inside si/: copy directives, symlink other subdirs.
  for _ent in "$ROOT/si"/*; do
    _base=$(basename "$_ent")
    if [ "$_base" = "directives" ]; then
      cp -R "$_ent" "$_dst/si/directives"
    else
      ln -s "$_ent" "$_dst/si/$_base"
    fi
  done

  # Inside seed/: real copies of mutable challenge trees, symlinks for the rest.
  for _ent in "$ROOT/seed"/*; do
    _base=$(basename "$_ent")
    case "$_base" in
      rung0|x86_64)
        cp -R "$_ent" "$_dst/seed/$_base"
        ;;
      substrate)
        for _sub in "$ROOT/seed/substrate"/*; do
          _sb=$(basename "$_sub")
          if [ "$_sb" = "m2_multi_isa" ]; then
            cp -R "$_sub" "$_dst/seed/substrate/m2_multi_isa"
          else
            ln -s "$_sub" "$_dst/seed/substrate/$_sb"
          fi
        done
        ;;
      rung4)
        for _sub in "$ROOT/seed/rung4"/*; do
          _sb=$(basename "$_sub")
          if [ "$_sb" = "tests" ]; then
            cp -R "$_sub" "$_dst/seed/rung4/tests"
          else
            ln -s "$_sub" "$_dst/seed/rung4/$_sb"
          fi
        done
        ;;
      *)
        ln -s "$_ent" "$_dst/seed/$_base"
        ;;
    esac
  done
}

run_section_negatives() {
  printf '\n=== [4/4] MANDATORY NEGATIVE CONTROLS (5/5, ISOLATED COPIES) ===\n'
  _e_v2="$ROOT/seed/challenge/expected-x86_64-v2.0.0.txt"
  if [ "$LAYOUT" = standalone ]; then _e_v2=$LIVE_X86_EXP; fi
  _e_a64="$ROOT/seed/challenge/expected.txt"

  # Record tracked repo digests before negative controls to prove zero mutation.
  _pre_s0=$(sha_file "$ROOT/seed/substrate/m2_multi_isa/seed0_x86_64.hex")
  _pre_o4=$(sha_file "$ROOT/seed/x86_64/om4_x86_64.s")
  _pre_v2=$(sha_file "$_e_v2")

  # NC1: 1-byte tampered seed0_x86_64.hex -> MUST fail (exact rc=1, never false-PASS).
  make_shadow_tree "$TMP/nc1_tree"
  _nc1_hex="$TMP/nc1_tree/seed/substrate/m2_multi_isa/seed0_x86_64.hex"
  [ -f "$_nc1_hex" ] && [ ! -L "$_nc1_hex" ] || fail "NC1 target is not an isolated regular file"
  _nc1_orig_sz=$(size_file "$_nc1_hex")
  sed 's/^00000005  # p_flags/00000007  # p_flags/' "$_nc1_hex" > "$_nc1_hex.mut"
  mv -f "$_nc1_hex.mut" "$_nc1_hex"
  [ "$(size_file "$_nc1_hex")" = "$_nc1_orig_sz" ] || fail "NC1 mutation changed file byte size"
  assert_files_differ "$_nc1_hex" "$ROOT/seed/substrate/m2_multi_isa/seed0_x86_64.hex" \
    "NC1 mutation did not modify seed0_x86_64.hex"
  _rc=0
  (
    cd "$ROOT"
    PATH="$RUN_SH_PATH" timeout --kill-after=10s 180s \
      sh seed/challenge/run.sh --expect "$_e_v2" --tree "$TMP/nc1_tree" --out "$TMP/nc1_out"
  ) > "$TMP/nc1.log" 2>&1 || _rc=$?
  [ "$_rc" -eq 1 ] || fail "NC1 tampered seed0_x86_64.hex expected rc=1 got rc=$_rc"
  grep -q '^FAIL input seed/substrate/m2_multi_isa/seed0_x86_64\.hex ' "$TMP/nc1_out/challenge.log" \
    || fail "NC1 log missing FAIL input seed0_x86_64.hex"
  grep -q '^FAIL rung seed0 ' "$TMP/nc1_out/challenge.log" \
    || fail "NC1 log missing FAIL rung seed0"
  grep -q '^CHALLENGE FAIL ' "$TMP/nc1_out/challenge.log" \
    || fail "NC1 log missing CHALLENGE FAIL"
  pass_neg "NC1 1-byte tampered seed0_x86_64.hex caught (rc=$_rc, input+rung FAIL)"

  # NC2: 1-byte tampered om4_x86_64.s -> MUST fail (exact rc=1).
  make_shadow_tree "$TMP/nc2_tree"
  _nc2_o4="$TMP/nc2_tree/seed/x86_64/om4_x86_64.s"
  [ -f "$_nc2_o4" ] && [ ! -L "$_nc2_o4" ] || fail "NC2 target is not an isolated regular file"
  _nc2_orig_sz=$(size_file "$_nc2_o4")
  awk '!done && $0 == "  .w 0x00000005" { $0 = "  .w 0x00000007"; done = 1 } { print }' \
    "$_nc2_o4" > "$_nc2_o4.mut"
  mv -f "$_nc2_o4.mut" "$_nc2_o4"
  [ "$(size_file "$_nc2_o4")" = "$_nc2_orig_sz" ] || fail "NC2 mutation changed file byte size"
  assert_files_differ "$_nc2_o4" "$ROOT/seed/x86_64/om4_x86_64.s" \
    "NC2 mutation did not modify om4_x86_64.s"
  _rc=0
  (
    cd "$ROOT"
    PATH="$RUN_SH_PATH" timeout --kill-after=10s 180s \
      sh seed/challenge/run.sh --expect "$_e_v2" --tree "$TMP/nc2_tree" --out "$TMP/nc2_out"
  ) > "$TMP/nc2.log" 2>&1 || _rc=$?
  [ "$_rc" -eq 1 ] || fail "NC2 tampered om4_x86_64.s expected rc=1 got rc=$_rc"
  grep -q '^FAIL input seed/x86_64/om4_x86_64\.s ' "$TMP/nc2_out/challenge.log" \
    || fail "NC2 log missing FAIL input om4_x86_64.s"
  grep -q '^FAIL rung om4 ' "$TMP/nc2_out/challenge.log" \
    || fail "NC2 log missing FAIL rung om4"
  grep -q '^CHALLENGE FAIL ' "$TMP/nc2_out/challenge.log" \
    || fail "NC2 log missing CHALLENGE FAIL"
  pass_neg "NC2 1-byte tampered om4_x86_64.s caught (rc=$_rc, input+rung FAIL)"

  # NC3: Tampered expected table -> MUST fail with exact rc=1 (fails=1 on rung omc_uni).
  awk '
    $1 == "rung" && $2 == "omc_uni" {
      ch = substr($3, 1, 1)
      repl = (ch == "0" ? "1" : "0")
      $3 = repl substr($3, 2)
    }
    { print }
  ' "$_e_v2" > "$TMP/nc3_expected.txt"
  assert_files_differ "$_e_v2" "$TMP/nc3_expected.txt" "NC3 mutation did not modify expected table"
  _rc=0
  (
    cd "$ROOT"
    set --
    if [ "$LAYOUT" = standalone ]; then set -- --tree .; fi
    PATH="$RUN_SH_PATH" timeout --kill-after=10s 180s \
      sh seed/challenge/run.sh --expect "$TMP/nc3_expected.txt" "$@" --out "$TMP/nc3_out"
  ) > "$TMP/nc3.log" 2>&1 || _rc=$?
  [ "$_rc" -eq 1 ] || fail "NC3 tampered expected table expected rc=1 got rc=$_rc"
  grep -q '^FAIL rung omc_uni ' "$TMP/nc3_out/challenge.log" \
    || fail "NC3 log missing FAIL rung omc_uni"
  grep -q '^CHALLENGE FAIL fails=1 ' "$TMP/nc3_out/challenge.log" \
    || fail "NC3 log missing CHALLENGE FAIL fails=1"
  if [ -n "$CHALLENGE_VERIFIER" ] && [ -x "$CHALLENGE_VERIFIER" ]; then
    _vrc=0
    run_x86 30s "$CHALLENGE_VERIFIER" "$TMP/nc3_expected.txt" "$TMP/nc3_out/challenge.log" \
      > "$TMP/nc3_ver.out" 2>&1 || _vrc=$?
    [ "$_vrc" -eq 1 ] || fail "NC3 challenge.om expected refusal rc=1 got rc=$_vrc"
    grep -q 'RESULT REFUSED' "$TMP/nc3_ver.out" || fail "NC3 challenge.om missing RESULT REFUSED"
  fi
  pass_neg "NC3 tampered expected table caught (exact rc=$_rc, FAIL rung omc_uni, fails=1)"

  # NC4: Cross-arch refusal -> MUST fail with exact rc=3 (CHALLENGE NOT_RUN).
  _rc=0
  (
    cd "$ROOT"
    PATH="$RUN_SH_PATH" timeout --kill-after=10s 30s \
      sh seed/challenge/run.sh --expect "$_e_a64" --out "$TMP/nc4_a64_on_x86"
  ) > "$TMP/nc4a.log" 2>&1 || _rc=$?
  [ "$_rc" -eq 3 ] || fail "NC4a aarch64 table under x86_64 expected rc=3 got rc=$_rc"
  grep -q '^CHALLENGE NOT_RUN:' "$TMP/nc4a.log" || fail "NC4a missing CHALLENGE NOT_RUN"

  if [ "$HOST_ARCH" = "aarch64" ]; then
    _rc=0
    (
      cd "$ROOT"
      PATH="$ORIG_PATH" timeout --kill-after=10s 30s \
        sh seed/challenge/run.sh --expect "$_e_v2" --out "$TMP/nc4_x86_on_a64"
    ) > "$TMP/nc4b.log" 2>&1 || _rc=$?
    [ "$_rc" -eq 3 ] || fail "NC4b x86_64 table on raw aarch64 expected rc=3 got rc=$_rc"
    grep -q '^CHALLENGE NOT_RUN:' "$TMP/nc4b.log" || fail "NC4b missing CHALLENGE NOT_RUN"
  fi

  sed 's/^arch x86_64$/arch riscv64/' "$_e_v2" > "$TMP/nc4_badarch.txt"
  _rc=0
  (
    cd "$ROOT"
    PATH="$RUN_SH_PATH" timeout --kill-after=10s 30s \
      sh seed/challenge/run.sh --expect "$TMP/nc4_badarch.txt" --out "$TMP/nc4_badarch_out"
  ) > "$TMP/nc4c.log" 2>&1 || _rc=$?
  [ "$_rc" -eq 3 ] || fail "NC4c unsupported arch riscv64 expected rc=3 got rc=$_rc"
  grep -q 'unsupported arch' "$TMP/nc4c.log" || fail "NC4c missing unsupported arch diagnostic"
  pass_neg "NC4 cross-arch & unsupported-arch refusal caught (exact rc=3, CHALLENGE NOT_RUN)"

  # NC5: Empty --out / missing --out arg / unknown flag -> MUST fail cleanly with exact rc=2.
  _rc=0
  (
    cd "$ROOT"
    PATH="$RUN_SH_PATH" timeout --kill-after=10s 30s \
      sh seed/challenge/run.sh --expect "$_e_v2" --out ""
  ) > "$TMP/nc5a.out" 2>"$TMP/nc5a.err" || _rc=$?
  [ "$_rc" -eq 2 ] || fail "NC5a empty --out expected rc=2 got rc=$_rc"
  grep -q -- '--out cannot be empty' "$TMP/nc5a.err" \
    || fail "NC5a missing '--out cannot be empty' diagnostic"

  _rc=0
  (
    cd "$ROOT"
    PATH="$RUN_SH_PATH" timeout --kill-after=10s 30s \
      sh seed/challenge/run.sh --expect "$_e_v2" --out
  ) > "$TMP/nc5b.out" 2>"$TMP/nc5b.err" || _rc=$?
  [ "$_rc" -eq 2 ] || fail "NC5b missing --out arg expected rc=2 got rc=$_rc"

  _rc=0
  (
    cd "$ROOT"
    PATH="$RUN_SH_PATH" timeout --kill-after=10s 30s \
      sh seed/challenge/run.sh --arch x86_64
  ) > "$TMP/nc5c.out" 2>"$TMP/nc5c.err" || _rc=$?
  [ "$_rc" -eq 2 ] || fail "NC5c unknown --arch flag expected rc=2 got rc=$_rc"
  grep -q '^usage:' "$TMP/nc5c.err" || fail "NC5c missing usage diagnostic"
  pass_neg "NC5 empty --out / missing --out arg / unknown flag refused cleanly (exact rc=2)"

  # The default standalone launcher must never fall back to a historical Git pin
  # when only one of the two release markers is present.
  if [ "$LAYOUT" = standalone ]; then
    _pkg="$TMP/incomplete"
    mkdir -p "$_pkg/seed/challenge" "$_pkg/si/release"
    cp "$ROOT/seed/challenge/run.sh" "$_pkg/seed/challenge/"
    for _missing in seed/build-hosts.sh si/release/CURRENT.tsv; do
      case "$_missing" in
        seed/build-hosts.sh) cp "$ROOT/si/release/CURRENT.tsv" "$_pkg/si/release/" ;;
        si/release/CURRENT.tsv)
          rm "$_pkg/si/release/CURRENT.tsv"
          cp "$ROOT/seed/build-hosts.sh" "$_pkg/seed/"
          ;;
      esac
      _rc=0
      PATH="$RUN_SH_PATH" timeout 5 sh "$_pkg/seed/challenge/run.sh" > "$TMP/incomplete.log" 2>&1 || _rc=$?
      [ "$_rc" = 1 ] && grep -Fxq "CHALLENGE FAIL missing $_missing" "$TMP/incomplete.log" \
        || fail "incomplete standalone package missing $_missing gave rc=$_rc or wrong diagnosis"
    done
    pass "standalone launcher rejects missing CURRENT.tsv or build-hosts.sh before Git lookup"
  fi

  # Prove zero tracked files were modified by negative controls.
  [ "$(sha_file "$ROOT/seed/substrate/m2_multi_isa/seed0_x86_64.hex")" = "$_pre_s0" ] \
    || fail "tracked seed0_x86_64.hex digest changed!"
  [ "$(sha_file "$ROOT/seed/x86_64/om4_x86_64.s")" = "$_pre_o4" ] \
    || fail "tracked om4_x86_64.s digest changed!"
  [ "$(sha_file "$_e_v2")" = "$_pre_v2" ] \
    || fail "tracked expected table digest changed!"
  pass "tracked repo inputs verified untouched after all 5 negative controls"
}

verify_live_pins

case "$ONLY" in
  all)
    run_section_seed0
    run_section_challenges
    run_section_convergence
    run_section_negatives
    ;;
  seed0)
    run_section_seed0
    ;;
  challenges)
    run_section_challenges
    ;;
  convergence)
    run_section_convergence
    ;;
  negatives)
    run_section_negatives
    ;;
esac

WALL=$(( $(date +%s) - START_EPOCH ))
printf '\nSEED_X86 PASS scope=%s host=%s/%s runner="%s" only=%s layout=%s pass=%d neg=%d efi_ovmf=%s wall=%ss\n' \
  "$SCOPE" "$HOST_OS" "$HOST_ARCH" "$RUNNER_DESC" "$ONLY" "$LAYOUT" "$PASS_CNT" "$NEG_CNT" "$EFI_OVMF_STATUS" "$WALL"
exit 0
