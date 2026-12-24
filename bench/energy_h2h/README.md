<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Energy per completed answer

M1.1 is a CPU-tested measurement harness. Physical GPU benchmark status is `NOT_RUN`. See [the amended protocol](PROTOCOL.md) before collecting data. M3 remains held on L1340. Treat each reported joule value derived from UPS load as an estimate. The displayed intervals cover quantization only.

## Build on Linux AArch64

From the repository root, use the seeded compiler matching the maintained Omega Harness PIN. The client uses the repository's bounded HTTP transfer decoder and strict JSON reader. Keep declarations before functions in the assembled unit. No TLS is required for this loopback client.

```sh
set -eu
src=bench/energy_h2h
b=$(mktemp -d)
{
  printf 'om2\n'
  sed '/^fn /,$d' seed/net/http.om
  sed '/^fn /,$d' seed/json/json.om
  sed '/^om2$/d' "$src/energy_bench.om"
  sed -n '/^fn /,$p' seed/net/http.om
  cat seed/net/notls.om
  sed -n '/^fn /,$p' seed/json/json.om
} > "$b/energy_bench.om"
cp "$src"/{energy_reduce,energy_sense,test_loopback,test_trial}.om "$b/"
for unit in energy_reduce energy_sense energy_bench test_loopback test_trial; do
  omega-inspector scan --strict "$b/$unit.om"
  "${OMC:-omc}" < "$b/$unit.om" > "$b/$unit"
  chmod +x "$b/$unit"
done
cd "$b"
./energy_reduce --self-test
./energy_bench --self-test
```

## CPU regression cases

The fixture writes synthetic data. The clean run must print `answers_ok=10 out_tokens=720`, `HEADLINE_GROSS_UPS_EST_J_PER_ANSWER=1000.000` and `VERDICT=VALID`. These values describe a constant synthetic input.

```sh
./test_trial v > clean.csv
./test_trial V > clean.tsv
./energy_reduce clean.csv clean.tsv
./energy_sense --post-window clean.csv 60
for mode in P Q C A M D O H N U X; do
  ./test_trial "$mode" > "$mode.tsv"
  if ./energy_reduce clean.csv "$mode.tsv"; then exit 1; else test "$?" = 1; fi
done
for mode in g d s b a z w; do
  ./test_trial "$mode" > "$mode.csv"
  if ./energy_reduce "$mode.csv" clean.tsv; then exit 1; else test "$?" = 1; fi
done
```

Uppercase modes remove pre or post idle (P, Q), cold (C), a steady answer (A) or the probe (N), mix trials (M), duplicate an ID (D), overlap requests (O), collapse probe latency (H), fail grounding (U) or append a malformed row (X). Lowercase modes inject a gap in the pre-window (g), a duplicate timestamp (d), short coverage (s), a busy lock (b), active GPU (a), zero power (z) or an off-grid reading (w). The post-window alone remains clean for g.

The one-shot mock binds only to loopback. Use a fresh port and output path per case. Start the mock first and wait until it listens. Example for two separate terminals in the build directory

```sh
./test_loopback 18871 1
./energy_bench 18871 q36 clean.tsv 256 1 2 STEADY_ANS 0 response.sse
```

Modes 1 and 8 return the same body under close-delimited and chunked framing. The two content chunks carry reported usage of 5379 input and 72 output tokens. Mode 0 fails the fact check (exit 7). Modes 2 through 7 reject HTTP 503, missing DONE, missing usage, a length stop, inconsistent totals and malformed JSON respectively (exit 4). Repeat mode 1 with an existing output path or /dev/full to check exclusive creation (exit 5). Use mode 1 with `256 1 11 CACHE_PROBE 6050` and a fresh path to reject collapsed latency (exit 8). Sub-millisecond mock requests can have zero elapsed milliseconds and are ineligible for real reduction.

## Trial contract

Use one TSV per trial, with no header, comments or blank records. Each row has ten tab-separated fields in order

```text
kind trial_id answer_id start_epoch_ms ttft_ms end_epoch_ms prompt_tokens completion_tokens grounded_ok cache_off_ok
```

1. Use the last output line of `energy_sense --idle-window SNAPSHOT.csv 60` before launch. Capture a complete bracketing sample on each side. The sensor tool checks columns 5 and 8 for zero GPU utilization and lock holders. Check process occupancy and quiet-machine status separately.
2. Use `energy_bench PORT MODEL PROMPT_FILE 256 TRIAL_ID 1 COLD_ANS1 0 SSE_OUT LAUNCH_MS` with the actual launch epoch in milliseconds. TTFT measures the request only. Record and verify launch time independently.
3. Run ten sequential `STEADY_ANS` requests with IDs 2 through 11, reference latency 0 and no launch argument. Follow the frozen prompt order. Repeat the last request with ID 11 and kind `CACHE_PROBE`, passing its measured original TTFT as the reference. The reducer checks that probe against answer 11 and excludes it from energy. A zero reference on ordinary rows means the separate probe is still required.
4. After teardown and cooldown use the last line of `energy_sense --post-window SNAPSHOT.csv 60`. Both idle rows use zero trial ID, answer ID, TTFT and token counts. Keep the original snapshots. Require exit zero for each pending trial step. Archive rejected attempts separately.
5. Run `energy_reduce SENSOR.csv TRIAL.tsv` on the full time range. Sensor files must be smaller than 16 MiB with at most 65536 rows. Record token counts, all request options and server responses. Compare trial IDs, prompts and tokenization across arms separately. The TSV cannot authenticate the raw evidence or judge prose. Require independent review before including a trial in a result.

## Quantization proof

Run from this directory with the Omega Evidentia tools on PATH and EVIDENTIA pointing at checkout `61ed15d6327b2b7d549f6ea6c8b55175175ea467`.

```sh
d=$(mktemp -d)
evidentia_store author "$EVIDENTIA/specs/native/induction.evp" "$d/types"
evidentia_store author "$EVIDENTIA/specs/native/arithmetic.evp" "$d/count" "$d/types"
evidentia_store author quantization.evp "$d/quantization.omev2" "$d/count"
evidentia_kernel_v2 --verify-v2 "$d/quantization.omev2" --no-axioms --require-root 969119bfa672d55440aeab494cb6ad84c61c6cf589da0f6642639655584c57f8
```

The two natural-number identities cover additivity of the common power offset over time and the sum of opposing active and idle error magnitudes. They apply to the duration multipliers in `integrate_window` and `run_reduce`. Meter accuracy, interpolation, machine arithmetic and execution correspondence remain outside this proof.

## V2 Benchmark Suite (Multi-Arm Energy Savings)

**What this unlocks for you:** One pure-Omega, pure-Omega benchmark that replaces the disqualified M2 prose-briefing workload with unambiguous, natural-stop prompts (`short` decode and `~5k`-token `long` needle-in-a-haystack), compares `R >= 3` repeated trials per arm directly from `energy_reduce` outputs, and refuses to crown a fake winner whenever UPS `10 W` quantization bands or empirical trial ranges overlap.

Physical GPU serving verdict remains `NOT_RUN` (the box was running `aien-manager` during setup and M3 remains held on `L1340`).

### Components added in V2

| File | Purpose |
| --- | --- |
| `energy_suite.om` | Pure seeded OM-2 deterministic corpus generator (`short_hash=5711f239908cbfa4`, `long_hash=65062913812c579e`, `23,594-23,814 B` ~5k-token regime), strict `ANSWER: <exact>` verifier, HTTP/1.1 SSE client, and cache-OFF probe check (`8/8` self-tests). |
| `energy_compare.om` | Pure seeded OM-2 multi-arm comparator reading unmodified `energy_reduce` outputs (`10/10` self-tests). Enforces `R >= 3` trials, `VERDICT=VALID`, `grounded_ok=10/10`, `cache_off_ok=10/10`, matching model/corpus/workload metadata, monotonic band order, and non-shrinking interval adjudication (`CANDIDATE_SAVES_ENERGY_FULLBIN`, `CANDIDATE_SAVES_ENERGY_CENTERED`, `BASELINE_SAVES_ENERGY_*`, or `INCONCLUSIVE_OVERLAP`). |
| `test_suite_mock.om` | Loopback SSE mock for `energy_suite` (close-delimited, chunked, wrong answer, HTTP 503, `finish_reason=length`, bad usage). |
| `savings_compare.evp` | Companion Evidentia `OMEV02` proof (`axiom_mask=0`, root `575cb4ce3ac97a3a421ddc6b62a79111bbfd4add418e2414357445241f39c00d`) covering batch scaling, offset conservation, and doubled-band error accounting. |
| `verify.sh` | One-command CPU-only verification gate (static scan, `seed/out/omc` compile of all 8 units, 32/32 self-tests, 18/18 hostile regressions, loopback SSE E2E, comparator E2E, Evidentia `OMEV02` replay + tamper control). |
| `run_arm.sh` | Turnkey per-arm runner enforcing watchdog-safe 60 s idle windows outside `/tmp/aien-gb10.lock`, sensor pre-audit, zero-GPU-tenant check, `R >= 3` trials, `SHA256SUMS.txt` sealing, and `--dry-run`. |

### Runbook (quiet Spark GB10 window)

```sh
# 1. CPU-only verification gate (any time, zero GPU contact)
sh bench/energy_h2h/verify.sh

# 2. Dry-run preflight against live spark-sensors CSV (zero GPU contact)
sh bench/energy_h2h/run_arm.sh --arm omega --mode long --trials 3 --out /tmp/eh2h-dry --dry-run

# 3. Live quiet-box run (requires 0 compute apps, no background tenants, authorized window)
sh bench/energy_h2h/run_arm.sh --arm vllm   --mode long --trials 3 --port 18950 --out ~/yardsticks/energy-v2/vllm-long --server-cmd "<vllm launch with --no-enable-prefix-caching>"
sh bench/energy_h2h/run_arm.sh --arm omega  --mode long --trials 3 --port 18950 --out ~/yardsticks/energy-v2/omega-long --server-cmd "<q36-serve launch>"
sh bench/energy_h2h/run_arm.sh --arm sglang --mode long --trials 3 --port 18950 --out ~/yardsticks/energy-v2/sglang-long --server-cmd "<sglang launch with --disable-radix-cache>"

# 4. Compare arms (standalone Pure Omega/jq glue)
/tmp/eh2h-dry/bin/energy_compare ~/yardsticks/energy-v2/vllm-long/vllm.man ~/yardsticks/energy-v2/omega-long/omega.man
```

### Repair note (`energy_reduce.om`)

Factored `integrate_gpu_seg` out of `integrate_window` to clear `seed/out/omc` `error 12` (16-register scalar pool exhaustion on line 782) while keeping exact bit-for-bit behavior across all 8/8 self-tests and 18/18 hostile regressions.
