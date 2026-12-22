#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Host orchestration only. Every exercised implementation is seeded Omega.
set -euo pipefail
umask 077
ulimit -c 0
cd "$(dirname "$0")/../../.."
root=$PWD
testdir=$root/intelligence/semantic-memory/test
build=$root/build/semantic-memory
out=$(mktemp -d "$build/check.XXXXXXXX")
codec=$build/codec
omgc=$root/seed/out/omgc
export OMEGA_INSPECTOR=${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}
printf "2b996a2f142ce66b74a3db24dfce50fe9047c922f028a19dae220ad8c14bf655  %s\n" "$OMEGA_INSPECTOR" | sha256sum --quiet -c -
store=${EVIDENTIA_STORE:-$HOME/.local/bin/evidentia_store}
kernel=${EVIDENTIA_KERNEL_V2:-$HOME/.local/bin/evidentia_kernel_v2}
printf "f82d0e926b79bbbd3637d01c61d7e3464dbdd94f1900b74b78cfc57448889049  %s\n" "$store" | sha256sum --quiet -c -
printf "a660e71cdff2f96a90afdcac826ab643e9eb45d270e970b9facb5808020f60dc  %s\n" "$kernel" | sha256sum --quiet -c -
echo "Synthetic results in $out"
test "$omgc" -ef seed/out/omc
for unit in codec measure vault collect; do
  timeout 10 "$OMEGA_INSPECTOR" scan "$testdir/../$unit.om" --strict --json >"$out/$unit.unit.scan"
  grep -Fq '"verdict":"CLEAN"' "$out/$unit.unit.scan"
  timeout 10 "$OMEGA_INSPECTOR" scan "$build/$unit.om" --strict --json >"$out/$unit.scan"
  grep -Fq '"verdict":"CLEAN"' "$out/$unit.scan"
done
timeout 10 "$OMEGA_INSPECTOR" scan "$build/ollm.om" --strict --json >"$out/ollm.scan"
grep -Fq '"verdict":"CLEAN"' "$out/ollm.scan"
# These two Forge commands only pack and verify a section. No device is opened.
OMC_BIN=$root/seed/out/omc timeout 25 sh train/forge/build_gb10_runner.sh "$out/forge"
sed '1d' omega-helix/tools/omkc/omkc.om | timeout 15 seed/out/omc >"$out/stock"
chmod 500 "$out/stock"
cd "$out"
reject() {
  local expected=$1 rc=0
  shift
  "$@" >refused || rc=$?
  [[ $rc == "$expected" && ! -s refused ]] || {
    echo "FAIL expected $expected, received $rc from $1" >&2
    exit 1
  }
}
"$codec" pack "$testdir/fit.tsv" >fit.omk
./stock pack "$testdir/fit.tsv" reference.omk
cmp fit.omk reference.omk
"$codec" encode fit.omk "$testdir/held.tsv" >held.omk
for split in fit held; do
  ./stock verify "$testdir/$split.tsv" "$split.omk"
  ./forge forge-pack-strand "$split.omk" "$split.omg"
  ./forge forge-verify-strand "$split.omg" "$split.checked"
  cmp "$split.omk" "$split.checked"
  "$codec" tokens fit.checked "$split.checked" >"$split.u16"
  "$codec" unpack "$split.checked" >"$split.tsv"
  cmp "$testdir/$split.tsv" "$split.tsv"
done
cp held.omg tampered.omg
printf '\377' | dd of=tampered.omg bs=1 seek=0 conv=notrunc status=none
reject 61 ./forge forge-verify-strand tampered.omg never-written
# Prove that token 256 has a specific meaning, even across equal-sized tables.
printf 'ABABABAB' >one
printf 'CDCDCDCD' >two
printf 'ABZ' >three
"$codec" pack one >one.omk
"$codec" pack two >two.omk
"$codec" encode one.omk three >three.omk
printf '\000\001Z\000' >expected.u16
"$codec" tokens one.omk three.omk | cmp - expected.u16
reject 61 "$codec" tokens two.omk three.omk
head -c -1 one.omk >bad
reject 61 "$codec" unpack bad
cat one.omk one.omk >bad
reject 61 "$codec" unpack bad
cp one.omk bad
printf '\000\001' | dd of=bad bs=1 seek=16 conv=notrunc status=none
reject 61 "$codec" unpack bad
cp three.omk bad
printf '\360' | dd of=bad bs=1 seek=$(($(wc -c <bad)-1)) conv=notrunc status=none
reject 61 "$codec" unpack bad
head -c 786433 /dev/zero >big
reject 61 "$codec" pack big
reject 61 "$codec" encode one.omk big
# Trusted directory layout, crossing a full shard into the next one.
mkdir -p omk/case-1
head -c 786432 big >full
"$codec" pack full >omk/case-1/00000.omk
cp three.omk omk/case-1/00001.omk
printf '%-24s%010d%010d\n' case-1 786431 4 '../' 0 1 >locations
printf '\000ABZ' >expected
"$codec" trace 1 | cmp - expected
reject 61 "$codec" trace 2
reject 70 "$codec" trace 3
reject 2 "$codec" trace 0
echo 'PASS OMK01, frozen token IDs, Forge integrity and cross-shard retrieval'
# Each synthetic catalog has explicit IDs, groups, offsets and byte sources.
add_fixture() {
  local n digest
  n=$(wc -c <"$4")
  digest=$(sha256sum <"$4" | cut -c1-64)
  printf '%s\t%d\t%d\t%s\t%s\tfixture-%s\n' "$2" "$3" "$n" "$digest" "$digest" "$1" >>catalog.tsv
  printf '%-24s%010d%010d\n' "$2" "$3" "$n" >>locations
}
. "$testdir/vault.sh"
. "$testdir/collect.sh"
. "$testdir/train.sh"
. "$testdir/proof.sh"

"$omgc" --memory --emit-om 0 16 8 <fit.tsv >rows.om
"$omgc" --pack-native rows.om >rows.omg
"$omgc" --native rows.omg >rows
chmod 500 rows
# Every row in order, then a repeated non-sequential query and invalid inputs.
printf '%b' '\000'{0..7}'\0\0\0\0\0\0\0' '\00'{10..17}'\0\0\0\0\0\0\0' >ids
./rows <ids >recalled
cmp recalled fit.tsv
printf '\017\0\0\0\0\0\0\0\000\0\0\0\0\0\0\0\017\0\0\0\0\0\0\0' >query
{ tail -c 8 fit.tsv; head -c 8 fit.tsv; tail -c 8 fit.tsv; } >expected
./rows <query | cmp - expected
printf '\020\0\0\0\0\0\0\0' >invalid
reject 2 ./rows <invalid
reject 2 ./rows <three
echo 'PASS MEMC exact retrieval through OMGC, all IDs, repeated query and invalid IDs'

"$build/measure" <recalled 3<held.tsv 4>graph >result
cmp "$testdir/expected.tsv" result
"$codec" pack graph >graph.omk
./forge forge-pack-strand graph.omk graph.omg
./forge forge-verify-strand graph.omg graph.checked
cmp graph.omk graph.checked
"$codec" unpack graph.checked >graph.restored
cmp graph graph.restored
"$build/measure" replay <recalled 3<held.tsv 4<graph.restored >replayed
cmp result replayed
head -c -1 graph >short
cat graph graph >extra
cp graph changed
printf '\377' | dd of=changed bs=1 seek=1 conv=notrunc status=none
for failure in short extra changed; do
  reject 61 "$build/measure" replay <recalled 3<held.tsv 4<"$failure"
done
reject 2 "$build/measure" replayX <recalled 3<held.tsv 4<graph
reject 2 "$build/measure" replay extra <recalled 3<held.tsv 4<graph
sed '1s/B/A/' held.tsv >overlap
reject 61 "$build/measure" <recalled 3<overlap 4>rejected-graph
sed '1s/addx/junk/' held.tsv >unknown
reject 61 "$build/measure" <recalled 3<unknown 4>rejected-graph
sed 's/B1/B0/g' held.tsv >mutated
"$build/measure" <recalled 3<mutated 4>other-graph >other-result
cmp graph other-graph
if cmp -s result other-result;then exit 1;fi
cat result
echo 'PASS Graph replay and tamper refusal, frozen Arboris tables, Turing costs and protected outcomes'
