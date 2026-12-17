# Spark GB10 Energy Head-to-Head Protocol ("Joules per Answer")

Status: **Pre-registered M1 specification** (CPU-only preparation; M2 and M4 conditional; **M3 HELD on L1340**).
Verdict: `NOT_RUN` (protocol specification only; zero GPU silicon executed in M1).
Repository: `omega-mv` (`bench/energy_h2h/`).
Hardware target (when M2 is authorized): Physical NVIDIA DGX Spark GB10 (`48` SM121 SMs, `20` Grace ARMv9 cores, `128 GiB` LPDDR5X unified memory).

---

## 1. Headline Metric and Companion Metrics

**Headline metric:** **Gross wall Joules per successfully completed answer** (`J_gross_per_answer`), measured from wall-outlet UPS load telemetry across matched, verified answers.

Reported alongside the headline metric for every arm and every trial (never omitted, never conflated):

| Metric | Definition | Units / Precision |
| --- | --- | --- |
| **Gross wall J / answer** *(headline)* | `E_wall_gross / N_completed_grounded_answers` | Exact integer mJ reduced to J, with systematic quantization interval `[J_lo, J_hi]` |
| **Incremental wall J / answer** | `(E_wall_gross - P_idle_mean * T_active) / N_completed_grounded_answers` | Exact integer mJ reduced to J, with propagated worst-case systematic interval |
| **Wall J / output token** | `E_wall_gross / N_output_tokens` and `E_wall_incr / N_output_tokens` | Exact integer mJ/tok reduced to J/tok with systematic bounds |
| **Cold-start-to-first-answer J** | Gross and incremental wall J from server launch (`mincore == 0.0%`) through ready + answer #1 completion | J with systematic bounds |
| **GPU board-level J / answer** | Integral of `nvidia-smi --query-gpu=power.draw` over active window (`nvidia.ko` arms only) | J (`BOARD_LEVEL_SENSOR`, display resolution 0.01 W != calibrated accuracy); `NOT_AVAILABLE` on VFIO |
| **Answer quality & grounding** | Completion (`N_tok`), coherence, and factual grounding against `prompt-ground-truth.json` (`5/5` locations, `7`, `53`, missed-alert records) | Pass/fail per answer (`grounded_ok=1` required) |

---

## 2. Sensor Accuracy Audit and Systematic Uncertainty Model

### 2.1 Wall Power Meter (`CyberPower CP1500PFCLCDa` via NUT `usbhid-ups` 2.8.1)

Validated read-only on Spark (`2026-12-17`):
- `upsc spark` exposes `ups.load` (integer percentage, e.g. `17`) and `ups.realpower.nominal: 1000` (W). It does **not** expose a live `ups.realpower` reading. Per NUT developer documentation, `ups.load` is a percentage of nominal capacity rather than a direct real-power measurement.
- `spark-sensors` logs `wall_W = ups.load * 10` every ~2 s to `~/yardsticks/sensors/<date>.csv`.
- Empirical cadence audit on `~/yardsticks/sensors/2026-12-17.csv` (`11,141` rows): `dt_min=2 s`, `dt_max=4 s`, `dt_mean=2.048 s`, `gaps_gt5s=0`, `non_10W_rows=0` (100% of rows are exact multiples of `10 W`, ranging `150..200 W` at idle/background load).
- **Systematic quantization bias does NOT average down with batch length.** Longer batches reduce random temporal jitter and endpoint edge quantization, but a constant true power sitting near a `10 W` bin edge produces a persistent systematic offset for the entire run.
- **Interval propagation in `energy_reduce.om` (exact integer millijoules, zero float drift):**
  - Every reported sample `W_rep = ups.load * 10 W` is reduced with **two explicit systematic bounds**:
    1. **Centered-rounding systematic bound (`+/- 5 W`):** `W_c_lo = max(0, W_rep - 5)`, `W_c_hi = W_rep + 5`.
    2. **Conservative full-bin systematic bound (`+/- 10 W`):** `W_f_lo = max(0, W_rep - 10)`, `W_f_hi = W_rep + 10` (covers unknown firmware floor/ceil rounding without external wattmeter calibration).
  - For any active interval `T` seconds, `E_gross` is reported as `E_rep` alongside `[E_c_lo, E_c_hi]` and `[E_f_lo, E_f_hi]`. Doubling or 10x-ing `T` scales `E_rep`, `E_lo`, and `E_hi` together; the relative systematic band `+/- dW / W_mean` stays invariant (verified by negative-control unit test in `energy_reduce.om`).
  - For **incremental energy** `E_incr = E_gross - P_idle * T`, independent quantization of `P_active` and `P_idle` doubles the worst-case systematic error: `+/- 10 W` (centered) and `+/- 20 W` (full-bin).
  - **Hard validity gates:** Any trial with sensor gap `> 5000 ms`, non-monotonic timestamps, `ups.load == 0` (invalid/disconnected UPS), fewer than 2 samples covering the window, or missing pre/post idle baseline is automatically rejected as `INVALID`.

### 2.2 GPU Board Power Telemetry (`nvidia-smi`)

- On `nvidia.ko` arms, `nvidia-smi --query-gpu=power.draw` displays two decimal places (`0.01 W` display resolution).
- Per NVIDIA `nvidia-smi` documentation, this is a board-level sensor reading with hardware averaging and undisclosed calibration tolerance; decimal display precision does **not** establish calibrated accuracy.
- GPU-rail Joules are reported strictly as supplementary board-level telemetry (`gpu_sensor_class=BOARD_LEVEL_UNSPECIFIED_TOLERANCE`), never substituted for gross wall Joules.

---

## 3. Four-Arm Matrix and Pinned Artifact Digests

Model checkpoint (identical across all 4 arms):
- Path on Spark: `~/models/qwen3.6-35b-a3b-fp8-95a723d0` (`Qwen3.6-35B-A3B` exact FP8, `34.7 GB`).
  - `config.json` SHA-256: `570ef7ea45a7e1d3de2b1d3c70c4ac3562d0e768acdc195778cb4f4d95025845`
  - `model.safetensors.index.json` SHA-256: `6f176f344e41d35b17af12904e33401da5ebff3b49fccb8bfa0185bc2d50f9d6`
- Prompt corpus on Spark (`~/archive/qwen-side-by-side-20261123/`):
  - `prompt1.txt` SHA-256: `24e9bfb3d29a9d5014993f49c53683356083223c7930106b7d015d3e3628739f`
  - `prompt2.txt` SHA-256: `7655b73d9698488c4fa45a5ec6e062c1f933ba4c59db6309e234553c3b5f4e2f`
  - `prompt-ground-truth.json` SHA-256: `613ca0e128e0fcff3903a821c858da77ae2319060186b1a7b5cbf899f373b06d`
- Fresh CPU-only `q36-serve` (`nvidia.ko` target) built from `omega-mv` `main` (`efc56079b`, includes `9883af43a`) via `om/gpu/q36/build.sh` with `omc` (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`):
  - `q36-serve` (`1,074,320` B) SHA-256: `73ba88fa7197872128f061aa3c566680d866c71995e77872ab0cbc21a1f7ad12`
  - `q36-decode` (`1,029,640` B) SHA-256: `46d3c97530ba71bd113e6bb5fa495bca2f1509d0a0356bb34b762d0ff73e7306`

| Arm | Engine / Stack | Driver / Runtime | Pinned Artifact / Digest | Milestone & Status |
| --- | --- | --- | --- | --- |
| **Arm 1** | Pure Seeded Omega FP8 VFIO (`q36-serve-fp8-vfio`) | Userspace `vfio-pci` + ARM SMMUv3 (zero `nvidia.ko`, zero CUDA) | `omega-mv` `main` (`9883af43a`) | **M3: HELD on L1340** |
| **Arm 2** | Pure Seeded Omega FP8 (`q36-serve`) | `nvidia.ko` (`/dev/nvidiactl`, `nvidia-uvm`), zero CUDA | `omega-mv` `main` (`9883af43a`), built via `om/gpu/q36/build.sh` | **M2: Conditional** |
| **Arm 3** | vLLM FP8 (`vllm serve`) | `nvidia.ko` + CUDA 13 (`VLLM_USE_DEEP_GEMM=0`, `--no-enable-prefix-caching`) | `vllm/vllm-openai@sha256:4a2f33a884222f7049b983263ad9976f89452bb81affecf5b67d89ad35c1bc31` | **M2: Conditional** |
| **Arm 4** | SGLang FP8 (`sglang.launch_server`) | `nvidia.ko` + CUDA (`--disable-radix-cache`, `--disable-prefill-cuda-graph`) | `lmsysorg/sglang@sha256:f832b5c39559c9caa900b22ad37c76fcce66470676855c42052102c537812f1f` | **M2: Conditional** |

---

## 4. M2 Preconditions (Mandatory Before Running Arms 2, 3, 4)

No GPU benchmark may run until M1 is approved and all M2 controls below are enforced:

1. **Repeated trials (`R >= 3` per arm):** Each arm executes at least `3` repeated trials so run-to-run variance (min, median, max) is measured empirically alongside the systematic quantization interval.
2. **Matched workloads:** Identical `5.4k`-token prompt corpus (`prompt1.txt`, `prompt2.txt` + deterministic distinct-prefix batch prompts with unique per-answer nonce lines), `max_tokens=256`, `temperature=0.0`, `top_k=1`, `enable_thinking=false`, `context=131072`, `stream=true`.
   - **Phase A (Cold start to first answer):** Page cache evicted (`mincore == 0.0%` verified before launch) -> server launch -> `/health` ready -> Answer #1 complete.
   - **Phase B (Steady-state 10-answer batch):** 10 consecutive uncached answers back-to-back on the warmed server.
3. **Cache verification (positive + negative control):**
   - Cold cache verified `0.0%` resident via `mincore` before Phase A.
   - Prefix/radix caching disabled via explicit flags on every engine AND verified via an explicit **cache-OFF negative control probe** (re-sending a matching prompt and checking that TTFT does not collapse to `< 50%` of the uncached prefill time; any silent prefix-cache hit marks `cache_off_ok=0` and invalidates the trial).
4. **Watchdog-compatible idle measurements:**
   - Spark's `chip-watchdog` kills any exclusive `/tmp/aien-gb10.lock` holder idle (`0%` GPU, `0` CPU) for `>= 45 s`.
   - Pre-run and post-run `60 s` quiet idle baselines MUST be sampled **outside** `/tmp/aien-gb10.lock` (before `spark-window open` and after `spark-window close`, with `nvidia-smi` confirming `0` compute apps and background load recorded). Never idle for `>= 45 s` while holding the exclusive GB10 lock.
5. **Clean inter-arm teardown:** `>= 12 s` cooldown after server exit until `nvidia-smi --query-compute-apps` is empty and NVRM memory is released, `XID_DELTA=0` checked before and after every arm, and `BOARD.md` `CLAIM`/`RELEASE` posted.

---

## 5. M3 Hold Gate (Incident L1340)

**M3 (Arm 1: Pure-Omega VFIO) is strictly HELD.**

Recorded evidence from Spark `~/handoffs/BOARD.md` (`2026-12-17T05:06:27Z` and `05:06:44Z`) and `~/handoffs/LEDGER.tsv` (`L1340`):
- Two unexpected host resets on `2026-12-17` (`04:42:05Z` and `05:04:15Z`) were associated with VFIO teardown.
- `touch /tmp/omega_vfio_stop` triggered `GSP unload step=53 rc=-11 (wfl0=0x0011dead)`, followed ~5 s later by a sudden host reset before page-cache flush, wiping `/tmp/e5_logs` and corrupting an unflushed board write.
- Incident `L1340` remains open and assigned to the `L1340 fixer` lane.

**Unblock criteria for M3:**
1. Root cause of `step=53 rc=-11` and unexpected host reset isolated and fixed under `L1340`.
2. Safe VFIO teardown and recovery demonstrated across repeated clean load/unload cycles with zero host reset and `gsp_unload_ok`.
3. Explicit operator authorization from Drake to lift the M3 hold.

---

## 6. Pure Seeded Omega Harness Architecture (M1 Deliverables)

All M1 measurement, HTTP/SSE driving, sensor validation, and reduction tools are written in **Pure Seeded OM-2** (`.om`, compiled by `seed/out/omc`, zero Python/C/shell hot-path wrappers):

| File | Role |
| --- | --- |
| `bench/energy_h2h/PROTOCOL.md` | Pre-registered protocol, uncertainty model, M2 preconditions, M3 hold gate. |
| `bench/energy_h2h/energy_reduce.om` | Deterministic integer-millijoule reducer: trapezoidal wall & GPU integration, centered (`+/- 5 W`) + conservative (`+/- 10 W`) systematic quantization bands, incremental propagation, hard validity/negative-control rejection, and built-in `--self-test` suite (8 positive + negative control cases). |
| `bench/energy_h2h/energy_bench.om` | Pure OM-2 TCP/HTTP/1.1 SSE client (`127.0.0.1:PORT`) driving `/v1/chat/completions`, recording `CLOCK_MONOTONIC` + `CLOCK_REALTIME` ms timestamps (launch, TTFT, completion), counting streamed SSE tokens, checking `prompt-ground-truth.json` grounding markers, running the cache-OFF negative control check, and emitting canonical TSV trial logs. |
| `bench/energy_h2h/energy_sense.om` | Pure OM-2 sensor validator: inspects `~/yardsticks/sensors/<date>.csv` (and optional high-rate GPU CSV), audits cadence (`dt_min`, `dt_max`, `gaps > 5 s`), quantization step (`10 W` grid), zero/corrupt rows, and baseline drift without touching the GPU or holding `/tmp/aien-gb10.lock`. |
