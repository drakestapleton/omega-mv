#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
ARCH=$(uname -m)
W=$(mktemp -d "${TMPDIR:-/tmp}/omega_relgate.XXXXXX")
trap 'rm -rf "$W"' EXIT INT TERM

QEMU="${QEMU:-}"
TARGET_HDR=""
if [ -n "${OMC_BIN:-}" ]; then
  OMC="$OMC_BIN"
  if [ "${OMC_TARGET:-}" = "x86linux" ]; then
    TARGET_HDR="target x86linux\n"
  fi
elif [ "$ARCH" = "x86_64" ] || [ "$ARCH" = "amd64" ]; then
  OMC="$ROOT/seed/out/omc-x86_64"
  TARGET_HDR="target x86linux\n"
elif [ "$(uname -s)" = "Darwin" ]; then
  OMC="$ROOT/seed/out/omc-macos"
  TARGET_HDR="target a64macos\n"
else
  OMC="$ROOT/seed/out/omc"
fi

if [ ! -x "$OMC" ]; then
  echo "FAIL release_gate compiler missing: $OMC" >&2
  exit 1
fi

{
  if [ -n "$TARGET_HDR" ]; then printf "$TARGET_HDR"; fi
  printf 'om2\n'
  cat "$ROOT/seed/ng/sha256.om" "$ROOT/si/release/release_gate.om"
} | $OMC > "$W/release_gate"
chmod 755 "$W/release_gate"
if [ "$(uname -s)" = "Darwin" ] && [ -z "$QEMU" ]; then
  codesign -s - -f "$W/release_gate" >/dev/null 2>&1 || true
fi

run_gate() {
  if [ -n "$QEMU" ]; then
    "$QEMU" "$W/release_gate" "$1"
  else
    "$W/release_gate" "$1"
  fi
}

# Positive test on live repo
run_gate "$ROOT"

# Helper to build a fast shadow copy (symlinks for immutable heavy dirs/binaries, real copies for mutable files)
make_shadow() {
  dst="$1"
  rm -rf "$dst"
  mkdir -p "$dst/seed/out" "$dst/seed/omc/proofs" "$dst/si/release" "$dst/si/release-1.7.1" \
           "$dst/si/harness/prompts" "$dst/docs/releases" "$dst/docs/handbook" "$dst/docs/img/launch"
  cp "$ROOT/LICENSE" "$ROOT/README.md" "$ROOT/AGENTS.md" "$ROOT/CITATION.cff" "$dst/"
  cp "$ROOT/seed/README.md" "$dst/seed/README.md"
  ln -s "$ROOT/seed/omc/omc.om" "$dst/seed/omc/omc.om"
  ln -s "$ROOT/seed/omc/proofs/for_clamp_sound.evp" "$dst/seed/omc/proofs/for_clamp_sound.evp"
  ln -s "$ROOT/seed/omc/proofs/for_clamp_sound.omev2" "$dst/seed/omc/proofs/for_clamp_sound.omev2"
  ln -s "$ROOT/seed/omc/proofs/rg_ubnd_sound.evp" "$dst/seed/omc/proofs/rg_ubnd_sound.evp"
  ln -s "$ROOT/seed/omc/proofs/rg_ubnd_sound.omev2" "$dst/seed/omc/proofs/rg_ubnd_sound.omev2"
  ln -s "$ROOT/seed/out/omc" "$dst/seed/out/omc"
  ln -s "$ROOT/seed/out/omc-macos" "$dst/seed/out/omc-macos"
  ln -s "$ROOT/seed/out/omc-x86_64" "$dst/seed/out/omc-x86_64"
  cp "$ROOT/seed/out/omc.sha256" "$ROOT/seed/out/omc-macos.sha256" "$ROOT/seed/out/omc-x86_64.sha256" "$dst/seed/out/"
  cp "$ROOT/si/release/CURRENT.tsv" "$dst/si/release/CURRENT.tsv"
  cp "$ROOT/si/release-1.7.1/SHA256SUMS.txt" "$dst/si/release-1.7.1/SHA256SUMS.txt"
  cp "$ROOT/docs/releases/v1.7.1.md" "$dst/docs/releases/v1.7.1.md"
  cp "$ROOT/docs/PROMPT-KIT.md" "$dst/docs/PROMPT-KIT.md"
  cp "$ROOT/si/harness/prompts/OMEGA-SYSTEM-PROMPT.md" "$dst/si/harness/prompts/OMEGA-SYSTEM-PROMPT.md"
  cp "$ROOT/docs/handbook/README.md" "$ROOT/docs/handbook/03-language-specification.md" \
     "$ROOT/docs/handbook/04-compiler-and-ir.md" "$ROOT/docs/handbook/09-verification-gates-and-evidence.md" \
     "$dst/docs/handbook/"
  cp "$ROOT/docs/img/launch/omega.png" "$ROOT/docs/img/launch/26-Omega-1-7-Improvements.jpg" \
     "$ROOT/docs/img/launch/27-Omega-1-7-Three-ISA.jpg" "$dst/docs/img/launch/"
  cp "$ROOT/docs/img/omega-social-preview.jpg" "$dst/docs/img/omega-social-preview.jpg"
}

resign_sums() {
  dst="$1"
  (cd "$dst" && sha256sum \
    LICENSE README.md docs/releases/v1.7.1.md \
    docs/img/launch/omega.png docs/img/launch/26-Omega-1-7-Improvements.jpg \
    docs/img/launch/27-Omega-1-7-Three-ISA.jpg docs/img/omega-social-preview.jpg \
    seed/out/omc seed/out/omc-macos seed/out/omc-x86_64 \
    seed/omc/omc.om seed/omc/proofs/for_clamp_sound.evp seed/omc/proofs/for_clamp_sound.omev2 \
    si/release/CURRENT.tsv docs/PROMPT-KIT.md si/harness/prompts/OMEGA-SYSTEM-PROMPT.md AGENTS.md \
    > si/release-1.7.1/SHA256SUMS.txt)
}

run_mutant() {
  name="$1"
  want_msg="$2"
  d="$W/$name"
  shift 2
  make_shadow "$d"
  "$@" "$d"
  set +e
  out=$(run_gate "$d" 2>&1)
  rc=$?
  set -e
  if [ "$rc" -ne 1 ]; then
    echo "FAIL mutant $name expected rc=1 got rc=$rc out=$out" >&2
    exit 1
  fi
  first_line=$(printf '%s' "$out" | head -n 1)
  if [ "$first_line" != "$want_msg" ]; then
    echo "FAIL mutant $name expected exact line [$want_msg] got [$first_line] (full: [$out])" >&2
    exit 1
  fi
  echo "PASS mutant $name caught rc=$rc msg=$first_line"
}

m_stale_pk() {
  sed -i.bak 's/# Omega 1.7 Agent Prompt Kit/# Omega 1.3 Agent Prompt Kit/' "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  resign_sums "$1"
}
m_stale_hb() {
  sed -i.bak 's/c2db71f522477acf74676f40faa5de0cbe5685d1ae04f320242001545368445b/0000000000000000000000000000000000000000000000000000000000000000/' "$1/docs/handbook/README.md"
  rm -f "$1/docs/handbook/README.md.bak"
}
m_stale_seed() {
  sed -i.bak 's/4d0f7119e165b1a9900e91294546e6e5c2f31c43aa38d864600f61420a01d034/1111111111111111111111111111111111111111111111111111111111111111/' "$1/seed/README.md"
  rm -f "$1/seed/README.md.bak"
}
m_big_img() {
  # Pad the REAL valid JPEG (preserving exact magic bytes) past 1,048,576 bytes to isolate max_image_bytes!
  cur_sz=$(wc -c < "$1/docs/img/omega-social-preview.jpg" | tr -d ' ')
  pad=$((1048577 - cur_sz))
  dd if=/dev/zero bs="$pad" count=1 >> "$1/docs/img/omega-social-preview.jpg" 2>/dev/null
  resign_sums "$1"
}
m_banned() {
  printf '\nLanguage Index comparison\n' >> "$1/docs/releases/v1.7.1.md"
  resign_sums "$1"
}
m_zero_cuda() {
  printf '\nZero-CUDA runtime\n' >> "$1/README.md"
  resign_sums "$1"
}
m_zero_python() {
  printf '\nZero Python helpers\n' >> "$1/docs/PROMPT-KIT.md"
  resign_sums "$1"
}
m_zero_c() {
  printf '\nBuilt with zero C.\n' >> "$1/docs/releases/v1.7.1.md"
  resign_sums "$1"
}

run_mutant mut_stale_prompt_kit "FAIL prompt_kit missing_required_text" m_stale_pk
run_mutant mut_stale_handbook_hash "FAIL handbook_readme sha256_mismatch" m_stale_hb
run_mutant mut_stale_seed_readme "FAIL seed_readme sha256_mismatch" m_stale_seed
run_mutant mut_oversized_image "FAIL image file_too_large" m_big_img
run_mutant mut_banned_word "FAIL release_notes banned_phrase" m_banned
run_mutant mut_zero_cuda "FAIL readme banned_phrase" m_zero_cuda
run_mutant mut_zero_python "FAIL prompt_kit banned_phrase" m_zero_python
run_mutant mut_zero_c "FAIL release_notes banned_phrase" m_zero_c

echo "RELEASE_GOVERNANCE_SELFTEST PASS positive=1 mutants=8/8"
