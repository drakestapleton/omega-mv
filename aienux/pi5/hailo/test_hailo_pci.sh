#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# aienux/pi5/hailo/test_hailo_pci.sh: Host verification suite for Raspberry Pi 5 AI HAT+
# Hailo/PCIe UEFI probe, parser unit tests, 5 Rule 24 mutants, omega-inspector --strict,
# and deterministic BOOTAA64.EFI PE32+ AArch64 build checks.

set -eu

DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
ROOT="$(CDPATH= cd -- "$DIR/../../.." && pwd)"
OMC="${OMC:-$ROOT/seed/out/omc}"

if [ ! -x "$OMC" ]; then
  echo "FAIL: missing executable compiler at $OMC" >&2
  exit 1
fi

TMP="$(mktemp -d "${TMPDIR:-/tmp}/aienos-pi5-hailo-test.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT INT TERM

OM_FILES="
$DIR/hailo_parse.om
$DIR/hailo_pci.om
$DIR/hlbridge.om
$DIR/gop.om
$DIR/test_hailo_pci.om
"

echo "=== [1/5] Positive copy, SPDX, hygiene, and omega-inspector --strict ==="

if grep -inE 'zero[- ](cuda|c(\+\+)?|python|gcc|llvm|rust|rocm|libc|pytorch|vulkan)' "$DIR"/*; then
  echo "FAIL: forbidden negative-definition copy found in aienux/pi5/hailo/" >&2
  exit 1
fi

if LC_ALL=C grep -nE "$(printf '\342\200\223|\342\200\224')" "$DIR"/*; then
  echo "FAIL: em/en dash found in aienux/pi5/hailo/" >&2
  exit 1
fi

PERS_PAT="$(printf '/%s/%s|/%s/%s' 'home' 'drakestapleton' 'Users' 'drakestapleton')"
if grep -nE "$PERS_PAT" "$DIR"/*; then
  echo "FAIL: hardcoded personal path found in aienux/pi5/hailo/" >&2
  exit 1
fi

for f in $OM_FILES "$DIR/build-efi.sh" "$DIR/test_hailo_pci.sh"; do
  grep -q 'SPDX-License-Identifier: LicenseRef-SRCL-1.3' "$f" || {
    echo "FAIL: missing LicenseRef-SRCL-1.3 SPDX header in $f" >&2
    exit 1
  }
done

INSPECTOR=""
if command -v omega-inspector >/dev/null 2>&1; then
  INSPECTOR="$(command -v omega-inspector)"
elif [ -x "$HOME/.local/bin/omega-inspector" ]; then
  INSPECTOR="$HOME/.local/bin/omega-inspector"
fi
if [ -z "$INSPECTOR" ]; then
  echo "FAIL: omega-inspector binary not found" >&2
  exit 1
fi

INSPECT_CNT=0
for f in $OM_FILES; do
  jout="$(timeout --kill-after=10s 120s "$INSPECTOR" scan "$f" --strict --json)"
  case "$jout" in
    *'"verdict":"CLEAN"'*)
      INSPECT_CNT=$((INSPECT_CNT + 1))
      ;;
    *)
      echo "FAIL: omega-inspector --strict failed on $f: $jout" >&2
      exit 1
      ;;
  esac
done
if [ "$INSPECT_CNT" -ne 5 ]; then
  echo "FAIL: expected 5 CLEAN inspector checks, got $INSPECT_CNT" >&2
  exit 1
fi
echo "PASS [1/5]: copy/SPDX/hygiene clean and omega-inspector --strict CLEAN (5/5)"

echo "=== [2/5] Host parser unit tests and negative controls (test_hailo_pci.om) ==="
cat "$DIR/hailo_parse.om" "$DIR/test_hailo_pci.om" > "$TMP/test_combined.om"
timeout --kill-after=10s 120s "$OMC" < "$TMP/test_combined.om" > "$TMP/test_hailo_pci"
chmod +x "$TMP/test_hailo_pci"
timeout --kill-after=10s 120s "$TMP/test_hailo_pci"
echo "PASS [2/5]: test_hailo_pci.om PASS (Hailo-8/8L, Hailo-10H, RP1, 64-bit BARs, cap guards, summary)"

echo "=== [3/5] Rule 24 mutation self-check (5/5 mutants must be killed) ==="
run_mutant() {
  mname="$1"
  pat="$2"
  rep="$3"
  msrc="$TMP/${mname}.om"
  sed "s|${pat}|${rep}|" "$DIR/hailo_parse.om" > "$msrc"
  if cmp -s "$DIR/hailo_parse.om" "$msrc"; then
    echo "FAIL: mutant $mname did not modify hailo_parse.om" >&2
    exit 1
  fi
  cat "$msrc" "$DIR/test_hailo_pci.om" > "$TMP/${mname}_c.om"
  timeout --kill-after=10s 120s "$OMC" < "$TMP/${mname}_c.om" > "$TMP/${mname}.bin"
  chmod +x "$TMP/${mname}.bin"
  set +e
  timeout --kill-after=10s 120s "$TMP/${mname}.bin"
  mrc=$?
  set -e
  if [ "$mrc" -eq 0 ]; then
    echo "FAIL: Rule 24 mutant $mname SURVIVED (rc=0)!" >&2
    exit 1
  fi
  if [ "$mrc" -ge 124 ]; then
    echo "FAIL: Rule 24 mutant $mname timed out or crashed abnormally (rc=$mrc)" >&2
    exit 1
  fi
  echo "  KILLED $mname (rc=$mrc)"
}

run_mutant m1_vid     'if eq vid 7776'             'if eq vid 7777'
run_mutant m2_did8    'if eq did 10340'            'if eq did 10341'
run_mutant m3_bar64   'ret or base shl hi 32'      'ret base'
run_mutant m4_caploop 'if eq nxt cur'              'if false'
run_mutant m5_linksta 'ret and shr stareg 16 15'   'ret and shr stareg 8 15'
echo "PASS [3/5]: 5/5 Rule 24 mutants killed"

echo "=== [4/5] Deterministic BOOTAA64.EFI (target a64efi) PE32+ AArch64 build ==="
mkdir -p "$TMP/out"
printf 'keep-me\n' > "$TMP/out/sentinel.txt"
sh "$DIR/build-efi.sh" "$TMP/out/BOOTAA64_1.EFI"
sh "$DIR/build-efi.sh" "$TMP/out/BOOTAA64_2.EFI"

# Verify caller files in output directory stayed untouched.
if [ "$(cat "$TMP/out/sentinel.txt")" != "keep-me" ]; then
  echo "FAIL: build-efi.sh disturbed pre-existing file in output dir" >&2
  exit 1
fi

if ! cmp -s "$TMP/out/BOOTAA64_1.EFI" "$TMP/out/BOOTAA64_2.EFI"; then
  echo "FAIL: build-efi.sh is non-deterministic (BOOTAA64_1.EFI != BOOTAA64_2.EFI)" >&2
  exit 1
fi

EFI="$TMP/out/BOOTAA64_1.EFI"
EFI_SZ="$(wc -c < "$EFI" | tr -d ' ')"
EFI_SHA="$(sha256sum "$EFI" | awk '{print $1}')"

# Validate DOS MZ header, e_lfanew -> PE\0\0 signature, ARM64 machine (0xaa64), PE32+ magic (0x020b).
MZ_HEX="$(od -An -tx1 -N2 "$EFI" | tr -d ' \n')"
if [ "$MZ_HEX" != "4d5a" ]; then
  echo "FAIL: bad DOS MZ header: $MZ_HEX" >&2
  exit 1
fi
PE_OFF="$(od -An -tu4 -j60 -N4 "$EFI" | tr -d ' \n')"
if [ -z "$PE_OFF" ] || [ "$PE_OFF" -lt 64 ] || [ $((PE_OFF + 26)) -gt "$EFI_SZ" ]; then
  echo "FAIL: invalid PE header offset $PE_OFF (size $EFI_SZ)" >&2
  exit 1
fi
PE_SIG="$(od -An -tx1 -j"$PE_OFF" -N4 "$EFI" | tr -d ' \n')"
if [ "$PE_SIG" != "50450000" ]; then
  echo "FAIL: bad PE signature at $PE_OFF: $PE_SIG" >&2
  exit 1
fi
PE_MACH="$(od -An -tx1 -j$((PE_OFF + 4)) -N2 "$EFI" | tr -d ' \n')"
if [ "$PE_MACH" != "64aa" ]; then
  echo "FAIL: expected ARM64 machine (64aa), got $PE_MACH" >&2
  exit 1
fi
PE_OPT="$(od -An -tx1 -j$((PE_OFF + 24)) -N2 "$EFI" | tr -d ' \n')"
if [ "$PE_OPT" != "0b02" ]; then
  echo "FAIL: expected PE32+ optional header magic (0b02), got $PE_OPT" >&2
  exit 1
fi
# Verify no-argument mode writes an identical BOOTAA64.EFI inside a fresh mktemp dir.
AUTO_EFI="$(TMPDIR="$TMP" sh "$DIR/build-efi.sh")"
if [ ! -f "$AUTO_EFI" ] || ! cmp -s "$TMP/out/BOOTAA64_1.EFI" "$AUTO_EFI"; then
  echo "FAIL: build-efi.sh no-arg mode did not produce identical BOOTAA64.EFI ($AUTO_EFI)" >&2
  exit 1
fi
echo "PASS [4/5]: deterministic BOOTAA64.EFI verified ($EFI_SZ bytes, PE32+ ARM64, sha256=$EFI_SHA)"

echo "=== [5/5] build-efi.sh fail-closed CLI negative controls ==="
ln -s "$TMP/out/BOOTAA64_1.EFI" "$TMP/out/bad_link.efi"
for case_id in dir symlink extra_args; do
  set +e
  case "$case_id" in
    dir)        sh "$DIR/build-efi.sh" "$TMP/out" >/dev/null 2>&1; rc=$? ;;
    symlink)    sh "$DIR/build-efi.sh" "$TMP/out/bad_link.efi" >/dev/null 2>&1; rc=$? ;;
    extra_args) sh "$DIR/build-efi.sh" "$TMP/out/a.efi" "$TMP/out/b.efi" >/dev/null 2>&1; rc=$? ;;
  esac
  set -e
  if [ "$rc" -ne 2 ]; then
    echo "FAIL: build-efi.sh control $case_id expected rc=2, got $rc" >&2
    exit 1
  fi
done
echo "PASS [5/5]: build-efi.sh negative controls (3/3 rc=2)"

echo "AIENUX_PI5_HAILO_GATE PASS inspector=5/5 unit=PASS mutants=5/5 efi_det=PASS pe32plus_arm64=PASS efi_bytes=$EFI_SZ efi_sha256=$EFI_SHA pi5_silicon=NOT_RUN"
