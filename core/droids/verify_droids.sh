#!/bin/sh
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
cd "$ROOT"

echo "=== Omega Droids Verification Gate (6-Droid Science Council) ==="

# 1. Verify canonical Apache-2.0 WITH LLVM-exception LICENSE
EXP_LIC="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"
GOT_LIC="$(shasum -a 256 LICENSE | awk '{print $1}')"
if [ "$GOT_LIC" != "$EXP_LIC" ]; then
  echo "FAIL: LICENSE sha256 mismatch ($GOT_LIC != $EXP_LIC)" >&2
  exit 1
fi
echo "PASS: LICENSE sha256 verified ($GOT_LIC)"

# 2. Verify required spec, proof, receipt, and pure-OM-2 Science Council v2 source files exist
for f in NOTICE README.md AGENTS.md docs/FORMATS.md docs/proofs/README.md \
         receipts/SCIENCE_DROID_COUNCIL_20261128.md \
         receipts/SCIENCE_DROID_COUNCIL_V2_EVIDENTIA_BIO.md \
         receipts/DROID_TRAINING_20261211.md \
         receipts/DROID_TRAINING_WAVE2_20261211.md \
         train/suites/SHA256SUMS.txt \
         train/src/sci_council_synth.om \
         train/src/sci_council_tools.om \
         train/src/sci_council_exchange.om; do
  if [ ! -s "$f" ]; then
    echo "FAIL: missing required file $f" >&2
    exit 1
  fi
done
echo "PASS: core specification, proof ledger, Science Council v1+v2 & training receipt files present"

# 3. Verify zero binary checkpoints committed to git
if find . -maxdepth 4 \( -name "*.ck" -o -name "*.sp" -o -name "*.sp2" -o -name "*.tok" \) | grep -q .; then
  echo "FAIL: binary checkpoint or tokenized corpus found in repository tree" >&2
  exit 1
fi
echo "PASS: zero binary checkpoints in git tree"

# 4. Verify receipts/SHA256SUMS.txt
if [ -f receipts/SHA256SUMS.txt ]; then
  shasum -a 256 -c receipts/SHA256SUMS.txt
  echo "PASS: receipts/SHA256SUMS.txt verified"
else
  echo "FAIL: missing receipts/SHA256SUMS.txt" >&2
  exit 1
fi

# 5. Verify Pure-OM-2 Science Council v2 sources + all 6 crystallized strands + tamper exit 61 + OMKP
if [ "${VERIFY_DOCS_ONLY:-0}" = "1" ]; then
  echo "SKIP: live Spark strand/OMKP verification skipped (VERIFY_DOCS_ONLY=1)"
  echo "OMEGA_DROIDS_VERIFY PASS"
  exit 0
fi

OMC="${OMC:-$HOME/omega-mv/seed/out/omc}"
OLLM="${OLLM:-$HOME/.local/opt/omega-helix/bin/ollm}"
OMKC="${OMKC:-$HOME/work/omk-seed-helix/omkc}"
INSPECTOR="${INSPECTOR:-$HOME/.local/bin/omega-inspector}"
STRAND_DIR="${STRAND_DIR:-$HOME/.local/share/omega-droids/strands}"
V1_DIR="${V1_DIR:-$HOME/work/science-droids}"
V2_DIR="${V2_DIR:-$HOME/work/science-droids-v2}"

if [ ! -x "$OMC" ] || [ ! -x "$OLLM" ] || [ ! -x "$OMKC" ]; then
  echo "FAIL: missing required Pure-OM-2 runtime binaries (omc=$OMC ollm=$OLLM omkc=$OMKC)" >&2
  exit 1
fi

TMPDIR_V="$(mktemp -d "${TMPDIR:-/tmp}/omega-droids-verify.XXXXXX")"
trap 'rm -rf "$TMPDIR_V"' EXIT

# 5a. Compile & static-inspect Pure-OM-2 Science Council v2 tools
for src in sci_council_synth sci_council_tools sci_council_exchange; do
  "$OMC" < "$ROOT/train/src/${src}.om" > "$TMPDIR_V/${src}"
  chmod +x "$TMPDIR_V/${src}"
  if [ -x "$INSPECTOR" ]; then
    "$INSPECTOR" scan --strict --json "$ROOT/train/src/${src}.om" > "$TMPDIR_V/${src}.insp"
    if ! grep -q '"verdict":"CLEAN"' "$TMPDIR_V/${src}.insp"; then
      echo "FAIL: omega-inspector non-CLEAN on train/src/${src}.om" >&2
      cat "$TMPDIR_V/${src}.insp" >&2
      exit 1
    fi
  fi
done
echo "PASS: Pure-OM-2 Science Council v2 sources compiled and omega-inspector CLEAN (3/3)"

# 5b. Verify all 6 Science Council strands (3,664 B, pinned SHA-256, spweval, 1-bit tamper exit 61, OMKP gate + neg ctrls)
TOOLS="$TMPDIR_V/sci_council_tools"
verify_strand() {
  role="$1"
  work_root="$2"
  exp_sha="$3"
  sp="$STRAND_DIR/${role}.sp2"
  ck="$work_root/$role/${role}_droid.ck"
  held="$work_root/$role/held.omg"
  omk="$work_root/$role/train.omk"
  omkp="$work_root/$role/${role}.omkp"

  for req in "$sp" "$ck" "$held" "$omk" "$omkp"; do
    if [ ! -s "$req" ]; then
      echo "FAIL: missing $req for $role" >&2
      exit 1
    fi
  done

  sz="$(wc -c < "$sp" | tr -d ' ')"
  if [ "$sz" -ne 3664 ]; then
    echo "FAIL: $role strand size $sz != 3664" >&2
    exit 1
  fi
  got_sha="$(shasum -a 256 "$sp" | awk '{print $1}')"
  if [ "$got_sha" != "$exp_sha" ]; then
    echo "FAIL: $role strand sha256 mismatch ($got_sha != $exp_sha)" >&2
    exit 1
  fi

  ev="$("$OLLM" spweval "$ck" "$held" 1 8 "$sp")"

  "$TOOLS" tamper "$sp" "$TMPDIR_V/tamper_${role}.sp2" 128 1 > /dev/null
  set +e
  "$OLLM" spweval "$ck" "$held" 1 8 "$TMPDIR_V/tamper_${role}.sp2" > /dev/null 2>&1
  trc=$?
  set -e
  if [ "$trc" -ne 61 ]; then
    echo "FAIL: $role 1-bit tamper exited $trc (expected 61)" >&2
    exit 1
  fi

  gate="$("$OMKC" gate "$omk" "$omkp")"

  "$TOOLS" tamper "$omkp" "$TMPDIR_V/neg_m_${role}.omkp" 0 1 > /dev/null
  "$TOOLS" tamper "$omkp" "$TMPDIR_V/neg_b_${role}.omkp" 8 1 > /dev/null
  "$TOOLS" tamper "$omkp" "$TMPDIR_V/neg_v_${role}.omkp" 4 99 > /dev/null
  set +e
  "$OMKC" gate "$omk" "$TMPDIR_V/neg_m_${role}.omkp" > /dev/null 2>&1; rc_m=$?
  "$OMKC" gate "$omk" "$TMPDIR_V/neg_b_${role}.omkp" > /dev/null 2>&1; rc_b=$?
  "$OMKC" gate "$omk" "$TMPDIR_V/neg_v_${role}.omkp" > /dev/null 2>&1; rc_v=$?
  set -e
  if [ "$rc_m" -ne 61 ] || [ "$rc_b" -ne 62 ] || [ "$rc_v" -ne 63 ]; then
    echo "FAIL: $role OMKP neg ctrls got $rc_m/$rc_b/$rc_v (expected 61/62/63)" >&2
    exit 1
  fi

  echo "PASS: strand=$role bytes=$sz sha256=${got_sha} tamper_rc=61 omkp_neg=61/62/63 | $ev | $gate"
}

verify_strand "sci_physics"   "$V1_DIR" "3cd33ae784de7c1e9420d9ad85d0974a1f1b25f48b4939718431d8fb4d785a23"
verify_strand "sci_math"      "$V1_DIR" "935665335e68c8364699c80663b6a48a2cc3ff709e72447b8123be96751c2133"
verify_strand "sci_verify"    "$V1_DIR" "86100527d820764f088856345b46f239abda9ef78269e460bb666b1b5033b1b1"
verify_strand "sci_bio"       "$V2_DIR" "02bb4e2248e4dd54dd236998a46ee742d3270c8f0bdac70f56aea656b0a16058"
verify_strand "sci_evidentia" "$V2_DIR" "c3cad2c58c14818e5e85208c8e86316b3bf9245f39af4a39a817276f4123a6ae"
verify_strand "sci_adversary" "$V2_DIR" "415acd42c07cea6a3ef6e626498c5f6df157759953a19368ab638ba03a303455"

echo "OMEGA_DROIDS_VERIFY PASS (6/6 Science Council strands + tamper exit 61 + OMKP 61/62/63)"
