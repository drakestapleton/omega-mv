#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/a0/test.sh OUT_DIR: grow asm2 from the 408-byte seed, assemble the doorway, build the Omega kernel,
# boot it in QEMU with the 12 programs in seed/a0/programs and check every result. Emulated, not hardware.
set -eu
[ $# -eq 1 ] || { echo "usage: seed/a0/test.sh OUT_DIR" >&2; exit 2; }
R=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd); mkdir "$1"; W=$(cd "$1" && pwd); cd "$R"; D=aienux/kernel/arm64
[ "$(sha256sum < seed/out/omc | cut -c1-64)" = "$(cut -c1-64 seed/out/omc.sha256)" ] || { echo "FAIL omc digest"; exit 1; }
sh seed/rung0/load0.sh seed/rung0/seed0.hex "$W/seed0"; chmod +x "$W/seed0"
"$W/seed0" < seed/rung1/hex1.hex > "$W/hex1"; chmod +x "$W/hex1"
"$W/hex1" < seed/rung2/asm2.hex1 > "$W/asm2"; chmod +x "$W/asm2"
cat seed/rung2/table.s2 $D/door/door-table.s2 $D/door/door.s | "$W/asm2" > "$W/door.bin"
{ echo 'note SPDX-License-Identifier: MIT'; echo 'note Copyright (c) 2026 Drake Stapleton <drake@aienos.com>'
  echo 'note door_words.om: the words asm2 makes from door/door.s. Zero words are left out.'
  echo 'const DOOR_BYTES ulong 4096'; echo 'fn door_write pa ulong to void'
  od -An -v -tx4 -w4 "$W/door.bin" | awk '{ if ($1!="00000000") printf "x = fwst add pa %d 4 0x%s\n", (NR-1)*4, $1 }'; echo 'end'; } > "$W/door_words.om"
cmp "$W/door_words.om" $D/door_words.om || { echo "FAIL door_words.om is stale"; exit 1; }
{ echo 'target a64efi'; echo om2; for f in seed/a64efi/efirt.om $D/fwops.om $D/uart.om $D/frames.om $D/acpi.om $D/mmu.om \
  $D/gicv3.om $D/smp.om om/tls/sha2.om protocol/omnet/om/sha512/sha512.om protocol/omnet/om/ed25519/ed25519.om \
  aienux/crates/aienos-artifact/artifact.om $D/door_words.om $D/program.om aienux/visor/visor.om aienux/allen/font-data.om aienux/allen/font.om \
  aienux/visor/screen.om $D/efi_boot.om; do case $f in */uart.om) sed 's/^fn \(uart_putc\|panichk\) /fn \1_line /' $f;; */font.om) sed 's/\<at\>/pos/g' $f;; *) grep -vx om2 $f;; esac; done; } > "$W/kernel.om"
seed/out/omc < "$W/kernel.om" > "$W/kernel.efi"
I=$W/disk.img; truncate -s 64M "$I"; mformat -i "$I" -F ::; mmd -i "$I" ::/EFI ::/EFI/BOOT ::/EFI/AIENOS ::/EFI/AIENOS/ARTIFACTS
mcopy -i "$I" "$W/kernel.efi" ::/EFI/BOOT/BOOTAA64.EFI; mcopy -i "$I" seed/a0/programs/P*.AIEN ::/EFI/AIENOS/ARTIFACTS/
rc=0; timeout 100 qemu-system-aarch64 -M virt,gic-version=3,its=on,virtualization=on -cpu max -smp 4 -m 2048 -display none \
  -bios "${A64EFI_CODE:-/usr/share/qemu-efi-aarch64/QEMU_EFI.fd}" -drive if=none,id=d0,format=raw,file="$I" \
  -device virtio-blk-device,drive=d0 -net none -serial file:"$W/serial.log" -monitor none -no-reboot </dev/null >/dev/null 2>&1 || rc=$?
[ $rc -eq 0 ] || { echo "FAIL qemu rc=$rc"; exit 1; }
tr -d '\r' < "$W/serial.log" > "$W/log"; bad=0
want() { if grep -q "^PROGRAM $1 $2" "$W/log"; then echo "PASS P$1 $3"; else echo "FAIL P$1 $3"; bad=1; fi; }
bytes() { h=$(od -An -v -tx1 "$2" | tr -d ' \n'); if awk -v p="PROGRAM $1 " 'f{print;exit} index($0,p)==1{f=1}' "$W/log" | grep -q "^MEMORY $h"; then r=same; else r=different; fi
  if [ $r = "$3" ]; then echo "PASS P$1 bytes $r: $2"; else echo "FAIL P$1 bytes $r: $2"; bad=1; fi; }
want 0 'exit=0x00000000000001c0' 'seedA0 rebuilds itself'
want 1 'exit=0xbabcd7385315b8fa' 'seedA0 builds seed0'; bytes 1 seed/rung0/seed0.bin same
want 2 'exit=0x85fd78cd75eee239' 'seedA0 builds hex1'; bytes 2 seed/rung1/hex1.bin same
want 3 'exit=0xbabcd7385315b8ea' 'one digit changed'; bytes 3 seed/rung0/seed0.bin different
want 4 'refused=18' 'changed signature'; want 5 'refused=18' 'changed code'
want 6 'stopped=clock' 'endless loop'; want 7 'fault esr=0x000000009200000f' 'reads kernel memory'
want 8 'fault esr=0x000000009200004f' 'writes its own code'; want 9 'fault esr=0x0000000002000000' 'privileged instruction'
want 10 'bad_call=0x0000000000000040' 'Linux write call'; want 11 'fault esr=0x000000001fe00000' 'floating point, not offered'
grep -q '^PROGRAMS_DONE count=12' "$W/log" || { echo "FAIL not all programs ran"; bad=1; }
[ $bad -eq 0 ] && echo "SEED_A0 PASS (EMULATED)"; exit $bad
