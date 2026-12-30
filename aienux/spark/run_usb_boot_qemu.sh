#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# aienux/spark/run_usb_boot_qemu.sh [EFI_OMC]: boot the Spark images from a USB stick in QEMU, through real UEFI firmware.
# The stick is a disk image laid out as the real one is: GPT, one FAT32 EFI system partition, /EFI/BOOT/BOOTAA64.EFI.
# It sits on an emulated xHCI controller as removable USB storage, so the firmware finds it, reads it and starts the image
# with no other boot disk. Checks: the QEMU build reaches the end of its stages; the real SPARK.EFI starts and stops itself
# at stage 2, because this is not a Spark; an empty stick starts nothing; no boot changes a byte of the stick.
# EMULATED. It says nothing about the Spark's own firmware, ports, screen or GPU: a boot on the machine stays NOT_RUN.
# Needs qemu-system-aarch64, EDK2 for Arm, sfdisk, mke2fs and mtools. Touches no real device.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OMC="${1:-${OMC:-$ROOT/seed/out/omc}}"
TMP=$(mktemp -d "${TMPDIR:-/tmp}/spark-usb.XXXXXX"); trap 'rm -rf "$TMP"' EXIT
export PATH="$PATH:/usr/sbin:/sbin"
for t in qemu-system-aarch64 sfdisk mke2fs mformat mcopy; do command -v $t >/dev/null || { echo "NOT_RUN usb_boot_qemu: no $t"; exit 77; }; done
code=${A64EFI_CODE:-}
for f in /opt/homebrew/share/qemu/edk2-aarch64-code.fd /usr/share/qemu-efi-aarch64/QEMU_EFI.fd /usr/share/edk2/aarch64/QEMU_EFI.fd /usr/share/AAVMF/QEMU_EFI.fd; do
  [ -z "$code" ] && [ -f "$f" ] && code=$f; done
[ -n "$code" ] || { echo "NOT_RUN usb_boot_qemu: no EDK2 firmware for Arm"; exit 77; }

PLAT=qemu OMC="$OMC" sh "$ROOT/aienux/spark/build_spark_efi.sh" "$TMP/SPARK-QEMU.EFI" > /dev/null
OMC="$OMC" sh "$ROOT/aienux/spark/build_spark_efi.sh" "$TMP/SPARK.EFI" > /dev/null
# the NVMe disk that stage 3 reads, as in run_spark_qemu_e2e.sh
"$OMC" < "$ROOT/aienux/spark/mk_qemu_disk.om" > "$TMP/mk"; chmod 755 "$TMP/mk"
mkdir -p "$TMP/root/aienos"; "$TMP/mk" bundle "$TMP/root/aienos/spark-bundle.img"
mke2fs -q -F -t ext4 -b 4096 -O 64bit,extent -L aienos -E root_owner=0:0 -d "$TMP/root" "$TMP/part.img" 32768k
"$TMP/mk" gpt "$TMP/part.img" "$TMP/disk.img"

stick() { # $1 = image, $2 = boot file or nothing
  truncate -s 96M "$TMP/$1"
  printf 'label: gpt\nstart=2048, size=190464, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name="EFI"\n' | sfdisk -q "$TMP/$1"
  mformat -i "$TMP/$1@@1048576" -F -T 190464 -h 64 -s 32 -v AIENOSRECOV ::
  mmd -i "$TMP/$1@@1048576" ::/EFI ::/EFI/BOOT
  [ -z "${2:-}" ] || { mcopy -i "$TMP/$1@@1048576" "$TMP/$2" ::/EFI/BOOT/BOOTAA64.EFI
    mcopy -n -i "$TMP/$1@@1048576" ::/EFI/BOOT/BOOTAA64.EFI "$TMP/back"; cmp "$TMP/$2" "$TMP/back"; rm "$TMP/back"; }
}
boot() { # $1 = stick, $2 = seconds at most
  sha256sum < "$TMP/$1" > "$TMP/$1.before"
  timeout "$2" qemu-system-aarch64 -M virt,gic-version=3,its=on,virtualization=on,iommu=smmuv3 -cpu max -smp 20 -m 4096 \
    -display none -bios "$code" \
    -drive if=none,id=nv0,format=raw,readonly=on,file="$TMP/disk.img" -device nvme,serial=spk0,drive=nv0 \
    -device edu,dma_mask=0xffffffffff \
    -drive if=none,id=u0,format=raw,file="$TMP/$1" -device qemu-xhci,id=xhci -device usb-storage,bus=xhci.0,drive=u0,removable=on \
    -net none -serial file:"$TMP/$1.log" -monitor none -no-reboot </dev/null >/dev/null 2>"$TMP/$1.err" || true
  sha256sum < "$TMP/$1" | cmp -s - "$TMP/$1.before" && : > "$TMP/$1.same" || true
  tr -d '\r' < "$TMP/$1.log" > "$TMP/$1.txt"
}
stick qemu.img SPARK-QEMU.EFI; stick real.img SPARK.EFI; stick empty.img
boot real.img 40 & boot empty.img 40 & wait
boot qemu.img 110
rc=0
want() { if grep -q "$3" "$TMP/$1.txt"; then echo "PASS $2"; else echo "FAIL $2"; rc=1; fi; }
wantno() { if grep -qE "$3" "$TMP/$1.txt"; then echo "FAIL $2"; rc=1; else echo "PASS $2"; fi; }
[ -z "${KEEP_LOG:-}" ] || cp "$TMP"/*.txt "$TMP"/*.err "$KEEP_LOG/"
want qemu.img "QEMU build from USB: all 20 cores up" 'SMP_ONLINE online=20 expected=20 failed=0'
want qemu.img "QEMU build from USB: stages 1 to 3 end to end" 'SPARK_QEMU_E2E_PASS real=stage1,stage2'
want real.img "SPARK.EFI from USB: starts, all 20 cores up" 'SMP_ONLINE online=20 expected=20 failed=0'
want real.img "SPARK.EFI from USB: stops itself at stage 2 on a machine that is not a Spark" '\[SPARK FAIL stage=2 code='
wantno real.img "SPARK.EFI from USB: goes no further" 'SPARK 3/6|PANIC'
wantno empty.img "a stick with no boot file starts nothing" '\[SPARK'
[ -f "$TMP/qemu.img.same" ] && [ -f "$TMP/real.img.same" ] && [ -f "$TMP/empty.img.same" ] && echo "PASS the sticks are unchanged after booting" || { echo "FAIL a stick changed"; rc=1; }
[ $rc = 0 ] && echo "PASS usb_boot_qemu EMULATED; a USB boot on the Spark itself is NOT_RUN" || echo "FAIL usb_boot_qemu"
exit $rc
