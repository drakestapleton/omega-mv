#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# scripts/test_pages.sh: Pure seeded OM-2 compile + live loopback E2E + negative/mutant gate
# for Lane 4 (Interplane Pages over omega-zeroip + omega-browser Dual-Entry Resolver).
# Runs on Linux AArch64 (DGX Spark) using pinned seed/out/omc. Standalone Pure Omega/JS.

set -eu

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OMC="${OMC:-$HOME/canon/omega-mv/seed/out/omc}"
BUILD_DIR="${BUILD_DIR:-$REPO_ROOT/bin/pages}"
WORK_DIR="${WORK_DIR:-/tmp/zeroip-pages-gate-$$}"
RECEIPT="${RECEIPT:-$REPO_ROOT/om/pages/RECEIPT.txt}"

RELAY_PORT="${RELAY_PORT:-18851}"
OMNET_PORT="${OMNET_PORT:-18852}"
PROXY_PORT="${PROXY_PORT:-18853}"
RCAP_PORT="${RCAP_PORT:-18854}"

SENTINEL="OMEGA_ZEROIP_SECRET_SENTINEL_9F3A7C2E"

PIDS=""
cleanup() {
  for p in $PIDS; do
    kill "$p" 2>/dev/null || true
    wait "$p" 2>/dev/null || true
  done
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT INT TERM

if [ ! -x "$OMC" ]; then
  echo "FAIL: pinned omc not found at $OMC" >&2
  exit 2
fi

mkdir -p "$BUILD_DIR" "$WORK_DIR"

OMC_SHA="$(sha256sum "$OMC" | awk '{print $1}')"
echo "=== COMPILING PURE SEEDED OM-2 BINARIES ==="
echo "OMC_PATH=$OMC"
echo "OMC_SHA256=$OMC_SHA"

compile_unit() {
  out_bin="$1"
  shift
  tmp_src="$WORK_DIR/$(basename "$out_bin").combined.om"
  tmp_bin="$out_bin.tmp"
  {
    printf 'om2\n'
    cat "$@"
  } > "$tmp_src"
  if ! "$OMC" < "$tmp_src" > "$tmp_bin"; then
    echo "FAIL: omc refused $out_bin" >&2
    rm -f "$tmp_bin"
    exit 1
  fi
  chmod +x "$tmp_bin"
  mv -f "$tmp_bin" "$out_bin"
  sz="$(wc -c < "$out_bin" | tr -d ' ')"
  sh="$(sha256sum "$out_bin" | awk '{print $1}')"
  echo "BUILT $(basename "$out_bin") bytes=$sz sha256=$sh"
}

# 1. omega-relay: links ONLY wire_cell_om2.om (ZERO crypto/decryption linked!)
compile_unit "$BUILD_DIR/omega-relay" \
  "$REPO_ROOT/om/pages/wire_cell_om2.om" \
  "$REPO_ROOT/om/pages/omega_relay.om"

# 2. omega-publish
compile_unit "$BUILD_DIR/omega-publish" \
  "$REPO_ROOT/om/crypto/sha2.om" \
  "$REPO_ROOT/om/crypto/hkdf.om" \
  "$REPO_ROOT/om/crypto/chacha.om" \
  "$REPO_ROOT/om/crypto/x25519.om" \
  "$REPO_ROOT/om/crypto/ed25519.om" \
  "$REPO_ROOT/om/crypto/ed_sign.om" \
  "$REPO_ROOT/om/pages/wire_cell_om2.om" \
  "$REPO_ROOT/om/pages/common.om" \
  "$REPO_ROOT/om/pages/omega_publish.om"

# 3. omega-resolve
compile_unit "$BUILD_DIR/omega-resolve" \
  "$REPO_ROOT/om/crypto/sha2.om" \
  "$REPO_ROOT/om/crypto/hkdf.om" \
  "$REPO_ROOT/om/crypto/chacha.om" \
  "$REPO_ROOT/om/crypto/x25519.om" \
  "$REPO_ROOT/om/crypto/ed25519.om" \
  "$REPO_ROOT/om/crypto/ed_sign.om" \
  "$REPO_ROOT/om/pages/wire_cell_om2.om" \
  "$REPO_ROOT/om/pages/common.om" \
  "$REPO_ROOT/om/pages/omega_resolve.om"

# 4. gate-pages
compile_unit "$BUILD_DIR/gate-pages" \
  "$REPO_ROOT/om/crypto/sha2.om" \
  "$REPO_ROOT/om/crypto/hkdf.om" \
  "$REPO_ROOT/om/crypto/chacha.om" \
  "$REPO_ROOT/om/crypto/x25519.om" \
  "$REPO_ROOT/om/crypto/ed25519.om" \
  "$REPO_ROOT/om/crypto/ed_sign.om" \
  "$REPO_ROOT/om/pages/wire_cell_om2.om" \
  "$REPO_ROOT/om/pages/common.om" \
  "$REPO_ROOT/om/pages/gate_pages.om"

RELAY_SHA="$(sha256sum "$BUILD_DIR/omega-relay" | awk '{print $1}')"
PUB_SHA="$(sha256sum "$BUILD_DIR/omega-publish" | awk '{print $1}')"
RES_SHA="$(sha256sum "$BUILD_DIR/omega-resolve" | awk '{print $1}')"
GATE_SHA="$(sha256sum "$BUILD_DIR/gate-pages" | awk '{print $1}')"

echo "=== GENERATING SIGNED TEST FIXTURES ==="
FIX_OUT="$("$BUILD_DIR/gate-pages" gen-fixtures "$WORK_DIR")"
APP_SEED="$(printf '%s\n' "$FIX_OUT" | sed -n 's/^APP_SEED=//p')"
ATTACKER_SEED="$(printf '%s\n' "$FIX_OUT" | sed -n 's/^ATTACKER_SEED=//p')"
APP_PK="$(printf '%s\n' "$FIX_OUT" | sed -n 's/^APP_PK=//p')"
echo "APP_PK=$APP_PK"

PASS_CNT=0
NEG_CNT=0

echo "=== NEG-3: WILDCARD 0.0.0.0 BIND REFUSAL (rc=12) ==="
set +e
OUT_CHK="$("$BUILD_DIR/omega-publish" check-bind 0.0.0.0 2>&1)"
RC_CHK=$?
OUT_SRV="$("$BUILD_DIR/omega-publish" serve --bind 0.0.0.0 --relay-port "$RELAY_PORT" --seed "$APP_SEED" --root "$WORK_DIR/pub_root" 2>&1)"
RC_SRV=$?
set -e
if [ "$RC_CHK" -ne 12 ] || [ "$RC_SRV" -ne 12 ]; then
  echo "FAIL NEG-3: expected rc=12, got check-bind=$RC_CHK serve=$RC_SRV" >&2
  exit 1
fi
echo "PASS NEG-3: omega-publish refused 0.0.0.0 bind (check-bind rc=$RC_CHK, serve rc=$RC_SRV)"
NEG_CNT=$((NEG_CNT + 1))

echo "=== NEG-5A: ORG-CHARTER v1 VERIFICATION + 1-BYTE TAMPER REFUSAL ==="
"$BUILD_DIR/omega-resolve" verify-charter "$WORK_DIR/org.manifest"
set +e
"$BUILD_DIR/omega-resolve" verify-charter "$WORK_DIR/org.manifest.tampered" >/dev/null 2>&1
RC_TAMP=$?
set -e
if [ "$RC_TAMP" -ne 14 ]; then
  echo "FAIL NEG-5A: expected Ed25519 sig failure rc=14 on 1-byte tampered page= line, got rc=$RC_TAMP" >&2
  exit 1
fi
echo "PASS NEG-5A: valid 2-of-3 charter accepted; 1-byte tampered page= line refused by Ed25519 verify (rc=$RC_TAMP)"
NEG_CNT=$((NEG_CNT + 1))

echo "=== NEG-5B: COMPONENT-WISE O_NOFOLLOW SYMLINK CONTAINMENT (-ELOOP) ==="
ln -s /etc/hostname "$WORK_DIR/pub_root/evil_link.html"
"$BUILD_DIR/gate-pages" test-symlink "$WORK_DIR/pub_root" "evil_link.html"
NEG_CNT=$((NEG_CNT + 1))

echo "=== NEG-6: UNTRUSTED LONG/MANY-LINE CHARTER FAILS CLOSED (NO TRAP-4 EXIT 104) ==="
{
  printf 'ORG-CHARTER v1\n'
  i=0
  while [ "$i" -lt 600 ]; do
    printf 'repo=r%d 0 m\n' "$i"
    i=$((i + 1))
  done
} > "$WORK_DIR/org.manifest.many"
{
  printf 'ORG-CHARTER v1\nrepo='
  i=0
  while [ "$i" -lt 1200 ]; do
    printf 'a'
    i=$((i + 1))
  done
  printf '\n'
} > "$WORK_DIR/org.manifest.long"
set +e
"$BUILD_DIR/omega-resolve" verify-charter "$WORK_DIR/org.manifest.many" >/dev/null 2>&1
RC_MANY=$?
"$BUILD_DIR/omega-resolve" verify-charter "$WORK_DIR/org.manifest.long" >/dev/null 2>&1
RC_LONG=$?
set -e
if [ "$RC_MANY" -ne 24 ] || [ "$RC_LONG" -ne 25 ]; then
  echo "FAIL NEG-6: expected rc=24/25 (no trap-4 104), got many=$RC_MANY long=$RC_LONG" >&2
  exit 1
fi
echo "PASS NEG-6: 600-line charter refused rc=$RC_MANY, 1200-byte line refused rc=$RC_LONG (zero trap-4)"
NEG_CNT=$((NEG_CNT + 1))

echo "=== NEG-7A: OVERSIZED threshold= VALUE FAILS CLOSED (NO TRAP-4 EXIT 104) ==="
printf 'ORG-CHARTER v1\norg_id=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\nthreshold=11111111111111111111111/2\n' > "$WORK_DIR/org.manifest.bigthresh"
set +e
"$BUILD_DIR/omega-resolve" verify-charter "$WORK_DIR/org.manifest.bigthresh" >/dev/null 2>&1
RC_BIGTH=$?
set -e
if [ "$RC_BIGTH" -ne 5 ]; then
  echo "FAIL NEG-7A: expected rc=5 (no trap-4 104) on oversized threshold=, got rc=$RC_BIGTH" >&2
  exit 1
fi
echo "PASS NEG-7A: oversized threshold= refused cleanly (rc=$RC_BIGTH, zero trap-4)"
NEG_CNT=$((NEG_CNT + 1))

echo "=== NEG-7B: DUPLICATE founder=/org_id=/threshold= REFUSED FAIL-CLOSED ==="
printf 'ORG-CHARTER v1\norg_id=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\norg_id=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\nthreshold=2/3\n' > "$WORK_DIR/org.manifest.dupoid"
printf 'ORG-CHARTER v1\norg_id=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\nthreshold=2/3\nthreshold=2/3\n' > "$WORK_DIR/org.manifest.dupth"
set +e
"$BUILD_DIR/omega-resolve" verify-charter "$WORK_DIR/org.manifest.dupfounder" >/dev/null 2>&1
RC_DUPF=$?
"$BUILD_DIR/omega-resolve" verify-charter "$WORK_DIR/org.manifest.dupoid" >/dev/null 2>&1
RC_DUPO=$?
"$BUILD_DIR/omega-resolve" verify-charter "$WORK_DIR/org.manifest.dupth" >/dev/null 2>&1
RC_DUPT=$?
set -e
if [ "$RC_DUPF" -ne 16 ] || [ "$RC_DUPO" -ne 4 ] || [ "$RC_DUPT" -ne 5 ]; then
  echo "FAIL NEG-7B: expected dup_founder=16 dup_orgid=4 dup_thresh=5, got $RC_DUPF $RC_DUPO $RC_DUPT" >&2
  exit 1
fi
echo "PASS NEG-7B: duplicate founder= (rc=$RC_DUPF), org_id= (rc=$RC_DUPO), threshold= (rc=$RC_DUPT) all refused"
NEG_CNT=$((NEG_CNT + 1))

echo "=== STARTING LIVE LOOPBACK RELAY + PUBLISHER + RESOLVER ==="
CAP_FILE="$WORK_DIR/relay_capture.bin"
"$BUILD_DIR/omega-relay" "$RELAY_PORT" --capture "$CAP_FILE" --rate-cap 64 > "$WORK_DIR/relay.log" 2>&1 &
RELAY_PID=$!
PIDS="$PIDS $RELAY_PID"
sleep 0.2

"$BUILD_DIR/omega-publish" serve --bind 127.0.0.1 --relay-port "$RELAY_PORT" --seed "$APP_SEED" --root "$WORK_DIR/pub_root" --max-reqs 16 > "$WORK_DIR/pub.log" 2>&1 &
PUB_PID=$!
PIDS="$PIDS $PUB_PID"
sleep 0.2

"$BUILD_DIR/omega-resolve" serve --charter "$WORK_DIR/org.manifest" --relay-port "$RELAY_PORT" --fallback-dir "$WORK_DIR/fallback_git" --omnet-port "$OMNET_PORT" --proxy-port "$PROXY_PORT" --max-reqs 16 > "$WORK_DIR/res.log" 2>&1 &
RES_PID=$!
PIDS="$PIDS $RES_PID"
sleep 0.2

echo "=== POS-1 & POS-2: LIVE E2E NATIVE OMNET1 OVER BLIND RELAY ==="
"$BUILD_DIR/gate-pages" test-omnet1 "$OMNET_PORT" "om://acme/demo/native.omn1" 0 "$SENTINEL" "-" 0 0
PASS_CNT=$((PASS_CNT + 1))

echo "=== POS-2B: LIVE E2E DISTILLED HTML OVER BLIND RELAY (OMNET1) ==="
"$BUILD_DIR/gate-pages" test-omnet1 "$OMNET_PORT" "om://acme/demo/index.html" 0 "$SENTINEL" "<html" 0 0
PASS_CNT=$((PASS_CNT + 1))

echo "=== NEG-4: HOSTILE <script> + TRACKER STRIPPED ON OMNET1 PATH ==="
"$BUILD_DIR/gate-pages" test-omnet1 "$OMNET_PORT" "om://acme/demo/hostile.html" 0 "Clean Prose Remains" "evil_xss_payload" 3 1
NEG_CNT=$((NEG_CNT + 1))

echo "=== POS-3A: LIVE STATIC HTML VIA RFC 1928 SOCKS5 LOOPBACK PROXY ==="
"$BUILD_DIR/gate-pages" test-socks5 "$PROXY_PORT" "demo.acme.interplane.om" "/index.html" "200 OK" "live-zeroip" "$SENTINEL"
PASS_CNT=$((PASS_CNT + 1))

echo "=== POS-3B: LIVE WASM BINARY VIA RFC 1928 SOCKS5 LOOPBACK PROXY ==="
"$BUILD_DIR/gate-pages" test-socks5 "$PROXY_PORT" "demo.acme.interplane.om" "/app.wasm" "200 OK" "live-zeroip" "wasm"
PASS_CNT=$((PASS_CNT + 1))

echo "=== NEG-7C: OVERSIZED >=48-CHAR SOCKS5 DNS LABEL REFUSED (DAEMON SURVIVES, NO TRAP-4) ==="
set +e
"$BUILD_DIR/gate-pages" test-socks5 "$PROXY_PORT" "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.om" "/index.html" "200 OK" "-" "-" >/dev/null 2>&1
RC_LONG_DNS=$?
set -e
if [ "$RC_LONG_DNS" -eq 0 ]; then
  echo "FAIL NEG-7C: oversized >=48-char SOCKS5 DNS label was unexpectedly accepted" >&2
  exit 1
fi
# Prove omega-resolve process is still alive and serves the next live request cleanly!
if ! kill -0 "$RES_PID" 2>/dev/null; then
  echo "FAIL NEG-7C: omega-resolve crashed on oversized SOCKS5 DNS label!" >&2
  exit 1
fi
"$BUILD_DIR/gate-pages" test-socks5 "$PROXY_PORT" "demo.acme.interplane.om" "/style.css" "200 OK" "live-zeroip" "background"
echo "PASS NEG-7C: >=48-char SOCKS5 DNS label refused (rc=$RC_LONG_DNS) and omega-resolve stayed alive & responsive"
NEG_CNT=$((NEG_CNT + 1))

echo "=== NEG-1: BLIND RELAY ZERO PLAINTEXT LEAKAGE + SCANNER MUTANT CONTROL ==="
"$BUILD_DIR/gate-pages" scan-capture "$CAP_FILE" "$SENTINEL"
NEG_CNT=$((NEG_CNT + 1))

echo "=== POS-4: SLEEPING DEVELOPER BOX -> AUTOMATIC SIGNED-GIT OFFLINE FALLBACK ==="
kill "$PUB_PID" 2>/dev/null || true
wait "$PUB_PID" 2>/dev/null || true
sleep 0.2
"$BUILD_DIR/gate-pages" test-socks5 "$PROXY_PORT" "demo.acme.interplane.om" "/app.wasm" "200 OK" "signed-git-fallback" "wasm"
"$BUILD_DIR/gate-pages" test-omnet1 "$OMNET_PORT" "om://acme/demo/index.html" 0 "$SENTINEL" "<html" 0 0
PASS_CNT=$((PASS_CNT + 1))

echo "=== NEG-2: FORGED APP ED25519 KEY FAILS CLOSED (ZERO FALLBACK MASKING) ==="
"$BUILD_DIR/omega-publish" serve --bind 127.0.0.1 --relay-port "$RELAY_PORT" --seed "$ATTACKER_SEED" --token-pk "$APP_PK" --root "$WORK_DIR/pub_root" --max-reqs 4 > "$WORK_DIR/pub_forged.log" 2>&1 &
FORGED_PID=$!
PIDS="$PIDS $FORGED_PID"
sleep 0.2
"$BUILD_DIR/gate-pages" test-omnet1 "$OMNET_PORT" "om://acme/demo/index.html" 2 "ERR_FORGED_KEY" "$SENTINEL" 0 0
"$BUILD_DIR/gate-pages" test-socks5 "$PROXY_PORT" "demo.acme.interplane.om" "/index.html" "403 Forbidden" "-" "ERR_FORGED_KEY"
kill "$FORGED_PID" 2>/dev/null || true
wait "$FORGED_PID" 2>/dev/null || true
NEG_CNT=$((NEG_CNT + 1))

echo "=== POS-5: RELAY PER-CIRCUIT RATE CAP ENFORCEMENT ==="
"$BUILD_DIR/omega-relay" "$RCAP_PORT" --rate-cap 3 --max-circuits 1 > "$WORK_DIR/rcap.log" 2>&1 &
RCAP_PID=$!
PIDS="$PIDS $RCAP_PID"
sleep 0.2
"$BUILD_DIR/gate-pages" test-ratecap "$RCAP_PORT" "$APP_PK" 3
wait "$RCAP_PID" 2>/dev/null || true
if ! grep -q "RELAY_RATE_CAP_ENFORCED" "$WORK_DIR/rcap.log"; then
  echo "FAIL POS-5: relay log did not record RELAY_RATE_CAP_ENFORCED" >&2
  cat "$WORK_DIR/rcap.log" >&2
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

echo "=== PURITY CHECK (standalone Pure Omega/PY/JS) ==="
if find "$REPO_ROOT/om/pages" -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' -o -name '*.js' -o -name '*.ts' \) | grep -q .; then
  echo "FAIL: non-.om source file found in om/pages" >&2
  exit 1
fi

echo "=== ALL GATES PASSED (positive=$PASS_CNT negative=$NEG_CNT) ==="
cat > "$RECEIPT" <<EOF
LANE: 4 (Interplane Pages over omega-zeroip + omega-browser Dual-Entry Resolver)
STATUS: PASS
POSITIVE_GATES_PASSED: $PASS_CNT
NEGATIVE_CONTROLS_PASSED: $NEG_CNT
OMC_PATH: $OMC
OMC_SHA256: $OMC_SHA
BINARIES:
  omega-relay   sha256=$RELAY_SHA
  omega-publish sha256=$PUB_SHA
  omega-resolve sha256=$RES_SHA
  gate-pages    sha256=$GATE_SHA
GATES_VERIFIED:
  POS-1/2: Live blind relay switches opaque 1400B OMZ1 cells; native OMNET1 + distilled HTML verified SHA-256
  POS-3:   Live static HTML + 24B WebAssembly binary loaded via RFC 1928 SOCKS5 loopback proxy (X-Omega-Source: live-zeroip)
  POS-4:   Sleeping developer publisher triggers automatic Ed25519+SHA-256 verified signed-Git offline fallback (X-Omega-Source: signed-git-fallback)
  POS-5:   Per-circuit cell rate cap enforced on omega-relay (RELAY_RATE_CAP_ENFORCED)
  NEG-1:   Blind relay raw wire capture proves 0 occurrences of plaintext sentinel + mutant scanner check confirms detection
  NEG-2:   Forged app Ed25519 key fails closed (OMNET1 status=2 ERR_FORGED_KEY, SOCKS5 HTTP 403, zero fallback masking)
  NEG-3:   Wildcard 0.0.0.0 bind strictly refused in omega-publish (rc=12 on both check-bind and serve)
  NEG-4:   Hostile <script>, onclick=, javascript:, and tracking pixel stripped on OMNET1 path (scripts>=3, trackers>=1, 0 leaks)
  NEG-5:   1-byte tamper in ORG-CHARTER v1 page= line refused by Ed25519 verify (rc=14); symlinked path refused with -ELOOP (-40) via component-wise O_NOFOLLOW
  NEG-6:   600-line (rc=24) and 1200-byte-line (rc=25) untrusted charters fail closed with zero trap-4 (exit 104)
  NEG-7:   Oversized threshold= refused (rc=5, zero trap-4); duplicate founder=/org_id=/threshold= refused (rc=16/4/5); >=48-char SOCKS5 DNS label refused with daemon staying alive & responsive
EOF
echo "Wrote receipt: $RECEIPT"
