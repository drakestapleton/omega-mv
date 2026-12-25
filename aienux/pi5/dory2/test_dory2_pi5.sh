#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# aienux/pi5/dory2/test_dory2_pi5.sh: Host verification suite for Raspberry Pi 5
# Dory 2.0 4B NVFP4 Milestone 1 packer (dory2_pack) and inference engine (dory2_infer).
# CI/offline friendly: needs no external weight files; if DORY2_CAPSULE is set,
# additionally verifies the capsule (--verify-fast if golden dir is available, else --verify-capsule).

set -eu

DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
ROOT="$(CDPATH= cd -- "$DIR/../../.." && pwd)"
SRC="$DIR/src"
OMC="${OMC:-$ROOT/seed/out/omc}"

if [ ! -x "$OMC" ]; then
  echo "FAIL: missing executable compiler at $OMC" >&2
  exit 1
fi

TMP="$(mktemp -d "${TMPDIR:-/tmp}/aienos-pi5-dory2-test.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT INT TERM

echo "=== [1/6] Hygiene, SPDX, positive copy, and composed omega-inspector --strict ==="

HYG_FAIL=0
PERS_PAT="$(printf '/%s/%s|/%s/%s' 'home' 'drakestapleton' 'Users' 'drakestapleton')"
DASH_PAT="$(printf '\342\200\223|\342\200\224')"

for f in "$DIR"/*.sh "$DIR"/*.md "$SRC"/*.om; do
  [ -f "$f" ] || continue
  if grep -inE 'zero[- ](cuda|c(\+\+)?|python|gcc|llvm|rust|rocm|libc|pytorch|vulkan)' "$f"; then
    echo "FAIL: forbidden negative-definition copy found in $f" >&2
    HYG_FAIL=1
  fi
  if LC_ALL=C grep -nE "$DASH_PAT" "$f"; then
    echo "FAIL: em/en dash found in $f" >&2
    HYG_FAIL=1
  fi
  if grep -nE "$PERS_PAT" "$f"; then
    echo "FAIL: hardcoded personal path found in $f" >&2
    HYG_FAIL=1
  fi
done
if [ "$HYG_FAIL" -ne 0 ]; then
  exit 1
fi

OM_CNT=0
for f in "$SRC"/*.om; do
  OM_CNT=$((OM_CNT + 1))
  grep -q 'SPDX-License-Identifier: LicenseRef-SRCL-1.3' "$f" || {
    echo "FAIL: missing LicenseRef-SRCL-1.3 SPDX header in $f" >&2
    exit 1
  }
  grep -q 'Copyright (c) 2026 Drake Stapleton <drake@aienos.com>' "$f" || {
    echo "FAIL: missing copyright header in $f" >&2
    exit 1
  }
done
if [ "$OM_CNT" -ne 17 ]; then
  echo "FAIL: expected 17 .om source units in $SRC, found $OM_CNT" >&2
  exit 1
fi
for f in "$DIR/build.sh" "$DIR/test_dory2_pi5.sh" "$DIR/README.md"; do
  if [ ! -f "$f" ]; then
    echo "FAIL: missing required deliverable $f" >&2
    exit 1
  fi
  grep -q 'SPDX-License-Identifier: LicenseRef-SRCL-1.3' "$f" || {
    echo "FAIL: missing LicenseRef-SRCL-1.3 SPDX header in $f" >&2
    exit 1
  }
done

INSPECTOR=""
if command -v omega-inspector >/dev/null 2>&1; then
  INSPECTOR="$(command -v omega-inspector)"
elif [ -x "$HOME/.local/bin/omega-inspector" ]; then
  INSPECTOR="$HOME/.local/bin/omega-inspector"
fi
if [ -z "$INSPECTOR" ]; then
  echo "FAIL: omega-inspector binary not found" >&2
  exit 1
fi

cat "$SRC/00_head.om" "$SRC/common_decls.om" "$SRC/sha256_decls.om" "$SRC/pack_decls.om" \
    "$SRC/common_math.om" "$SRC/sha256_bare.om" "$SRC/pack_st.om" "$SRC/pack_tok.om" "$SRC/pack_main.om" \
    > "$TMP/pack_unit.om"
cat "$SRC/00_head.om" "$SRC/common_decls.om" "$SRC/sha256_decls.om" "$SRC/dory2_tok_decls.om" \
    "$SRC/dory2_state_decls.om" "$SRC/dory2_cli_decls.om" \
    "$SRC/common_math.om" "$SRC/sha256_bare.om" "$SRC/dory2_io_linux.om" "$SRC/dory2_tok.om" \
    "$SRC/dory2_gemv.om" "$SRC/dory2_model.om" "$SRC/dory2_cli.om" \
    > "$TMP/infer_unit.om"

for u in "$TMP/pack_unit.om" "$TMP/infer_unit.om"; do
  jout="$(timeout --kill-after=10s 60s "$INSPECTOR" scan --strict --json "$u")"
  case "$jout" in
    *'"verdict":"CLEAN"'*) ;;
    *)
      echo "FAIL: omega-inspector --strict failed on $u: $jout" >&2
      exit 1
      ;;
  esac
done
echo "PASS [1/6]: 17/17 SPDX/copy/hygiene clean and 2/2 composed units omega-inspector --strict CLEAN"

echo "=== [2/6] Deterministic 2x ELF64 build + dit=0 + caller-dir preservation ==="
mkdir -p "$TMP/b1" "$TMP/b2"
printf 'preserve-me\n' > "$TMP/b1/sentinel.txt"

sh "$DIR/build.sh" all "$TMP/b1"
sh "$DIR/build.sh" all "$TMP/b2"

if [ "$(cat "$TMP/b1/sentinel.txt")" != "preserve-me" ]; then
  echo "FAIL: build.sh disturbed pre-existing caller file in output dir" >&2
  exit 1
fi

for name in dory2_pack dory2_infer; do
  if ! cmp -s "$TMP/b1/$name" "$TMP/b2/$name"; then
    echo "FAIL: non-deterministic build for $name" >&2
    exit 1
  fi
  magic="$(od -An -tx1 -N4 "$TMP/b1/$name" | tr -d ' \n')"
  if [ "$magic" != "7f454c46" ]; then
    echo "FAIL: expected ELF64 magic (7f454c46) for $name, got $magic" >&2
    exit 1
  fi
  if command -v objdump >/dev/null 2>&1; then
    dit_n="$(objdump -d "$TMP/b1/$name" 2>/dev/null | grep -i -E '\bdit\b' | wc -l | tr -d ' ' || true)"
    if [ "$dit_n" != "0" ]; then
      echo "FAIL: DIT instructions found in $name: $dit_n" >&2
      exit 1
    fi
  fi
done

PACK_BIN="$TMP/b1/dory2_pack"
INFER_BIN="$TMP/b1/dory2_infer"
PACK_SZ="$(wc -c < "$PACK_BIN" | tr -d ' ')"
INFER_SZ="$(wc -c < "$INFER_BIN" | tr -d ' ')"
PACK_SHA="$(sha256sum "$PACK_BIN" | awk '{print $1}')"
INFER_SHA="$(sha256sum "$INFER_BIN" | awk '{print $1}')"
echo "PASS [2/6]: deterministic ELF64 + dit=0 (dory2_pack=${PACK_SZ}B ${PACK_SHA}; dory2_infer=${INFER_SZ}B ${INFER_SHA})"

echo "=== [3/6] Offline negative controls & loop-bound guard ==="
# Prepare synthetic capsules (no 3.2 GB weights needed):
#   trunc.omd2: 64 bytes (< 58,368 B minimum header + directory)
#   bad_magic.omd2: 58,368 zero bytes (invalid magic -> rc=2)
#   bad_magic_b0.omd2: 58,368 bytes with "XMD20001" (byte-0 magic corrupt -> rc=2)
#   bad_ver.omd2: 58,368 bytes with OMD20001 + ver=2 (invalid version -> rc=4)
#   bad_sha.omd2: 58,368 bytes with OMD20001 + ver=1 + total=58368 + payload=54272 + slots=848 + empty SHA (invalid hdr SHA -> rc=9)
dd if=/dev/zero of="$TMP/trunc.omd2" bs=64 count=1 2>/dev/null
dd if=/dev/zero of="$TMP/bad_magic.omd2" bs=512 count=114 2>/dev/null

cp "$TMP/bad_magic.omd2" "$TMP/bad_magic_b0.omd2"
printf 'XMD20001\001\000\000\000\000\000\000\000' | dd of="$TMP/bad_magic_b0.omd2" bs=1 conv=notrunc 2>/dev/null

cp "$TMP/bad_magic.omd2" "$TMP/bad_ver.omd2"
printf 'OMD20001\002\000\000\000\000\000\000\000' | dd of="$TMP/bad_ver.omd2" bs=1 conv=notrunc 2>/dev/null

cp "$TMP/bad_magic.omd2" "$TMP/bad_sha.omd2"
# Header fields (u64 LE):
#   0..7:   "OMD20001"
#   8..15:  ver = 1                (01 00 00 00 00 00 00 00)
#   16..23: total = 58368 = 0xe400 (00 e4 00 00 00 00 00 00)
#   24..31: pay   = 54272 = 0xd400 (00 d4 00 00 00 00 00 00)
#   32..39: dir_off = 4096 = 0x1000(00 10 00 00 00 00 00 00)
#   40..47: slots = 848 = 0x0350   (50 03 00 00 00 00 00 00)
printf 'OMD20001\001\000\000\000\000\000\000\000\000\344\000\000\000\000\000\000\000\324\000\000\000\000\000\000\000\020\000\000\000\000\000\000\120\003\000\000\000\000\000\000' \
  | dd of="$TMP/bad_sha.omd2" bs=1 conv=notrunc 2>/dev/null

expect_rc() {
  label="$1"
  want="$2"
  shift 2
  set +e
  out="$(timeout --kill-after=10s 30s "$@" 2>&1)"
  got=$?
  set -e
  if [ "$got" -ne "$want" ]; then
    echo "FAIL: control '$label' expected rc=$want, got rc=$got (out: $out)" >&2
    return 1
  fi
}

run_infer_controls() {
  bin="$1"
  expect_rc "infer_no_args" 1 "$bin" || return 1
  expect_rc "infer_missing_cap" 3 "$bin" --verify-capsule "$TMP/does_not_exist.omd2" || return 1
  expect_rc "infer_trunc_cap" 3 "$bin" --verify-capsule "$TMP/trunc.omd2" || return 1
  expect_rc "infer_bad_magic" 2 "$bin" --verify-capsule "$TMP/bad_magic.omd2" || return 1
  expect_rc "infer_bad_magic_b0" 2 "$bin" --verify-capsule "$TMP/bad_magic_b0.omd2" || return 1
  expect_rc "infer_bad_ver" 4 "$bin" --verify-capsule "$TMP/bad_ver.omd2" || return 1
  expect_rc "infer_bad_hdr_sha" 9 "$bin" --verify-capsule "$TMP/bad_sha.omd2" || return 1
  expect_rc "infer_unknown_cmd" 7 "$bin" --unknown-cmd "$TMP/bad_magic.omd2" || return 1
  # Verify loop-count bounds guard (k=0 and k=5 rejected cleanly without touching weights)
  inv_out="$(timeout --kill-after=10s 30s "$bin" --check-invalid-loops "$TMP/bad_magic.omd2")" || return 1
  case "$inv_out" in
    *"INVALID_LOOPS_PASS k0_rc=1 k5_rc=1"*) ;;
    *)
      echo "FAIL: unexpected --check-invalid-loops output: $inv_out" >&2
      return 1
      ;;
  esac
}

expect_rc "pack_no_args" 1 "$PACK_BIN"
set +e
timeout --kill-after=10s 30s "$PACK_BIN" "$TMP/no_such_model_dir" "$TMP/bad_out.omd2" >/dev/null 2>&1
pk_rc=$?
set -e
if [ "$pk_rc" -eq 0 ] || [ "$pk_rc" -ge 124 ]; then
  echo "FAIL: pack missing model_dir expected clean nonzero refusal, got rc=$pk_rc" >&2
  exit 1
fi
run_infer_controls "$INFER_BIN"
echo "PASS [3/6]: 11/11 offline negative controls & loop-bound guard PASS (no crashes)"

echo "=== [4/6] build.sh CLI safety controls ==="
expect_rc "build_bad_mode" 2 sh "$DIR/build.sh" bogus "$TMP/b1"
expect_rc "build_root_dir" 2 sh "$DIR/build.sh" all /
expect_rc "build_extra_args" 2 sh "$DIR/build.sh" all "$TMP/b1" extra
ln -s "$TMP/b1" "$TMP/sym_out"
expect_rc "build_symlink_dir" 2 sh "$DIR/build.sh" all "$TMP/sym_out"
echo "PASS [4/6]: build.sh safety controls (4/4 rc=2)"

echo "=== [5/6] Rule 24 mutation self-check (5/5 mutants must be killed) ==="
run_dory_mutant() {
  mname="$1"
  target_file="$2"
  pat="$3"
  rep="$4"
  msrc="$TMP/msrc_${mname}"
  mkdir -p "$msrc"
  cp "$SRC"/*.om "$msrc/"
  sed "s|${pat}|${rep}|" "$SRC/$target_file" > "$msrc/$target_file"
  if cmp -s "$SRC/$target_file" "$msrc/$target_file"; then
    echo "FAIL: mutant $mname did not modify $target_file" >&2
    exit 1
  fi
  cat "$msrc/00_head.om" "$msrc/common_decls.om" "$msrc/sha256_decls.om" "$msrc/dory2_tok_decls.om" \
      "$msrc/dory2_state_decls.om" "$msrc/dory2_cli_decls.om" \
      "$msrc/common_math.om" "$msrc/sha256_bare.om" "$msrc/dory2_io_linux.om" "$msrc/dory2_tok.om" \
      "$msrc/dory2_gemv.om" "$msrc/dory2_model.om" "$msrc/dory2_cli.om" \
      > "$TMP/${mname}_unit.om"
  timeout --kill-after=10s 60s "$OMC" < "$TMP/${mname}_unit.om" > "$TMP/${mname}.bin"
  chmod +x "$TMP/${mname}.bin"
  if run_infer_controls "$TMP/${mname}.bin" >/dev/null 2>&1; then
    echo "FAIL: Rule 24 mutant $mname SURVIVED!" >&2
    exit 1
  fi
  echo "  KILLED $mname"
}

run_dory_mutant m1_magic   dory2_io_linux.om 'ne get d2_hdr_buf 0 79' 'eq get d2_hdr_buf 0 255'
run_dory_mutant m2_ver     dory2_io_linux.om 'if ne ver 1'            'if eq ver 99'
run_dory_mutant m3_hdr_sha dory2_io_linux.om 'if ne get s2_out i get d2_hdr_buf add 4064 i' 'if false'
run_dory_mutant m4_loops   dory2_model.om    'if or lt num_loops 1 gt num_loops 4'          'if false'
run_dory_mutant m5_argcnt  dory2_cli.om      'if lt argcnt 3'         'if lt argcnt 1'
echo "PASS [5/6]: 5/5 Rule 24 mutants killed"

echo "=== [6/6] Optional DORY2_CAPSULE weights check ==="
WEIGHTS_STATUS="NOT_RUN"
if [ -n "${DORY2_CAPSULE:-}" ]; then
  if [ ! -f "$DORY2_CAPSULE" ]; then
    echo "FAIL: DORY2_CAPSULE set to missing file: $DORY2_CAPSULE" >&2
    exit 1
  fi
  GOLDEN_DIR="${DORY2_GOLDEN:-$(dirname -- "$DORY2_CAPSULE")/../golden}"
  if [ -d "$GOLDEN_DIR" ] && [ -f "$GOLDEN_DIR/tok_cases.tsv" ]; then
    timeout --kill-after=10s 120s "$INFER_BIN" --test-tok "$DORY2_CAPSULE" "$GOLDEN_DIR/tok_cases.tsv"
  fi
  if [ -d "$GOLDEN_DIR" ] && [ -f "$GOLDEN_DIR/p1_k1_meta.tsv" ]; then
    timeout --kill-after=10s 120s "$INFER_BIN" --verify-fast "$DORY2_CAPSULE" "$GOLDEN_DIR"
  else
    timeout --kill-after=10s 120s "$INFER_BIN" --verify-capsule "$DORY2_CAPSULE"
  fi
  WEIGHTS_STATUS="VERIFIED"
  echo "PASS [6/6]: optional capsule verified ($DORY2_CAPSULE)"
else
  echo "PASS [6/6]: DORY2_CAPSULE unset (offline CI mode, weights=NOT_RUN)"
fi

echo "AIENUX_PI5_DORY2_GATE PASS units=17 inspector=2/2 det=PASS dit=0 neg=15 mutants=5/5 pack_bytes=$PACK_SZ infer_bytes=$INFER_SZ weights=$WEIGHTS_STATUS pi5_silicon=NOT_RUN"
