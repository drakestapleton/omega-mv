#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Build script for AIEN Crucible v2.0 - Firelang (--system AOT) competitor.
# Pure POSIX shell + firec --system + cc -O3 (zero C shims, zero Python).
# Usage:
#   sh bench/aien_crucible/v2/firelang/build.sh [--out <bin>] [--mutant M01..M14]
set -eu

DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
SRC="$DIR/crucible_v2.fire"
FIREC="${FIREC:-/Users/drakestapleton/workspace/firelang/.fire-build/firec}"
OUT="$DIR/crucible_v2"
MUTANT=""

while [ $# -gt 0 ]; do
  case "$1" in
    --out) OUT="$2"; shift 2 ;;
    --mutant) MUTANT="$2"; shift 2 ;;
    --firec) FIREC="$2"; shift 2 ;;
    *) echo "unknown flag: $1" >&2; exit 2 ;;
  esac
done

if [ ! -x "$FIREC" ]; then
  echo "firec not found or not executable: $FIREC" >&2
  exit 1
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

BUILD_SRC="$SRC"
if [ -n "$MUTANT" ]; then
  BUILD_SRC="$TMP/crucible_v2_mut.fire"
  case "$MUTANT" in
    M01) OLD='let ovf_bad := hdr_off > 18446744073709551615 - hdr_len;'; NEW='let ovf_bad := false;' ;;
    M02) OLD='else if u1 >= 55296 && u1 <= 56319 then'; NEW='else if false && u1 >= 55296 && u1 <= 56319 then' ;;
    M03) OLD='rtStore(accs + 0, rtLoad(accs + 0) + xor64(st, val, key))'; NEW='rtStore(accs + 0, rtLoad(accs + 0) + val)' ;;
    M04) OLD='let c1 := f32Mul(st, 1, 1073741824) = 2;'; NEW='let c1 := false;' ;;
    M05) OLD='if mlen >= 3 then'; NEW='if false then' ;;
    M06) OLD='let bad := ctEq16(st, tag, tag2, 0, 0) != 0;'; NEW='let bad := false;' ;;
    M07) OLD='let stop := if endPos < nTasks then endPos else nTasks;'; NEW='let stop := if endPos < nTasks then endPos - 1 else nTasks;' ;;
    M08) OLD='let okStream := got = len && eqBytes(buf, recvBuf, len);'; NEW='let okStream := got = len && eqBytes(buf, recvBuf, len) && false;' ;;
    M09) OLD='let deadlineMs := if prof = 0 then 250 else if prof = 1 then 500 else 1000;'; NEW='let deadlineMs := 0;' ;;
    M10) OLD='let s0 := a0 + b0; let c0 := if s0 < a0 then 1 else 0;'; NEW='let s0 := a0 + b0; let c0 := 0;' ;;
    M11) OLD='if rtByte(rtLoad(tbls + 48) + i) = 0 then'; NEW='if true then' ;;
    M12) OLD='ti < tj || (ti = tj && rtLoad(h + i * 16 + 8) < rtLoad(h + j * 16 + 8))'; NEW='ti > tj || (ti = tj && rtLoad(h + i * 16 + 8) < rtLoad(h + j * 16 + 8))' ;;
    M13) OLD='if ct != 3 then m13SetErr(cs, 1) else'; NEW='if ct = 99 then m13SetErr(cs, 1) else' ;;
    M14) OLD='let wr := if q = 0 then pc else if q = 1 then ps else if q = 2 then f64Neg(st, ps) else f64Neg(st, pc);'; NEW='let wr := if q = 0 then ps else if q = 1 then pc else if q = 2 then f64Neg(st, ps) else f64Neg(st, pc);' ;;
    *) echo "unknown mutant: $MUTANT" >&2; exit 2 ;;
  esac
  MUT_OLD="$OLD" MUT_NEW="$NEW" awk '
    BEGIN { old = ENVIRON["MUT_OLD"]; rep = ENVIRON["MUT_NEW"]; hits = 0 }
    {
      idx = index($0, old)
      if (idx > 0) {
        hits++
        $0 = substr($0, 1, idx - 1) rep substr($0, idx + length(old))
      }
      print
    }
    END { if (hits != 1) { print "mutant match count=" hits > "/dev/stderr"; exit 3 } }
  ' "$SRC" > "$BUILD_SRC"
fi

"$FIREC" --system main < "$BUILD_SRC" > "$TMP/crucible_v2.o"
cc -O3 "$TMP/crucible_v2.o" -o "$OUT"
chmod +x "$OUT"
