#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# build.sh -- compile tools/inst/inst.om with the seeded omc. Run from anywhere: sh tools/inst/build.sh
# inst.om follows the seeded SHA-256 core and tools/codebook/codebook.om, composed as tools/codebook/build.sh does.
set -eu
R=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$R"
OMC=${OMC:-seed/out/omc}
B=${B:-build/inst}
SRC=${SRC:-tools/inst/inst.om}
mkdir -p "$B"
{ printf 'om2\n'; grep '^abstract ' tools/codebook/codebook.om; sed '/^fn sha256 /,$d' seed/trace/sha256.om; grep -v '^abstract ' tools/codebook/codebook.om; sed '/^fn batch /,$d' tools/words/words.om; cat "$SRC"; } > "$B/inst.full.om"
"$OMC" < "$B/inst.full.om" > "$B/inst"
chmod +x "$B/inst"
sha256sum "$OMC" "$SRC" tools/codebook/codebook-v2.tsv "$B/inst"
