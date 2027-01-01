#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# aienux/visor/screen.sh CHAIN_OUT: boots two machines with a screen: one runs the list of chain.sh, one has too little
# memory and has to stop with a report. A picture of each screen is compared with the serial line, place by place: a
# letter has light, a space has none, the same letter always looks the same and no two do, save Allen's I and l. CHAIN_OUT is TEST_OUT after chain.sh.
# Emulated (QEMU virt); VISOR_KVM=1 as in chain.sh.
set -eu
[ -s "${1:-}/chain/chain.img" ] || { echo "usage: aienux/visor/screen.sh TEST_OUT (made by seed/a0/test.sh and chain.sh)" >&2; exit 2; }
I=$(cd "$1/chain" && pwd)/chain.img; S=$(cd "$1" && pwd)/screen; rm -rf "$S"; mkdir "$S"; bad=0
if [ "${VISOR_KVM:-0}" = 1 ]; then M="-accel kvm -M virt,gic-version=3,its=on -cpu host"; HOW="THIS PROCESSOR, EMULATED BOARD"
else M="-M virt,gic-version=3,its=on,virtualization=on -cpu max"; HOW=EMULATED; fi
boot() { n=$1; shift; mkfifo "$S/$n.in"
  timeout 180 qemu-system-aarch64 $M "$@" -display none -device ramfb -bios "${A64EFI_CODE:-/usr/share/qemu-efi-aarch64/QEMU_EFI.fd}" \
    -drive if=none,id=d0,format=raw,readonly=on,file="$I" -device virtio-blk-device,drive=d0 -net none \
    -serial file:"$S/$n.raw" -monitor stdio -no-reboot < "$S/$n.in" > "$S/$n.mon" 2>&1 & q=$!
  exec 3> "$S/$n.in"; i=0
  while [ $i -lt 340 ] && ! grep -aq 'then the machine starts again' "$S/$n.raw" 2>/dev/null; do sleep 0.5; i=$((i + 1)); done
  sleep 1; echo "screendump $S/$n.ppm" >&3; sleep 1; echo quit >&3; exec 3>&-; wait $q || true; tr -d '\r' < "$S/$n.raw" > "$S/$n.log"; }
boot list -smp 4 -m 2048 & boot crash -smp 4 -m 256 & wait
# picture NAME: what the serial line says must be on the screen, in cells of 10 by 18 dots.
picture() { set -- "$1" $(head -c 15 "$S/$1.ppm" | tr '\n' ' '); [ "$2" = P6 ] || return 1
  { sed -n '/AIENUX_A64EFI_BOOT_START\|PANIC post-EBS/,$p' "$S/$1.log"; echo; echo END_OF_TEXT; tail -c $(($3 * $4 * 3)) "$S/$1.ppm" | od -An -v -tu1 -w$(($3 * 3)); } |
  awk -v w="$3" -v h="$4" 'BEGIN { cols = int(w / 10); rows = int(h / 18); r = 1 }
    function line(  c) { r = (r + 1) * 18 > h - 18 && r + 2 > rows ? 0 : r + 1; for (c = 0; c < cols; c++) { t[r, c] = " "; t[r + 1, c] = " " } }
    !pic && $0 == "END_OF_TEXT" { pic = 1; next }
    !pic { if (NR > 1) { line(); k = 0 } for (i = 1; i <= length($0); i++) { if (k >= cols) { line(); k = 0 } t[r, k++] = substr($0, i, 1) } next }
    { y = n++; a = int(y / 18); if (a < rows) for (c = 0; c < cols; c++) { s = ""; for (x = 0; x < 10; x++) { v = $((c * 10 + x) * 3 + 1); if (v) lit[a, c] = 1; s = s v "," } cell[a, c] = cell[a, c] s } }
    END { for (a = 0; a < rows; a++) for (c = 0; c < cols; c++) { ch = t[a, c] == "" ? " " : t[a, c]; seen++
        if ((ch != " ") != ((a, c) in lit)) { wrong++; if (wrong < 4) print "line " a " place " c " should be [" ch "]" }
        if (ch != " ") { letters++; if (ch in look && look[ch] != cell[a, c]) { wrong++; if (wrong < 4) print "two looks for " ch } look[ch] = cell[a, c] } }
      for (p in look) for (q in look) if (p < q && p q != "Il" && look[p] == look[q]) { wrong++; print p " and " q " look the same" }
      print "places " seen ", letters " letters + 0 ", wrong " wrong + 0; exit !(letters > 100 && !wrong) }'; }
check() { if grep -Eq "$2" "$S/$1.log" && picture "$1" > "$S/$1.txt"; then echo "PASS $1: $3 ($(tail -1 "$S/$1.txt"))"; else echo "FAIL $1: $3"; tail -4 "$S/$1.txt" || true; bad=1; fi; }
check list 'VISOR PASS steps=' 'the whole run is on the screen as on the serial line'
check crash 'PANIC post-EBS' 'a crash report stays on the screen'
# Control: one letter taken away on the serial side has to be noticed.
sed -i 's/^VISOR PASS/VISOR P SS/' "$S/list.log"; if picture list > /dev/null; then echo 'FAIL a missing letter is not noticed'; bad=1; else echo 'PASS a missing letter is noticed'; fi
[ $bad -eq 0 ] && echo "VISOR_SCREEN PASS ($HOW)"; exit $bad
