#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# aienux/visor/compiler.sh TEST_OUT: the Omega compiler runs on Aienux, under Visor, on the kernel in TEST_OUT.
# There it builds the signer, itself and that same kernel, each byte for byte what Linux built. Then six lists that
# must fail. Emulated (QEMU virt), not physical hardware.
set -eu
[ -s "${1:-}/kernel.efi" ] && [ -f "$1/kernel.om" ] || { echo "usage: aienux/visor/compiler.sh TEST_OUT (made by seed/a0/test.sh)" >&2; exit 2; }
W=$(cd "$1" && pwd); R=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd); cd "$R"
V=$W/compiler; rm -rf "$V"; mkdir "$V"; OMC=seed/out/omc
S="om/tls/sha2.om protocol/omnet/om/sha512/sha512.om protocol/omnet/om/ed25519/ed25519.om aienux/crates/aienos-artifact/artifact.om"
h() { sha256sum < "$1" | cut -c1-64; }

# The first compiler and the first signer have to come from somewhere: Linux makes and signs them.
echo 'target aienux' > "$V/tgt"
{ echo om2; for f in $S aienux/visor/sign.om; do grep -vx om2 "$f"; done; } > "$V/sign.om"
"$OMC" < "$V/sign.om" > "$V/sign.linux"; chmod +x "$V/sign.linux"
cat "$V/tgt" "$V/sign.om" | "$OMC" > "$V/sign.un"; "$V/sign.linux" < "$V/sign.un" > "$V/sign.AIEN"
cat "$V/tgt" seed/omc/omc.om | "$OMC" > "$V/omc.un"; "$V/sign.linux" < "$V/omc.un" > "$V/omc.AIEN"
sed 's/^fn main to int$/fn main to intt/' aienux/visor/once.om > "$V/broken.om"
{ head -c 100000 "$V/omc.AIEN"; echo X; tail -c +100003 "$V/omc.AIEN"; } > "$V/changed.AIEN"
cmp -s "$V/omc.AIEN" "$V/changed.AIEN" && { echo "FAIL the changed compiler is not changed"; exit 1; }
[ "$(wc -c < "$V/omc.AIEN")" -eq "$(wc -c < "$V/changed.AIEN")" ]

# list NAME FILE...: starts the list NAME with one `take NAME FINGERPRINT` per NAME=FILE and keeps the files.
list() { n=$1; shift; mkdir "$V/$n"; i=0
  for o in "$@"; do cp "${o#*=}" "$V/$n/O$(printf %02d $i)"; echo "take ${o%%=*} $(h "${o#*=}")"; i=$((i + 1)); done > "$V/$n/LIST"; cat >> "$V/$n/LIST"; }
C="omc=$V/omc.AIEN tgt=$V/tgt sign.om=$V/sign.om"
list self $C "sign=$V/sign.AIEN" omc.om=seed/omc/omc.om "broken=$V/broken.om" "kernel.om=$W/kernel.om" <<X
say the compiler and the signer build the signer
join tgt sign.om > s1
run omc s1 > s2
run sign s2 > sign.new
same sign.new sign
say the compiler refuses a broken program
join tgt broken > b1
fails omc b1
say the compiler builds itself
join tgt omc.om > c1
run omc c1 > c2
run sign.new c2 > omc.new
same omc.new omc
say the compiler it built builds this kernel
run omc.new kernel.om > kernel
is kernel $(h "$W/kernel.efi")
X
list broken $C "broken=$V/broken.om" <<X
join tgt broken > b1
run omc b1 > b2
X
list notfail $C <<X
join tgt sign.om > s1
fails omc s1
X
list changed "omc=$V/changed.AIEN" "tgt=$V/tgt" "sign.om=$V/sign.om" <<X
join tgt sign.om > s1
run omc s1 > s2
X
list other $C "sign=$V/sign.AIEN" once.om=aienux/visor/once.om <<X
join tgt once.om > s1
run omc s1 > s2
run sign s2 > s3
same s3 sign
X
list joinname $C <<X
join tgt nothing > s1
X
list joindup $C <<X
join tgt sign.om > tgt
X

boot() { I=$V/$1.img; truncate -s 128M "$I"; mformat -i "$I" -F ::; mmd -i "$I" ::/EFI ::/EFI/BOOT ::/EFI/VISOR
  mcopy -i "$I" "$W/kernel.efi" ::/EFI/BOOT/BOOTAA64.EFI; mcopy -i "$I" "$V/$1"/* ::/EFI/VISOR/
  timeout 300 qemu-system-aarch64 -M virt,gic-version=3,its=on,virtualization=on -cpu max -smp 4 -m 2048 -display none \
    -bios "${A64EFI_CODE:-/usr/share/qemu-efi-aarch64/QEMU_EFI.fd}" -drive if=none,id=d0,format=raw,file="$I" \
    -device virtio-blk-device,drive=d0 -net none -serial file:"$V/$1.raw" -monitor none -no-reboot </dev/null >/dev/null 2>&1 || true
  tr -d '\r' < "$V/$1.raw" > "$V/$1.log"; rm -f "$I"; }
for n in self broken notfail changed other joinname joindup; do boot $n & done; wait
bad=0
want() { if grep -Fq "$2" "$V/$1.log" && ! grep -Eq "$3" "$V/$1.log"; then echo "PASS $1: $4"
  else echo "FAIL $1: $4"; grep -A3 -E '^VISOR|PANIC' "$V/$1.log" || true; bad=1; fi; }
want self 'VISOR PASS steps=' 'VISOR FAIL|PANIC' 'the compiler builds the signer, itself and this kernel, byte for byte'
want broken 'VISOR FAIL line 6: the program gave an error' 'VISOR PASS|PANIC' 'a compile error ends the list'
want notfail 'VISOR FAIL line 5: the program ran to its end, but had to fail' 'VISOR PASS|PANIC' 'a good compile is not a failure'
want changed "VISOR FAIL line 5: the program's signature or form was refused" 'VISOR PASS|PANIC' 'a compiler with one changed place is refused'
want other 'VISOR FAIL line 9: the fingerprints are not as required' 'VISOR PASS|PANIC' 'another program is not the signer'
want joinname 'VISOR FAIL line 4: no such name' 'VISOR PASS|PANIC' 'join of an unknown name'
want joindup 'VISOR FAIL line 4: that name is already used' 'VISOR PASS|PANIC' 'join onto a used name'
[ $bad -eq 0 ] && echo "VISOR_COMPILER PASS (EMULATED)"; exit $bad
