#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# aienux/visor/disk.sh OUT_DIR: disk.om makes Visor starting disks; fsck.vfat, sfdisk and mtools, which had no part in
# making them, read them back. Then inputs it must refuse, and a changed disk.om that must be caught. Linux only, no boot:
# chain.sh boots these disks.
set -eu
[ $# -eq 1 ] || { echo "usage: aienux/visor/disk.sh OUT_DIR" >&2; exit 2; }
R=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd); mkdir "$1"; W=$(cd "$1" && pwd); cd "$R"
seed/out/omc < aienux/visor/disk.om > "$W/mkdisk"; chmod +x "$W/mkdisk"
ok() { echo "PASS $1"; }; no() { echo "FAIL $1" | tee -a "$W/failed"; }
pack() { for o in "$@"; do echo $(($(wc -c < "$o"))); cat "$o"; done; }
some() { head -c "$1" seed/omc/omc.om; }
# readback NAME KERNEL LIST OBJECT...: the disk in $W/NAME.img holds these and nothing else.
readback() { n=$1; shift; r=0; p=$W/$n.part
  tail -c +1048577 "$W/$n.img" > "$p"; fsck.vfat -n "$p" > "$W/$n.fsck" 2>&1 || r=1
  sfdisk -J "$W/$n.img" 2>/dev/null | tr -d ' \n' | grep -q "\"start\":2048,\"size\":$(($(wc -c < "$p") / 512)),\"type\":\"ef\"" || r=1
  cp "$1" "$W/want"; mtype -i "$p" ::/EFI/BOOT/BOOTAA64.EFI | cmp -s - "$1" || r=1; shift
  mtype -i "$p" ::/EFI/VISOR/LIST | cmp -s - "$1" || r=1; shift; i=0
  for o in "$@"; do mtype -i "$p" "::/EFI/VISOR/O$(printf %02d $i)" | cmp -s - "$o" || r=1; i=$((i + 1)); done
  [ "$(mdir -b -/ -i "$p" :: | grep -c -v '/$')" -eq $((i + 2)) ] || r=1
  [ $r -eq 0 ] && ok "$n: $i objects read back, no faults found" || no "$n"; }
{ printf MZ; some 5000; } > "$W/k"; some 700 > "$W/list"
for s in 0 1 511 512 513 1023 1024; do some $s > "$W/s$s"; done; some 3000000 > "$W/big"
pack "$W/k" "$W/list" | "$W/mkdisk" > "$W/none.img"; readback none "$W/k" "$W/list"
set -- "$W/s0" "$W/s1" "$W/s511" "$W/s512" "$W/s513" "$W/s1023" "$W/s1024"
pack "$W/k" "$W/list" "$@" | "$W/mkdisk" > "$W/edges.img"; readback edges "$W/k" "$W/list" "$@"
set -- "$@" "$@" "$@" "$@"; set -- "$@" "$W/s1" "$W/s0" "$W/s513" "$W/big"
pack "$W/k" "$W/list" "$@" | "$W/mkdisk" > "$W/full.img"; readback full "$W/k" "$W/list" "$@"
pack "$W/k" "$W/list" "$@" | "$W/mkdisk" | cmp -s - "$W/full.img" && ok 'the same files give the same disk' || no 'the same files give the same disk'
# refuse CODE WHAT: standard input must be refused with this exit code and no output.
refuse() { rc=0; "$W/mkdisk" > "$W/out" || rc=$?; [ $rc -eq "$1" ] && [ ! -s "$W/out" ] && ok "refused: $2" || no "refused: $2 (exit $rc)"; }
refuse 2 'nothing' < /dev/null
pack "$W/k" | refuse 3 'no list'
pack "$W/list" "$W/k" | refuse 3 'the list first'
pack "$W/k" "$W/s0" | refuse 3 'an empty list'
pack "$W/k" "$W/list" "$@" "$W/s1" | refuse 3 '33 objects'
{ pack "$W/k" "$W/list"; echo 10; printf 123456789; } | refuse 3 'a file cut short'
{ pack "$W/k" "$W/list"; echo 1x; echo; } | refuse 3 'a length that is not a number'
{ pack "$W/k" "$W/list"; echo; } | refuse 3 'an empty length'
{ pack "$W/k" "$W/list"; echo 99999999999999999999; } | refuse 3 'a length past any number'
{ pack "$W/k" "$W/list"; printf 5; } | refuse 3 'an input that ends in a length'
some 1000000 > "$W/m"; { for i in 1 2 3 4 5 6 7; do cat "$W/m"; done; some 500000; } > "$W/m7"
pack "$W/k" "$W/list" "$W/m7" | refuse 4 'more than the disk may hold'
{ cat "$W/m7"; cat "$W/m7"; } | refuse 2 'an input over 8 MiB'
# A changed maker: files that do not start a new cluster chain where they should.
sed 's/^put dk_s 4 add c n$/put dk_s 4 add c sub n 1/' aienux/visor/disk.om > "$W/changed.om"
cmp -s aienux/visor/disk.om "$W/changed.om" && no 'the changed maker is not changed'
seed/out/omc < "$W/changed.om" > "$W/mkbad"; chmod +x "$W/mkbad"
pack "$W/k" "$W/list" "$W/s513" | "$W/mkbad" > "$W/changed.img" || true
[ -s "$W/failed" ] && mv "$W/failed" "$W/before"
readback changed "$W/k" "$W/list" "$W/s513" > /dev/null 2>&1
if [ -s "$W/failed" ]; then rm "$W/failed"; ok 'a changed maker is caught'; else no 'a changed maker is caught'; fi
[ -s "$W/before" ] || [ -s "$W/failed" ] && { echo "VISOR_DISK FAIL"; exit 1; }
echo "VISOR_DISK PASS"
