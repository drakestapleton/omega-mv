#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# AIEN Crucible Milestone C1 self-verification gate:
# Verifies golden bit-exact vectors (4096, 65536, 262144) + 7/7 single-bit / overflow-bypass negative controls.
set -eu
D="$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
OMC="${1:-$HOME/.local/bin/omc}"
OS="$(uname -s)"
HDR=""
if [ "$OS" = "Darwin" ]; then
  HDR="target a64macos"
fi
T="$(mktemp -d "${TMPDIR:-/tmp}/aien-crucible-gate.XXXXXX")"
trap 'rm -rf "$T"' EXIT INT TERM

compile_om() {
  src="$1"
  out="$2"
  { [ -n "$HDR" ] && printf '%s\n' "$HDR"; cat "$src"; } | "$OMC" > "$out"
  chmod 755 "$out"
}

compile_om "$D/omega/crucible.om" "$T/crucible"

for n in 4096 65536 262144; do
  got="$("$T/crucible" "$n")"
  want="$(cat "$D/expect/$n.txt")"
  if [ "$got" != "$want" ]; then
    echo "FAIL golden n=$n: got=[$got] want=[$want]" >&2
    exit 1
  fi
  echo "PASS golden n=$n (EXACT)"
done

want4="$(cat "$D/expect/4096.txt")"

run_mutant() {
  name="$1"
  from="$2"
  to="$3"
  perl -0777 -pe "s/\Q$from\E/$to/ or die 'mutant pattern not found'" "$D/omega/crucible.om" > "$T/$name.om"
  compile_om "$T/$name.om" "$T/$name.bin"
  got="$("$T/$name.bin" 4096 2>&1 || true)"
  if [ "$got" = "$want4" ]; then
    echo "FAIL mutant $name survived!" >&2
    exit 1
  fi
  echo "PASS mutant $name caught (root/faults altered -> DISQUALIFIED)"
}

# 7 fail-closed negative controls (one per stage + Stage 2 overflow wrap bypass):
run_mutant "neg_s1_bitflip"   "mul flg 90 255"                          "mul flg 91 255"
run_mutant "neg_s2_ovf_wrap"  "if gt hdr_off sub max_u64 hdr_len"       "if eq hdr_off 0"
run_mutant "neg_s3_myers"     "ph = or shl ph 1 1"                      "ph = or shl ph 1 0"
run_mutant "neg_s4_mxfp4"     "put e2m1 7 24"                           "put e2m1 7 23"
run_mutant "neg_s5_graph"     "clen = add clen 1"                       "clen = add clen 2"
run_mutant "neg_s6_vm16"      "r0 = add add r0 r1 im"                   "r0 = add add r0 r1 add im 1"
run_mutant "neg_s6_sha256"    "put sh_k 0 0x428a2f98"                   "put sh_k 0 0x428a2f99"

echo "AIEN_CRUCIBLE_C1_GATE PASS golden=3/3 mutants=7/7"
