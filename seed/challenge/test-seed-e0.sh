#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# test-seed-e0.sh -- Standalone cold-start bootstrap, formal proof, and negative-control
# verifier for Omega 2.0.0 Seed 3 (Authorship-Erased Clean-Room AArch64 E0, seedE0.hex).
#
# Runs entirely inside an isolated mktemp -d workspace and leaves the repository untouched.
# Pure Seeded Omega binaries + minimal POSIX shell host glue.
#
# Usage:
#   sh seed/challenge/test-seed-e0.sh [--expect FILE]
#
# Optional tool overrides via environment:
#   EVIDENTIA_KERNEL_V2, EVIDENTIA_STORE, OM4D_BIN, OMEGA_INSPECTOR, QEMU_X86_64
#
# Exit 0 = PASS, 1 = FAIL, 2 = usage, 3 = NOT_RUN (non-aarch64 Linux host).

set -eu

REPO=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
EXP="$REPO/seed/challenge/expected-e0-v2.0.0.txt"

while [ $# -gt 0 ]; do
  case "$1" in
    --expect)
      [ $# -ge 2 ] || { echo "usage: test-seed-e0.sh [--expect FILE]" >&2; exit 2; }
      EXP=$2
      shift 2
      ;;
    -h|--help)
      echo "usage: test-seed-e0.sh [--expect FILE]"
      exit 0
      ;;
    *)
      echo "usage: test-seed-e0.sh [--expect FILE]" >&2
      exit 2
      ;;
  esac
done

HOST_ID="$(uname -s)/$(uname -m)"
if [ "$HOST_ID" != "Linux/aarch64" ]; then
  echo "NOT_RUN: test-seed-e0.sh requires Linux/aarch64 (got $HOST_ID)"
  exit 3
fi

[ -r "$EXP" ] || { echo "FAIL: missing expected table: $EXP" >&2; exit 1; }

WORK=$(mktemp -d "${TMPDIR:-/tmp}/seed-e0-test.XXXXXX")
cleanup() {
  rm -rf "$WORK"
}
trap cleanup EXIT INT TERM

BUILD="$WORK/build"
BIN_DIR="$WORK/bin"
NC_DIR="$WORK/nc"
mkdir -p "$BUILD" "$BIN_DIR" "$NC_DIR"

say() {
  printf '%s\n' "$*"
}

die() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

run_t() {
  timeout --kill-after=10s 120s "$@"
}

sha_file() {
  sha256sum "$1" | awk '{print $1}'
}

size_file() {
  wc -c < "$1" | tr -d ' '
}

assert_files_differ() {
  _afd_a=$1
  _afd_b=$2
  _afd_lbl=$3
  [ -f "$_afd_a" ] && [ -f "$_afd_b" ] || die "$_afd_lbl: missing cmp operand"
  _afd_rc=0
  cmp -s "$_afd_a" "$_afd_b" || _afd_rc=$?
  [ "$_afd_rc" -eq 1 ] || die "$_afd_lbl: expected cmp rc=1 (differ), got rc=$_afd_rc"
}

# Flip bit 0 of a single byte at 0-based offset OFF from SRC into DST using POSIX utilities.
flip_byte() {
  _fb_src=$1
  _fb_dst=$2
  _fb_off=$3
  _fb_hex=$(od -An -tx1 -j "$_fb_off" -N 1 "$_fb_src" | tr -d ' \n')
  [ -n "$_fb_hex" ] || return 1
  _fb_dec=$(printf '%d' "0x$_fb_hex")
  if [ $(( _fb_dec % 2 )) -eq 0 ]; then
    _fb_new=$(( _fb_dec + 1 ))
  else
    _fb_new=$(( _fb_dec - 1 ))
  fi
  _fb_oct=$(printf '%03o' "$_fb_new")
  dd if="$_fb_src" of="$_fb_dst" bs=1 count="$_fb_off" 2>/dev/null || return 1
  printf "\\$_fb_oct" >> "$_fb_dst" || return 1
  tail -c +$(( _fb_off + 2 )) "$_fb_src" >> "$_fb_dst" || return 1
  _fb_cmp=0
  cmp -s "$_fb_src" "$_fb_dst" || _fb_cmp=$?
  [ "$_fb_cmp" -eq 1 ] || return 1
  [ "$(size_file "$_fb_src")" = "$(size_file "$_fb_dst")" ] || return 1
}

resolve_bin() {
  _rb_env=$1
  _rb_name=$2
  if [ -n "$_rb_env" ] && [ -x "$_rb_env" ]; then
    printf '%s\n' "$_rb_env"
    return 0
  fi
  if [ -x "$HOME/.local/bin/$_rb_name" ]; then
    printf '%s\n' "$HOME/.local/bin/$_rb_name"
    return 0
  fi
  _rb_cmd=$(command -v "$_rb_name" 2>/dev/null || true)
  if [ -n "$_rb_cmd" ] && [ -x "$_rb_cmd" ]; then
    printf '%s\n' "$_rb_cmd"
    return 0
  fi
  return 1
}

table_field() {
  awk -v k="$1" '$1==k {print $2; exit}' "$2"
}

verify_expected_header() {
  _vh_exp=$1
  _vh_arch=$(table_field arch "$_vh_exp")
  _vh_seed=$(table_field seed "$_vh_exp")
  _vh_pin=$(table_field pin "$_vh_exp")
  _vh_root=$(table_field evidentia_root "$_vh_exp")
  [ "$_vh_arch" = "aarch64" ] || { echo "bad arch in $_vh_exp: $_vh_arch" >&2; return 1; }
  [ "$_vh_seed" = "seedE0" ] || { echo "bad seed in $_vh_exp: $_vh_seed" >&2; return 1; }
  case "$_vh_pin" in
    *[!0-9a-f]*|'') echo "bad pin in $_vh_exp: $_vh_pin" >&2; return 1 ;;
  esac
  [ "${#_vh_pin}" -eq 40 ] || { echo "pin length != 40 in $_vh_exp" >&2; return 1; }
  case "$_vh_root" in
    *[!0-9a-f]*|'') echo "bad evidentia_root in $_vh_exp: $_vh_root" >&2; return 1 ;;
  esac
  [ "${#_vh_root}" -eq 64 ] || { echo "evidentia_root length != 64 in $_vh_exp" >&2; return 1; }
  return 0
}

verify_table_entry() {
  _vt_kind=$1
  _vt_name=$2
  _vt_file=$3
  _vt_exp=$4
  _vt_want=$(awk -v k="$_vt_kind" -v n="$_vt_name" '$1==k && $2==n {print $3" "$4; exit}' "$_vt_exp")
  if [ -z "$_vt_want" ]; then
    echo "missing expected entry: $_vt_kind $_vt_name" >&2
    return 1
  fi
  if [ ! -f "$_vt_file" ]; then
    echo "missing file for $_vt_kind $_vt_name: $_vt_file" >&2
    return 1
  fi
  _vt_got="$(sha_file "$_vt_file") $(size_file "$_vt_file")"
  if [ "$_vt_got" != "$_vt_want" ]; then
    echo "mismatch $_vt_kind $_vt_name: got ($_vt_got) want ($_vt_want)" >&2
    return 1
  fi
  return 0
}

verify_inputs_against_table() {
  _vi_tree=$1
  _vi_exp=$2
  _vi_check_git=$3
  verify_expected_header "$_vi_exp" || return 1
  _vi_pin=$(table_field pin "$_vi_exp")
  if [ "$_vi_check_git" = "1" ]; then
    git -C "$REPO" cat-file -e "${_vi_pin}^{commit}" 2>/dev/null \
      || { echo "git pin commit missing: $_vi_pin" >&2; return 1; }
  fi
  _vi_cnt=0
  _vi_list="$WORK/inputs_list.$$.txt"
  awk '$1=="input" && NF==4 {print $2" "$3" "$4}' "$_vi_exp" > "$_vi_list"
  while read -r _vi_path _vi_wsha _vi_wsz; do
    [ -n "$_vi_path" ] || continue
    verify_table_entry input "$_vi_path" "$_vi_tree/$_vi_path" "$_vi_exp" || { rm -f "$_vi_list"; return 1; }
    if [ "$_vi_check_git" = "1" ]; then
      _vi_gsha=$(git -C "$REPO" show "${_vi_pin}:${_vi_path}" | sha256sum | awk '{print $1}')
      _vi_gsz=$(git -C "$REPO" show "${_vi_pin}:${_vi_path}" | wc -c | tr -d ' ')
      if [ "$_vi_gsha" != "$_vi_wsha" ] || [ "$_vi_gsz" != "$_vi_wsz" ]; then
        echo "git pin mismatch for $_vi_path: pin=($_vi_gsha $_vi_gsz) table=($_vi_wsha $_vi_wsz)" >&2
        rm -f "$_vi_list"
        return 1
      fi
    fi
    _vi_cnt=$(( _vi_cnt + 1 ))
  done < "$_vi_list"
  rm -f "$_vi_list"
  for _vi_req in \
    seed/rung0/load0.sh \
    seed/substrate/m1_authorship/seedE0.hex \
    seed/substrate/m1_authorship/seed0_equiv.omev2 \
    seed/substrate/m1_authorship/seed0_formal_verify.om \
    seed/substrate/m1_authorship/gate_m1_authorship.om \
    seed/substrate/shards/substrate_m1_m6.tsv \
    si/directives/om2.om \
    seed/ng/sha256.om \
    seed/rung1/hex1.hex \
    seed/rung2/asm2.hex1 \
    seed/rung2/table.s2 \
    seed/rung3/table3.s2 \
    seed/rung4/table4.s2 \
    seed/rung4/om4.s \
    seed/omc/omc.om \
    seed/omc/uni/omc_compose.om \
    seed/omc/uni/omc-uni.units \
    seed/rung4/tests/r5b_fwd.om; do
    awk -v p="$_vi_req" '$1=="input" && $2==p && NF==4 {found=1} END{exit !found}' "$_vi_exp" \
      || { echo "missing required input entry in $_vi_exp: $_vi_req" >&2; return 1; }
  done
  [ "$_vi_cnt" -ge 18 ] || { echo "too few input entries verified: $_vi_cnt" >&2; return 1; }
  return 0
}

build_rung0_seedE0() {
  _r0_hex=$1
  _r0_out=$2
  _r0_exp=$3
  mkdir -p "$_r0_out"
  run_t sh "$REPO/seed/rung0/load0.sh" "$_r0_hex" "$_r0_out/seedE0.bin" || return 1
  chmod 755 "$_r0_out/seedE0.bin" || return 1
  verify_table_entry rung seedE0 "$_r0_out/seedE0.bin" "$_r0_exp" || return 1
  cmp -s "$_r0_out/seedE0.bin" "$REPO/seed/substrate/m1_authorship/seedE0.bin" \
    || { echo "seedE0.bin differs from tracked seed/substrate/m1_authorship/seedE0.bin" >&2; return 1; }
  run_t "$_r0_out/seedE0.bin" < "$_r0_hex" > "$_r0_out/seedE0_s2.bin" || return 1
  cmp -s "$_r0_out/seedE0.bin" "$_r0_out/seedE0_s2.bin" \
    || { echo "seedE0 self-rebuild fixpoint mismatch" >&2; return 1; }
  return 0
}

verify_hex1_self_rebuild() {
  _hs_bin=$1
  _hs_out=$2
  _hs_rc=0
  run_t "$_hs_bin" < "$REPO/seed/rung1/hex1.hex" > "$_hs_out" || _hs_rc=$?
  if [ "$_hs_rc" -ne 0 ]; then
    if [ "$_hs_rc" -eq 124 ] || [ "$_hs_rc" -eq 126 ] || [ "$_hs_rc" -eq 127 ]; then
      echo "infra failure executing hex1 (rc=$_hs_rc)" >&2
      return "$_hs_rc"
    fi
    echo "hex1 self-rebuild execution failed (rc=$_hs_rc)" >&2
    return 1
  fi
  cmp -s "$_hs_bin" "$_hs_out" || { echo "hex1 self-rebuild fixpoint mismatch" >&2; return 1; }
  return 0
}

verify_from_hex1() {
  _h1_bin=$1
  _h1_out=$2
  _h1_exp=$3
  mkdir -p "$_h1_out"
  verify_table_entry rung hex1 "$_h1_bin" "$_h1_exp" || return 1
  cmp -s "$_h1_bin" "$REPO/seed/rung1/hex1.bin" \
    || { echo "hex1.bin differs from tracked seed/rung1/hex1.bin" >&2; return 1; }
  verify_hex1_self_rebuild "$_h1_bin" "$_h1_out/hex1_s2.bin" || return 1

  run_t "$_h1_bin" < "$REPO/seed/rung2/asm2.hex1" > "$_h1_out/asm2.bin" || return 1
  chmod 755 "$_h1_out/asm2.bin" || return 1
  verify_table_entry rung asm2 "$_h1_out/asm2.bin" "$_h1_exp" || return 1
  cmp -s "$_h1_out/asm2.bin" "$REPO/seed/rung2/asm2.bin" \
    || { echo "asm2.bin differs from tracked seed/rung2/asm2.bin" >&2; return 1; }

  cat "$REPO/seed/rung2/table.s2" "$REPO/seed/rung3/table3.s2" \
      "$REPO/seed/rung4/table4.s2" "$REPO/seed/rung4/om4.s" > "$_h1_out/om4.in"
  run_t "$_h1_out/asm2.bin" < "$_h1_out/om4.in" > "$_h1_out/om4.bin" || return 1
  chmod 755 "$_h1_out/om4.bin" || return 1

  _h1_n=$(size_file "$_h1_out/om4.bin")
  sed "s/^  \.w 0x[0-9a-f]* ; p_filesz = the size of om4.bin.*/  .w $(printf 0x%08x "$_h1_n") ; p_filesz = the size of om4.bin, $_h1_n bytes (asm2 has no size arithmetic; gate4.sh checks it)/" \
    "$REPO/seed/rung4/om4.s" > "$_h1_out/om4.s.sized"
  cmp -s "$REPO/seed/rung4/om4.s" "$_h1_out/om4.s.sized" \
    || { echo "seed/rung4/om4.s p_filesz does not match $_h1_n bytes" >&2; return 1; }

  verify_table_entry rung om4 "$_h1_out/om4.bin" "$_h1_exp" || return 1
  cmp -s "$_h1_out/om4.bin" "$REPO/seed/rung4/om4.bin" \
    || { echo "om4.bin differs from tracked seed/rung4/om4.bin" >&2; return 1; }
  return 0
}

verify_om4_compile_omc_s1() {
  _o4c_bin=$1
  _o4c_out=$2
  _o4c_exp=$3
  mkdir -p "$_o4c_out"
  _o4c_rc=0
  run_t "$_o4c_bin" < "$SRC_REPO/seed/omc/omc.om" > "$_o4c_out/omc_s1" || _o4c_rc=$?
  if [ "$_o4c_rc" -ne 0 ]; then
    if [ "$_o4c_rc" -eq 124 ] || [ "$_o4c_rc" -eq 126 ] || [ "$_o4c_rc" -eq 127 ]; then
      echo "infra failure executing om4 (rc=$_o4c_rc)" >&2
      return "$_o4c_rc"
    fi
    echo "om4 failed compiling omc_s1 (rc=$_o4c_rc)" >&2
    return 1
  fi
  chmod 755 "$_o4c_out/omc_s1" || return 1
  verify_table_entry rung omc_s1 "$_o4c_out/omc_s1" "$_o4c_exp" || return 1
  return 0
}

verify_from_om4() {
  _o4_bin=$1
  _o4_out=$2
  _o4_exp=$3
  mkdir -p "$_o4_out"
  verify_table_entry rung om4 "$_o4_bin" "$_o4_exp" || return 1
  cmp -s "$_o4_bin" "$REPO/seed/rung4/om4.bin" \
    || { echo "om4.bin differs from tracked seed/rung4/om4.bin" >&2; return 1; }

  verify_om4_compile_omc_s1 "$_o4_bin" "$_o4_out" "$_o4_exp" || return 1

  run_t "$_o4_out/omc_s1" < "$SRC_REPO/seed/omc/omc.om" > "$_o4_out/omc_boot" || return 1
  chmod 755 "$_o4_out/omc_boot"
  verify_table_entry rung omc_boot "$_o4_out/omc_boot" "$_o4_exp" || return 1

  run_t "$_o4_out/omc_boot" < "$SRC_REPO/seed/omc/omc.om" > "$_o4_out/omc_boot_s3" || return 1
  chmod 755 "$_o4_out/omc_boot_s3"
  cmp -s "$_o4_out/omc_s1" "$_o4_out/omc_boot" \
    || { echo "Rung-5 omc_s1 != omc_boot" >&2; return 1; }
  cmp -s "$_o4_out/omc_boot" "$_o4_out/omc_boot_s3" \
    || { echo "Rung-5 omc_boot self-rebuild fixpoint mismatch" >&2; return 1; }

  run_t "$_o4_out/omc_boot" < "$SRC_REPO/seed/rung4/tests/r5b_fwd.om" > "$_o4_out/r5b_fwd" || return 1
  chmod 755 "$_o4_out/r5b_fwd"
  _o4_rc=0
  run_t "$_o4_out/r5b_fwd" > /dev/null || _o4_rc=$?
  [ "$_o4_rc" -eq 7 ] || { echo "r5b_fwd probe exited $_o4_rc, wanted 7" >&2; return 1; }
  return 0
}

verify_rung6_and_cross() {
  _r6_boot=$1
  _r6_out=$2
  _r6_exp=$3
  mkdir -p "$_r6_out"

  run_t "$_r6_boot" < "$SRC_REPO/seed/omc/uni/omc_compose.om" > "$_r6_out/omc_compose" || return 1
  chmod 755 "$_r6_out/omc_compose"

  (cd "$SRC_REPO" && run_t "$_r6_out/omc_compose" --manifest seed/omc/uni/omc-uni.units --target a64linux > "$_r6_out/omc_uni.om") || return 1
  [ -s "$_r6_out/omc_uni.om" ] || { echo "empty omc_uni.om" >&2; return 1; }

  run_t "$_r6_boot" < "$_r6_out/omc_uni.om" > "$_r6_out/omc_uni_s1" || return 1
  chmod 755 "$_r6_out/omc_uni_s1"
  run_t "$_r6_out/omc_uni_s1" < "$_r6_out/omc_uni.om" > "$_r6_out/omc" || return 1
  chmod 755 "$_r6_out/omc"
  run_t "$_r6_out/omc" < "$_r6_out/omc_uni.om" > "$_r6_out/omc_s2" || return 1
  chmod 755 "$_r6_out/omc_s2"

  cmp -s "$_r6_out/omc_uni_s1" "$_r6_out/omc" \
    || { echo "Rung-6 omc_uni_s1 != omc" >&2; return 1; }
  cmp -s "$_r6_out/omc" "$_r6_out/omc_s2" \
    || { echo "Rung-6 omc self-rebuild fixpoint mismatch" >&2; return 1; }
  verify_table_entry rung omc_uni "$_r6_out/omc" "$_r6_exp" || return 1
  if [ "$EXP_IS_LIVE" -eq 1 ]; then
    cmp -s "$_r6_out/omc" "$REPO/seed/out/omc" \
      || { echo "E0-born omc differs from tracked seed/out/omc" >&2; return 1; }
  fi

  # Cross-target omc-macos built by E0-born omc
  (cd "$SRC_REPO" && run_t "$_r6_out/omc_compose" --manifest seed/omc/uni/omc-uni.units --target a64macos > "$_r6_out/omc_macos.om") || return 1
  run_t "$_r6_out/omc" < "$_r6_out/omc_macos.om" > "$_r6_out/omc-macos" || return 1
  chmod 755 "$_r6_out/omc-macos"
  verify_table_entry rung omc_macos "$_r6_out/omc-macos" "$_r6_exp" || return 1
  if [ "$EXP_IS_LIVE" -eq 1 ]; then
    cmp -s "$_r6_out/omc-macos" "$REPO/seed/out/omc-macos" \
      || { echo "E0-born omc-macos differs from tracked seed/out/omc-macos" >&2; return 1; }
  fi

  # Cross-target omc-x86_64 built by E0-born omc
  (cd "$SRC_REPO" && run_t "$_r6_out/omc_compose" --manifest seed/omc/uni/omc-uni.units --target x86linux > "$_r6_out/omc_x86.om") || return 1
  run_t "$_r6_out/omc" < "$_r6_out/omc_x86.om" > "$_r6_out/omc-x86_64" || return 1
  chmod 755 "$_r6_out/omc-x86_64"
  verify_table_entry rung omc_x86_64 "$_r6_out/omc-x86_64" "$_r6_exp" || return 1
  if [ "$EXP_IS_LIVE" -eq 1 ]; then
    cmp -s "$_r6_out/omc-x86_64" "$REPO/seed/out/omc-x86_64" \
      || { echo "E0-born omc-x86_64 differs from tracked seed/out/omc-x86_64" >&2; return 1; }
  fi
  return 0
}

verify_all_rungs() {
  _va_dir=$1
  _va_exp=$2
  verify_table_entry rung seedE0 "$_va_dir/seedE0.bin" "$_va_exp" || return 1
  verify_table_entry rung hex1 "$_va_dir/hex1.bin" "$_va_exp" || return 1
  verify_table_entry rung asm2 "$_va_dir/asm2.bin" "$_va_exp" || return 1
  verify_table_entry rung om4 "$_va_dir/om4.bin" "$_va_exp" || return 1
  verify_table_entry rung omc_s1 "$_va_dir/omc_s1" "$_va_exp" || return 1
  verify_table_entry rung omc_boot "$_va_dir/omc_boot" "$_va_exp" || return 1
  verify_table_entry rung omc_uni "$_va_dir/omc" "$_va_exp" || return 1
  verify_table_entry rung omc_macos "$_va_dir/omc-macos" "$_va_exp" || return 1
  verify_table_entry rung omc_x86_64 "$_va_dir/omc-x86_64" "$_va_exp" || return 1
  return 0
}

verify_evidentia() {
  _ve_file=$1
  _ve_root=$2
  _ve_rc=0
  _ve_out=$(run_t "$EV_KERNEL" --verify-v2 "$_ve_file" --no-axioms --require-root "$_ve_root" 2>&1) || _ve_rc=$?
  if [ "$_ve_rc" -ne 0 ]; then
    echo "evidentia_kernel_v2 rejected $_ve_file (rc=$_ve_rc): $_ve_out" >&2
    if [ "$_ve_rc" -eq 124 ] || [ "$_ve_rc" -eq 126 ] || [ "$_ve_rc" -eq 127 ]; then
      return "$_ve_rc"
    fi
    return 1
  fi
  printf '%s\n' "$_ve_out" | grep -F -q "OMEV02_KERNEL_V2_PASS" \
    || { echo "missing OMEV02_KERNEL_V2_PASS: $_ve_out" >&2; return 1; }
  printf '%s\n' "$_ve_out" | grep -F -q "axiom_mask=0" \
    || { echo "missing axiom_mask=0: $_ve_out" >&2; return 1; }
  printf '%s\n' "$_ve_out" | grep -F -q "declared_axioms=NONE" \
    || { echo "missing declared_axioms=NONE: $_ve_out" >&2; return 1; }
  printf '%s\n' "$_ve_out" | grep -F -q "slab_merkle_root=$_ve_root" \
    || { echo "slab_merkle_root mismatch: $_ve_out" >&2; return 1; }
  return 0
}

verify_inspector_file() {
  _if_file=$1
  _if_out=$(run_t "$INSPECTOR" scan --strict --json "$_if_file" 2>&1) || {
    echo "omega-inspector failed on $_if_file: $_if_out" >&2
    return 1
  }
  printf '%s\n' "$_if_out" | grep -F -q '"rc":0' \
    || { echo "inspector rc != 0 on $_if_file: $_if_out" >&2; return 1; }
  printf '%s\n' "$_if_out" | grep -F -q '"verdict":"CLEAN"' \
    || { echo "inspector verdict != CLEAN on $_if_file: $_if_out" >&2; return 1; }
  for _if_key in reg_over spill_regs param_over6 decl_after_fn nested_new long_ident \
                 eager_bounds unbounded_while witt_xor_guard call_cycles zeon_retry_trap \
                 err16_syntax err11_ambig err9_params err25_target; do
    printf '%s\n' "$_if_out" | grep -F -q "\"$_if_key\":0" \
      || { echo "inspector finding $_if_key != 0 on $_if_file: $_if_out" >&2; return 1; }
  done
  return 0
}

NC_PASS=0

expect_fail_rc_grep() {
  _ef_label=$1
  _ef_want_rc=$2
  _ef_needle=$3
  shift 3
  _ef_log="$NC_DIR/last_nc.log"
  _ef_rc=0
  ( ulimit -c 0 2>/dev/null || true; "$@" ) > "$_ef_log" 2>&1 || _ef_rc=$?
  if [ "$_ef_rc" -eq 0 ]; then
    die "negative control unexpectedly PASSED (rc=0): $_ef_label"
  fi
  if [ "$_ef_rc" -eq 124 ] || [ "$_ef_rc" -eq 126 ] || [ "$_ef_rc" -eq 127 ]; then
    die "negative control hit infrastructure failure (rc=$_ef_rc): $_ef_label ($(head -c 240 "$_ef_log"))"
  fi
  if [ "$_ef_rc" -ne "$_ef_want_rc" ]; then
    die "negative control exited rc=$_ef_rc, want rc=$_ef_want_rc: $_ef_label ($(head -c 240 "$_ef_log"))"
  fi
  if [ -z "$_ef_needle" ] || ! grep -F -q "$_ef_needle" "$_ef_log"; then
    die "negative control missing expected diagnostic '$_ef_needle': $_ef_label (got: $(head -c 240 "$_ef_log"))"
  fi
  NC_PASS=$(( NC_PASS + 1 ))
  say "PASS NC: $_ef_label (rc=$_ef_rc: $_ef_needle)"
}

# ===========================================================================
# 1. Resolve live vs historical pin and verify pinned inputs against $EXP
# ===========================================================================
PIN=$(table_field pin "$EXP")
EXP_ROOT=$(table_field evidentia_root "$EXP")
LIVE_VER=""
LIVE_A64_PAIR=""
if [ -r "$REPO/si/release/CURRENT.tsv" ]; then
  LIVE_VER=$(awk -F'\t' '$1=="release_version"{print $2; exit}' "$REPO/si/release/CURRENT.tsv")
  _la_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2; exit}' "$REPO/si/release/CURRENT.tsv")
  _la_b=$(awk -F'\t' '$1=="omc_a64_bytes"{print $2; exit}' "$REPO/si/release/CURRENT.tsv")
  [ -n "$_la_sha" ] && [ -n "$_la_b" ] && LIVE_A64_PAIR="$_la_sha $_la_b"
fi
EXP_UNI_PAIR=$(awk '$1=="rung" && $2=="omc_uni"{print $3" "$4; exit}' "$EXP")
EXP_OMC_PAIR=$(awk '$1=="input" && $2=="seed/omc/omc.om"{print $3" "$4; exit}' "$EXP")
LIVE_OMC_PAIR="$(sha_file "$REPO/seed/omc/omc.om") $(size_file "$REPO/seed/omc/omc.om")"
EXP_IS_LIVE=0
if [ -n "$LIVE_A64_PAIR" ] && [ "$EXP_UNI_PAIR" = "$LIVE_A64_PAIR" ] && [ "$EXP_OMC_PAIR" = "$LIVE_OMC_PAIR" ]; then
  EXP_IS_LIVE=1
fi
SRC_REPO="$REPO"
if [ "$EXP_IS_LIVE" -eq 0 ] && git -C "$REPO" cat-file -e "${PIN}^{commit}" 2>/dev/null; then
  SRC_REPO="$WORK/pin_src"
  mkdir -p "$SRC_REPO"
  _plist="$WORK/pin_paths.txt"
  _units="$WORK/pin_units.txt"
  : > "$_units"
  if git -C "$REPO" cat-file -e "${PIN}:seed/omc/uni/omc-uni.units" 2>/dev/null; then
    git -C "$REPO" show "${PIN}:seed/omc/uni/omc-uni.units" > "$_units"
  fi
  {
    printf '%s\n' seed/rung0 seed/rung1 seed/rung2 seed/rung3 seed/rung4 seed/omc seed/ng seed/substrate si/directives
    awk '$1=="input" && NF>=2 { print $2 }' "$EXP"
    awk '!/^[[:space:]]*#/ && NF>=2 { print $2 }' "$_units"
  } | LC_ALL=C sort -u | grep -v '^seed/out' > "$_plist"
  set --
  while IFS= read -r _ap; do
    [ -n "$_ap" ] || continue
    set -- "$@" "$_ap"
  done < "$_plist"
  git -C "$REPO" archive "$PIN" -- "$@" > "$WORK/pin.tar" || die "git archive $PIN failed"
  tar -xf "$WORK/pin.tar" -C "$SRC_REPO" || die "tar extract $PIN failed"
  rm -f "$WORK/pin.tar"
fi

say "=== [1/7] Verify pinned inputs against $EXP ==="
verify_inputs_against_table "$SRC_REPO" "$EXP" 1 || die "pinned input verification failed"
say "PASS pinned inputs verified (pin=$PIN, live=$EXP_IS_LIVE)"

# ===========================================================================
# 2. Execute complete cold-start ladder from seedE0.hex -> Rung-6 omc + cross
# ===========================================================================
say "=== [2/7] Execute full cold-start Omega 2.0.0 ladder from seedE0.hex ==="
build_rung0_seedE0 "$REPO/seed/substrate/m1_authorship/seedE0.hex" "$BUILD" "$EXP" \
  || die "Rung-0 seedE0 build or self-rebuild failed"
say "PASS rung seedE0 $(sha_file "$BUILD/seedE0.bin") $(size_file "$BUILD/seedE0.bin") B (self-rebuild fixpoint + tracked match)"

run_t "$BUILD/seedE0.bin" < "$REPO/seed/rung1/hex1.hex" > "$BUILD/hex1.bin" \
  || die "seedE0 failed to build hex1.bin"
chmod 755 "$BUILD/hex1.bin"

verify_from_hex1 "$BUILD/hex1.bin" "$BUILD" "$EXP" \
  || die "Rung-1..4 (hex1 -> asm2 -> om4) verification failed"
say "PASS rung hex1 $(sha_file "$BUILD/hex1.bin") $(size_file "$BUILD/hex1.bin") B (self-rebuild fixpoint + tracked match)"
say "PASS rung asm2 $(sha_file "$BUILD/asm2.bin") $(size_file "$BUILD/asm2.bin") B (tracked match)"
say "PASS rung om4 $(sha_file "$BUILD/om4.bin") $(size_file "$BUILD/om4.bin") B (p_filesz + tracked match)"

verify_from_om4 "$BUILD/om4.bin" "$BUILD" "$EXP" \
  || die "Rung-5 (omc_s1 -> omc_boot fixpoint + probe) verification failed"
say "PASS rung omc_s1 $(sha_file "$BUILD/omc_s1") $(size_file "$BUILD/omc_s1") B"
say "PASS rung omc_boot $(sha_file "$BUILD/omc_boot") $(size_file "$BUILD/omc_boot") B (3-stage fixpoint + r5b_fwd exit 7)"

verify_rung6_and_cross "$BUILD/omc_boot" "$BUILD" "$EXP" \
  || die "Rung-6 unified omc or cross-target verification failed"
verify_all_rungs "$BUILD" "$EXP" || die "verify_all_rungs failed"
say "PASS rung omc_uni $(sha_file "$BUILD/omc") $(size_file "$BUILD/omc") B (fixpoint + matches seed/out/omc)"
say "PASS rung omc_macos $(sha_file "$BUILD/omc-macos") $(size_file "$BUILD/omc-macos") B (matches seed/out/omc-macos)"
say "PASS rung omc_x86_64 $(sha_file "$BUILD/omc-x86_64") $(size_file "$BUILD/omc-x86_64") B (matches seed/out/omc-x86_64)"

E0_OMC="$BUILD/omc"

# ===========================================================================
# Resolve verification binaries (in-repo fallback built by E0-born omc)
# ===========================================================================
EV_KERNEL=$(resolve_bin "${EVIDENTIA_KERNEL_V2:-}" evidentia_kernel_v2 || true)
if [ -z "$EV_KERNEL" ]; then
  [ -r "$REPO/proofs/evidentia/src/evidentia_kernel_v2.om" ] \
    || die "evidentia_kernel_v2 binary not found and in-repo source missing"
  run_t "$E0_OMC" < "$REPO/proofs/evidentia/src/evidentia_kernel_v2.om" > "$BIN_DIR/evidentia_kernel_v2" \
    || die "failed to compile in-repo evidentia_kernel_v2.om"
  chmod 755 "$BIN_DIR/evidentia_kernel_v2"
  EV_KERNEL="$BIN_DIR/evidentia_kernel_v2"
fi

EV_STORE=$(resolve_bin "${EVIDENTIA_STORE:-}" evidentia_store || true)
if [ -z "$EV_STORE" ]; then
  [ -r "$REPO/proofs/evidentia/src/evidentia_store.om" ] \
    || die "evidentia_store binary not found and in-repo source missing"
  run_t "$E0_OMC" < "$REPO/proofs/evidentia/src/evidentia_store.om" > "$BIN_DIR/evidentia_store" \
    || die "failed to compile in-repo evidentia_store.om"
  chmod 755 "$BIN_DIR/evidentia_store"
  EV_STORE="$BIN_DIR/evidentia_store"
fi

OM4D=$(resolve_bin "${OM4D_BIN:-}" om4d || true)
if [ -z "$OM4D" ]; then
  [ -r "$REPO/apps/mind4d/om/om4d_core.om" ] && [ -r "$REPO/apps/mind4d/om/om4d_cli.om" ] \
    || die "om4d binary not found and in-repo apps/mind4d/om sources missing"
  cat "$REPO/apps/mind4d/om/om4d_core.om" "$REPO/apps/mind4d/om/om4d_cli.om" \
    | run_t "$E0_OMC" > "$BIN_DIR/om4d" \
    || die "failed to compile in-repo om4d with E0-born omc"
  chmod 755 "$BIN_DIR/om4d"
  OM4D="$BIN_DIR/om4d"
fi

INSPECTOR=$(resolve_bin "${OMEGA_INSPECTOR:-}" omega-inspector || true)
[ -n "$INSPECTOR" ] || die "omega-inspector binary required (set OMEGA_INSPECTOR or install in PATH)"

QEMU_BIN=$(resolve_bin "${QEMU_X86_64:-}" qemu-x86_64 || true)
if [ -z "$QEMU_BIN" ] && [ -x /usr/bin/qemu-x86_64 ]; then
  QEMU_BIN=/usr/bin/qemu-x86_64
fi
[ -n "$QEMU_BIN" ] || QEMU_BIN="-"

# ===========================================================================
# 3. Replay Evidentia OMEV02 proof (seed0_equiv.omev2)
# ===========================================================================
say "=== [3/7] Replay Evidentia OMEV02 seed0_equiv.omev2 ==="
verify_evidentia "$REPO/seed/substrate/m1_authorship/seed0_equiv.omev2" "$EXP_ROOT" \
  || die "Evidentia OMEV02 verification failed"
say "PASS Evidentia OMEV02 replay (axiom_mask=0, declared_axioms=NONE, root=$EXP_ROOT)"

# ===========================================================================
# 4. Compile with E0-born omc and run seed0_formal_verify.om
# ===========================================================================
say "=== [4/7] Compile (E0-born omc) & run seed0_formal_verify.om ==="
cat "$REPO/si/directives/om2.om" "$REPO/seed/ng/sha256.om" \
    "$REPO/seed/substrate/m1_authorship/seed0_formal_verify.om" \
  | run_t "$E0_OMC" > "$BIN_DIR/seed0_formal_verify" \
  || die "E0-born omc failed to compile seed0_formal_verify.om"
chmod 755 "$BIN_DIR/seed0_formal_verify"
mkdir -p "$WORK/sv_scr"
SV_OUT=$(run_t "$BIN_DIR/seed0_formal_verify" "$REPO" "$WORK/sv_scr" 2>&1) \
  || die "seed0_formal_verify failed: $SV_OUT"
printf '%s\n' "$SV_OUT"
printf '%s\n' "$SV_OUT" | grep -F -q "SEED0_FORMAL_VERIFY PASS checks=5 transitions=8212 neg_controls=3" \
  || die "seed0_formal_verify missing expected PASS summary"
OV_PCT=$(printf '%s\n' "$SV_OUT" | sed -n 's/.*overlap_pct=\([0-9][0-9]*\).*/\1/p' | tail -n 1)
[ -n "$OV_PCT" ] && [ "$OV_PCT" -le 35 ] \
  || die "seed0_formal_verify anti-clone overlap_pct invalid or > 35: '$OV_PCT'"
expect_fail_rc_grep "seed0_formal_verify wrong-mode self-check" 15 \
  "SEED0_FORMAL_VERIFY FAIL step=5 code=90" \
  run_t "$BIN_DIR/seed0_formal_verify" "$REPO" "$WORK/sv_scr" wrong

# ===========================================================================
# 5. Compile with E0-born omc and run gate_m1_authorship.om
# ===========================================================================
say "=== [5/7] Compile (E0-born omc) & run gate_m1_authorship.om ==="
cat "$REPO/si/directives/om2.om" "$REPO/seed/ng/sha256.om" \
    "$REPO/seed/substrate/m1_authorship/gate_m1_authorship.om" \
  | run_t "$E0_OMC" > "$BIN_DIR/gate_m1_authorship" \
  || die "E0-born omc failed to compile gate_m1_authorship.om"
chmod 755 "$BIN_DIR/gate_m1_authorship"
mkdir -p "$WORK/gm_scr"
GM_OUT=$(run_t "$BIN_DIR/gate_m1_authorship" "$E0_OMC" "$REPO" "$WORK/gm_scr" \
  "$EV_KERNEL" "$EV_STORE" "$OM4D" "$QEMU_BIN" 2>&1) \
  || die "gate_m1_authorship failed: $GM_OUT"
printf '%s\n' "$GM_OUT"
printf '%s\n' "$GM_OUT" | grep -F -q "GATE_M1_AUTHORSHIP PASS checks=5 neg_controls=6 omev2_axioms=0 om4d_verified=1" \
  || die "gate_m1_authorship missing expected PASS summary"
expect_fail_rc_grep "gate_m1_authorship wrong-mode self-check" 25 \
  "GATE_M1_AUTHORSHIP FAIL step=5 code=90" \
  run_t "$BIN_DIR/gate_m1_authorship" "$E0_OMC" "$REPO" "$WORK/gm_scr" \
    "$EV_KERNEL" "$EV_STORE" "$OM4D" "$QEMU_BIN" wrong

# ===========================================================================
# 6. Run omega-inspector scan --strict --json on seed/substrate/m1_authorship/*.om
# ===========================================================================
say "=== [6/7] Run omega-inspector scan --strict --json on m1_authorship/*.om ==="
INSP_CNT=0
for omf in "$REPO"/seed/substrate/m1_authorship/*.om; do
  [ -f "$omf" ] || continue
  verify_inspector_file "$omf" || die "omega-inspector failed on $omf"
  say "PASS inspector CLEAN (0 findings): $(basename "$omf")"
  INSP_CNT=$(( INSP_CNT + 1 ))
done
[ "$INSP_CNT" -ge 2 ] || die "expected at least 2 .om files in seed/substrate/m1_authorship, got $INSP_CNT"

# ===========================================================================
# 7. Mandatory negative controls (all MUST fail with exact status + diagnostic)
# ===========================================================================
say "=== [7/7] Run mandatory negative controls (NC1..NC4) ==="

# NC1: 1-byte tampered seedE0.hex (mutate one valid hex digit in LUT word 03020100 -> 03020101)
mkdir -p "$NC_DIR/nc1"
sed 's/^03020100  # 0x30\.\.0x33/03020101  # 0x30..0x33/' \
  "$REPO/seed/substrate/m1_authorship/seedE0.hex" > "$NC_DIR/nc1/seedE0.hex"
assert_files_differ "$REPO/seed/substrate/m1_authorship/seedE0.hex" "$NC_DIR/nc1/seedE0.hex" \
  "NC1 setup failed: tampered seedE0.hex identical to original"
[ "$(size_file "$REPO/seed/substrate/m1_authorship/seedE0.hex")" = "$(size_file "$NC_DIR/nc1/seedE0.hex")" ] \
  || die "NC1 setup failed: expected exact 1-byte substitution"
expect_fail_rc_grep "NC1a 1-byte tampered seedE0.hex rejected by input hash check" 1 \
  "mismatch input seed/substrate/m1_authorship/seedE0.hex:" \
  verify_table_entry input seed/substrate/m1_authorship/seedE0.hex "$NC_DIR/nc1/seedE0.hex" "$EXP"
expect_fail_rc_grep "NC1b 1-byte tampered seedE0.hex rejected by rung0 ladder" 1 \
  "mismatch rung seedE0:" \
  build_rung0_seedE0 "$NC_DIR/nc1/seedE0.hex" "$NC_DIR/nc1/out" "$EXP"

# NC2: corrupted seed0_equiv.omev2 (1-byte flip) AND wrong --require-root
mkdir -p "$NC_DIR/nc2"
flip_byte "$REPO/seed/substrate/m1_authorship/seed0_equiv.omev2" "$NC_DIR/nc2/bad.omev2" 160 \
  || die "NC2 setup failed: could not flip byte in seed0_equiv.omev2"
expect_fail_rc_grep "NC2a 1-byte corrupted seed0_equiv.omev2 rejected by Evidentia" 1 \
  "OMEV02_KERNEL_V2_REJECT" \
  verify_evidentia "$NC_DIR/nc2/bad.omev2" "$EXP_ROOT"
expect_fail_rc_grep "NC2b wrong --require-root rejected by Evidentia" 1 \
  "OMEV02_KERNEL_V2_REJECT" \
  verify_evidentia "$REPO/seed/substrate/m1_authorship/seed0_equiv.omev2" \
    "0000000000000000000000000000000000000000000000000000000000000000"

# NC2c: valid axiom-bearing .omev2 (Quot.sound, axiom_mask=4) must pass without --no-axioms
# (proving fixture non-vacuity) and be rejected by verify_evidentia with OMEV02_KERNEL_V2_REJECT.
AXIOM_OMEV2="$REPO/proofs/evidentia/data/pilots/quot_pilot_v4331.omev2"
AXIOM_ROOT="44eb77c5d35fce8eefea784f403bfc541e11973fa7b5b4f8a2aa449fb7eb5e10"
[ -r "$AXIOM_OMEV2" ] || die "NC2c setup failed: missing axiom fixture $AXIOM_OMEV2"
AXIOM_BASE_OUT=$(run_t "$EV_KERNEL" --verify-v2 "$AXIOM_OMEV2" --require-root "$AXIOM_ROOT" 2>&1) \
  || die "NC2c fixture check failed without --no-axioms: $AXIOM_BASE_OUT"
printf '%s\n' "$AXIOM_BASE_OUT" | grep -F -q "OMEV02_KERNEL_V2_PASS" \
  || die "NC2c fixture missing OMEV02_KERNEL_V2_PASS: $AXIOM_BASE_OUT"
printf '%s\n' "$AXIOM_BASE_OUT" | grep -F -q "axiom_mask=4" \
  || die "NC2c fixture missing axiom_mask=4: $AXIOM_BASE_OUT"
expect_fail_rc_grep "NC2c axiom-bearing .omev2 (Quot.sound) rejected by --no-axioms" 1 \
  "OMEV02_KERNEL_V2_REJECT" \
  verify_evidentia "$AXIOM_OMEV2" "$AXIOM_ROOT"

# NC3: tampered expected-e0-v2.0.0.txt (mutated rung hash AND mutated input hash)
mkdir -p "$NC_DIR/nc3"
awk '
  $1=="rung" && $2=="omc_uni" {
    ch=substr($3,1,1); repl=(ch=="0" ? "1" : "0");
    $3=repl substr($3,2);
  }
  { print }
' "$EXP" > "$NC_DIR/nc3/expected_bad_rung.txt"
assert_files_differ "$EXP" "$NC_DIR/nc3/expected_bad_rung.txt" \
  "NC3a setup failed: tampered rung table identical to original"
expect_fail_rc_grep "NC3a tampered rung entry in expected-e0-v2.0.0.txt rejected" 1 \
  "mismatch rung omc_uni:" \
  verify_all_rungs "$BUILD" "$NC_DIR/nc3/expected_bad_rung.txt"

awk '
  $1=="input" && $2=="seed/substrate/m1_authorship/seedE0.hex" {
    ch=substr($3,1,1); repl=(ch=="0" ? "1" : "0");
    $3=repl substr($3,2);
  }
  { print }
' "$EXP" > "$NC_DIR/nc3/expected_bad_input.txt"
assert_files_differ "$EXP" "$NC_DIR/nc3/expected_bad_input.txt" \
  "NC3b setup failed: tampered input table identical to original"
expect_fail_rc_grep "NC3b tampered input entry in expected-e0-v2.0.0.txt rejected" 1 \
  "mismatch input seed/substrate/m1_authorship/seedE0.hex:" \
  verify_inputs_against_table "$SRC_REPO" "$NC_DIR/nc3/expected_bad_input.txt" 0

# NC4: poisoned hex1 binary AND poisoned om4 binary
mkdir -p "$NC_DIR/nc4_hex1" "$NC_DIR/nc4_om4"
flip_byte "$BUILD/hex1.bin" "$NC_DIR/nc4_hex1/hex1.bin" 700 \
  || die "NC4a setup failed: could not poison hex1.bin"
chmod 755 "$NC_DIR/nc4_hex1/hex1.bin"
expect_fail_rc_grep "NC4a poisoned hex1 binary rejected by rung verifier" 1 \
  "mismatch rung hex1:" \
  verify_from_hex1 "$NC_DIR/nc4_hex1/hex1.bin" "$NC_DIR/nc4_hex1/out" "$EXP"
expect_fail_rc_grep "NC4a2 poisoned hex1 binary rejected by self-rebuild check" 1 \
  "hex1 self-rebuild fixpoint mismatch" \
  verify_hex1_self_rebuild "$NC_DIR/nc4_hex1/hex1.bin" "$NC_DIR/nc4_hex1/hex1_s2.bin"

flip_byte "$BUILD/om4.bin" "$NC_DIR/nc4_om4/om4.bin" 16000 \
  || die "NC4b setup failed: could not poison om4.bin"
chmod 755 "$NC_DIR/nc4_om4/om4.bin"
expect_fail_rc_grep "NC4b poisoned om4 binary rejected by rung verifier" 1 \
  "mismatch rung om4:" \
  verify_from_om4 "$NC_DIR/nc4_om4/om4.bin" "$NC_DIR/nc4_om4/out" "$EXP"
expect_fail_rc_grep "NC4b2 poisoned om4 binary rejected when compiling omc_s1" 1 \
  "om4 failed compiling omc_s1" \
  verify_om4_compile_omc_s1 "$NC_DIR/nc4_om4/om4.bin" "$NC_DIR/nc4_om4/out_s1" "$EXP"

# NC4b3: stealthy Trojan om4 stub that exits 0 while emitting a 1-byte-poisoned omc_s1 (same byte size)
flip_byte "$BUILD/omc_s1" "$NC_DIR/nc4_om4/omc_s1_poison.bin" 200 \
  || die "NC4b3 setup failed: could not flip byte in omc_s1"
cat > "$NC_DIR/nc4_om4/trojan_om4.sh" <<EOF
#!/bin/sh
cat "$NC_DIR/nc4_om4/omc_s1_poison.bin"
EOF
chmod 755 "$NC_DIR/nc4_om4/trojan_om4.sh"
expect_fail_rc_grep "NC4b3 stealthy Trojan om4 emitting 1-byte-poisoned omc_s1 rejected" 1 \
  "mismatch rung omc_s1" \
  verify_om4_compile_omc_s1 "$NC_DIR/nc4_om4/trojan_om4.sh" "$NC_DIR/nc4_om4/out_trojan" "$EXP"

say "TEST_SEED_E0 PASS pin=$PIN omc=$(sha_file "$BUILD/omc") omc_macos=$(sha_file "$BUILD/omc-macos") omc_x86_64=$(sha_file "$BUILD/omc-x86_64") inspector_files=$INSP_CNT neg_controls=$NC_PASS"
exit 0
