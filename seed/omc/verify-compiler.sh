#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
# seed/omc/verify-compiler.sh -- Fail-closed compiler qualification & stamp writer.
# Runs:
#   1. gate-corpus.sh (auto-discovers real first-party build targets)
#   2. gate_diff.om   (deterministic Pure-OM-2 differential & regression suite)
#   3. gate_enc.om    (note enc: tag check + compiled AArch64 probe word checks)
#   4. core compiler suites (gate-range, gate-simd, gate-fma, gate-regalloc,
#      gate-recursion, gate-params8, gate-global-view, gate-contracts-v2, gate-macos-lib on Darwin)
# Atomically writes $(git rev-parse --git-path omc-gate-stamp) only if ALL four pass.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OS=$(uname -s)
if [ -n "${1:-}" ]; then
  OMC="$1"
elif [ "$OS" = "Darwin" ] && [ -x "$ROOT/seed/out/omc-macos" ]; then
  OMC="$ROOT/seed/out/omc-macos"
else
  OMC="$ROOT/seed/out/omc"
fi
if [ ! -x "$OMC" ]; then
  echo "VERIFY_COMPILER FAIL missing executable: $OMC" >&2
  exit 2
fi

BASE_OMC="${BASE_OMC:-}"
TMP=$(mktemp -d "${TMPDIR:-/tmp}/omc-verify.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM
cd "$ROOT"

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

TGT_PREFIX=""
MODE="linux"
if [ "$OS" = "Darwin" ]; then
  TGT_PREFIX="target a64macos
"
  MODE="macos"
fi

echo "=== [1/4] gate-corpus.sh ==="
sh seed/omc/gate-corpus.sh "$OMC"

echo "=== [2/4] gate_diff.om ==="
DIFF_BIN="$TMP/gate_diff"
{ printf '%s' "$TGT_PREFIX"; cat seed/omc/gate_diff.om; } | "$OMC" > "$DIFF_BIN"
chmod 755 "$DIFF_BIN"
mkdir -p "$TMP/diff"
"$DIFF_BIN" "$TMP/diff" "$MODE" "${DIFF_SEED:-20261218}"

diff_cnt=0
while IFS='	' read -r cname cexp; do
  [ -n "$cname" ] || continue
  csrc="$TMP/diff/$cname.om"
  cbin="$TMP/diff/$cname.bin"
  if ! "$OMC" < "$csrc" > "$cbin" 2> "$TMP/diff/$cname.err"; then
    echo "GATE_DIFF FAIL compile $cname:" >&2
    cat "$TMP/diff/$cname.err" >&2
    exit 1
  fi
  chmod 755 "$cbin"
  crc=0
  "$cbin" >/dev/null 2>&1 || crc=$?
  if [ "$crc" -ne "$cexp" ]; then
    echo "GATE_DIFF FAIL runtime $cname: got rc=$crc expected $cexp" >&2
    exit 1
  fi
  if [ -n "$BASE_OMC" ] && [ -x "$BASE_OMC" ]; then
    bbin="$TMP/diff/$cname.base"
    if "$BASE_OMC" < "$csrc" > "$bbin" 2>/dev/null; then
      chmod 755 "$bbin"
      brc=0
      "$bbin" >/dev/null 2>&1 || brc=$?
      if [ "$brc" -ne "$crc" ]; then
        echo "GATE_DIFF WARN/DIVERGE vs BASE_OMC on $cname: cand=$crc base=$brc exp=$cexp" >&2
      fi
    fi
  fi
  diff_cnt=$((diff_cnt + 1))
done < "$TMP/diff/manifest.tsv"
echo "GATE_DIFF PASS cases=$diff_cnt"

echo "=== [3/4] gate_enc.om ==="
ENC_BIN="$TMP/gate_enc"
{ printf '%s' "$TGT_PREFIX"; cat seed/omc/gate_enc.om; } | "$OMC" > "$ENC_BIN"
chmod 755 "$ENC_BIN"
"$ENC_BIN" source seed/omc/omc.om
"$ENC_BIN" probe-vf "$TMP/diff/diff_vf_probe.bin"
"$ENC_BIN" probe-vtconv "$TMP/diff/diff_vt_conv.bin"
"$ENC_BIN" probe-enhelp "$TMP/diff/diff_en_probe.bin"

echo "=== [4/4] compiler suites ==="
if [ "$OS" = "Linux" ]; then
  for g in \
    seed/omc/gate-range.sh \
    seed/omc/gate-simd.sh \
    seed/omc/gate-fma.sh \
    seed/omc/gate-regalloc.sh \
    seed/omc/gate-recursion.sh \
    seed/omc/gate-params8.sh \
    seed/omc/gate-global-view.sh \
    seed/omc/gate-contracts-v2.sh
  do
    sh "$g" "$OMC"
  done
elif [ "$OS" = "Darwin" ] && [ -f seed/omc/gate-macos-lib.sh ]; then
  sh seed/omc/gate-macos-lib.sh "$OMC"
fi

STAMP=$(git rev-parse --git-path omc-gate-stamp)
mkdir -p "$(dirname "$STAMP")"
OM_SHA=$(sha256_file seed/omc/omc.om)
BIN_SHA=$(sha256_file "$OMC")
TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)
TMP_STAMP="$STAMP.tmp.$$"
cat > "$TMP_STAMP" <<EOF
omc_om_sha256=$OM_SHA
omc_bin_sha256=$BIN_SHA
corpus=PASS
diff=PASS
enc=PASS
suites=PASS
host=$OS-$(uname -m)
ts=$TS
EOF
mv -f "$TMP_STAMP" "$STAMP"
echo "VERIFY_COMPILER PASS stamp=$STAMP omc_om_sha256=$OM_SHA"
