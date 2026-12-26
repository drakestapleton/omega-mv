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
  mkdir -p "$dst/seed/out" "$dst/seed/omc/proofs" "$dst/si/release" "$dst/si/release-2.0" \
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
  cp "$ROOT/si/release-2.0/SHA256SUMS.txt" "$dst/si/release-2.0/SHA256SUMS.txt"
  cp "$ROOT/docs/releases/v2.0.0.md" "$dst/docs/releases/v2.0.0.md"
  cp "$ROOT/docs/PROMPT-KIT.md" "$dst/docs/PROMPT-KIT.md"
  cp "$ROOT/si/harness/prompts/OMEGA-SYSTEM-PROMPT.md" "$dst/si/harness/prompts/OMEGA-SYSTEM-PROMPT.md"
  cp "$ROOT/docs/handbook/README.md" "$ROOT/docs/handbook/03-language-specification.md" \
     "$ROOT/docs/handbook/04-compiler-and-ir.md" "$ROOT/docs/handbook/09-verification-gates-and-evidence.md" \
     "$dst/docs/handbook/"
  cp "$ROOT/docs/img/launch/32-Omega-2-0-Hero.jpg" "$ROOT/docs/img/launch/33-Omega-2-0-Social.jpg" \
     "$ROOT/docs/img/launch/34-Omega-2-0-Speed-Infographic.jpg" "$ROOT/docs/img/launch/35-Omega-2-0-GSP-Architecture.jpg" \
     "$dst/docs/img/launch/"
}

resign_sums() {
  dst="$1"
  (cd "$dst" && sha256sum \
    LICENSE README.md docs/releases/v2.0.0.md \
    docs/img/launch/32-Omega-2-0-Hero.jpg docs/img/launch/33-Omega-2-0-Social.jpg \
    docs/img/launch/34-Omega-2-0-Speed-Infographic.jpg docs/img/launch/35-Omega-2-0-GSP-Architecture.jpg \
    seed/out/omc seed/out/omc-macos seed/out/omc-x86_64 \
    seed/omc/omc.om seed/omc/proofs/for_clamp_sound.evp seed/omc/proofs/for_clamp_sound.omev2 \
    si/release/CURRENT.tsv docs/PROMPT-KIT.md si/harness/prompts/OMEGA-SYSTEM-PROMPT.md AGENTS.md \
    > si/release-2.0/SHA256SUMS.txt)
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
  sed -i.bak 's/# Omega 2.0 Agent Prompt Kit/# Omega 1.3 Agent Prompt Kit/' "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  resign_sums "$1"
}
m_stale_hb() {
  x86_sha=$(awk -F'\t' '$1=="omc_x86_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak "s/${x86_sha}/0000000000000000000000000000000000000000000000000000000000000000/" "$1/docs/handbook/README.md"
  rm -f "$1/docs/handbook/README.md.bak"
}
m_stale_seed() {
  src_sha=$(awk -F'\t' '$1=="omc_src_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak "s/${src_sha}/1111111111111111111111111111111111111111111111111111111111111111/" "$1/seed/README.md"
  rm -f "$1/seed/README.md.bak"
}
m_big_img() {
  # Pad the REAL valid JPEG (preserving exact magic bytes) past 1,048,576 bytes to isolate max_image_bytes!
  cur_sz=$(wc -c < "$1/docs/img/launch/33-Omega-2-0-Social.jpg" | tr -d ' ')
  pad=$((1048577 - cur_sz))
  dd if=/dev/zero bs="$pad" count=1 >> "$1/docs/img/launch/33-Omega-2-0-Social.jpg" 2>/dev/null
  resign_sums "$1"
}
m_banned() {
  printf '\nLanguage %s comparison\n' 'Index' >> "$1/docs/releases/v2.0.0.md"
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
  printf '\nBuilt with zero %s.\n' 'C' >> "$1/docs/releases/v2.0.0.md"
  resign_sums "$1"
}

m_stale_readme_hash() {
  a64_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak "s/${a64_sha}/5bfaaa84c2be479d5d8df574e5311c8cd433ae6c5494066063121db30b607c37/" "$1/README.md"
  rm -f "$1/README.md.bak"
  resign_sums "$1"
}
m_swapped_image() {
  cp "$1/docs/img/launch/32-Omega-2-0-Hero.jpg" "$1/docs/img/launch/33-Omega-2-0-Social.jpg"
  resign_sums "$1"
}
m_wrong_release_img_size() {
  hero_bytes=$(awk -F'\t' '$1=="hero_image_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  hero_comma=$(printf '%s' "$hero_bytes" | sed -E 's/([0-9])([0-9]{3})$/\1,\2/')
  bad_bytes=$((hero_bytes + 1))
  bad_comma=$(printf '%s' "$bad_bytes" | sed -E 's/([0-9])([0-9]{3})$/\1,\2/')
  sed -i.bak "s/${hero_comma}/${bad_comma}/g" "$1/docs/releases/v2.0.0.md"
  rm -f "$1/docs/releases/v2.0.0.md.bak"
  resign_sums "$1"
}
m_stale_prompt_kit_tag() {
  sed -i.bak 's/at tag v2.0.0/at tag v1.7.2/' "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  resign_sums "$1"
}
m_swapped_readme_hashes() {
  a64_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  mac_sha=$(awk -F'\t' '$1=="omc_macos_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak -e "s/${a64_sha}/__SWAP_TMP__/g" -e "s/${mac_sha}/${a64_sha}/g" -e "s/__SWAP_TMP__/${mac_sha}/g" "$1/README.md"
  rm -f "$1/README.md.bak"
  resign_sums "$1"
}
m_swapped_release_img_bytes() {
  h_b=$(awk -F'\t' '$1=="hero_image_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  s_b=$(awk -F'\t' '$1=="social_image_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  h_c=$(printf '%s' "$h_b" | sed -E 's/([0-9])([0-9]{3})$/\1,\2/')
  s_c=$(printf '%s' "$s_b" | sed -E 's/([0-9])([0-9]{3})$/\1,\2/')
  sed -i.bak -e "s/${h_c}/__SWAP_B__/g" -e "s/${s_c}/${h_c}/g" -e "s/__SWAP_B__/${s_c}/g" "$1/docs/releases/v2.0.0.md"
  rm -f "$1/docs/releases/v2.0.0.md.bak"
  resign_sums "$1"
}
m_swapped_release_img_hashes() {
  h_h=$(awk -F'\t' '$1=="hero_image_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  s_h=$(awk -F'\t' '$1=="social_image_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak -e "s/${h_h}/__SWAP_H__/g" -e "s/${s_h}/${h_h}/g" -e "s/__SWAP_H__/${s_h}/g" "$1/docs/releases/v2.0.0.md"
  rm -f "$1/docs/releases/v2.0.0.md.bak"
  resign_sums "$1"
}
m_prefix_prompt_kit_tag() {
  sed -i.bak 's/at tag v2.0.0/at tag v2.0.01/' "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  resign_sums "$1"
}
m_swapped_prompt_kit_hashes() {
  a64_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  mac_sha=$(awk -F'\t' '$1=="omc_macos_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak -e "s/${a64_sha}/__SWAP_PK__/g" -e "s/${mac_sha}/${a64_sha}/g" -e "s/__SWAP_PK__/${mac_sha}/g" "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  resign_sums "$1"
}
m_swapped_handbook_hashes() {
  a64_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  mac_sha=$(awk -F'\t' '$1=="omc_macos_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak -e "s/${a64_sha}/__SWAP_HB__/g" -e "s/${mac_sha}/${a64_sha}/g" -e "s/__SWAP_HB__/${mac_sha}/g" "$1/docs/handbook/README.md"
  rm -f "$1/docs/handbook/README.md.bak"
}
m_plus_prompt_kit_tag() {
  sed -i.bak 's/at tag v2.0.0/at tag v2.0.0+test/' "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  resign_sums "$1"
}
m_decimal_release_img_size() {
  hero_bytes=$(awk -F'\t' '$1=="hero_image_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  hero_comma=$(printf '%s' "$hero_bytes" | sed -E 's/([0-9])([0-9]{3})$/\1,\2/')
  sed -i.bak "s/${hero_comma}/${hero_comma}.1/g" "$1/docs/releases/v2.0.0.md"
  rm -f "$1/docs/releases/v2.0.0.md.bak"
  resign_sums "$1"
}
m_wrong_readme_omc_bytes() {
  a64_b=$(awk -F'\t' '$1=="omc_a64_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  a64_c=$(printf '%s' "$a64_b" | sed -E 's/([0-9])([0-9]{3})([0-9]{3})$/\1,\2,\3/')
  sed -i.bak "s/${a64_c}/7,999,999/g" "$1/README.md"
  rm -f "$1/README.md.bak"
  resign_sums "$1"
}
m_wrong_release_omc_bytes() {
  a64_b=$(awk -F'\t' '$1=="omc_a64_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  a64_c=$(printf '%s' "$a64_b" | sed -E 's/([0-9])([0-9]{3})([0-9]{3})$/\1,\2,\3/')
  sed -i.bak "s/${a64_c}/7,999,999/g" "$1/docs/releases/v2.0.0.md"
  rm -f "$1/docs/releases/v2.0.0.md.bak"
  resign_sums "$1"
}
m_malformed_prompt_kit_sha() {
  a64_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak "s/${a64_sha}/${a64_sha}+bad/" "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  resign_sums "$1"
}
m_malformed_handbook_sha() {
  a64_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak "s/${a64_sha}/${a64_sha}+bad/" "$1/docs/handbook/README.md"
  rm -f "$1/docs/handbook/README.md.bak"
}
m_comma_prompt_kit_tag() {
  sed -i.bak 's/at tag v2.0.0/at tag v2.0.0,hotfix/' "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  resign_sums "$1"
}
m_semi_prompt_kit_tag() {
  sed -i.bak 's/at tag v2.0.0/at tag v2.0.0;test/' "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  resign_sums "$1"
}
m_div_release_img_size() {
  hero_bytes=$(awk -F'\t' '$1=="hero_image_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  hero_comma=$(printf '%s' "$hero_bytes" | sed -E 's/([0-9])([0-9]{3})$/\1,\2/')
  sed -i.bak "s|${hero_comma}|${hero_comma}/2|g" "$1/docs/releases/v2.0.0.md"
  rm -f "$1/docs/releases/v2.0.0.md.bak"
  resign_sums "$1"
}
m_superseded_readme_omc_bytes() {
  a64_b=$(awk -F'\t' '$1=="omc_a64_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  a64_c=$(printf '%s' "$a64_b" | sed -E 's/([0-9])([0-9]{3})([0-9]{3})$/\1,\2,\3/')
  a64_mib=$(awk -v b="$a64_b" 'BEGIN{printf "%.2f", b/1048576}')
  sed -i.bak "s|\`${a64_c}\` B (\`${a64_mib} MiB\`)|\`7,999,999\` B (formerly \`${a64_c}\` B)|" "$1/README.md"
  rm -f "$1/README.md.bak"
  resign_sums "$1"
}
m_malformed_readme_sha() {
  a64_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak "s/${a64_sha}/${a64_sha}+bad/" "$1/README.md"
  rm -f "$1/README.md.bak"
  resign_sums "$1"
}
m_dup_readme_row() {
  a64_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  a64_b=$(awk -F'\t' '$1=="omc_a64_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  a64_c=$(printf '%s' "$a64_b" | sed -E 's/([0-9])([0-9]{3})([0-9]{3})$/\1,\2,\3/')
  a64_mib=$(awk -v b="$a64_b" 'BEGIN{printf "%.2f", b/1048576}')
  awk -v sha="$a64_sha" -v bc="$a64_c" -v mib="$a64_mib" '
    /^\| `seed\/out\/omc` \|/ && !done {
      print "| `seed/out/omc` | Linux AArch64 static ELF64 | `" bc "` B (`" mib " MiB`) | `0000000000000000000000000000000000000000000000000000000000000000` |"
      print "| `seed/out/omc` | Linux AArch64 static ELF64 | `9,999,999` B (`9.54 MiB`) | `" sha "` |"
      done = 1
      next
    }
    { print }
  ' "$1/README.md" > "$1/README.md.tmp"
  mv "$1/README.md.tmp" "$1/README.md"
  resign_sums "$1"
}
m_wrong_readme_mib() {
  a64_b=$(awk -F'\t' '$1=="omc_a64_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  a64_mib=$(awk -v b="$a64_b" 'BEGIN{printf "%.2f", b/1048576}')
  sed -i.bak "s/(\`${a64_mib} MiB\`)/(\`99.99 MiB\`)/" "$1/README.md"
  rm -f "$1/README.md.bak"
  resign_sums "$1"
}
m_wrong_checkout_plus_right_tag() {
  sed -i.bak 's/clone https:\/\/github\.com\/drakestapleton\/omega-mv\.git at tag v2\.0\.0/clone https:\/\/github.com\/drakestapleton\/omega-mv.git at tag v1.9.9/' "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  printf '\nExample note: at tag v2.0.0\n' >> "$1/docs/PROMPT-KIT.md"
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
run_mutant mut_stale_readme_hash "FAIL readme sha256_mismatch" m_stale_readme_hash
run_mutant mut_swapped_image "FAIL image size_mismatch" m_swapped_image
run_mutant mut_wrong_release_img_size "FAIL release_notes size_mismatch" m_wrong_release_img_size
run_mutant mut_stale_prompt_kit_tag "FAIL prompt_kit missing_required_text" m_stale_prompt_kit_tag
run_mutant mut_swapped_readme_hashes "FAIL readme sha256_mismatch" m_swapped_readme_hashes
run_mutant mut_swapped_release_img_bytes "FAIL release_notes size_mismatch" m_swapped_release_img_bytes
run_mutant mut_swapped_release_img_hashes "FAIL release_notes sha256_mismatch" m_swapped_release_img_hashes
run_mutant mut_prefix_prompt_kit_tag "FAIL prompt_kit missing_required_text" m_prefix_prompt_kit_tag
run_mutant mut_swapped_prompt_kit_hashes "FAIL prompt_kit sha256_mismatch" m_swapped_prompt_kit_hashes
run_mutant mut_swapped_handbook_hashes "FAIL handbook_readme sha256_mismatch" m_swapped_handbook_hashes
run_mutant mut_plus_prompt_kit_tag "FAIL prompt_kit missing_required_text" m_plus_prompt_kit_tag
run_mutant mut_decimal_release_img_size "FAIL release_notes size_mismatch" m_decimal_release_img_size
run_mutant mut_wrong_readme_omc_bytes "FAIL readme size_mismatch" m_wrong_readme_omc_bytes
run_mutant mut_wrong_release_omc_bytes "FAIL release_notes size_mismatch" m_wrong_release_omc_bytes
run_mutant mut_malformed_prompt_kit_sha "FAIL prompt_kit sha256_mismatch" m_malformed_prompt_kit_sha
run_mutant mut_malformed_handbook_sha "FAIL handbook_readme sha256_mismatch" m_malformed_handbook_sha
run_mutant mut_comma_prompt_kit_tag "FAIL prompt_kit missing_required_text" m_comma_prompt_kit_tag
run_mutant mut_semi_prompt_kit_tag "FAIL prompt_kit missing_required_text" m_semi_prompt_kit_tag
run_mutant mut_div_release_img_size "FAIL release_notes size_mismatch" m_div_release_img_size
run_mutant mut_superseded_readme_omc_bytes "FAIL readme size_mismatch" m_superseded_readme_omc_bytes
run_mutant mut_malformed_readme_sha "FAIL readme sha256_mismatch" m_malformed_readme_sha
run_mutant mut_dup_readme_row "FAIL readme duplicate_entry" m_dup_readme_row
run_mutant mut_wrong_readme_mib "FAIL readme size_mismatch" m_wrong_readme_mib
run_mutant mut_wrong_checkout_plus_right_tag "FAIL prompt_kit missing_required_text" m_wrong_checkout_plus_right_tag

echo "RELEASE_GOVERNANCE_SELFTEST PASS positive=1 mutants=32/32"
