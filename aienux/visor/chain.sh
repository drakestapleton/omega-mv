#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# aienux/visor/chain.sh TEST_OUT: one Visor list goes from the 448-byte seed to the Omega compiler, the signer, this
# kernel and the very disk it started from, on the kernel in TEST_OUT. Then lists that must fail.
# Linux makes the same programs by another way (the 408-byte seed's ladder and check.awk) and gives the fingerprints.
# disk.om makes every disk here. Emulated (QEMU virt), not physical hardware. VISOR_KVM=1 runs it on this machine's own
# processor, where that is an arm64 one; the board around it is still QEMU's.
set -eu
[ -s "${1:-}/kernel.efi" ] && [ -f "$1/kernel.om" ] || { echo "usage: aienux/visor/chain.sh TEST_OUT (made by seed/a0/test.sh)" >&2; exit 2; }
W=$(cd "$1" && pwd); R=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd); cd "$R"
V=$W/chain; rm -rf "$V"; mkdir "$V"; OMC=seed/out/omc; C=aienux/visor/chain
h() { sha256sum < "$1" | cut -c1-64; }
ed() { awk -f $C/check.awk "$C/$1" "$2" > "$3"; }
same() { cmp "$1" "$2" || { echo "FAIL Linux side: $3"; exit 1; }; }

# The Linux side. $W/hex1 and $W/asm2 come from seed0 (seed/a0/test.sh).
cat seed/rung2/table.s2 seed/rung3/table3.s2 seed/rung4/table4.s2 > "$V/tables"
sh seed/rung0/load0.sh $C/editA0.hex "$V/editA0"
ed hexA1.edit seed/rung1/hex1.hex "$V/hexA1.hex"; sh seed/rung0/load0.sh "$V/hexA1.hex" "$V/hexA1"
ed asmA2.edit seed/rung2/asm2.hex1 "$V/asmA2.hex1"; "$W/hex1" < "$V/asmA2.hex1" > "$V/asmA2"
ed om4-out.edit seed/rung4/om4.s "$V/om4x.s"; cat "$V/tables" "$V/om4x.s" | "$W/asm2" > "$V/om4x"; chmod +x "$V/om4x"
ed om4-in.edit "$V/om4x.s" "$V/omA4.s"; cat "$V/tables" "$V/omA4.s" | "$W/asm2" > "$V/omA4"
"$V/om4x" < seed/omc/omc.om > "$V/core"
echo 'target aienux' > "$V/tgt"
S="om/tls/sha2.om protocol/omnet/om/sha512/sha512.om protocol/omnet/om/ed25519/ed25519.om aienux/crates/aienos-artifact/artifact.om"
{ echo om2; for f in $S aienux/visor/sign.om; do grep -vx om2 "$f"; done; } > "$V/sign.om"
"$OMC" < "$V/sign.om" > "$V/sign.linux"; chmod +x "$V/sign.linux"
cat "$V/tgt" "$V/sign.om" | "$OMC" > "$V/sign.un"; "$V/sign.linux" < "$V/sign.un" > "$V/sign"
cat "$V/tgt" aienux/visor/disk.om | "$OMC" > "$V/mkdisk.un"; "$V/sign.linux" < "$V/mkdisk.un" > "$V/mkdisk"
"$OMC" < aienux/visor/disk.om > "$V/mkdisk.linux"; chmod +x "$V/mkdisk.linux"
cat "$V/tgt" seed/omc/omc.om | "$OMC" > "$V/omc.un"; "$V/sign.linux" < "$V/omc.un" > "$V/omc"
# om4-out.edit carries the compiler's shared routines (omc.om aie_run) as words: 416 bytes at 240.
for f in core omc.un; do tail -c +241 "$V/$f" | head -c 416 > "$V/$f.run"; done; same "$V/core.run" "$V/omc.un.run" "the shared routines in om4-out.edit are stale"
# Controls: a changed digit in a page, a source with an error, one without fn main, a text without rules.
sed 's/^d4000001  # \[64\].*/d4000021/' $C/editA0.hex > "$V/changed.hex"; cmp -s $C/editA0.hex "$V/changed.hex" && { echo "FAIL the changed page is not changed"; exit 1; }
sed 's/^+  at x9 0x550$/+  at x9 0x560/' $C/om4-in.edit > "$V/changed.edit"; cmp -s $C/om4-in.edit "$V/changed.edit" && { echo "FAIL the changed rules are not changed"; exit 1; }
printf 'fn main to int\nret nothing\nend\n' > "$V/broken.om"
printf 'fn one to int\nret 1\nend\n' > "$V/nomain.om"
printf '  nosuch x0 x1\n' > "$V/broken.s"

# list NAME FILE...: starts the list NAME with one `take NAME FINGERPRINT` per NAME=FILE and keeps the files.
list() { n=$1; shift; mkdir "$V/$n.d"; i=0
  for o in "$@"; do cp "${o#*=}" "$V/$n.d/O$(printf %02d $i)"; echo "take ${o%%=*} $(h "${o#*=}")"; i=$((i + 1)); done > "$V/$n.d/LIST"; cat >> "$V/$n.d/LIST"; }
E="seedA0=seed/a0/programs/P02.AIEN edit.hex=$C/editA0.hex"
E1="run seedA0 edit.hex > edit work 1024 bytes $(wc -c < "$V/editA0")"
T1="trust edit $(h "$V/editA0")"
H="$E hexA1.edit=$C/hexA1.edit hex1.hex=seed/rung1/hex1.hex asmA2.edit=$C/asmA2.edit asm2.hex1=seed/rung2/asm2.hex1"
A="om4-out=$C/om4-out.edit om4.s=seed/rung4/om4.s tables=$V/tables"
TOASM="say the seed builds the editor
$E1
$T1
say hex1 for Aienux
join hexA1.edit hex1.hex > h1
run edit h1 > hexA1.hex
run seedA0 hexA1.hex > hexA1 work 1024 bytes $(wc -c < "$V/hexA1")
trust hexA1 $(h "$V/hexA1")
say asm2 for Aienux
join asmA2.edit asm2.hex1 > a1
run edit a1 > asmA2.hex1
run hexA1 asmA2.hex1 > asmA2
trust asmA2 $(h "$V/asmA2")"
TOOM4="$TOASM
say om4 for Aienux
join om4-out om4.s > m1
run edit m1 > om4x.s
join om4-in om4x.s > m2
run edit m2 > omA4.s
join tables omA4.s > m3
run asmA2 m3 > omA4
trust omA4 $(h "$V/omA4")"
list chain $H $A om4-in=$C/om4-in.edit omc.om=seed/omc/omc.om "tgt=$V/tgt" "sign.om=$V/sign.om" "kernel.om=$W/kernel.om" disk.om=aienux/visor/disk.om <<X2
$TOOM4
say om4 builds the compiler
run omA4 omc.om > core
trust core $(h "$V/core")
say the compiler builds the signer, which signs itself
join tgt sign.om > s1
run core s1 > s2
trust s2 $(h "$V/sign.un")
run s2 s2 > sign
is sign $(h "$V/sign")
say the compiler builds itself, signed
join tgt omc.om > c1
run core c1 > c2
run sign c2 > omc
is omc $(h "$V/omc")
say the signed compiler builds itself again, and this kernel
run omc c1 > c3
same c3 c2
run omc kernel.om > kernel
is kernel $(h "$W/kernel.efi")
say and the disk this machine started from
join tgt disk.om > d1
run omc d1 > d2
run sign d2 > mkdisk
is mkdisk $(h "$V/mkdisk")
self list
pack kernel list seedA0 edit.hex hexA1.edit hex1.hex asmA2.edit asm2.hex1 om4-out om4.s tables om4-in > d3
pack omc.om tgt sign.om kernel.om disk.om > d4
join d3 d4 > d5
run mkdisk d5 > disk
X2
list nosig $E "tiny=aienux/visor/tiny" <<X2
$E1
run edit tiny > x
X2
list wrongtrust $E <<X2
$E1
trust edit $(h "$V/hexA1")
X2
list nottrusted $E "changed.hex=$V/changed.hex" "tiny=aienux/visor/tiny" <<X2
$E1
$T1
run seedA0 changed.hex > other work 1024 bytes $(wc -c < "$V/editA0")
run other tiny > x
X2
list notprogram "tiny=aienux/visor/tiny" <<X2
trust tiny $(h aienux/visor/tiny)
run tiny tiny > x
X2
list shorttrust $E <<X2
$E1
trust edit
X2
list norules $E "tiny=aienux/visor/tiny" <<X2
$E1
$T1
fails edit tiny
run edit tiny > x
X2
list badrules $H $A "om4-in=$V/changed.edit" <<X2
$TOOM4
X2
list badasm $H "broken.s=$V/broken.s" <<X2
$TOASM
run asmA2 broken.s > x
X2
list badom4 $H $A om4-in=$C/om4-in.edit "broken=$V/broken.om" "nomain=$V/nomain.om" <<X2
$TOOM4
fails omA4 nomain
run omA4 broken > x
X2
list badself "tiny=aienux/visor/tiny" <<X2
self tiny
X2
list nopack "tiny=aienux/visor/tiny" <<X2
self list
pack list nosuch tiny > p
X2
list nokernel "mkdisk=$V/mkdisk" "tiny=aienux/visor/tiny" <<X2
self list
pack list tiny > p1
fails mkdisk p1
join list tiny > p2
run mkdisk p2 > x
X2

# disk.om on Linux makes the disk, from the kernel, the list and the objects in order.
pack() { for o in "$@"; do echo $(($(wc -c < "$o"))); cat "$o"; done; }
if [ "${VISOR_KVM:-0}" = 1 ]; then M="-accel kvm -M virt,gic-version=3,its=on -cpu host"; HOW="THIS PROCESSOR, EMULATED BOARD"
else M="-M virt,gic-version=3,its=on,virtualization=on -cpu max"; HOW=EMULATED; fi
boot() { I=$V/$1.img; pack "$W/kernel.efi" "$V/$1.d/LIST" "$V/$1.d"/O* | "$V/mkdisk.linux" > "$I"
  timeout 600 qemu-system-aarch64 $M -smp 4 -m 2048 -display none \
    -bios "${A64EFI_CODE:-/usr/share/qemu-efi-aarch64/QEMU_EFI.fd}" -drive if=none,id=d0,format=raw,readonly=on,file="$I" \
    -device virtio-blk-device,drive=d0 -net none -serial file:"$V/$1.raw" -monitor none -no-reboot </dev/null >/dev/null 2>&1 || true
  tr -d '\r' < "$V/$1.raw" > "$V/$1.log"; }
for n in ${CHAIN_ONLY:-chain nosig wrongtrust nottrusted notprogram shorttrust norules badrules badasm badom4 badself nopack nokernel}; do boot $n & done; wait
bad=0
line() { grep -nFx -- "$2" "$V/$1.d/LIST" | tail -1 | cut -d: -f1; }
want() { if grep -Fq "$2" "$V/$1.log" && ! grep -Eq "$3" "$V/$1.log"; then echo "PASS $1: $4"
  else echo "FAIL $1: $4"; grep -B3 -A3 -E '^VISOR|PANIC' "$V/$1.log" || true; bad=1; fi; }
F='VISOR PASS|PANIC'; no="the program's signature or form was refused"
want chain 'VISOR PASS steps=' 'VISOR FAIL|PANIC' 'from the 448-byte seed to the compiler, the signer and this kernel, each byte for byte'
want chain "  made disk $(h "$V/chain.img")" 'VISOR FAIL|PANIC' 'the list makes the disk it started from, byte for byte'
want nosig "VISOR FAIL line $(line nosig 'run edit tiny > x'): $no" "$F" 'a program without a signature is refused unless it is trusted'
want wrongtrust "VISOR FAIL line 4: the fingerprints are not as required" "$F" 'trust needs the right fingerprint'
want nottrusted "VISOR FAIL line $(line nottrusted 'run other tiny > x'): $no" "$F" 'trust in one program does not cover a changed one'
want notprogram "VISOR FAIL line 3: $no" "$F" 'trust does not turn other bytes into a program'
want shorttrust 'VISOR FAIL line 4: no such step' "$F" 'trust without a fingerprint'
want norules "VISOR FAIL line $(line norules 'run edit tiny > x'): the program gave an error" "$F" 'the editor refuses a text without rules'
want badrules "VISOR FAIL line $(line badrules "trust omA4 $(h "$V/omA4")"): the fingerprints are not as required" "$F" 'one changed rule is caught'
want badasm "VISOR FAIL line $(line badasm 'run asmA2 broken.s > x'): the program gave an error" "$F" 'asm2 refuses an unknown instruction'
want badasm 'asm2: line 1: error 3' "$F" 'asm2 says where'
want badom4 "VISOR FAIL line $(line badom4 'run omA4 broken > x'): the program gave an error" "$F" 'om4 refuses an unknown name'
want badom4 'om4: line 2: error 3' "$F" 'om4 says where'
want badom4 'gave an error, as required: 9' "$F" 'om4 refuses a source without fn main'
want badself "VISOR FAIL line $(line badself 'self tiny'): that name is already used" "$F" 'the list cannot take a name in use'
want nopack "VISOR FAIL line $(line nopack 'pack list nosuch tiny > p'): no such name" "$F" 'pack refuses an unknown name'
want nokernel "VISOR FAIL line $(line nokernel 'run mkdisk p2 > x'): the program gave an error" "$F" 'the disk maker refuses an input that is not packed'
want nokernel 'gave an error, as required: 3' "$F" 'the disk maker refuses a disk that does not start with a kernel'
[ $bad -eq 0 ] && echo "VISOR_CHAIN PASS ($HOW)"; exit $bad
