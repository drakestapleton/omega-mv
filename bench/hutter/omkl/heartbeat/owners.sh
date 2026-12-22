#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Build-only adapters. All installed binaries are read-only inputs.
set -euo pipefail
export LC_ALL=C
here=$(cd "$(dirname "$0")" && pwd)
repo=$(realpath "${OMEGA_REPO:-$here/../../../..}")
omc=$(realpath "${OMC:-$HOME/.local/bin/omc}")
simd=$(realpath "${OMC_SIMD:-$repo/seed/out/omc}")
cortex=${CORTEX_ROOT:-"$HOME/workspace/cortex"}
helix=${HELIX_ROOT:-"$HOME/workspace/omega-helix"}
immortal=${IMMORTAL_ROOT:-"$HOME/workspace/omega-immortal"}
out=$(realpath -m "${OUT_DIR:?set OUT_DIR to a new directory}")
mkdir "$out"
cd "$out"
check() {
  test "$(sha256sum "$1" | cut -d' ' -f1)" = "$2" || {
    echo "Wrong pin $1" >&2
    exit 2
  }
}
check "$omc" 7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7
check "$simd" 1ab34108e7a96436cabbf530e3201349681534dafbeb2e8c68937d44e1221782
check "$cortex/om/uni_fts.om" c75ea029f9dfcb065937f3121fe10e85d44753e3c18ab1ce7418429771271589
check "$cortex/om/flog.om" 0d680f39e3aa151bd3a33c9ad77ca44d8f7bc508251c3830be3332245d63cf2b
check "$cortex/om/fts.om" 557872578721ff9b60f0af114a70fae1031bf8812be36c54697a4479caa8f307
check "$repo/seed/ng/verify/egp3_checker.om" 6ab051ce0f85979699bcb4a531098aae9a9b4abba87080df74765f34abd506af
check "$repo/seed/ng/verify/gate_egp3.om" ec35d28a9822aacede2c8f3ae64f5e9e5a0cc83dcc0cf2915d70a39f9f97b0de
timeout 10 sh "$repo/seed/rung0/load0.sh" "$repo/seed/rung0/seed0.hex" root408
cmp root408 "$repo/seed/rung0/seed0.bin"
test "$(wc -c <root408)" = 408
check root408 aca00cf3677236809f0f223437398c6bb429e4c65f13d58762bcf96d13799474
cp "$HOME/.local/bin/evidentia_store" store
cp "$HOME/.local/bin/evidentia_kernel_v2" kernel
cp "$immortal/build/crumb_ledger" ledger
check store f82d0e926b79bbbd3637d01c61d7e3464dbdd94f1900b74b78cfc57448889049
check kernel a660e71cdff2f96a90afdcac826ab643e9eb45d270e970b9facb5808020f60dc
check ledger 9f14ed1a100b766c69122e66f9b35db5b2b615d38b54a171f51902819ad2683d
cat "$repo/seed/ng/verify/"{egp3_checker,gate_egp3}.om >egv.unit.om
timeout 20 "$omc" <egv.unit.om >egv
check egv 801d5188cc6c60323eb564427c69523d2fdb7ae807e864cc29136b56744b42dc
{ cat "$here/common.om" "$cortex"/om/{uni_fts,flog,fts}.om
  sed 1d "$here/cortex.om"
} >cindex.unit.om
timeout 20 "$omc" <cindex.unit.om >cindex
OUT="$out/engine" OMC="$simd" TARGET=aarch64 timeout 45 sh "$helix/scripts/build.sh"
check engine/ollm.om 0deb5dfbb05f837ec02409575c5f4b02629f71e849abdf8ad5f31a08fc9b441a
cp engine/ollm ollm
check ollm 8d519915802f5107f8fef1e800e097f422f8bd2d909e447cca3cecafe7274294
{ sed 's/^fn main to int$/fn hbLegacyCli to int/' engine/ollm.om
  sed 1d "$here/helix-read.om"
} >hscore.unit.om
timeout 30 "$simd" <hscore.unit.om >hscore
chmod +x egv cindex hscore
./egv
OMC="$omc" OUT_DIR=. bash "$here/../build.sh" omkl omkm omkt omcheck turing_score
OMC="$omc" OUT_DIR=. bash "$here/build.sh"
cp "$here/base.evp" "$here/PROFILE.md" .
cp "$here/"*.sh .
sha256sum "$omc" "$simd" "$here/"*.om "$here/"*.evp "$here/"*.sh >source.sha256
sha256sum *.unit.om *.build.om *.sh PROFILE.md base.evp root408 egv store kernel ledger \
  ollm cindex hscore omkl omkm omkt omcheck turing_score \
  world solve refactor referee render proof judge >fixed.sha256
sha256sum -c --quiet fixed.sha256
sha256sum fixed.sha256
