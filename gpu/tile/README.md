<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Pure-Omega Physics-Driven, Proof-Carrying Tile Compiler (`gpu/tile/`)

**What this unlocks:** Instead of artificial node/register caps or multi-second black-box GPU JITs, `gpu/tile/` synthesizes schedules against information-theoretic Shannon bit-entropy (`385,024 B` packed for `4,096` 2-expert `K=16` MXFP4 MoE tiles) and live-calibrated hardware Roofline cycle floors, proves zero spills statically in `O(nodes)` with tamper-evident 96-byte `OM3C01` certificates, emits 4,368-state `0-ULP` exhaustively proved kernels across five native backends (SPIR-V 1.2, Intel Xe2/Xe3/Xe3P 128-bit EU ISA, NVIDIA Blackwell SM121 SASS, NVIDIA Hopper SM90 SASS with an in-process H200 SXM measurement of `105.458 tok/s`, and 128-bit AArch64 NEON SIMD at `28.4x` speedup on DGX Spark Grace / `10.69x` on Apple Silicon), and fails closed (`exit 74`) on any speed, byte, or spill regression.

Built in pure seeded OM-2 compiled by pinned `seed/out/omc` (zero C, zero LLVM, zero CUDA, zero Python scaffolding).

## Q36 on Blackwell

The Q36 decoder and server use [Tile IR](q36_ir.om) for 27 SM121 packet slots. The first twelve cover dense projection, RMS normalization, conversion and embedding. [T3](../../docs/evidence/q36-tile-t3-20261217/README.md) adds fifteen slots for gated delta recurrence, rotary position encoding, KV-cache writes and attention in FP8 decode and prefill. The stages reuse Q36 instruction builders. Q36 slots have a separate ID space from the portable `tilec` catalog. Expert routing, grouped projections, the shortlist and optional packed-state and integer-cache variants retain their previous paths.

The standard Q36 builder runs the [SM121 address checker](sm121_addresses.om) across all 65 registered kernels before compiling the decoder or server. From the repository root, run the resulting `q36-tile-manifest` on the host to inspect kernel hashes or add `--ir` for graph hashes and launch contracts. See [T0 and T1](../../docs/evidence/q36-tile-t01-20261217/README.md) for the original failures and [T2](../../docs/evidence/q36-tile-t2-20261217/README.md) for scope and replay.

The [T3 device comparison](../../docs/evidence/q36-tile-t3-replay-20261217/README.md) preserved both frozen execution paths and their different answers at 511 tokens. The [host checks](../../docs/evidence/q36-tile-t3-replay-20261217/REPLAY.md) rebuild the instruments and replay the state certificate.

## Architecture (Zero Caps + First-Principles Synthesis + 5 Backends)

| Unit | Role |
| --- | --- |
| `gpu/tile/sha256_dyn.om` | Unbounded FIPS 180-4 SHA-256 over dynamic `enlarge` buffer (`0 B` static BSS vs `16 MiB` legacy `sha256.om`). |
| `gpu/tile/chip_cache.om` | 1-read `OMCH01` binary chip loader (`0 mmap`/`0 mremap` from `seed/ng/target/chips.tsv`) + content-addressed proof-gated `OMEM` realization cache (`1-bit` disk tamper fail-closed `rc=61`). |
| `gpu/tile/ir.om` | Four composable Tile IR primitives (`BIT_UNPACK`, `SYSTOLIC_MMA`, `ORDERED_REDUCE`, `PERSISTENT_LOOP`), thirty IR operations (`TI_OP_TOTAL_COUNT = 30`, ops `1..30`) with backend-specific support: core ops `1..8`, seven Hopper SM90 Qwen3.8-27B decode ops `9..15` (`fp8_gemv_k5120`, `fp8_gemv_k6144`, `fp8_gemv_k17408`, `fp8_gate_up_silu`, `bf16_gemv_k5120`, `addnorm_5120`, `attn256_part`), five TSNC ops `16..20`, `su3_sd5_score` (`21`), four OMG ops `22..25` (`omg_nvfp4_gemm_fwd/bwd`, `omg_adamw_step`, `omg_unpack_gemm`), and five block/FSDP2 ops `26..30` (`bf16_block_gemm`, `fp8_e4m3_block_gemm`, `fp8_e5m2_block_gemm`, `fp8_moe_grouped_gemm`, `fsdp2_fp8_cast`). Order-independent `SEMANTIC_ID` and unbounded DAG pools (`<= 64` nodes zero-`mmap` inline + single dynamic `enlarge` pool above `64`). |
| `gpu/tile/budget.om` | Unbounded `O(N_nodes)` weighted-interval peak & disjoint coloring verifier (`0` `64`-reg cap), physical cache-geometry L0I crystallization check from `chips.tsv`, OM-3 `ObserverMask=0x01` + domain checks, and 96-byte `OM3C01` cert codec (`rc=61` on tamper). |
| `gpu/tile/physics.om` | Shannon compulsory bit-entropy floor (`94 B/tile` = `385,024 B` packed `9 B/tile/expert` vs `704,512 B` legacy), live silicon clock calibration (`262,144` dependent adds via `monons`), Roofline cycle floor, Speed-of-Light basis points, and causality cheat guard. |
| `gpu/tile/synth.om` | Unbounded e-graph emitting `EGP3` proof certificates verified independently by `seed/ng/verify/egp3_checker.om`, plus exhaustive 4,368-state `0-ULP` proof (`16` `E2M1` + `4,096` `(E2M1, E8M0)` + `256` `FP8 E4M3`) proving `(binary32(q) & 0xffff) == 0` for all `q in 0..15`. |
| `gpu/tile/emit_spv.om` | Proof-gated SPIR-V 1.2 OpenCL backend for all 8 ops (`rmsnorm_mxfp4_moe` uses deterministic 4-step Newton-Raphson `invsqrt` with `0` `OpExtInst`), `10/10` validated by `spirv-val` (`v2025.4` & `v2026.4`) and `omega-verify-spv` (`hazard_mask=0`). |
| `gpu/tile/emit_xe.om` | Proof-gated native Intel Xe2/Xe3/Xe3P 128-bit EU ISA backend (`Op::DPAS=0x59` + `txAuditXeIsa` SWSB/GRF/L0I/EOT verifier killing zero-SWSB mutants `rc=72`). |
| `gpu/tile/emit_sm121.om` | Proof-gated native NVIDIA Blackwell SM121 128-bit SASS backend (`om/encoder/bw_enc_sm121.om`) emitting `mxfp4_moe_gemm` (`604` insts), `mxfp4_gemv`, `rope_f32` (`512 B` microkernel), and `rmsnorm_mxfp4_moe` + `HXP1` certificates (`monk_check` `4/4` `hazards=0`). |
| `gpu/tile/sm90_kern.om` and `gpu/tile/emit_sm90.om` | The Hopper backend emits seven SM90 kernels and checks register and shared memory budgets, explicit spills, scheduling fields and pending address reads. It allocates scratch space on demand for branch analysis. |
| `gpu/tile/emit_a64.om` | Proof-gated native 128-bit AArch64 NEON SIMD backend (`emit-a64`) outputting static Linux ELF64 (`EM_AARCH64=183`) and Apple Silicon Mach-O (`0xfeedfacf`) binaries with 2-register `TBL.16B + SHLL.4S #16` zero-branch decode, `CNTVCT_EL0` timing, and `taAuditA64Isa` (`FMLA` cheat blocker). |
| `gpu/tile/emit_wgsl.om` | Proof-gated Tile-to-WebGPU WGSL compute shader backend (`tsnc_mlp_decode`, `coop_vec_matvec`, `quant_int4_gemm`, `flash_attn_coop`, `tsnc_mlp_train_step`). |
| `gpu/tile/omg_strand.om` | Canonical `.omg` strand engine (`OMGS01 v1`) with CRC32C and SHA-256 `SEMANTIC_ID` verification and `--close-loop` round-trip into SM121 `HXP1`. |
| `gpu/tile/hole_synth.om`, `gpu/tile/gate_hole_synth.om` | Typed-hole 16-bit token micro-kernel synthesizer for AArch64 and Blackwell SM121 SASS (Milestone 2) and its host gate (`docs/evidence/tile-hole-synth-m2-20261217/`). |
| `gpu/tile/word_replay.om`, `gpu/tile/gate_word_replay.om` | Emitted-word semantic replay engine and zero-axiom Evidentia OMEV02 (`.evp`) emitter for AArch64 and SM121 SASS (Milestone 3) and its host gate (`docs/evidence/tile-word-replay-gb10-m3-20261217/`). |
| `gpu/tile/q36_manifest.om`, `gpu/tile/q36_router_ab.om` | Host-only `q36` registry manifest sink (`qdEmitAll` / `qdPreEmitKernels`) and standalone `kid 13` router wait-mask A/B check (`--gb10` required to open device). |
| `gpu/tile/check_gb10.om`, `gpu/tile/check_hole_gb10.om`, `gpu/tile/check_refine.om` | GB10 kernel check, typed-hole GB10 check, and refinement check utilities. |
| `gpu/tile/omc_unified_main.om`, `gpu/tile/build_omc_unified.sh` | Earlier Track 1A standalone unified `omc` + Tile wrapper; superseded for normal use by Rung-6 unified `seed/out/omc` (M5/M6). |
| `gpu/tile/run_gb10.om` | Static Zero-CUDA AArch64 ELF executor for 48-SM GB10 dispatch (`--host-only` offline check + physical `run`). |
| `gpu/tile/oracle.om` | Standalone `0-ULP` CPU reference oracle (`be721c85...`) + `1-ULP` negative control. |
| `gpu/tile/tilec.om` | Unified CLI (`check`, `emit-spv`, `emit-xe`, `emit-sm121`, `emit-sm90`, `emit-a64`, `bake-chips`, `verify-cert`, `matrix`, `selftest`) supporting `--chips <.tsv|.omch>`, `--out <file|->`, and `--memo <dir>`. |
| `gpu/tile/gate.om` | 3-lock verification gate including `256`-node no-caps DAG, `sm90=7/7` + `3/3` mutant kills, `EGP3` tamper kill, `4,368`-state proof, 8-attack OM-4 breaker, and strict Pareto `OMGN01 v2` speed+bytes+spill ratchet (`ratchet_fnv64=0xd5fec434e472e676`). |
| `gpu/tile/bench_h2h.om` | Cross-platform micro-benchmark + native Mach-O NEON verifier + fail-closed regression gate (`exit 74`). |
| `gpu/tile/bench_linux_exec.om` | Linux `fork+pipefds+execprog+waitpid` harness running 1-core + 4-worker NEON ELF64 and 20-run cold CLI H2H (`--test` fail-closed `exit 74`). |

## Supported operations

The resource check covers an IR schedule. Emission also requires an implemented backend operation. SPIR-V and Xe accept operations 1 through 8. SM121 accepts the two MXFP4 operations, RoPE, fused RMSNorm and SU3 SD5 scoring. AArch64 accepts only the two MXFP4 operations. WGSL accepts TSNC/cooperative-vector ops 16 through 20. Other requests on these backends return 72 before writing output or consulting the memo cache. The general TSNC decoder runs through the CPU and WGSL paths. Historical emission hashes alone do not demonstrate numerical equivalence.

The [SPIR-V emitter](emit_spv.om) checks `tiPortableOp` before building a recipe. The [AArch64 emitter](emit_a64.om) requires an MXFP4 lowering. To reproduce both refusals and a supported control on AArch64 Linux, run this host check from the repository root. It uses fresh output paths so previous artifacts cannot mask a failure.

```sh
(
  set -eu
  d=$(mktemp -d)
  (cd seed/out && sha256sum -c omc.sha256)
  { printf 'om2\n'; cat $(cat gpu/tile/compiler.units) gpu/tile/tilec.om; } |
    seed/out/omc > "$d/tilec"
  chmod +x "$d/tilec"
  "$d/tilec" selftest
  for backend in spv a64; do
    chip=spirv-vulkan
    if [ "$backend" = a64 ]; then chip=arm-linux-a64; fi
    for op in fp8_gemv_k5120 mxfp4_gemv; do
      path="$d/$backend-$op"
      rc=0
      "$d/tilec" "emit-$backend" --chips seed/ng/target/chips.tsv \
        --chip "$chip" --op "$op" --out "$path.bin" --cert "$path.cert" || rc=$?
      if [ "$op" = fp8_gemv_k5120 ]; then
        test "$rc" -eq 72
        test ! -e "$path.bin"
        test ! -e "$path.cert"
      else
        test "$rc" -eq 0
        test -s "$path.bin"
        test -s "$path.cert"
      fi
      echo "Host emission checked: $backend $op rc=$rc"
    done
  done
)
```

This tests host emission and refusal only. Hardware execution and numerical parity require separate checks.

## Unified `omc` Integration (Rung-6 M5/M6)

Unified `seed/out/omc` (`docs/evidence/omc-uni-m5-20261218/RECEIPT.md`, `docs/evidence/omc-uni-m6-20261218/RECEIPT.md`) embeds these backends directly with zero external subprocesses:
- **M5 standalone target compilation:** `target sm121`, `target sm90`, `target intel-xe`, `target spirv` (Tile IR and scalar `OSC1IR`), `target wgsl`, `target tile-a64`, `target gfx942` (via `gpu/amd/gfx942/hsaco_lib.om`), and canonical `OMGS01` strands (`--close-loop`).
- **M6 single-file mixed host+GPU compilation:** embed `kernel <name> target <gpu> [chip <id>] ... end` blocks directly inside a single Pure OM-2 host program and expose read-only `<name>_len`, `<name>_cert_len`, `<name>_hxp_len`, and `<name>_sha256` bindings.

### Host checks for NVIDIA tile kernels

[Compile a Tile kernel using the packaged omgc](../../README.md#compile-a-gpu-kernel-with-omgc) or [rebuild the unified compiler](OMGC.md#build-and-try-it).

The unified gate replays the encoded SM121 normalization instructions on four 16-lane inputs and compares each result with an independent double-precision reference (epsilon 1e-6, absolute tolerance 1e-5). The emitter checks the encoded stall count against its six-cycle ALU schedule before exposing SASS or HXP output.

The SM90 audit tracks both halves of a global pointer and the general register of a shared address. It propagates outstanding reads through direct branches, both paths of predicated branches, loop backedges and direct calls. Returns conservatively join every call continuation. An invalid target or unfinished fixed point fails the audit. The gate includes skipped waits, loop-carried hazards, calls and returns, plus positive controls with matching waits. The checks model ordered loads and grouped barriers in these seven kernels. Uniform registers have a separate register file. The audit covers general register lifetimes and does not prove uniform address safety, dynamic targets, reconvergence or device timing.

## Build & Verify

```bash
# Linux AArch64 (DGX Spark / seed/out/omc)
cat si/directives/om2.om $(cat gpu/tile/compiler.units) gpu/tile/tilec.om | seed/out/omc > /tmp/tilec
cat si/directives/om2.om $(cat gpu/tile/compiler.units) seed/ng/verify/egp3_checker.om gpu/tile/gate.om | seed/out/omc > /tmp/tile_gate
chmod +x /tmp/tilec /tmp/tile_gate
/tmp/tilec selftest
/tmp/tile_gate

# Apple Silicon macOS (~/.local/bin/omc)
{ printf 'target a64macos\nom2\n'; cat $(cat gpu/tile/compiler.units) gpu/tile/tilec.om; } | ~/.local/bin/omc > /tmp/tilec
chmod +x /tmp/tilec && codesign -s - -f /tmp/tilec
/tmp/tilec selftest
```

## Fail-Closed Exit Codes

| Exit Code | Meaning |
| --- | --- |
| `0` | Verification checks, zero-spill proof, and parity checks passed. |
| `61` | Tamper or structural proof failure (`OM3C01`, `OMEM`, or `EGP3`). |
| `72` | Physical budget, contract, or ISA audit refusal (spill, SMEM, L2, L0I, SWSB, or `FMLA` contract). |
| `73` | `chips.tsv` / `OMCH01` missing or malformed. |
| `74` | Strict Pareto `OMGN01 v2` speed, memory-byte, or causality regression killed. |
| `75` | OM-3 unit-domain overflow (`dom_units > 1`). |
| `76` | OM-3 `ObserverMask` violation (`obs_mask != 0x01`). |

## Honest Hardware Scope

- **NVIDIA H200 SXM (`sm_90`)** recorded `KTEST=47/47`, `XID_DELTA=0`, `EXACT` and `EXACT_256`. The historical c24 run measured Omega in process at `105.458 tok/s` and the vLLM and SGLang HTTP clients at `102.475 tok/s` and `102.019 tok/s`. The timing boundaries differ. These rates cannot establish a winner. See `docs/evidence/do-h2h-h200-tile-sm90-20261216/RECEIPT.md`.
- Verified on host & CPU NEON SIMD across Apple Silicon (`a64macos`), DGX Spark Grace ARMv9 (`a64linux`), and `qemu-x86_64` static ELF (`x86linux`), with full evidence archived in `docs/evidence/tile-physics-synth-20261216/RECEIPT.md` and `docs/evidence/do-h2h-h200-tile-sm90-20261216/RECEIPT.md`.
- Physical Intel GPU execution: `NOT_RUN`.
- Physical AMD GPU execution: `NOT_RUN`.
- The [GB10 receipt](../../docs/evidence/q36-fp8-tile-20261217/RECEIPT.md) records execution of all five SM121 kernels at `74b4b4aff` with the native NVIDIA kernel driver. The numerical test rejects an underscheduled image before opening the GPU. The host and device checks have separate commands and scopes. The earlier offline-only result remains tied to its original revision.
