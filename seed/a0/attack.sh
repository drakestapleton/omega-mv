#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/a0/attack.sh TEST_OUT: attack the kernel that seed/a0/test.sh built in TEST_OUT. Emulated, not hardware.
# 1. Flip every bit of the signed seedA0 file, one at a time, and ask the kernel's own checker. All must be refused.
# 2. Boot with 24 hostile signed programs. After each one seedA0 must still build the 408-byte seed exactly.
set -eu
[ -s "${1:-}/kernel.efi" ] || { echo "usage: seed/a0/attack.sh TEST_OUT (made by seed/a0/test.sh)" >&2; exit 2; }
W=$(cd "$1" && pwd); R=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd); cd "$R"; bad=0
{ echo om2; for f in om/tls/sha2.om protocol/omnet/om/sha512/sha512.om protocol/omnet/om/ed25519/ed25519.om \
  aienux/crates/aienos-artifact/artifact.om seed/a0/forge.om; do grep -vx om2 $f; done; } > "$W/forge.src"
seed/out/omc < "$W/forge.src" > "$W/forge"; chmod +x "$W/forge"
G=seed/a0/programs/P00.AIEN; bits=$(($(wc -c < $G) * 8))
le() { printf "$(printf '\\%03o\\%03o\\%03o\\%03o' $(($1 & 255)) $(($1 >> 8 & 255)) $(($1 >> 16 & 255)) $(($1 >> 24 & 255)))"; }
k=0; while [ $k -lt 8 ]; do { printf S; le $((bits * k / 8)); le $((bits * (k + 1) / 8)); cat $G; } > "$W/s$k"; "$W/forge" < "$W/s$k" > "$W/r$k" & k=$((k + 1)); done; wait
got=$(cat "$W"/r[0-7] | awk '/refused/{r+=$2;a+=$4}END{print r+0,a+0}')
if [ "$got" = "$bits 0" ]; then echo "PASS $bits one-bit changes: all refused"; else echo "FAIL one-bit changes: refused, accepted = $got of $bits"; bad=1; fi
h=$(od -An -v -tx1 seed/rung0/seed0.bin | tr -d ' \n')
boot() { I=$W/a$1.img; rm -f "$I"; truncate -s 64M "$I"; mformat -i "$I" -F ::; mmd -i "$I" ::/EFI ::/EFI/BOOT ::/EFI/AIENOS ::/EFI/AIENOS/ARTIFACTS
  mcopy -i "$I" "$W/kernel.efi" ::/EFI/BOOT/BOOTAA64.EFI; i=0
  while [ $i -lt 6 ]; do mcopy -i "$I" seed/a0/attacks/A$(printf %02d $(($1 * 6 + i))).AIEN ::/EFI/AIENOS/ARTIFACTS/P$(printf %02d $((i * 2))).AIEN
    mcopy -i "$I" seed/a0/programs/P01.AIEN ::/EFI/AIENOS/ARTIFACTS/P$(printf %02d $((i * 2 + 1))).AIEN; i=$((i + 1)); done
  timeout 110 qemu-system-aarch64 -M virt,gic-version=3,its=on,virtualization=on -cpu max -smp 4 -m 2048 -display none \
    -bios "${A64EFI_CODE:-/usr/share/qemu-efi-aarch64/QEMU_EFI.fd}" -drive if=none,id=d0,format=raw,file="$I" \
    -device virtio-blk-device,drive=d0 -net none -serial file:"$W/a$1.raw" -monitor none -no-reboot </dev/null >/dev/null 2>&1 || true
  tr -d '\r' < "$W/a$1.raw" > "$W/a$1.log"; }
for g in 0 1 2 3; do boot $g & done; wait
while read -r n name; do d=${n#A}; d=${d#0}; g=$((d / 6)); s=$((d % 6 * 2)); want=' fault '; [ $n = A12 ] && want=' exit=0xffffffffffffffff'
  if grep "^PROGRAM $s " "$W/a$g.log" | grep -q "$want" && awk -v p="PROGRAM $((s + 1)) " 'f{print;exit} index($0,p)==1{f=1}' "$W/a$g.log" | grep -q "^MEMORY $h"
  then echo "PASS $n $name"; else echo "FAIL $n $name"; bad=1; fi; done < seed/a0/attacks/NAMES
[ $bad -eq 0 ] && echo "ATTACK PASS (EMULATED)"; exit $bad
