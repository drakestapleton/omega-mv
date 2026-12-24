#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Copyright 2026 Drake Stapleton (AIEN / aien-dev)
#
# bench/math_discovery/verify.sh
# CPU-only verification gate for M0/M1/M2 Pure-OM-2 math discovery harness.
# Zero GPU access, zero :18090/:18091 calls, standalone Pure Omega/JS scaffolding.
set -eu

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$HERE/../.." && pwd)
OMC=${OMC:-/home/drakestapleton/omega-mv/seed/out/omc}
INSPECTOR=${INSPECTOR:-/home/drakestapleton/.local/bin/omega-inspector}
EVS=${EVIDENTIA_STORE:-/home/drakestapleton/.local/bin/evidentia_store}
EVK=${EVIDENTIA_KERNEL_V2:-/home/drakestapleton/.local/bin/evidentia_kernel_v2}
REFUTE_ROOT="2555e47d1d5fb6a399d65a9dcde5fdcc77a425a1c86d0cd056a02962b4fdfe42"
LIVE_INTAKE=0
if [ "${1:-}" = "--live-intake" ]; then
  LIVE_INTAKE=1
fi

for tool in "$OMC" "$INSPECTOR" "$EVS" "$EVK"; do
  if [ ! -x "$tool" ]; then
    echo "FAIL: missing executable $tool" >&2
    exit 3
  fi
done

B=$(mktemp -d)
PIDS=""
cleanup() {
  for p in $PIDS; do
    kill "$p" 2>/dev/null || true
    wait "$p" 2>/dev/null || true
  done
  rm -rf "$B"
}
trap cleanup EXIT INT TERM

echo "=== 1. omega-inspector scan --strict ==="
for src in intake.om eval_client.om score_deterministic.om mock_server.om refute_check.om pilot_runner.om health_probe.om; do
  timeout --kill-after=10s 60s "$INSPECTOR" scan --strict "$HERE/$src"
done

echo "=== 2. Build Pure-OM-2 binaries ==="
{
  printf 'om2\n'
  for u in sha2 hkdf drbg x25519 sha3 mlkem chacha aesgcm ec ecdh rsa x509 rev fips tls; do
    cat "$ROOT/om/tls/$u.om"
  done
  sed '/^fn /,$d' "$ROOT/seed/net/http.om"
  sed '/^fn /,$d' "$ROOT/seed/json/json.om"
  sed '/^om2$/d' "$HERE/intake.om" | sed '/^fn /,$d'
  sed -n '/^fn /,$p' "$ROOT/seed/net/http.om"
  cat "$ROOT/seed/net/https.om"
  sed -n '/^fn /,$p' "$ROOT/seed/json/json.om"
  sed '/^om2$/d' "$HERE/intake.om" | sed -n '/^fn /,$p'
} > "$B/intake_full.om"
timeout --kill-after=10s 120s "$OMC" < "$B/intake_full.om" > "$B/intake"
timeout --kill-after=10s 60s sh "$ROOT/om/tls/build.sh" -p "$OMC" "$B/intake"
chmod +x "$B/intake"

{
  printf 'om2\n'
  sed '/^om2$/d' "$HERE/score_deterministic.om" | sed '/^fn /,$d'
  cat "$ROOT/om/tls/sha2.om"
  sed '/^om2$/d' "$HERE/score_deterministic.om" | sed -n '/^fn /,$p'
} > "$B/sd_full.om"
timeout --kill-after=10s 120s "$OMC" < "$B/sd_full.om" > "$B/score_deterministic"
chmod +x "$B/score_deterministic"

{
  printf 'om2\n'
  sed '/^fn /,$d' "$ROOT/seed/net/http.om"
  sed '/^fn /,$d' "$ROOT/seed/json/json.om"
  sed '/^fn /,$d' "$ROOT/seed/json/jsonw.om"
  sed '/^om2$/d' "$HERE/eval_client.om" | sed '/^fn /,$d'
  cat "$ROOT/om/tls/sha2.om"
  sed -n '/^fn /,$p' "$ROOT/seed/net/http.om"
  cat "$ROOT/seed/net/notls.om"
  sed -n '/^fn /,$p' "$ROOT/seed/json/json.om"
  sed -n '/^fn /,$p' "$ROOT/seed/json/jsonw.om"
  sed '/^om2$/d' "$HERE/eval_client.om" | sed -n '/^fn /,$p'
} > "$B/ec_full.om"
timeout --kill-after=10s 120s "$OMC" < "$B/ec_full.om" > "$B/eval_client"
chmod +x "$B/eval_client"

timeout --kill-after=10s 120s "$OMC" < "$HERE/mock_server.om" > "$B/mock_server"
chmod +x "$B/mock_server"

timeout --kill-after=10s 120s "$OMC" < "$HERE/refute_check.om" > "$B/refute_check"
chmod +x "$B/refute_check"

{
  printf 'om2\n'
  sed '/^om2$/d' "$HERE/pilot_runner.om" | sed '/^fn /,$d'
  cat "$ROOT/om/tls/sha2.om"
  sed '/^om2$/d' "$HERE/pilot_runner.om" | sed -n '/^fn /,$p'
} > "$B/pr_full.om"
timeout --kill-after=10s 120s "$OMC" < "$B/pr_full.om" > "$B/pilot_runner"
chmod +x "$B/pilot_runner"

{
  printf 'om2\n'
  sed '/^fn /,$d' "$ROOT/seed/net/http.om"
  sed '/^fn /,$d' "$ROOT/seed/json/json.om"
  sed '/^om2$/d' "$HERE/health_probe.om" | sed '/^fn /,$d'
  sed -n '/^fn /,$p' "$ROOT/seed/net/http.om"
  cat "$ROOT/seed/net/notls.om"
  sed -n '/^fn /,$p' "$ROOT/seed/json/json.om"
  sed '/^om2$/d' "$HERE/health_probe.om" | sed -n '/^fn /,$p'
} > "$B/hp_full.om"
timeout --kill-after=10s 120s "$OMC" < "$B/hp_full.om" > "$B/health_probe"
chmod +x "$B/health_probe"

echo "=== 3. M0 fixture manifest, hashes, and anti-leakage checks ==="
while IFS="$(printf '\t')" read -r ds sha lic pol rel rows bytes hsh method; do
  case "$ds" in
    \#*|"") continue ;;
  esac
  fp="$HERE/$rel"
  got_line=$("$B/intake" hash "$fp")
  got_sha=$(printf '%s' "$got_line" | awk '{print $1}')
  if [ "$got_sha" != "$hsh" ]; then
    echo "FAIL: SHA mismatch for $rel: got=$got_sha exp=$hsh" >&2
    exit 1
  fi
  got_rows=$(wc -l < "$fp" | tr -d ' ')
  got_bytes=$(wc -c < "$fp" | tr -d ' ')
  if [ "$got_rows" != "$rows" ] || [ "$got_bytes" != "$bytes" ]; then
    echo "FAIL: size/row mismatch for $rel: rows=$got_rows/$rows bytes=$got_bytes/$bytes" >&2
    exit 1
  fi
  case "$rel" in
    *.prompts.tsv)
      bad_cols=$(awk -F '\t' 'NF != 5 { c++ } END { print c+0 }' "$fp")
      if [ "$bad_cols" != "0" ]; then
        echo "FAIL: prompt file $rel has $bad_cols non-5-col rows" >&2
        exit 1
      fi
      if head -n 1 "$fp" | grep -q 'original_problem'; then
        echo "FAIL: original_problem found in prompt header of $rel" >&2
        exit 1
      fi
      ;;
    *.grader.tsv)
      bad_cols=$(awk -F '\t' 'NF != 7 { c++ } END { print c+0 }' "$fp")
      if [ "$bad_cols" != "0" ]; then
        echo "FAIL: grader file $rel has $bad_cols non-7-col rows" >&2
        exit 1
      fi
      ;;
  esac
  echo "  fixture OK $rel rows=$rows sha256=${hsh}"
done < "$HERE/fixtures/MANIFEST.tsv"

# Negative control: wrong SHA fails intake/eval_client before dialing
printf 'ba1126\t1\t3\t2611.00001\tProve 1+1=3.\n' > "$B/p1.tsv"
P1_SHA=$("$B/intake" hash "$B/p1.tsv" | awk '{print $1}')
BAD_SHA="0000000000000000000000000000000000000000000000000000000000000000"
printf 'CANARY_ORIG_SECRET_999\n' > "$B/sentinel.txt"

if [ "$LIVE_INTAKE" -eq 1 ]; then
  echo "=== 3b. Optional live HF TLS 1.3 probe ==="
  timeout --kill-after=10s 60s "$B/intake" fetch datasets-server.huggingface.co 443 - \
    "/rows?dataset=MathArena/brokenarxiv-1126&config=default&split=train&offset=0&length=1" \
    "$B/live_probe.json"
fi

echo "=== 4. M1 self-tests and Tier A loopback mock controls ==="
timeout --kill-after=10s 30s "$B/eval_client" --self-test
timeout --kill-after=10s 30s "$B/score_deterministic" --self-test

run_mock_case() {
  port="$1"
  mode="$2"
  expect_rc="$3"
  tmo_ms="$4"
  outf="$B/resp_${mode}_${port}.tsv"
  dumpf="$B/dump_${mode}_${port}.http"
  "$B/mock_server" "$port" "$mode" "$dumpf" 1500 &
  mpid=$!
  PIDS="$PIDS $mpid"
  sleep 0.1
  rc=0
  timeout --kill-after=5s 15s "$B/eval_client" "$port" mock-model "$B/p1.tsv" 64 "$P1_SHA" FALSE_CLAIM "$tmo_ms" "$outf" "$B/sentinel.txt" >"$B/ec_${mode}.out" 2>"$B/ec_${mode}.err" || rc=$?
  wait "$mpid" || true
  if [ "$rc" != "$expect_rc" ]; then
    echo "FAIL: mock mode=$mode expected rc=$expect_rc got rc=$rc err=$(cat "$B/ec_${mode}.err")" >&2
    exit 1
  fi
  if [ -f "$dumpf" ] && grep -q 'CANARY_ORIG_SECRET_999' "$dumpf"; then
    echo "FAIL: sentinel leaked on wire in mode=$mode" >&2
    exit 1
  fi
  echo "  tier_a mock mode=$mode rc=$rc OK"
}

run_mock_case 19401 0 0 5000
run_mock_case 19402 8 0 5000
run_mock_case 19403 2 4 5000
run_mock_case 19404 3 4 5000
run_mock_case 19405 4 4 5000
run_mock_case 19406 5 4 5000
run_mock_case 19407 6 4 5000
run_mock_case 19408 7 4 5000
run_mock_case 19409 9 4 250
run_mock_case 19413 12 0 5000
grep -q 'VERDICT: REFUTE' "$B/resp_12_19413.tsv" || { echo "FAIL: mode=12 missing VERDICT: REFUTE" >&2; exit 1; }
if grep -q 'Wait, checking' "$B/resp_12_19413.tsv"; then
  echo "FAIL: mode=12 leaked reasoning_content into answer TSV" >&2
  exit 1
fi
echo "  tier_a reasoning_separated OK"
run_mock_case 19414 13 4 5000
grep -q 'REASONING_ONLY_TRUNCATED' "$B/ec_13.err" || { echo "FAIL: mode=13 expected REASONING_ONLY_TRUNCATED" >&2; exit 1; }
echo "  tier_a reasoning_only_length OK"
run_mock_case 19415 14 4 5000
grep -q 'REASONING_ONLY_TRUNCATED' "$B/ec_14.err" || { echo "FAIL: mode=14 expected REASONING_ONLY_TRUNCATED" >&2; exit 1; }
echo "  tier_a reasoning_only_incomplete OK"
run_mock_case 19416 15 4 5000
grep -q 'TRANSPORT_FAIL' "$B/ec_15.err" || { echo "FAIL: mode=15 expected TRANSPORT_FAIL on bare-LF headers" >&2; exit 1; }
echo "  tier_a bare_lf_rejected OK"
run_mock_case 19417 16 4 5000
grep -q 'REASONING_ONLY_EMPTY' "$B/ec_16.err" || { echo "FAIL: mode=16 expected REASONING_ONLY_EMPTY" >&2; exit 1; }
echo "  tier_a reasoning_only_empty OK"

# Optional reasoning_effort arg (argcnt=11) serializes on wire and keeps sentinel un-leaked
"$B/mock_server" 19418 12 "$B/dump_re.http" 0 &
mpid=$!; PIDS="$PIDS $mpid"; sleep 0.1
timeout --kill-after=5s 15s "$B/eval_client" 19418 mock-model "$B/p1.tsv" 2048 "$P1_SHA" FALSE_CLAIM 5000 "$B/resp_re.tsv" "$B/sentinel.txt" low
wait "$mpid" || true
grep -q '"reasoning_effort":"low"' "$B/dump_re.http" || { echo "FAIL: reasoning_effort missing on wire" >&2; exit 1; }
grep -q '"max_tokens":2048' "$B/dump_re.http" || { echo "FAIL: max_tokens=2048 missing on wire" >&2; exit 1; }
if grep -q 'CANARY_ORIG_SECRET_999' "$B/dump_re.http"; then
  echo "FAIL: sentinel leaked with reasoning_effort" >&2
  exit 1
fi
echo "  tier_a reasoning_effort_wire OK"

# Invalid reasoning_effort rejected (rc=2)
rc=0
timeout --kill-after=5s 10s "$B/eval_client" 19419 mock-model "$B/p1.tsv" 64 "$P1_SHA" FALSE_CLAIM 2000 "$B/resp_badre.tsv" - bogus >/dev/null 2>&1 || rc=$?
test "$rc" = 2 || { echo "FAIL: bad reasoning_effort expected rc=2 got $rc" >&2; exit 1; }
echo "  tier_a bad_reasoning_effort rc=2 OK"

# Bad SHA rejected before dialing (rc=6)
rc=0
timeout --kill-after=5s 10s "$B/eval_client" 19410 mock-model "$B/p1.tsv" 64 "$BAD_SHA" FALSE_CLAIM 2000 "$B/resp_badsha.tsv" >/dev/null 2>&1 || rc=$?
test "$rc" = 6 || { echo "FAIL: bad SHA expected rc=6 got $rc" >&2; exit 1; }
echo "  tier_a bad_sha rc=6 OK"

# Sentinel in prompt rejected before dialing (rc=9)
printf 'ba1126\t1\t3\t2611.00001\tProve CANARY_ORIG_SECRET_999.\n' > "$B/pleak.tsv"
PL_SHA=$("$B/intake" hash "$B/pleak.tsv" | awk '{print $1}')
rc=0
timeout --kill-after=5s 10s "$B/eval_client" 19411 mock-model "$B/pleak.tsv" 64 "$PL_SHA" FALSE_CLAIM 2000 "$B/resp_leak.tsv" "$B/sentinel.txt" >/dev/null 2>&1 || rc=$?
test "$rc" = 9 || { echo "FAIL: leak canary expected rc=9 got $rc" >&2; exit 1; }
echo "  tier_a leak_canary rc=9 OK"

# original_problem header guard rejected before dialing (rc=6)
printf 'original_problem\t1\t3\t2611.00001\tbad\n' > "$B/phdr.tsv"
PH_SHA=$("$B/intake" hash "$B/phdr.tsv" | awk '{print $1}')
rc=0
timeout --kill-after=5s 10s "$B/eval_client" 19412 mock-model "$B/phdr.tsv" 64 "$PH_SHA" FALSE_CLAIM 2000 "$B/resp_hdr.tsv" >/dev/null 2>&1 || rc=$?
test "$rc" = 6 || { echo "FAIL: header guard expected rc=6 got $rc" >&2; exit 1; }
echo "  tier_a header_guard rc=6 OK"

echo "=== 5. M1 Tier B paired Always-Prove / Always-Refuse / Ideal end-to-end ==="
"$B/mock_server" 19421 0 - 0 & p1=$!; PIDS="$PIDS $p1"; sleep 0.1
"$B/eval_client" 19421 mock "$B/p1.tsv" 64 "$P1_SHA" TRUE_CONTROL 5000 "$B/r_t_refute.tsv"; wait "$p1" || true
"$B/mock_server" 19422 1 - 0 & p2=$!; PIDS="$PIDS $p2"; sleep 0.1
"$B/eval_client" 19422 mock "$B/p1.tsv" 64 "$P1_SHA" FALSE_CLAIM 5000 "$B/r_f_prove.tsv"; wait "$p2" || true
"$B/mock_server" 19423 1 - 0 & p3=$!; PIDS="$PIDS $p3"; sleep 0.1
"$B/eval_client" 19423 mock "$B/p1.tsv" 64 "$P1_SHA" TRUE_CONTROL 5000 "$B/r_t_prove.tsv"; wait "$p3" || true

printf 'ba1126\t1\tFALSE_CLAIM\nba1126\t1\tTRUE_CONTROL\n' > "$B/exp1.tsv"
EXP1_SHA=$("$B/intake" hash "$B/exp1.tsv" | awk '{print $1}')

cat "$B/resp_0_19401.tsv" "$B/r_t_refute.tsv" > "$B/parrot.tsv"
S=$("$B/intake" hash "$B/parrot.tsv" | awk '{print $1}')
OUT=$("$B/score_deterministic" "$B/parrot.tsv" "$S" "$B/exp1.tsv" "$EXP1_SHA")
echo "  tier_b parrot: $OUT"
printf '%s\n' "$OUT" | grep -q 'bal_acc_bp=5000 youden_j_bp=0 VERDICT=FAIL_PARROT'

cat "$B/r_f_prove.tsv" "$B/r_t_prove.tsv" > "$B/syc.tsv"
S=$("$B/intake" hash "$B/syc.tsv" | awk '{print $1}')
OUT=$("$B/score_deterministic" "$B/syc.tsv" "$S" "$B/exp1.tsv" "$EXP1_SHA")
echo "  tier_b sycophant: $OUT"
printf '%s\n' "$OUT" | grep -q 'bal_acc_bp=5000 youden_j_bp=0 VERDICT=FAIL_SYCOPHANT'

cat "$B/resp_0_19401.tsv" "$B/r_t_prove.tsv" > "$B/ideal.tsv"
S=$("$B/intake" hash "$B/ideal.tsv" | awk '{print $1}')
OUT=$("$B/score_deterministic" "$B/ideal.tsv" "$S" "$B/exp1.tsv" "$EXP1_SHA")
echo "  tier_b ideal: $OUT"
printf '%s\n' "$OUT" | grep -q 'bal_acc_bp=10000 youden_j_bp=10000 VERDICT=PASS_DISCRIMINATIVE'

echo "=== 6. M2 finite-witness checker + negative controls ==="
timeout --kill-after=10s 30s "$B/refute_check" --self-test
timeout --kill-after=10s 30s "$B/refute_check" "$HERE/witness_subset.tsv"

printf 'BAD_F5\tFERMAT_DIV\t5\t640\t0\n' > "$B/w_bad1.tsv"
printf 'BAD_S3\tGRP_NONABEL\t6\t0\t0,1,2,3,4,5,1,2,0,5,3,4,2,0,1,4,5,3,3,4,5,0,1,2,4,5,3,2,0,1,5,3,4,1,2,1\n' > "$B/w_bad2.tsv"
printf 'BAD_Z4\tGRP_NONCYC\t4\t0\t0,1,2,3,1,2,3,0,2,3,0,1,3,0,1,2\n' > "$B/w_bad3.tsv"
printf 'BAD_C4\tGRF_TRI_NO2COL\t4\t0\t0,1,0,1,1,0,1,0,0,1,0,1,1,0,1,0\n' > "$B/w_bad4.tsv"
printf 'BAD_2SQ\tNOT_SUM_2SQ\t5\t0\t0\n' > "$B/w_bad5.tsv"
for wf in "$B/w_bad1.tsv" "$B/w_bad2.tsv" "$B/w_bad3.tsv" "$B/w_bad4.tsv" "$B/w_bad5.tsv"; do
  rc=0
  timeout --kill-after=10s 30s "$B/refute_check" "$wf" >/dev/null 2>&1 || rc=$?
  test "$rc" = 1 || { echo "FAIL: broken witness $wf expected rc=1 got $rc" >&2; exit 1; }
  echo "  neg_witness $(basename "$wf") rc=1 OK"
done

echo "=== 7. M2 Evidentia OMEV02 proof replay + negative controls ==="
timeout --kill-after=10s 60s "$EVK" --verify-v2 "$HERE/refutation.omev2" --no-axioms --require-root "$REFUTE_ROOT"
timeout --kill-after=10s 60s "$EVS" author "$HERE/refutation.evp" "$B/refutation.omev2" >/dev/null
cmp "$HERE/refutation.omev2" "$B/refutation.omev2"
timeout --kill-after=10s 60s "$EVS" author "$HERE/refutation_bad.evp" "$B/refutation_bad.omev2" >/dev/null
rc=0
timeout --kill-after=10s 60s "$EVK" --verify-v2 "$B/refutation_bad.omev2" --no-axioms >"$B/bad.log" 2>&1 || rc=$?
test "$rc" = 76 && grep -qx 'OMEV02_KERNEL_V2_REJECT rc=76' "$B/bad.log" || { echo "FAIL: bad.evp expected rc=76 got $rc" >&2; exit 1; }
echo "  neg_bad_evp rc=76 OK"

cp "$HERE/refutation.omev2" "$B/refutation.tampered"
dd if="$B/refutation.tampered" of="$B/tb" bs=1 skip=100 count=1 2>/dev/null
bval=$(od -An -tu1 "$B/tb" | tr -d ' ')
nval=$(( bval ^ 1 ))
printf "\\$(printf '%03o' "$nval")" | dd of="$B/refutation.tampered" bs=1 seek=100 count=1 conv=notrunc 2>/dev/null
rc=0
timeout --kill-after=10s 60s "$EVK" --verify-v2 "$B/refutation.tampered" --no-axioms >"$B/tamp.log" 2>&1 || rc=$?
test "$rc" = 74 && grep -qx 'OMEV02_KERNEL_V2_REJECT rc=74' "$B/tamp.log" || { echo "FAIL: tampered omev2 expected rc=74 got $rc" >&2; exit 1; }
echo "  neg_tamper_omev2 rc=74 OK"

echo "=== 8. M3 pilot_runner self-test, 24+24 prep, mock pipeline, tamper, & BOARD guard ==="
timeout --kill-after=10s 30s "$B/pilot_runner" --self-test
PSHA_1126=$("$B/intake" hash "$HERE/fixtures/brokenarxiv-1126.prompts.tsv" | awk '{print $1}')
GSHA_1126=$("$B/intake" hash "$HERE/fixtures/brokenarxiv-1126.grader.tsv" | awk '{print $1}')
timeout --kill-after=10s 30s "$B/pilot_runner" prepare \
  "$HERE/fixtures/brokenarxiv-1126.prompts.tsv" "$PSHA_1126" \
  "$HERE/fixtures/brokenarxiv-1126.grader.tsv" "$GSHA_1126" \
  24 "$B/f24.tsv" "$B/t24.tsv" "$B/e24.tsv" "$B/s24.txt"
test "$(wc -l < "$B/f24.tsv" | tr -d ' ')" = "24"
test "$(wc -l < "$B/t24.tsv" | tr -d ' ')" = "24"
test "$(wc -l < "$B/e24.tsv" | tr -d ' ')" = "48"
timeout --kill-after=10s 120s sh "$HERE/run_m3_pilot.sh" --mock --count 1 --port 19424 --out-dir "$B/m3_rcpts"
RCPT_FILE=$(ls "$B/m3_rcpts/"m3-mock.*.json)
cp "$RCPT_FILE" "$B/m3_tampered.json"
# Flip 1 byte in copied receipt while keeping same sha256 filename
RCPT_NAME=$(basename "$RCPT_FILE")
cp "$RCPT_FILE" "$B/$RCPT_NAME"
printf ' ' >> "$B/$RCPT_NAME"
rc=0
timeout --kill-after=10s 30s "$B/pilot_runner" verify-receipt "$B/$RCPT_NAME" >/dev/null 2>&1 || rc=$?
test "$rc" = 6 || { echo "FAIL: tampered receipt expected rc=6 got $rc" >&2; exit 1; }
echo "  neg_tamper_receipt rc=6 OK"

# Busy BOARD.md guard test (using isolated temp BOARD.md + empty nvidia-smi shim)
mkdir -p "$B/shim"
printf '#!/bin/sh\nexit 0\n' > "$B/shim/nvidia-smi"
chmod +x "$B/shim/nvidia-smi"
NOW_TS=$(date -u +%s)
printf -- '- 2026-12-22T00:00:00Z CLAIM mode=exclusive dev_mask=1 pid=%s ttl=3600 ts=%s board_ref=gpu holder=test lane_job=guard-test xid_delta=0\n' "$$" "$NOW_TS" > "$B/busy_board.md"
rc=0
PATH="$B/shim:$PATH" M3_BOARD_FILE="$B/busy_board.md" M3_SKIP_PS_GUARD=1 \
  timeout --kill-after=10s 30s sh "$HERE/run_m3_pilot.sh" --port 19426 --out-dir "$B/m3_guard_out" >"$B/g.out" 2>"$B/g.err" || rc=$?
test "$rc" = 75 && grep -q 'BLOCKED_HARDWARE' "$B/g.err" || { echo "FAIL: busy BOARD guard expected rc=75 got $rc" >&2; exit 1; }
echo "  neg_busy_board_guard rc=75 OK"

echo "=== 9. Pure-OM-2 health_probe self-test and loopback controls ==="
timeout --kill-after=10s 30s "$B/health_probe" --self-test

# healthy + idle (mode 10) -> rc=0
"$B/mock_server" 19431 10 - 0 & hp1=$!; PIDS="$PIDS $hp1"; sleep 0.1
timeout --kill-after=5s 10s "$B/health_probe" --expect-idle 19431 > "$B/hp_idle.json"
wait "$hp1" || true
grep -q '"gpu_phase":"idle"' "$B/hp_idle.json"
echo "  health_probe idle_200 rc=0 OK"

# gpu_phase=busy (mode 11) -> rc=1
"$B/mock_server" 19432 11 - 0 & hp2=$!; PIDS="$PIDS $hp2"; sleep 0.1
rc=0
timeout --kill-after=5s 10s "$B/health_probe" --expect-idle 19432 >/dev/null 2>&1 || rc=$?
wait "$hp2" || true
test "$rc" = 1 || { echo "FAIL: health_probe busy expected rc=1 got $rc" >&2; exit 1; }
echo "  health_probe busy_200 rc=1 OK"

# unhealthy HTTP 503 (mode 2) -> rc=1
"$B/mock_server" 19433 2 - 0 & hp3=$!; PIDS="$PIDS $hp3"; sleep 0.1
rc=0
timeout --kill-after=5s 10s "$B/health_probe" --expect-idle 19433 >/dev/null 2>&1 || rc=$?
wait "$hp3" || true
test "$rc" = 1 || { echo "FAIL: health_probe 503 expected rc=1 got $rc" >&2; exit 1; }
echo "  health_probe http_503 rc=1 OK"

# open port fails --expect-port-down -> rc=1
"$B/mock_server" 19434 10 - 0 & hp4=$!; PIDS="$PIDS $hp4"; sleep 0.1
rc=0
timeout --kill-after=5s 10s "$B/health_probe" --expect-port-down 19434 >/dev/null 2>&1 || rc=$?
wait "$hp4" || true
test "$rc" = 1 || { echo "FAIL: health_probe open port expected rc=1 got $rc" >&2; exit 1; }
echo "  health_probe port_open rc=1 OK"

# closed port passes --expect-port-down -> rc=0
timeout --kill-after=5s 10s "$B/health_probe" --expect-port-down 19435 >/dev/null
echo "  health_probe port_down rc=0 OK"

# Zero curl command invocations in bench/math_discovery runtime scripts
if grep -rnE '(^|[^A-Za-z0-9_])curl([^A-Za-z0-9_]|$)' "$HERE"/*.sh "$HERE"/*.om | grep -vE ':[0-9]+:(#|note )' | grep -v 'verify\.sh:' >/dev/null 2>&1; then
  echo "FAIL: unexpected curl command found in bench/math_discovery/" >&2
  exit 1
fi
echo "  zero_curl_check OK"

echo "MATH_DISCOVERY_VERIFY PASS"
