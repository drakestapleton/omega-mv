#!/bin/sh
# CPU-only full verification gate for bench/energy_h2h (M1.1 + v2 suite + comparator).
# Zero GPU contact, zero driver loads, zero Python/C/gcc.
set -eu

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SRC="$ROOT/bench/energy_h2h"
OMC="${OMC:-$ROOT/seed/out/omc}"
INSPECTOR="${OMEGA_INSPECTOR:-omega-inspector}"
EVID_DIR="${EVIDENTIA:-$ROOT/omega-evidentia}"
EVID_STORE="${EVIDENTIA_STORE:-evidentia_store}"
EVID_KERNEL="${EVIDENTIA_KERNEL:-evidentia_kernel_v2}"

b=$(mktemp -d)
trap 'rm -rf "$b"' EXIT

assemble_net() {
  out="$1"
  in="$2"
  {
    printf 'om2\n'
    sed '/^fn /,$d' "$ROOT/seed/net/http.om"
    sed '/^fn /,$d' "$ROOT/seed/json/json.om"
    sed '/^om2$/d' "$in"
    sed -n '/^fn /,$p' "$ROOT/seed/net/http.om"
    cat "$ROOT/seed/net/notls.om"
    sed -n '/^fn /,$p' "$ROOT/seed/json/json.om"
  } > "$out"
}

assemble_net "$b/energy_bench.om" "$SRC/energy_bench.om"
assemble_net "$b/energy_suite.om" "$SRC/energy_suite.om"
for unit in energy_reduce energy_sense energy_compare test_loopback test_suite_mock test_trial; do
  cp "$SRC/$unit.om" "$b/"
done

echo "=== [1/6] Static scan & Pure-OM-2 compile (seed/out/omc) ==="
for unit in energy_reduce energy_sense energy_bench energy_suite energy_compare test_loopback test_suite_mock test_trial; do
  "$INSPECTOR" scan --strict "$b/$unit.om" > /dev/null
  timeout 60 "$OMC" < "$b/$unit.om" > "$b/$unit"
  chmod +x "$b/$unit"
  printf '  OK %s (%s B)\n' "$unit" "$(wc -c < "$b/$unit")"
done

echo "=== [2/6] Unit self-tests ==="
(
  cd "$b"
  ./energy_reduce --self-test
  ./energy_bench --self-test
  ./energy_suite --self-test
  ./energy_compare --self-test
)

echo "=== [3/6] M1.1 reducer & sensor regressions (18 hostile modes) ==="
(
  cd "$b"
  ./test_trial v > clean.csv
  ./test_trial V > clean.tsv
  ./energy_reduce clean.csv clean.tsv > clean.red
  grep -q '^VERDICT=VALID$' clean.red
  grep -q '^HEADLINE_GROSS_UPS_EST_J_PER_ANSWER=1000.000$' clean.red
  ./energy_sense --post-window clean.csv 60 > post.out
  grep -q '^IDLE_POST	' post.out
  for mode in P Q C A M D O H N U X; do
    ./test_trial "$mode" > "$mode.tsv"
    if ./energy_reduce clean.csv "$mode.tsv" > /dev/null; then
      echo "FAIL: mode $mode was accepted"
      exit 1
    else
      test "$?" = 1
    fi
  done
  for mode in g d s b a z w; do
    ./test_trial "$mode" > "$mode.csv"
    if ./energy_reduce "$mode.csv" clean.tsv > /dev/null; then
      echo "FAIL: mode $mode was accepted"
      exit 1
    else
      test "$?" = 1
    fi
  done
  echo "  PASS 18/18 hostile regression modes rejected"
)

echo "=== [4/6] Loopback SSE E2E (energy_bench + energy_suite) ==="
(
  cd "$b"
  printf 'Synthetic incident packet for loopback verification only.\n' > bench_prompt.txt
  ./test_loopback 18911 1 &
  pid=$!; sleep 0.2
  ./energy_bench 18911 q36 bench_prompt.txt 256 1 2 STEADY_ANS 0 b1.sse > bench_pos.tsv
  wait "$pid"
  ./test_loopback 18912 8 &
  pid=$!; sleep 0.2
  ./energy_bench 18912 q36 bench_prompt.txt 256 1 2 STEADY_ANS 0 b8.sse > bench_chk.tsv
  wait "$pid"
  ./test_loopback 18913 0 &
  pid=$!; sleep 0.2
  rc=0; ./energy_bench 18913 q36 bench_prompt.txt 256 1 2 STEADY_ANS 0 b0.sse > /dev/null || rc=$?
  wait "$pid"; test "$rc" = 7

  EXP=$(./energy_suite --dump-expect long 11)
  ./test_suite_mock 18921 1 "$EXP" &
  pid=$!; sleep 0.2
  ./energy_suite 18921 q36 long 256 1 11 STEADY_ANS 0 s1.sse > s1.tsv
  wait "$pid"
  ./test_suite_mock 18922 8 "$EXP" &
  pid=$!; sleep 0.2
  ./energy_suite 18922 q36 long 256 1 11 STEADY_ANS 0 s8.sse > s8.tsv
  wait "$pid"
  for pair in "0:7" "2:4" "5:4" "6:4"; do
    mode="${pair%%:*}"
    want="${pair##*:}"
    ./test_suite_mock 18923 "$mode" "$EXP" &
    pid=$!; sleep 0.2
    rc=0; ./energy_suite 18923 q36 long 256 1 11 STEADY_ANS 0 "sm${mode}.sse" > /dev/null || rc=$?
    wait "$pid"; test "$rc" = "$want"
  done
  ./test_suite_mock 18924 1 "$EXP" &
  pid=$!; sleep 0.2
  rc=0; ./energy_suite 18924 q36 long 256 1 11 CACHE_PROBE 5000 sh.sse > /dev/null || rc=$?
  wait "$pid"; test "$rc" = 8
  echo "  PASS loopback SSE E2E (close, chunked, wrong, 503, length, bad-usage, cache-hit)"
)

echo "=== [5/6] Multi-arm comparator E2E (positive win, overlap, mismatches) ==="
(
  cd "$b"
  sed 's/,200,/,150,/' clean.csv > cand.csv
  sed 's/,200,/,190,/' clean.csv > close.csv
  ./energy_reduce cand.csv clean.tsv > cand.red
  ./energy_reduce close.csv clean.tsv > close.red
  printf 'arm\tvllm\nmodel_sha256\t570ef7ea\ncorpus_hash\t65062913812c579e\nmode\tlong\nmax_tokens\t256\ncontext_len\t131072\ntrial\tclean.red\ntrial\tclean.red\ntrial\tclean.red\n' > base.man
  printf 'arm\tomega\nmodel_sha256\t570ef7ea\ncorpus_hash\t65062913812c579e\nmode\tlong\nmax_tokens\t256\ncontext_len\t131072\ntrial\tcand.red\ntrial\tcand.red\ntrial\tcand.red\n' > cand.man
  printf 'arm\tomega\nmodel_sha256\t570ef7ea\ncorpus_hash\t65062913812c579e\nmode\tlong\nmax_tokens\t256\ncontext_len\t131072\ntrial\tclose.red\ntrial\tclose.red\ntrial\tclose.red\n' > close.man
  printf 'arm\tomega\nmodel_sha256\t570ef7ea\ncorpus_hash\tdeadbeef\nmode\tlong\nmax_tokens\t256\ncontext_len\t131072\ntrial\tcand.red\ntrial\tcand.red\ntrial\tcand.red\n' > badcor.man
  printf 'arm\tomega\nmodel_sha256\t570ef7ea\ncorpus_hash\t65062913812c579e\nmode\tlong\nmax_tokens\t256\ncontext_len\t131072\ntrial\tcand.red\ntrial\tcand.red\n' > few.man
  sed '/^HEADLINE_GROSS_UPS_EST_J_PER_ANSWER_CENTERED_5W=/d' cand.red > trunc.red
  printf 'arm\tomega\nmodel_sha256\t570ef7ea\ncorpus_hash\t65062913812c579e\nmode\tlong\nmax_tokens\t256\ncontext_len\t131072\ntrial\ttrunc.red\ntrial\ttrunc.red\ntrial\ttrunc.red\n' > trunc.man
  sed 's/FULLBIN_10W=\[[0-9.]*,/FULLBIN_10W=[730.000,/' cand.red > invband.red
  printf 'arm\tomega\nmodel_sha256\t570ef7ea\ncorpus_hash\t65062913812c579e\nmode\tlong\nmax_tokens\t256\ncontext_len\t131072\ntrial\tinvband.red\ntrial\tinvband.red\ntrial\tinvband.red\n' > invband.man

  ./energy_compare base.man cand.man | grep -q '^COMPARE_VERDICT=CANDIDATE_SAVES_ENERGY_FULLBIN$'
  ./energy_compare base.man close.man | grep -q '^COMPARE_VERDICT=INCONCLUSIVE_OVERLAP$'
  if ./energy_compare base.man badcor.man > /dev/null; then exit 1; else test "$?" = 1; fi
  if ./energy_compare base.man few.man > /dev/null; then exit 1; else test "$?" = 1; fi
  if ./energy_compare base.man trunc.man > /dev/null; then exit 1; else test "$?" = 1; fi
  if ./energy_compare base.man invband.man > /dev/null; then exit 1; else test "$?" = 1; fi
  sed -e 's/HEADLINE_GROSS_UPS_EST_J_PER_ANSWER=[0-9.]*/HEADLINE_GROSS_UPS_EST_J_PER_ANSWER=2635.559/' \
      -e 's/CENTERED_5W=\[[0-9.]*,[0-9.]*\]/CENTERED_5W=[2600.000,2670.000]/' \
      -e 's/FULLBIN_10W=\[[0-9.]*,[0-9.]*\]/FULLBIN_10W=[2550.000,2720.000]/' cand.red > u_hi.red
  sed -e 's/HEADLINE_GROSS_UPS_EST_J_PER_ANSWER=[0-9.]*/HEADLINE_GROSS_UPS_EST_J_PER_ANSWER=2550.652/' \
      -e 's/CENTERED_5W=\[[0-9.]*,[0-9.]*\]/CENTERED_5W=[2510.000,2590.000]/' \
      -e 's/FULLBIN_10W=\[[0-9.]*,[0-9.]*\]/FULLBIN_10W=[2470.000,2630.000]/' cand.red > u_mid.red
  sed -e 's/HEADLINE_GROSS_UPS_EST_J_PER_ANSWER=[0-9.]*/HEADLINE_GROSS_UPS_EST_J_PER_ANSWER=2550.392/' \
      -e 's/CENTERED_5W=\[[0-9.]*,[0-9.]*\]/CENTERED_5W=[2510.000,2590.000]/' \
      -e 's/FULLBIN_10W=\[[0-9.]*,[0-9.]*\]/FULLBIN_10W=[2470.000,2630.000]/' cand.red > u_lo.red
  printf 'arm\tvllm\nmodel_sha256\t570ef7ea\ncorpus_hash\t65062913812c579e\nmode\tlong\nmax_tokens\t256\ncontext_len\t131072\ntrial\tu_hi.red\ntrial\tu_mid.red\ntrial\tu_lo.red\n' > u_base.man
  printf 'arm\tomega\nmodel_sha256\t570ef7ea\ncorpus_hash\t65062913812c579e\nmode\tlong\nmax_tokens\t256\ncontext_len\t131072\ntrial\tu_lo.red\ntrial\tu_hi.red\ntrial\tu_mid.red\n' > u_cand.man
  ./energy_compare u_base.man u_cand.man > u_out.txt
  grep -q '^BASE arm=vllm trials=3 med_gross_J_per_ans=2550.652 ' u_out.txt
  grep -q '^CAND arm=omega trials=3 med_gross_J_per_ans=2550.652 ' u_out.txt
  echo "  PASS comparator E2E (fullbin win, overlap inconclusive, unsorted medians, mismatch/few/truncated/inverted-band rejected)"
)

echo "=== [6/6] Evidentia OMEV02 replay (quantization + savings_compare + tamper control) ==="
if command -v "$EVID_STORE" > /dev/null 2>&1 && command -v "$EVID_KERNEL" > /dev/null 2>&1 && [ -f "$EVID_DIR/specs/native/arithmetic.evp" ]; then
  timeout 60 "$EVID_STORE" author "$EVID_DIR/specs/native/induction.evp" "$b/types" > /dev/null
  timeout 60 "$EVID_STORE" author "$EVID_DIR/specs/native/arithmetic.evp" "$b/count" "$b/types" > /dev/null
  timeout 60 "$EVID_STORE" author "$SRC/quantization.evp" "$b/quant.omev2" "$b/count" > /dev/null
  timeout 60 "$EVID_KERNEL" --verify-v2 "$b/quant.omev2" --no-axioms --require-root 969119bfa672d55440aeab494cb6ad84c61c6cf589da0f6642639655584c57f8
  timeout 60 "$EVID_STORE" author "$SRC/savings_compare.evp" "$b/savings.omev2" "$b/count" > /dev/null
  timeout 60 "$EVID_KERNEL" --verify-v2 "$b/savings.omev2" --no-axioms
  cp "$b/savings.omev2" "$b/savings_bad.omev2"
  printf '\377' | dd of="$b/savings_bad.omev2" bs=1 seek=40 count=1 conv=notrunc 2>/dev/null
  if timeout 60 "$EVID_KERNEL" --verify-v2 "$b/savings_bad.omev2" --no-axioms > /dev/null 2>&1; then
    echo "FAIL: tampered OMEV02 artifact was accepted"
    exit 1
  fi
  echo "  PASS Evidentia OMEV02 replay + tampered-byte rejection"
else
  echo "  NOT_RUN Evidentia toolchain or specs unavailable"
fi

echo "ENERGY_H2H_VERIFY PASS"
