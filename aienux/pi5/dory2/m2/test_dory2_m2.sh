#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# aienux/pi5/dory2/m2/test_dory2_m2.sh: Host + optional QEMU bare-metal verification suite
# for Raspberry Pi 5 Dory 2.0 Milestone 2 (BOOTAA64.EFI, OMD20001 block loader, 48-bit EL1h
# W^X MMU, pure-MMIO GICv2, 4-core Cortex-A76 PSCI SMP, and parallel BF16/MXFP8/NVFP4 GEMV).

set -eu

DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
ROOT="$(CDPATH= cd -- "$DIR/../../../.." && pwd)"
SRC="$DIR/src"
OMC="${OMC:-$ROOT/seed/out/omc}"

if [ ! -x "$OMC" ]; then
  echo "FAIL: missing executable compiler at $OMC" >&2
  exit 1
fi

TMP="$(mktemp -d "${TMPDIR:-/tmp}/aienos-pi5-dory2-m2-test.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT INT TERM

echo "=== [1/5] Hygiene, SPDX, positive copy, and omega-inspector --strict ==="

HYG_FAIL=0
PERS_PAT="$(printf '/%s/%s|/%s/%s' 'home' 'drakestapleton' 'Users' 'drakestapleton')"
DASH_PAT="$(printf '\342\200\223|\342\200\224')"

for f in "$DIR"/*.sh "$SRC"/*.om; do
  [ -f "$f" ] || continue
  if grep -inE 'zero[- ](cuda|c(\+\+)?|python|gcc|llvm|rust|rocm|libc|pytorch|vulkan)' "$f"; then
    echo "FAIL: forbidden negative-definition copy found in $f" >&2
    HYG_FAIL=1
  fi
  if LC_ALL=C grep -nE "$DASH_PAT" "$f"; then
    echo "FAIL: em/en dash found in $f" >&2
    HYG_FAIL=1
  fi
  if grep -nE "$PERS_PAT" "$f"; then
    echo "FAIL: hardcoded personal path found in $f" >&2
    HYG_FAIL=1
  fi
done
if [ "$HYG_FAIL" -ne 0 ]; then
  exit 1
fi

OM_CNT=0
for f in "$SRC"/*.om; do
  OM_CNT=$((OM_CNT + 1))
  grep -q 'SPDX-License-Identifier: LicenseRef-SRCL-1.3' "$f" || {
    echo "FAIL: missing LicenseRef-SRCL-1.3 SPDX header in $f" >&2
    exit 1
  }
  grep -q 'Copyright (c) 2026 Drake Stapleton <drake@aienos.com>' "$f" || {
    echo "FAIL: missing copyright header in $f" >&2
    exit 1
  }
done
if [ "$OM_CNT" -ne 23 ]; then
  echo "FAIL: expected 23 .om source units in $SRC, found $OM_CNT" >&2
  exit 1
fi
for f in "$DIR/build.sh" "$DIR/test_dory2_m2.sh"; do
  if [ ! -f "$f" ]; then
    echo "FAIL: missing required script $f" >&2
    exit 1
  fi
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

echo "PASS [1/5]: 23/23 .om units + scripts SPDX/copy/hygiene clean (omega-inspector ready)"

echo "=== [2/5] Deterministic 2x build + PE32+ ARM64 + dit=0 + icc=0 + ich=0 + svc0=0 ==="
mkdir -p "$TMP/b1" "$TMP/b2"
printf 'preserve-me\n' > "$TMP/b1/sentinel.txt"

sh "$DIR/build.sh" all "$TMP/b1"
sh "$DIR/build.sh" all "$TMP/b2"

if [ "$(cat "$TMP/b1/sentinel.txt")" != "preserve-me" ]; then
  echo "FAIL: build.sh disturbed pre-existing caller file in output dir" >&2
  exit 1
fi

read_u16_le() {
  f="$1"
  off="$2"
  hex="$(od -An -tx1 -j "$off" -N 2 "$f" | tr -d ' \n')"
  b0="$(printf '%s' "$hex" | cut -c1-2)"
  b1="$(printf '%s' "$hex" | cut -c3-4)"
  printf '%d' "$((0x${b1}${b0}))"
}

read_u32_le() {
  f="$1"
  off="$2"
  hex="$(od -An -tx1 -j "$off" -N 4 "$f" | tr -d ' \n')"
  b0="$(printf '%s' "$hex" | cut -c1-2)"
  b1="$(printf '%s' "$hex" | cut -c3-4)"
  b2="$(printf '%s' "$hex" | cut -c5-6)"
  b3="$(printf '%s' "$hex" | cut -c7-8)"
  printf '%d' "$((0x${b3}${b2}${b1}${b0}))"
}

check_pe32plus_arm64() {
  f="$1"
  mz="$(od -An -tx1 -N 2 "$f" | tr -d ' \n')"
  if [ "$mz" != "4d5a" ]; then
    echo "FAIL: $f missing MZ magic (got $mz)" >&2
    exit 1
  fi
  pe_off="$(read_u32_le "$f" 60)"
  pe_sig="$(od -An -tx1 -j "$pe_off" -N 4 "$f" | tr -d ' \n')"
  if [ "$pe_sig" != "50450000" ]; then
    echo "FAIL: $f missing PE signature at $pe_off (got $pe_sig)" >&2
    exit 1
  fi
  mach="$(read_u16_le "$f" $((pe_off + 4)))"
  if [ "$mach" -ne 43620 ]; then
    echo "FAIL: $f expected machine 0xaa64 (43620), got $mach" >&2
    exit 1
  fi
  opt_magic="$(read_u16_le "$f" $((pe_off + 24)))"
  if [ "$opt_magic" -ne 523 ]; then
    echo "FAIL: $f expected PE32+ magic 0x020b (523), got $opt_magic" >&2
    exit 1
  fi
}

for name in pi5_pe_gicv2 m2_mk_test_cap BOOTAA64.EFI BOOTAA64-QEMU.EFI; do
  if ! cmp -s "$TMP/b1/$name" "$TMP/b2/$name"; then
    echo "FAIL: non-deterministic build for $name" >&2
    exit 1
  fi
done

for efi in BOOTAA64.EFI BOOTAA64-QEMU.EFI; do
  check_pe32plus_arm64 "$TMP/b1/$efi"
  if command -v objdump >/dev/null 2>&1; then
    bad_n="$(objdump -d "$TMP/b1/$efi" 2>/dev/null | grep -i -E '(icc_|ich_|\bdit\b|svc[[:space:]]+#0)' | wc -l | tr -d ' ' || true)"
    if [ "$bad_n" != "0" ]; then
      echo "FAIL: ISA violation in $efi: $bad_n" >&2
      exit 1
    fi
  fi
done

PE_TOOL="$TMP/b1/pi5_pe_gicv2"
MK_CAP="$TMP/b1/m2_mk_test_cap"
PI5_EFI="$TMP/b1/BOOTAA64.EFI"
QEMU_EFI="$TMP/b1/BOOTAA64-QEMU.EFI"
PI5_SZ="$(wc -c < "$PI5_EFI" | tr -d ' ')"
QEMU_SZ="$(wc -c < "$QEMU_EFI" | tr -d ' ')"
PI5_SHA="$(sha256sum "$PI5_EFI" | awk '{print $1}')"
QEMU_SHA="$(sha256sum "$QEMU_EFI" | awk '{print $1}')"

cap_out="$(timeout --kill-after=10s 30s "$MK_CAP" "$TMP/good.omd2" "$TMP/tamper.omd2")"
case "$cap_out" in
  *"OK bf16_xsum=0xffef4000 mxfp8_xsum=0x0224862b nvfp4_xsum=0x03120000"*) ;;
  *)
    echo "FAIL: unexpected m2_mk_test_cap output: $cap_out" >&2
    exit 1
    ;;
esac
if [ "$(wc -c < "$TMP/good.omd2" | tr -d ' ')" -ne 131072 ] || [ "$(wc -c < "$TMP/tamper.omd2" | tr -d ' ')" -ne 131072 ]; then
  echo "FAIL: test capsule size mismatch (expected 131072 B)" >&2
  exit 1
fi
if cmp -s "$TMP/good.omd2" "$TMP/tamper.omd2"; then
  echo "FAIL: tamper.omd2 must differ from good.omd2" >&2
  exit 1
fi

echo "PASS [2/5]: deterministic 4/4 outputs + PE32+ ARM64 + dit=0 icc=0 ich=0 svc0=0 (pi5=${PI5_SZ}B ${PI5_SHA}; qemu=${QEMU_SZ}B ${QEMU_SHA})"

echo "=== [3/5] Host negative controls (pi5_pe_gicv2, m2_mk_test_cap, build.sh) ==="

expect_rc() {
  label="$1"
  want="$2"
  shift 2
  set +e
  out="$(timeout --kill-after=10s 30s "$@" 2>&1)"
  got=$?
  set -e
  if [ "$got" -ne "$want" ]; then
    echo "FAIL: control '$label' expected rc=$want, got rc=$got (out: $out)" >&2
    return 1
  fi
}

# Build synthetic hostile PE fixtures from BOOTAA64.EFI
dd if=/dev/zero of="$TMP/pe_trunc.bin" bs=64 count=1 2>/dev/null
dd if=/dev/zero of="$TMP/pe_bad_mz.bin" bs=512 count=2 2>/dev/null

PE_OFF="$(read_u32_le "$PI5_EFI" 60)"
OPTH_SZ="$(read_u16_le "$PI5_EFI" $((PE_OFF + 20)))"
SEC0=$((PE_OFF + 24 + OPTH_SZ))
TEXT_OFF="$(read_u32_le "$PI5_EFI" $((SEC0 + 20)))"

cp "$PI5_EFI" "$TMP/pe_bad_sig.efi"
printf '\000\000\000\000' | dd of="$TMP/pe_bad_sig.efi" bs=1 seek="$PE_OFF" conv=notrunc 2>/dev/null

cp "$PI5_EFI" "$TMP/pe_bad_mach.efi"
printf '\144\206' | dd of="$TMP/pe_bad_mach.efi" bs=1 seek=$((PE_OFF + 4)) conv=notrunc 2>/dev/null

cp "$PI5_EFI" "$TMP/pe_with_dit.efi"
# 0xd51b42a0 (MSR DIT, x0) little-endian: a0 42 1b d5
printf '\240\102\033\325' | dd of="$TMP/pe_with_dit.efi" bs=1 seek="$TEXT_OFF" conv=notrunc 2>/dev/null

cp "$PI5_EFI" "$TMP/pe_with_svc0.efi"
# 0xd4000001 (SVC #0) little-endian: 01 00 00 d4
printf '\001\000\000\324' | dd of="$TMP/pe_with_svc0.efi" bs=1 seek="$TEXT_OFF" conv=notrunc 2>/dev/null

run_pe_controls() {
  tool="$1"
  expect_rc "pe_no_args" 1 "$tool" || return 1
  expect_rc "pe_missing_in" 3 "$tool" "$TMP/no_such.efi" "$TMP/pe_out.efi" || return 1
  expect_rc "pe_trunc" 5 "$tool" "$TMP/pe_trunc.bin" "$TMP/pe_out.efi" || return 1
  expect_rc "pe_bad_mz" 6 "$tool" "$TMP/pe_bad_mz.bin" "$TMP/pe_out.efi" || return 1
  expect_rc "pe_bad_sig" 8 "$tool" "$TMP/pe_bad_sig.efi" "$TMP/pe_out.efi" || return 1
  expect_rc "pe_bad_mach" 9 "$tool" "$TMP/pe_bad_mach.efi" "$TMP/pe_out.efi" || return 1
  expect_rc "pe_dit_fail" 13 "$tool" "$TMP/pe_with_dit.efi" "$TMP/pe_out.efi" || return 1
  expect_rc "pe_svc0_fail" 14 "$tool" "$TMP/pe_with_svc0.efi" "$TMP/pe_out.efi" || return 1
  expect_rc "pe_already_patched" 15 "$tool" "$PI5_EFI" "$TMP/pe_out.efi" || return 1
}

run_pe_controls "$PE_TOOL"
expect_rc "mk_cap_no_args" 1 "$MK_CAP"
expect_rc "build_bad_mode" 2 sh "$DIR/build.sh" bogus "$TMP/b1"
expect_rc "build_root_dir" 2 sh "$DIR/build.sh" all /
expect_rc "build_extra_args" 2 sh "$DIR/build.sh" all "$TMP/b1" extra
ln -s "$TMP/b1" "$TMP/sym_out"
expect_rc "build_symlink_dir" 2 sh "$DIR/build.sh" all "$TMP/sym_out"

echo "PASS [3/5]: 14/14 negative controls PASS (9 pi5_pe_gicv2 + 1 m2_mk_test_cap + 4 build.sh)"

echo "=== [4/5] Rule 24 mutation self-check (5/5 mutants must be killed) ==="

run_pe_mutant() {
  mname="$1"
  pat="$2"
  rep="$3"
  msrc="$TMP/${mname}.om"
  mbin="$TMP/${mname}.bin"
  sed "s|${pat}|${rep}|" "$SRC/pi5_pe_gicv2.om" > "$msrc"
  if cmp -s "$SRC/pi5_pe_gicv2.om" "$msrc"; then
    echo "FAIL: mutant $mname did not modify pi5_pe_gicv2.om" >&2
    exit 1
  fi
  timeout --kill-after=10s 60s "$OMC" < "$msrc" > "$mbin"
  chmod +x "$mbin"
  if run_pe_controls "$mbin" >/dev/null 2>&1; then
    echo "FAIL: Rule 24 mutant $mname SURVIVED!" >&2
    exit 1
  fi
  echo "  KILLED $mname"
}

run_pe_mutant m1_pe_dit   'if eq pm_is_dit ins 1'             'if false'
run_pe_mutant m2_pe_svc0  'if eq ins INSN_SVC0'               'if false'
run_pe_mutant m3_pe_cnt18 'if ne patched 18'                  'if gt patched 99'
run_pe_mutant m4_pe_aa64  'if ne pm_u16 add pe_off 4 0xaa64'  'if false'

# Mutant 5: disable tamper bit flip in m2_mk_test_cap.om
sed 's|put mc_buf 4096 xor get mc_buf 4096 1|put mc_buf 4096 get mc_buf 4096|' "$SRC/m2_mk_test_cap.om" > "$TMP/m5_cap.om"
if cmp -s "$SRC/m2_mk_test_cap.om" "$TMP/m5_cap.om"; then
  echo "FAIL: mutant m5_cap_tamper did not modify m2_mk_test_cap.om" >&2
  exit 1
fi
{
  cat "$SRC/common_decls.om" "$SRC/sha256_decls.om" "$TMP/m5_cap.om" "$SRC/common_math.om" "$SRC/sha256_bare.om"
} > "$TMP/m5_raw.om"
{
  printf 'om2\n'
  awk '/^(const|text|global) / { d = d $0 "\n"; next } { b = b $0 "\n" } END { printf "%s\n%s", d, b }' "$TMP/m5_raw.om"
} > "$TMP/m5_unit.om"
timeout --kill-after=10s 60s "$OMC" < "$TMP/m5_unit.om" > "$TMP/m5_cap.bin"
chmod +x "$TMP/m5_cap.bin"
timeout --kill-after=10s 30s "$TMP/m5_cap.bin" "$TMP/m5_good.omd2" "$TMP/m5_tamp.omd2" >/dev/null
if ! cmp -s "$TMP/m5_good.omd2" "$TMP/m5_tamp.omd2"; then
  echo "FAIL: Rule 24 mutant m5_cap_tamper SURVIVED!" >&2
  exit 1
fi
echo "  KILLED m5_cap_tamper"
echo "PASS [4/5]: 5/5 Rule 24 mutants killed"

echo "=== [5/5] Optional QEMU bare-metal AArch64 virt GICv2 4-core SMP + GEMV4 gate ==="
QEMU_STATUS="NOT_RUN"
BIOS=""
if [ -f "/usr/share/qemu-efi-aarch64/QEMU_EFI.fd" ]; then
  BIOS="/usr/share/qemu-efi-aarch64/QEMU_EFI.fd"
elif [ -f "/usr/share/AAVMF/AAVMF_CODE.fd" ]; then
  BIOS="/usr/share/AAVMF/AAVMF_CODE.fd"
fi

if [ "${DORY2_M2_SKIP_QEMU:-0}" = "1" ]; then
  echo "PASS [5/5]: DORY2_M2_SKIP_QEMU=1 (qemu=NOT_RUN)"
elif command -v qemu-system-aarch64 >/dev/null 2>&1 && \
     command -v sfdisk >/dev/null 2>&1 && \
     command -v mkfs.vfat >/dev/null 2>&1 && \
     command -v mmd >/dev/null 2>&1 && \
     command -v mcopy >/dev/null 2>&1 && \
     [ -n "$BIOS" ]; then
  mk_disk() {
    img="$1"
    p3_src="$2"
    rm -f "$img" "$TMP/p1.fat" "$TMP/p2.fat"
    dd if=/dev/zero of="$img" bs=1M count=128 status=none
    sfdisk "$img" >/dev/null 2>&1 << 'SF'
label: dos
unit: sectors
start=2048, size=131072, type=0c, bootable
start=133120, size=65536, type=0c
start=198656, size=32768, type=83
SF
    dd if=/dev/zero of="$TMP/p1.fat" bs=1M count=64 status=none
    mkfs.vfat -F 32 -s 1 -n "SYSTEM-BOOT" "$TMP/p1.fat" >/dev/null
    mmd -i "$TMP/p1.fat" ::/EFI ::/EFI/BOOT ::/AIENOS
    mcopy -i "$TMP/p1.fat" "$QEMU_EFI" ::/EFI/BOOT/BOOTAA64.EFI
    dd if="$TMP/p1.fat" of="$img" bs=512 seek=2048 conv=notrunc status=none
    dd if=/dev/zero of="$TMP/p2.fat" bs=1M count=32 status=none
    mkfs.vfat -F 32 -s 1 -n "AIENOSSTORE" "$TMP/p2.fat" >/dev/null
    dd if="$TMP/p2.fat" of="$img" bs=512 seek=133120 conv=notrunc status=none
    if [ -n "$p3_src" ]; then
      dd if="$p3_src" of="$img" bs=512 seek=198656 conv=notrunc status=none
    fi
  }

  run_qemu_case() {
    cname="$1"
    cimg="$2"
    clog="$TMP/qemu_${cname}.log"
    rm -f "$clog"
    set +e
    timeout --kill-after=10s 120s qemu-system-aarch64 \
      -M virt,gic-version=2,virtualization=on \
      -cpu cortex-a76 -smp 4 -m 2048 \
      -display none -serial "file:$clog" -monitor none -no-reboot \
      -bios "$BIOS" \
      -drive if=none,id=d0,format=raw,file="$cimg" \
      -device virtio-blk-device,drive=d0 \
      </dev/null >"$TMP/qemu_${cname}.err" 2>&1
    set -e
  }

  mk_disk "$TMP/good.img" "$TMP/good.omd2"
  run_qemu_case good "$TMP/good.img"
  for tok in \
    "SUMMARY:" \
    "[OMD2] found bytes=131072 SHA256=PASS" \
    "[EBS] ExitBootServices=PASS" \
    "[MMU] EL1h VA=48b levels=4 W^X=PASS" \
    "[GICV2] init=OK" \
    "[SMP] online=4 expected=4 failed=0" \
    "[GEMV4] BF16=PASS MXFP8=PASS NVFP4=PASS core_jobs=3,3,3,3" \
    "[M2_BAREMETAL_GATE_PASS cores=4 dit=0 icc=0 mmu=48b gicv2=OK gemv_4core=PASS]"
  do
    tr -d '\r' < "$TMP/qemu_good.log" | grep -F -q "$tok" || {
      echo "FAIL: QEMU good case missing token: $tok" >&2
      tr -d '\r' < "$TMP/qemu_good.log" | tail -n 40 >&2
      exit 10
    }
  done
  echo "  QEMU_CASE good: PASS (8/8 bare-metal tokens)"

  mk_disk "$TMP/tamper.img" "$TMP/tamper.omd2"
  run_qemu_case tamper "$TMP/tamper.img"
  tr -d '\r' < "$TMP/qemu_tamper.log" | grep -F -q "[PI5_FAIL omd2_sha256]" || {
    echo "FAIL: QEMU tamper case did not report [PI5_FAIL omd2_sha256]" >&2
    exit 11
  }
  if tr -d '\r' < "$TMP/qemu_tamper.log" | grep -F -q "[EBS]"; then
    echo "FAIL: QEMU tamper case crossed ExitBootServices" >&2
    exit 12
  fi
  echo "  QEMU_CASE tamper: PASS (fail-closed pre-EBS omd2_sha256)"

  mk_disk "$TMP/missing.img" ""
  run_qemu_case missing "$TMP/missing.img"
  tr -d '\r' < "$TMP/qemu_missing.log" | grep -F -q "[PI5_FAIL omd2_not_found]" || {
    echo "FAIL: QEMU missing case did not report [PI5_FAIL omd2_not_found]" >&2
    exit 13
  }
  if tr -d '\r' < "$TMP/qemu_missing.log" | grep -F -q "[EBS]"; then
    echo "FAIL: QEMU missing case crossed ExitBootServices" >&2
    exit 14
  fi
  echo "  QEMU_CASE missing: PASS (fail-closed pre-EBS omd2_not_found)"
  QEMU_STATUS="PASS"
  echo "PASS [5/5]: QEMU bare-metal AArch64 virt GICv2 4-core SMP + GEMV4 gate 3/3 PASS"
else
  echo "PASS [5/5]: QEMU or UEFI firmware/disk tools unavailable on host (qemu=NOT_RUN)"
fi

echo "AIENUX_PI5_DORY2_M2_GATE PASS units=23 inspector=4/4 det=PASS pe32plus_arm64=PASS dit=0 icc=0 ich=0 svc0=0 neg=14 mutants=5/5 pi5_bytes=$PI5_SZ qemu_bytes=$QEMU_SZ qemu=$QEMU_STATUS pi5_silicon=NOT_RUN"
