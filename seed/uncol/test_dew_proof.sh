#!/bin/sh
# SPDX-License-Identifier: MIT
set -eu
# Run at the root of the patched checkout with an absolute OMC path.
out=$(mktemp -d "${TMPDIR:-/tmp}/dew-proof.XXXXXX")
trap 'rm -rf "$out"' EXIT
"$OMC" --target x86linux --out "$out/store" < proofs/evidentia/src/evidentia_store.om
"$OMC" --target x86linux --out "$out/kernel" < proofs/evidentia/src/evidentia_kernel_v2.om
src=seed/uncol/proofs/dew_frames.evp
"$out/store" author "$src" "$out/good"
"$out/kernel" --verify-v2 "$out/good" --no-axioms
sed 's/(unwind (Dew.pop top))/(unwind top)/' "$src" > "$out/broken.evp"
"$out/store" author "$out/broken.evp" "$out/broken"
rc=0
"$out/kernel" --verify-v2 "$out/broken" --no-axioms || rc=$?
test "$rc" -eq 76
