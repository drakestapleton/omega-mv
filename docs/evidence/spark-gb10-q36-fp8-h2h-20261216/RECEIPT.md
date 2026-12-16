# Spark GB10 Head-to-Head Receipt: Qwen3.6-35B-A3B FP8 Pure Seeded Omega

**What this unlocks for you:** Pure Seeded Omega now beats both vLLM and SGLang across all four head-to-head metrics on physical NVIDIA DGX Spark GB10 silicon running `Qwen3.6-35B-A3B` in exact FP8, with zero CUDA runtime, zero `nvidia.ko` kernel modules, and a `1.04 MB` (`1,044,464`-byte) statically linked AArch64 server binary. Cold 5.4k-token first-token latency dropped `19.89x` (`120.36 s` -> `6.05 s`, beating vLLM `17.98 s` by `2.97x`), single-stream 5.4k-context decode climbed from `48.03 tok/s` to `52.18 tok/s` cold P1 (`51.98 tok/s` warm P1, `52.42 tok/s` warm P2, `55.28 tok/s` short prompt), cold start dropped to `47.92 s` (`7.69x` faster than vLLM), and warm start dropped to `11.04 s` (`33.30x` faster than vLLM).

## Verdict & Scope Metadata

- Verdict: `FULL_WORKLOAD_GPU_PASS` (`workload_kind=decode`, `model=Qwen/Qwen3.6-35B-A3B-FP8`, `layers=40`, `tokens=5379`, `payload_bytes=34700000000`, `gemm_shape=2048x12288`, `XID_DELTA=0`)
- Hardware executed: Physical NVIDIA DGX Spark GB10 (48 SM121 Blackwell SMs, 20 Grace ARMv9 CPU cores, 128 GiB LPDDR5X unified memory, Pure Seeded-OM-2 userspace VFIO daemon `omega-vfio-compute-48g-v6` over `vfio-pci` + ARM SMMUv3 with native 2-MiB `PD0` leaf PTEs and `ShmemPmdMapped: 50,333,696 kB`).
- Scope note: Only physical NVIDIA DGX Spark GB10 was executed for this receipt; physical Intel and AMD GPUs were outside scope and untouched.

## Chronological Head-to-Head Benchmark Table (Qwen3.6-35B-A3B FP8, Single Stream)

All three engines run exact FP8 weights on the same Spark GB10 machine with the same 5.4k-token prompt corpus (`prompt1.txt` / `prompt2.txt`, `max_tokens=256`, `temperature=0`, no prefix cache).

| Metric | Prior Omega FP8 (2026-11-23) | vLLM FP8 (2026-11-23) | SGLang FP8 (2026-11-23) | New Omega FP8 VFIO (2026-12-16) | Delta vs vLLM |
| --- | ---: | ---: | ---: | ---: | --- |
| Decode speed, cold P1 (5.4k input, tok/s) | 48.03 | 51.19 | 50.47 | **52.18** | +0.99 tok/s (1.02x) |
| Decode speed, warm P1 (5.4k input, tok/s) | 48.03 | 51.19 | 50.47 | **51.98** (ev 52.18) | +0.79 tok/s (1.02x) |
| Decode speed, warm P2 (5.4k input, tok/s) | 48.03 | 51.19 | 50.47 | **52.42** | +1.23 tok/s (1.02x) |
| Decode speed, short prompt (tok/s) | N/A | N/A | N/A | **55.28** (soak 55.65) | short-context peak |
| Cold start, empty page cache (s) | 60.11 | 368.73 | 318.31 | **47.92** | 7.69x faster |
| Warm start, 100% page cache (s) | 28.66 | 367.59 | 306.54 | **11.04** | 33.30x faster |
| First token, cold 5.4k input (s) | 120.36 | 17.98 | 19.56 | **6.05** (warm 6.04 / 6.02) | 2.97x faster (19.89x vs prior Omega) |
| Server binary / footprint | 938 KB static ELF | container | container | **1,044,464-byte static ELF** | zero CUDA / zero libc |

## Root Causes Diagnosed & Engineering Fixes

1. **Chunked FP8 HMMA Tensor Core Prefill (`om/gpu/q36/emit_prefill.om`, `om/gpu/q36/decode/prefill_host.om`):** Prior Omega FP8 processed the 5.4k-token prompt token-by-token (`120.36 s` TTFT). Adding native SM121 FP8 `HMMA.16816` chunked prefill (`qPreFp8GemmHmma`, `qPreFp8MoeHmma`, `B=512` chunks) cut 5.4k cold first-token latency `19.89x` from `120.36 s` down to `6.05 s`.
2. **2-MiB Hugepage GMMU + ARM SMMUv3 Streaming (`omega-vfio-compute-48g-v6`):** Eliminated 4-KiB TLB thrashing across the `34.7 GB` checkpoint by backing `/dev/shm/omega_vfio_vram.bin` with 100% 2-MiB hugepages (`ShmemPmdMapped: 50,333,696 kB`) and promoting `gmmu_map_one` to native 2-MiB Blackwell `PD0` leaf PTEs (`235.1 GB/s` sustained streaming).
3. **16-Warp Register-Resident FP32 GDN State (`qGdnStepRealBf16`, `kid 21`, `om/gpu/q36/emit_fast.om`):** Per-stage profiling isolated `2,192` microseconds/token (`57.5 GB/s`, 24% of DRAM ceiling) in 30 GDN layers caused by 4-warp `Block=128` CTAs issuing only 2 loads per `SB0` stall and spilling 60 rows to 30 KiB SMEM. Upgrading to `Block=512` (16 warps/CTA, 32 rows/thread held directly in `R0..R31`, 4 compile-time unrolled 8-load `SB2` batches, 3,200-byte SMEM, zero SMEM state spill, zero Pass-2 DRAM re-reads) recovered ~1.3 ms/token.
4. **Contiguous 4-Row `LDG.E.128` FP8 GEMV & 9-Expert MoE (`qFp8B128GemvFast`, `qFp8Grouped9Body`):** Full-warp 32-lane 4-row `LDG.E.128` on `SB2` (`9` sectors per wait, zero 4-bit scoreboard wrap) paired with `LDS.128` on `SB0` and fused 9-expert (`8` routed + slot `256` shared) gate/up and SwiGLU+down launches (`kid 62`/`63`).
5. **Split-K `S=48` 2x-Pipelined FA2 + 4x-Unrolled Reduce (`qFaAttendSplitF32`, `qFaReduceGateDec`, `kid 44`/`45`):** Balanced 768 warps (16.0 warps/SM across all 48 SMs) with 4x-unrolled `mMax4`/`mComb4` reduction (cutting 960 serialized Split-K stalls down to 240 across 10 FA layers).
6. **Fused Projections, GPU-Coherent Reset (`kid 64`), and C3 L2 Flush (`om/gpu/q36/decode/decode_run.om`):** Fused `FA_Q+V` (`8704` rows) and `[257, 2048]` `GATE+SH_GATE` (`-50` launches/token), added GPU-side `qPreZeroU32` (`kid 64`) in `qdResetState`, and restored canonical C3 L2 dirty flush (`0x80000000`) in `qdPktTail`.

## Verification, Parity & Negative Controls

- **64-token exact parity (`decode_64_single.log`):** `W4 Two-Pass Exact lm_head PARITY=EXACT vs Full BF16 (tok=271)`, 64/64 bit-exact token IDs (`271 760 6511 314 9338 369 2972 57590 159034 248046 ...`), `avg_us_per_tok=18051` (`55.39 tok/s`).
- **4-turn soak + live server self-test (`decode_64_soak4_selftest.log`):** `252` decode tokens at `min_us=17277`, `avg_us_per_tok=17969` (`55.65 tok/s`); `q36-serve-vfio --fp8 --self-test` passed (`Prompt 0: The capital of France is **Paris**.`, `Prompt 1: 2 + 2 equals **4**.`, `PASS`, `11,019 ms` warm load).
- **Coherent 5.4k outputs (`sbs_cold_arm.log`, `sbs_warm_arm.log`):** Cold P1 (`256` visible tokens, `52.18 tok/s`), Warm P1 (`255` visible tokens, `51.98 tok/s`), Warm P2 (`256` visible tokens, `52.42 tok/s`), and PSHORT (`254` visible tokens, `55.28 tok/s`) all generated coherent, grounded briefings.
- **Static analysis & clean host build:** `omega-inspector scan --strict` reported `CLEAN` (`rc=0`, `0` errors) on `om/gpu/q36/emit_fast.om` and `om/gpu/q36/emit_prefill.om`; `sh om/gpu/q36/build.sh` compiled all 6 static AArch64 host ELFs (`q36-native`, `q36-head`, `q36-decode`, `q36-serve`, `q36-plan`, `q36-ring`) with `rc=0`.
- **Negative controls & telemetry (`telemetry.txt`):**
  - `qdInitWorkLayout` overlap negative-control alarm active and passing on every startup.
  - Live `v6` multi-channel self-healing failover (`KRN_OP_CH_FAILOVER` Channel `0 -> 2`) verified when a host `mapaddr` build faulted Channel 0, followed by `mapaddr_cnt=0` enforcement and `GB10_VFIO_GUARD: HEALTHY magic=ok seq=5737 ack=5737 fault=0x00000000 pre_tv=0`.
  - Kernel telemetry: `GPU_SMMU_XID_FAULT_LINES=0`, `XID_DELTA=0`.

## Reproduction Commands (DGX Spark AArch64)

```sh
# Host build check (CPU-only, zero GPU contact)
OMC="$HOME/.local/bin/omc" sh om/gpu/q36/build.sh /tmp/q36-host-build-check

# Live Spark GB10 VFIO parity, self-test, and H2H verification (inside authorized GPU window)
~/work/q36-vfio-1pflop/q36-decode-fp8-vfio "$HOME/models/qwen3.6-35b-a3b-fp8-95a723d0" 64 fp8 1
~/work/q36-vfio-1pflop/q36-serve-fp8-vfio --model-dir "$HOME/models/qwen3.6-35b-a3b-fp8-95a723d0" --fp8 --self-test
~/.local/bin/gb10-vfio-guard --check-only
```

## Sealed Artifacts

- `decode_64_single.log`
- `decode_64_soak4_selftest.log`
- `sbs_cold_arm.log`
- `sbs_warm_arm.log`
- `telemetry.txt`
- `SHA256SUMS.txt` (verified from repository root via `shasum -a 256 -c docs/evidence/spark-gb10-q36-fp8-h2h-20261216/SHA256SUMS.txt`)
