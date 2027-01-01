#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/a0/shell.sh TEST_OUT [hand]: boot the kernel that seed/a0/test.sh built in TEST_OUT with one program, shell0.
# With `hand` the keyboard is yours. Without it a script sends the keys and checks the results. Emulated, not hardware.
set -eu
[ -s "${1:-}/kernel.efi" ] || { echo "usage: seed/a0/shell.sh TEST_OUT [hand] (TEST_OUT is made by seed/a0/test.sh)" >&2; exit 2; }
W=$(cd "$1" && pwd); R=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd); cd "$R"; A=seed/a0; bad=0
{ echo om2; for f in om/tls/sha2.om protocol/omnet/om/sha512/sha512.om protocol/omnet/om/ed25519/ed25519.om \
  aienux/crates/aienos-artifact/artifact.om $A/forge.om; do grep -vx om2 $f; done; } > "$W/forge.src"
seed/out/omc < "$W/forge.src" > "$W/forge"; chmod +x "$W/forge"
# The signed file: at most 65536 calls (the format allows no more), 212 bytes of code, 16384 zero bytes to type into.
sh seed/rung0/load0.sh $A/shell0.hex "$W/shell0.bin"; [ "$(wc -c < "$W/shell0.bin")" -eq 212 ]
{ printf 'C\000\000\001\000\324\000\000\000'; cat "$W/shell0.bin"; head -c 16384 /dev/zero; } | "$W/forge" > "$W/shell0.AIEN"
I=$W/shell.img; rm -f "$I"; truncate -s 64M "$I"; mformat -i "$I" -F ::; mmd -i "$I" ::/EFI ::/EFI/BOOT ::/EFI/AIENOS ::/EFI/AIENOS/ARTIFACTS
mcopy -i "$I" "$W/kernel.efi" ::/EFI/BOOT/BOOTAA64.EFI; mcopy -i "$I" "$W/shell0.AIEN" ::/EFI/AIENOS/ARTIFACTS/P00.AIEN
vm() { qemu-system-aarch64 -M virt,gic-version=3,its=on,virtualization=on -cpu max -smp 4 -m 2048 -display none \
  -bios "${A64EFI_CODE:-/usr/share/qemu-efi-aarch64/QEMU_EFI.fd}" -drive if=none,id=d0,format=raw,file="$I" \
  -device virtio-blk-device,drive=d0 -net none -monitor none -no-reboot -serial "$1"; }
if [ "${2:-}" = hand ]; then vm mon:stdio; exit 0; fi
keys() { S=$A/shell0.hex; Z=seed/rung0/seed0.hex
  cat $S; printf '!'; printf '464c457ex'; cat $Z; printf '='                     # 1 seed0, with one word taken back first
  cat $S; printf '!'; cat seed/rung1/hex1.hex; printf '='                        # 2 hex1
  cat $S; printf '!'; sed 's/^d2800149/d2800148/' $Z; printf '='                 # 3 one digit changed
  printf '14000000!'                                                            # 4 endless loop
  printf 'd2a80000 f9400001!'                                                   # 5 reads kernel memory
  printf 'd2800000 8b030044 f8408445 aa050000 eb04005f 54ffffa3 d2800048 d4000001!' # 6 looks for anything left behind
  printf '140!'; printf 'd2800540 d2800048 d4000001!'                           # 7 cut word refused, then a program that ends with 42
  cat $S; printf '!'; cat $S; printf '!'; printf '14000000!'; printf '=='        # 8 9 a third level is refused
  cat $S; printf '='; }                                                         # 0 its own page
rm -f "$W/keys"; mkfifo "$W/keys"; : > "$W/shell.raw"
timeout 100 sh -c 'exec 3<>"$0"; exec cat <&3' "$W/keys" 2>/dev/null | { vm stdio > "$W/shell.raw" 2>/dev/null || true; } & 
n=0; until grep -aq '^PROGRAM 0' "$W/shell.raw"; do sleep 0.2; n=$((n + 1)); [ $n -lt 200 ] || { echo "FAIL no shell"; exit 1; }; done
keys > "$W/keys"
n=0; until grep -aq '^PROGRAMS_DONE' "$W/shell.raw"; do sleep 0.2; n=$((n + 1)); [ $n -lt 350 ] || { echo "FAIL the shell did not end"; break; }; done
pkill -f "$W/keys$" 2>/dev/null || true
tr -d '\r' < "$W/shell.raw" > "$W/shell.log"
awk '/^ENDED level=/{n++; print n, $0; f=1; next} / us=[0-9]+$/&&!f{print 0, $0; f=1; n0=1; next} f&&/^MEMORY /{print (n0?0:n) "m", $2; f=0}' "$W/shell.log" > "$W/ends"
hx() { od -An -v -tx1 "$1" | tr -d ' \n'; }
want() { if grep -q "^$1 .*$2" "$W/ends"; then echo "PASS $1 $3"; else echo "FAIL $1 $3"; bad=1; fi; }
bytes() { if grep -q "^$1m $(hx "$2")" "$W/ends"; then r=same; else r=different; fi
  if [ $r = "$3" ]; then echo "PASS $1 bytes $r: $2"; else echo "FAIL $1 bytes $r: $2"; bad=1; fi; }
want 1 'level=1 exit=0x0000000000000198' 'typed shell builds seed0, 408 bytes'; bytes 1 seed/rung0/seed0.bin same
want 2 'level=1 exit=0x0000000000000308' 'typed shell builds hex1, 776 bytes'; bytes 2 seed/rung1/hex1.bin same
want 3 'level=1 exit=0x0000000000000198' 'one digit changed'; bytes 3 seed/rung0/seed0.bin different
want 4 'level=1 stopped=clock' 'endless loop, and the shell lives on'; want 5 'level=1 fault esr=0x' 'reads kernel memory'
want 6 'level=1 exit=0x0000000000000000' 'finds nothing left by earlier programs'
want 7 'level=1 exit=0x000000000000002a' 'a word cut short is refused, the next program runs'
want 8 'level=2 exit=0x0000000000000000' 'a shell typed into a typed shell'; want 9 'level=1 exit=0x' 'and back out'
want 0 'exit=0x00000000000000d4' 'shell0 types itself, 212 bytes'; bytes 0 "$W/shell0.bin" same
if grep -q 'level=3' "$W/shell.log"; then echo "FAIL a fourth program ran"; bad=1; else echo "PASS no fourth level"; fi
[ $bad -eq 0 ] && echo "SHELL PASS (EMULATED)"; exit $bad
