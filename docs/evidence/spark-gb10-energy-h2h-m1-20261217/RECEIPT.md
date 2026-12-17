# Spark GB10 Energy H2H Milestone 1 Receipt (CPU-Only Harness, Sensor Audit & Image Pins)

**What this unlocks for you:** Milestone 1 is built, audited, and host-verified on DGX Spark AArch64 with zero GPU contact, zero driver loads, and zero reboots. The pre-registered protocol (`bench/energy_h2h/PROTOCOL.md`) establishes **gross wall Joules per successfully completed grounded answer** as the headline metric, enforces non-shrinking systematic quantization uncertainty bounds for Spark's CyberPower UPS (`ups.load * 10 W`), locks all M2 repeated-trial / cache-OFF / watchdog-safe idle preconditions, and strictly holds M3 (Pure-Omega VFIO) on incident `L1340` (`GSP unload step=53 rc=-11`).

## Verdict & Hardware Scope

- **GPU Silicon Verdict:** `NOT_RUN` (Milestone 1 is CPU-only + network image pulls on DGX Spark AArch64; zero GPU opened, `0` `nvidia`/`vfio` kernel modules loaded, zero reboots; `XID_DELTA=0` / no driver loaded).
- **Host Build & Audit Verdict:** `HOST_VERIFIED` (`PASS` on Spark AArch64 CPU-only build, unit self-tests, loopback SSE E2E, and live sensor audit).
- **Hardware Scope:**
  - `host_cpu_spark_a64=HOST_VERIFIED`
  - `physical_gb10_gpu=NOT_RUN` (M2 conditional on operator sign-off; M3 HELD on `L1340`)
  - `physical_intel_gpu=NOT_RUN`
  - `physical_amd_gpu=NOT_RUN`

## Sensor Accuracy Validation (Read-Only on Spark, 2026-12-17)

Executed via Pure Seeded OM-2 `energy_sense` (`driver_contact=NONE`, `gb10_lock_held=0`) against live `~/yardsticks/sensors/2026-12-17.csv` and `upsc spark`:
- **UPS model:** CyberPower `CP1500PFCLCDa`, NUT `usbhid-ups` `2.8.1`, `ups.realpower.nominal: 1000`, `ups.status: OL`, `input.voltage: 121.0`, `output.voltage: 121.0`.
- **Confirmed gap:** `ups.realpower` is **not exposed**; `spark-sensors` logs `ups.load * 10 W`.
- **Live cadence & grid audit (`11,386` rows):** `dt_min_ms=2000`, `dt_mean_ms=2048`, `dt_max_ms=4000`, `gaps_gt5s=0`, `non_10w_rows=0`, `zero_wall_rows=0`, `nonmono=0`, `wall_min_W=150.000`, `wall_max_W=200.000`, `SENSOR_AUDIT_VERDICT=PASS`.
- **Systematic uncertainty enforced in `energy_reduce.om`:** Centered rounding `+/-5 W` and conservative full-bin `+/-10 W` on gross wall energy (doubled to `+/-10 W` and `+/-20 W` on incremental subtraction). Self-test `T3_QUANT_BIAS_INVARIANCE` verifies relative systematic bounds remain invariant between `10 s` and `100 s` runs (`2.5%` / `5.0%` at `200 W`).
- **GPU board sensor (`nvidia-smi`):** Explicitly tagged `BOARD_LEVEL_UNSPECIFIED_TOLERANCE` (0.01 W display resolution != calibrated accuracy); `NOT_AVAILABLE` when `nvidia.ko` is absent.

## Pure Seeded OM-2 Harness Verification

All four `.om` units compiled cleanly on DGX Spark AArch64 (`~/.local/bin/omc`, SHA-256 `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`) and passed `omega-inspector scan --strict` (`rc=0`, `0` hazards: `zeon_retry_trap=0`, `eager_bounds=0`, `call_cycles=0`):

| Binary | Size (B) | SHA-256 (Spark AArch64) | Checks Passed |
| --- | ---: | --- | --- |
| `energy_reduce` | 43,240 | `8c2dbbd285eb7f028f2e3f2b8f114db4701f653f925e442dae64e201f4b6a42b` | `SELFTEST PASS 8/8` (incl. `T3_QUANT_BIAS_INVARIANCE`, `T4_INCREMENTAL_PROPAGATION`, `T5..T8` negative controls) + real `2026-11-23.csv` E2E PASS + CLI negative controls rejected (`rc=1`) |
| `energy_sense` | 16,184 | `ee62e0e3dc177fb10785d2296a0e67e3fad08623eb7c1ac57afface4e17a1aa6` | Live `2026-12-17.csv` `11,386`-row audit `PASS` + watchdog-safe 60 s idle baseline extraction (`gb10_lock_held=0`) |
| `energy_bench` | 24,164 | `9843b9c49d81c43caa37d5910d5c699ba66bdb3cabeee94bfeb89b5f31ff9595` | `BENCH_SELFTEST PASS 6/6` + live TCP loopback SSE positive (`grounded_ok=1, cache_off_ok=1`) + ungrounded negative (`grounded_ok=0`) + cache-OFF TTFT-collapse negative (`cache_off_ok=0`) |
| `test_loopback` | 4,972 | `1fe4a9deb1b914931f209244c1922149e32298f969e84c873d2b334745fc19c7` | 3 live loopback SSE scenarios (`18871`, `18872`, `18873`) |

## Pinned M2 Artifacts Staged (CPU-Only / Network-Only)

- **Fresh `q36-serve` (`nvidia.ko` target, `omega-mv` `main` `efc56079b`):**
  - `q36-serve` (`1,074,320` B): `73ba88fa7197872128f061aa3c566680d866c71995e77872ab0cbc21a1f7ad12`
  - `q36-decode` (`1,029,640` B): `46d3c97530ba71bd113e6bb5fa495bca2f1509d0a0356bb34b762d0ff73e7306`
- **Model checkpoint (`~/models/qwen3.6-35b-a3b-fp8-95a723d0`):**
  - `config.json`: `570ef7ea45a7e1d3de2b1d3c70c4ac3562d0e768acdc195778cb4f4d95025845`
  - `model.safetensors.index.json`: `6f176f344e41d35b17af12904e33401da5ebff3b49fccb8bfa0185bc2d50f9d6`
- **Prompt corpus (`~/archive/qwen-side-by-side-20261123/`):**
  - `prompt1.txt`: `24e9bfb3d29a9d5014993f49c53683356083223c7930106b7d015d3e3628739f`
  - `prompt2.txt`: `7655b73d9698488c4fa45a5ec6e062c1f933ba4c59db6309e234553c3b5f4e2f`
  - `prompt-ground-truth.json`: `613ca0e128e0fcff3903a821c858da77ae2319060186b1a7b5cbf899f373b06d`
- **Pinned container digests (`docker_image_pins.log`):**
  - vLLM: `vllm/vllm-openai@sha256:4a2f33a884222f7049b983263ad9976f89452bb81affecf5b67d89ad35c1bc31`
  - SGLang: `lmsysorg/sglang@sha256:f832b5c39559c9caa900b22ad37c76fcce66470676855c42052102c537812f1f`

## Sealed Artifacts

- `sensor_audit.log`
- `m1_verification.log`
- `omega_inspector_strict.log`
- `m1_build_hashes.log`
- `docker_image_pins.log`
- `SHA256SUMS.txt` (verified from repository root via `shasum -a 256 -c docs/evidence/spark-gb10-energy-h2h-m1-20261217/SHA256SUMS.txt`)
