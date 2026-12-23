#!/usr/bin/env bash
# Failing control for cert_prio single-source-of-truth and fail-closed merge:
# 1. Exactly one file in src/*.om (src/loom_cert_common.om) may define cert_prio and cert_merge.
# 2. src/loom_cert_common.om must pass omega-inspector scan --strict --json CLEAN.
# 3. For every unit in src/*.om that calls cert_merge, extract that unit CERT_* constants,
#    concatenate src/loom_cert_common.om, compile with pinned omc, and verify:
#    - unknown codes (0, 6) merged with CERT_SAFE in either order never return CERT_SAFE
#      and rank priority 5 (CERT_INVALID);
#    - CERT_SAFE + CERT_SAFE returns CERT_SAFE with priority 1 (catches dropped CERT_SAFE guard);
#    - strict precedence ordering SAFE < INC_PREC < VIOL < INC_RNG < INVALID holds.
# Exit 0: PASS. Exit 1: FAIL. Exit 3: NOT_RUN.
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT"

OMC="${OMC:-$(cd "$ROOT/../.." && pwd)/seed/out/omc}"
INSPECTOR="${INSPECTOR:-/home/drakestapleton/.local/bin/omega-inspector}"
EXP_OMC_SHA="0ca853b6af366b294d3835640bac81b4251b15e42c6f174e9576cf262585a1d8"
SRC_DIR="${1:-src}"
COMMON="$SRC_DIR/loom_cert_common.om"

[ -x "$OMC" ] || { echo "NOT_RUN: no compiler at $OMC"; exit 3; }
[ -x "$INSPECTOR" ] || { echo "NOT_RUN: no inspector at $INSPECTOR"; exit 3; }
[ -f "$COMMON" ] || { echo "FAIL: missing shared unit $COMMON" >&2; exit 1; }
got="$(sha256sum "$OMC" | cut -d" " -f1)"
[ "$got" = "$EXP_OMC_SHA" ] || { echo "NOT_RUN: omc sha256 $got != PIN $EXP_OMC_SHA"; exit 3; }

prio_defs="$(grep -l "^fn cert_prio " "$SRC_DIR"/*.om || true)"
merge_defs="$(grep -l "^fn cert_merge " "$SRC_DIR"/*.om || true)"
if [ "$prio_defs" != "$COMMON" ] || [ "$merge_defs" != "$COMMON" ]; then
  echo "FAIL: cert_prio/cert_merge must be defined ONLY in $COMMON" >&2
  echo "  cert_prio defs: $prio_defs" >&2
  echo "  cert_merge defs: $merge_defs" >&2
  exit 1
fi

INSP_OUT="$(timeout --kill-after=10s 60s "$INSPECTOR" scan --strict --json "$COMMON")"
for chk in "\"verdict\":\"CLEAN\"" "\"call_cycles\":0" "\"reg_over\":0" "\"unbounded_while\":0"; do
  echo "$INSP_OUT" | grep -q "$chk" || {
    echo "FAIL: $COMMON failed inspector check $chk: $INSP_OUT" >&2
    exit 1
  }
done

WORK="$(mktemp -d)"
trap "rm -rf \"$WORK\"" EXIT

fail=0
units=0
for f in "$SRC_DIR"/*.om; do
  [ "$f" = "$COMMON" ] && continue
  grep -q "cert_merge " "$f" || continue
  units=$((units + 1))
  u="$(basename "$f" .om)"
  h="$WORK/$u.om"
  {
    printf "om2\n"
    grep -E "^const CERT_(SAFE|VIOL|INC_PREC|INC_RNG|INVALID) " "$f"
    cat "$COMMON"
    cat << "OMEOF"
fn unknown_ok a ulong b ulong to bool
  m = cert_merge a b
  if eq m CERT_SAFE
    ret false
  end
  ret eq cert_prio m 5
end
fn main to int
  bad = int 0
  if not unknown_ok CERT_SAFE 0
    bad = add bad 1
  end
  if not unknown_ok CERT_SAFE 6
    bad = add bad 2
  end
  if not unknown_ok 0 CERT_SAFE
    bad = add bad 4
  end
  if not unknown_ok 6 CERT_SAFE
    bad = add bad 8
  end
  if or ne cert_merge CERT_SAFE CERT_SAFE CERT_SAFE ne cert_prio CERT_SAFE 1
    bad = add bad 16
  end
  if or ne cert_merge CERT_SAFE CERT_VIOL CERT_VIOL ne cert_merge CERT_VIOL CERT_SAFE CERT_VIOL
    bad = add bad 32
  end
  if or ne cert_merge CERT_SAFE CERT_INC_PREC CERT_INC_PREC ne cert_merge CERT_INC_PREC CERT_VIOL CERT_VIOL
    bad = add bad 64
  end
  if or ne cert_merge CERT_VIOL CERT_INC_RNG CERT_INC_RNG ne cert_merge CERT_INC_RNG CERT_INVALID CERT_INVALID
    bad = add bad 128
  end
  ret bad
end
OMEOF
  } > "$h"
  if ! timeout --kill-after=10s 60s "$OMC" < "$h" > "$WORK/$u.bin" 2> "$WORK/$u.err"; then
    echo "FAIL $u harness did not compile: $(head -c 200 "$WORK/$u.err")" >&2
    fail=1
    continue
  fi
  chmod +x "$WORK/$u.bin"
  set +e
  "$WORK/$u.bin"
  rc=$?
  set -e
  if [ "$rc" -eq 0 ]; then
    echo "PASS $u"
  else
    echo "FAIL $u mask=$rc (1,2: SAFE+0/6; 4,8: 0/6+SAFE; 16: SAFE guard; 32,64,128: precedence)" >&2
    fail=1
  fi
done

[ "$units" -eq 7 ] || { echo "FAIL expected 7 consumer units, got $units" >&2; exit 1; }
if [ "$fail" -eq 0 ]; then
  echo "CERT_PRIO PASS units=$units single_source=$COMMON"
  exit 0
fi
echo "CERT_PRIO FAIL units=$units" >&2
exit 1
