# Spark GB10 Energy-v2 Receipt: Qwen3.6-35B-A3B FP8 Multi-Arm Head-to-Head (2026-12-22)

**What this unlocks for you:** Launching `Qwen3.6-35B-A3B-FP8` from cold disk to the first verified long-context answer on NVIDIA DGX Spark GB10 takes **5,956.7 J** (`33.9 s`) with Pure Seeded Omega v2 (`B=4096`), cutting cold-start wall energy **12.3x vs vLLM** (`73,248.3 J` cold median; `70,479.9 J` on steady-median trial `t1`) and **8.9x vs SGLang** (`52,822.5 J` cold median; `52,493.2 J` on steady-median trial `t3`). Against Omega v1 (`B=1024`), Omega v2 cuts steady wall energy per answer by **35.2%** (`2,550.652 -> 1,653.541 J/ans`, `1.542x`, `CANDIDATE_SAVES_ENERGY_FULLBIN`), cuts GPU board energy per answer by **33.2%** (`547.991 -> 366.207 J/ans` median across trials), and cuts cold-start energy by **48.8%** (`11,636.240 -> 5,956.688 J`).

**Honest steady-state tradeoff:** On the 9.5K-token prefill-heavy steady batch (10 consecutive exact-answer prompts with prefix caching disabled), SGLang (`337.068 J/ans`, `16.9 s`) and vLLM (`424.836 J/ans`, `20.7 s`) still used **3.9x to 4.9x less** steady-state energy per answer than Omega v2 (`1,653.541 J/ans`, `68.8 s`), because Omega v2 prefill currently unpacks FP8 weights in software instead of issuing native Blackwell FP8 Tensor Core instructions.

---

## Hardware, Scope & Measurement Provenance

- **Host & silicon:** NVIDIA DGX Spark (Grace ARMv9 CPU + Blackwell GB10 GPU, 48 SM121 SMs, unified 128 GiB host memory), exclusive FIFO `spark-window` (`win_verdict=quiet machine` on all 12/12 trials).
- **Workload scope:** `workload_scope=FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer`, `model=Qwen3.6-35B-A3B-FP8`, `payload_bytes=37463662160` (34.89 GiB safetensors weights), `context_len=131072`, `max_tokens=256`, `mode=long` (~9.3K to 9.6K prompt tokens per request, 10 steady exact-answer requests + 1 cold request + 1 uncached probe per trial).
- **Pinned inputs:**
  - `model_sha256` (`config.json`): `570ef7ea45a7e1d3de2b1d3c70c4ac3562d0e768acdc195778cb4f4d95025845`
  - `corpus_hash` (`mode=long`): `65062913812c579e`
  - `omega` v1 `q36-serve` binary: `1,216,344` bytes, SHA-256 `5235702a20fd4d8a289030ba5f847e0886d33ca62df1e3317f06715f18dc741b`
  - `omega-v2` (`B=4096` prefill, landed in `42810584d`) `q36-serve` binary: `1,230,820` bytes, SHA-256 `36813a83db6d5b4a048d151f30b7cfced82ccb84c4c9bd47631c6f6bd03d0165`
  - `vllm` container digest: `vllm/vllm-openai@sha256:4a2f33a884222f7049b983263ad9976f89452bb81affecf5b67d89ad35c1bc31` (`--no-enable-prefix-caching --language-model-only --max-model-len 131072 --max-num-seqs 1 --gpu-memory-utilization 0.50`)
  - `sglang` container digest: `lmsysorg/sglang@sha256:f832b5c39559c9caa900b22ad37c76fcce66470676855c42052102c537812f1f` (`--disable-radix-cache --disable-prefill-cuda-graph --context-length 131072 --max-running-requests 1 --mem-fraction-static 0.60`)
- **Power sensor honesty:** Wall power comes from the host UPS telemetry (`ups.load * 10 W`, 2 s cadence, 0 gaps > 5 s across all 12 trials): `source=UPS_LOAD_ESTIMATE`, `calibration=UNKNOWN`, `uncertainty=QUANTIZATION_ONLY` (centered +/-5 W and full-bin +/-10 W bands reported on every trial). GPU board telemetry reports `gpu_sensor_class=BOARD_LEVEL_UNSPECIFIED_TOLERANCE`.
- **Kernel XID telemetry:** `XID_DELTA=0` across all 12/12 trial windows verified against `journalctl -k` (`NVRM: Xid` count = `0` during every trial interval). Note: `meta.txt` records `xid_delta` from `spark-sensors` column 9 (`grep -c "NVRM" /var/log/kern.log`), which counts all `NVRM:` lines rather than Xids alone; the 1-line increments in `omega-v2/t1`, `sglang/t1,t3`, and `vllm/t1,t2` were benign `NVRM: nvCheckOkFailedNoLog: Out of memory [NV_ERR_NO_MEMORY]` allocation probe lines (`0` Xid faults).
- **Excluded earlier run:** Dec 17 M2 energy attempts failed reduction validation (`reduce.rc=1`) and are excluded.

---

## Complete 12-Trial Progression (All 4 Arms x 3 Trials)

All 12 trials passed `VERDICT=VALID`, `grounded_ok=10/10`, `cache_off_ok=10/10`, `out_tokens=157`, `gaps_gt5s=0`, and `win_verdict=quiet machine`. Every `trial.red` in this directory was independently re-verified bit-for-bit against the 2026-12-22 sensor log using `bench/energy_h2h/energy_reduce.om` compiled from `main`.

| Arm | Trial | Load (s) | Cold-to-Ans1 (s) | Cold Wall (J) | Steady Batch (s) | Steady Gross (J/ans) | Steady Full-Bin +/-10W (J/ans) | Steady Incr (J/ans) | GPU Board (J/ans) | Kernel Xids | Verdict |
| --- | --- | ---: | ---: | ---: | ---: | ---: | --- | ---: | ---: | ---: | --- |
| `omega` (v1) | `t1` | 59 | 69.848 | 12,403.400 | 106.615 | 2,635.559 | `[2528.944, 2742.174]` | 708.492 | 547.991 | 0 | `VALID` |
| `omega` (v1) | `t2` | 56 | 66.803 | 11,636.240 | 106.273 | **2,550.652** | `[2444.379, 2656.925]` | 756.413 | 547.953 | 0 | `VALID` |
| `omega` (v1) | `t3` | 50 | 60.799 | 10,017.840 | 106.803 | 2,550.392 | `[2443.589, 2657.195]` | 711.159 | 554.160 | 0 | `VALID` |
| `omega-v2` (`B=4096`) | `t1` | 27 | 34.020 | 6,762.490 | 69.569 | 1,819.024 | `[1749.455, 1888.593]` | 639.830 | 374.370 | 0 | `VALID` |
| `omega-v2` (`B=4096`) | `t2` | 27 | 33.909 | **5,956.688** | 68.570 | **1,653.541** | `[1584.971, 1722.111]` | 464.427 | 364.063 | 0 | `VALID` |
| `omega-v2` (`B=4096`) | `t3` | 26 | 32.914 | 5,779.896 | 68.813 | 1,531.904 | `[1463.091, 1600.717]` | 357.500 | 366.207 | 0 | `VALID` |
| `sglang` | `t1` | 285 | 289.245 | **52,822.520** | 16.678 | 316.882 | `[300.204, 333.560]` | 36.414 | 99.647 | 0 | `VALID` |
| `sglang` | `t2` | 283 | 287.223 | 56,546.284 | 17.328 | 480.490 | `[463.162, 497.818]` | 176.530 | 100.757 | 0 | `VALID` |
| `sglang` | `t3` | 282 | 286.502 | 52,493.220 | 16.889 | **337.068** | `[320.179, 353.957]` | 48.126 | 100.335 | 0 | `VALID` |
| `vllm` | `t1` | 361 | 380.771 | 70,479.940 | 20.566 | **424.836** | `[404.270, 445.402]` | 47.280 | 113.140 | 0 | `VALID` |
| `vllm` | `t2` | 370 | 389.690 | 78,308.960 | 20.685 | 413.700 | `[393.015, 434.385]` | 57.229 | 139.600 | 0 | `VALID` |
| `vllm` | `t3` | 366 | 385.130 | **73,248.300** | 20.658 | 540.759 | `[520.101, 561.417]` | 190.864 | 123.701 | 0 | `VALID` |

*Bold cells mark each arm's median steady-state gross energy per answer (and per-metric cold-start median where different from the steady-median trial).*

---

## Multi-Arm Pairwise Comparisons (Post-`67b2eabd8` Fixed Comparator)

Generated directly from `manifests/*.man` using `bench/energy_h2h/energy_compare.om` (with the `67b2eabd8` `sort_arm` median fix applied). Comparator percentages truncate to 0.1% integer precision (`(2550.652 - 1653.541) / 2550.652 = 35.172%`, printed as `35.1%` by `energy_compare` and rounded to `35.2%` in prose).

| Comparison File | Baseline | Candidate | Base Med (J/ans) | Cand Med (J/ans) | Delta (J/ans) | Ratio (Base/Cand) | Full-Bin Ratio Band | Steady Verdict |
| --- | --- | --- | ---: | ---: | ---: | ---: | --- | --- |
| [`compare_omega_vs_omega_v2.txt`](compare/compare_omega_vs_omega_v2.txt) | `omega` | `omega-v2` | 2,550.652 | 1,653.541 | +897.111 (35.1%) | **1.542x** | `[1.419x, 1.676x]` | `CANDIDATE_SAVES_ENERGY_FULLBIN` |
| [`compare_omega_v2_vs_sglang.txt`](compare/compare_omega_v2_vs_sglang.txt) | `sglang` | `omega-v2` | 337.068 | 1,653.541 | -1,316.473 (-390.5%) | 0.203x | `[0.185x, 0.223x]` | `BASELINE_SAVES_ENERGY_FULLBIN` |
| [`compare_omega_v2_vs_vllm.txt`](compare/compare_omega_v2_vs_vllm.txt) | `vllm` | `omega-v2` | 424.836 | 1,653.541 | -1,228.705 (-289.2%) | 0.256x | `[0.234x, 0.281x]` | `BASELINE_SAVES_ENERGY_FULLBIN` |
| [`compare_omega_vs_sglang.txt`](compare/compare_omega_vs_sglang.txt) | `sglang` | `omega` | 337.068 | 2,550.652 | -2,213.584 (-656.7%) | 0.132x | `[0.120x, 0.144x]` | `BASELINE_SAVES_ENERGY_FULLBIN` |
| [`compare_omega_vs_vllm.txt`](compare/compare_omega_vs_vllm.txt) | `vllm` | `omega` | 424.836 | 2,550.652 | -2,125.816 (-500.3%) | 0.166x | `[0.152x, 0.182x]` | `BASELINE_SAVES_ENERGY_FULLBIN` |
| [`compare_sglang_vs_vllm.txt`](compare/compare_sglang_vs_vllm.txt) | `vllm` | `sglang` | 424.836 | 337.068 | +87.768 (20.6%) | 1.260x | `[1.142x, 1.391x]` | `INCONCLUSIVE_OVERLAP` |

---

## Verification, Formal Proofs (Evidentia OMEV02) & Negative Controls

Full output captured in [`verify_log.txt`](verify_log.txt) (`ENERGY_H2H_VERIFY PASS`, 6/6 stages):

1. **Static scan & Pure-OM-2 compile (`seed/out/omc`):** 8/8 binaries compiled cleanly (`energy_reduce`, `energy_sense`, `energy_bench`, `energy_suite`, `energy_compare`, `test_loopback`, `test_suite_mock`, `test_trial`).
2. **Unit self-tests:** `energy_reduce` 8/8, `energy_bench` 6/6, `energy_suite` 8/8, `energy_compare` 11/11 (including `C11_SORT_MEDIAN_UNSORTED`).
3. **Hostile reducer/sensor regressions:** 18/18 hostile modes rejected (sensor gaps > 5 s, 0 W UPS rows, ungrounded answers, cache hits, truncated windows).
4. **Loopback SSE E2E:** PASS across close, chunked, wrong answer, HTTP 503, length truncation, bad usage, and cache-hit negative controls.
5. **Multi-arm comparator E2E:** PASS across full-bin win, overlap inconclusive, unsorted 3-trial medians, and mismatch/few-trial/truncated/inverted-band rejections.
6. **Evidentia OMEV02 zero-axiom proof replay (zero Lean proofs used):**
   - `bench/energy_h2h/quantization.evp`: `OMEV02_KERNEL_V2_PASS profile=1 decls=40 slab_merkle_root=969119bfa672d55440aeab494cb6ad84c61c6cf589da0f6642639655584c57f8 payload_sha256=281dc41bc5d3001ddddfb688cdc29e5975e18f2459e53f571fec669b2f36a198 axiom_mask=0 declared_axioms=NONE`
   - `bench/energy_h2h/savings_compare.evp`: `OMEV02_KERNEL_V2_PASS profile=1 decls=41 slab_merkle_root=575cb4ce3ac97a3a421ddc6b62a79111bbfd4add418e2414357445241f39c00d payload_sha256=ad8f582ad4c558512fc248f8643081b039564ddb3d58f59e421d67108dbb86b8 axiom_mask=0 declared_axioms=NONE`
   - **Negative control:** Flipping byte 40 of `savings.omev2` to `0xff` was rejected by `evidentia_kernel_v2 --verify-v2 --no-axioms`.

---

## Independent Reproduction Commands

From the repository root on AArch64 Linux (DGX Spark):

```sh
# 1. Verify every committed file checksum in this receipt bundle
sha256sum -c docs/evidence/spark-gb10-energy-v2-20261222/SHA256SUMS.txt

# 2. Run the full 6-stage energy_h2h verification suite (including Evidentia OMEV02 replay)
timeout 120 sh bench/energy_h2h/verify.sh seed/out/omc

# 3. Rebuild energy_compare from source and replay all 6 pairwise comparisons bit-for-bit
seed/out/omc < bench/energy_h2h/energy_compare.om > /tmp/energy_compare && chmod +x /tmp/energy_compare
/tmp/energy_compare \
  docs/evidence/spark-gb10-energy-v2-20261222/manifests/omega.man \
  docs/evidence/spark-gb10-energy-v2-20261222/manifests/omega-v2.man | \
  diff -u docs/evidence/spark-gb10-energy-v2-20261222/compare/compare_omega_vs_omega_v2.txt -
```
