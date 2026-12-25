<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Aienux Raspberry Pi 5 Dory 2.0 4B NVFP4 Stack (Milestone 1)

## What This Unlocks

Think of this package as a self-contained language model cartridge builder and player written entirely in Pure Seeded Omega (`seed/out/omc`). You take raw Dory 2.0 4B NVFP4 model shards and pack them into one verified binary cartridge (`OMD20001`), then run tokenization and 52-layer causal inference from a single `76 KB` AArch64 executable compiled directly from `.om` source.

The compute core (`common_math.om`, `sha256_bare.om`, `dory2_tok.om`, `dory2_gemv.om`, `dory2_model.om`) contains no host I/O words and emits `dit=0` (no ARMv8.4-A `DIT` instructions, keeping it compatible with Raspberry Pi 5 Cortex-A76 silicon). Only the thin storage and CLI adapters (`dory2_io_linux.om`, `dory2_cli.om`, `pack_*.om`) talk to the Linux host today, giving Milestones 2 through 5 a direct seam to swap in bare-metal Aienux UEFI storage and multi-core Cortex-A76 execution.

## Architecture Summary

| Component | Specification |
|---|---|
| Source units | 17 Pure Seeded OM-2 files (`6,727` lines total under `src/`) |
| Capsule format | `OMD20001` deterministic binary capsule: 4,096 B header, 54,272 B directory (848 tensor slots), 20.8 MB conditioning tables, `OMT20001` ByteLevel BPE tokenizer, aligned weights, FIPS 180-4 SHA-256 header and payload integrity digests |
| Model topology | Dory 2.0 4B causal LM: 52 layers (14 entry, 24 recurrent, 14 exit), `d_model=3072`, `d_inter=12288`, `vocab=131072`, configurable recurrent loop depth `k` in `1..4` with seam conditioning |
| Core kernels | Gated Delta Product (`GDP M=3`), NoPE Grouped-Query Attention (`24 Q / 8 KV / d=128`), ReLU2 MLP, and mixed-precision BF16 / MXFP8 / NVFP4 GEMV with 4-way FMA ILP |
| Target safety | Deterministic AArch64 ELF64 output, `dit=0` verified via `objdump -d`, `omega-inspector scan --strict` CLEAN on both composed units, no model weights committed to git |

## Files

| File | Role |
|---|---|
| `src/00_head.om` | Shared `om2` language header for composed units. |
| `src/common_decls.om` | Dory 2.0 model dimensions, `OMD20001` layout offsets, and LUT globals. |
| `src/common_math.om` | Bare-metal-ready math primitives, FP4/FP8/E8M0 LUT initialization, and 52-layer map (`dit=0`). |
| `src/sha256_decls.om` | FIPS 180-4 SHA-256 state globals. |
| `src/sha256_bare.om` | Bare-metal-ready FIPS 180-4 SHA-256 block compression and finalization. |
| `src/pack_decls.om` | Packer declarations for safetensors parsing, tokenizer packing, and `OMD20001` output. |
| `src/pack_st.om` | Dual-shard safetensors header parser and streaming reader. |
| `src/pack_tok.om` | `tokenizer.json` parser and `OMT20001` binary tokenizer emitter. |
| `src/pack_main.om` | Deterministic `OMD20001` capsule packer CLI (`dory2_pack`). |
| `src/dory2_tok_decls.om` | `OMT20001` ByteLevel BPE tokenizer declarations and merge hash-table globals. |
| `src/dory2_tok.om` | Bare-metal-ready `OMT20001` ByteLevel BPE encoder and decoder. |
| `src/dory2_state_decls.om` | Inference KV cache, recurrent state, activation, and scratch buffer globals. |
| `src/dory2_io_linux.om` | Linux host `mapnew`/`mapread` storage adapter and `OMD20001` SHA-256 verifier. |
| `src/dory2_gemv.om` | Bare-metal-ready BF16, MXFP8, and NVFP4 mixed-precision GEMV with 4-way FMA ILP. |
| `src/dory2_model.om` | Bare-metal-ready 52-layer Dory 2.0 forward pass, loop seam, and bounds guards (`k` in `1..4`). |
| `src/dory2_cli_decls.om` | Inference CLI string constants and argument/buffer declarations. |
| `src/dory2_cli.om` | Host inference CLI (`--verify-capsule`, `--test-tok`, `--verify-fast`, `--verify-golden`, `--check-invalid-loops`, `--one-tok-bench`, `--prompt`). |
| `build.sh` | Deterministic POSIX builder producing `dory2_pack` and `dory2_infer` via repo `seed/out/omc` (overrideable with `OMC=...`) with `omega-inspector --strict` and `dit=0` checks. |
| `test_dory2_pi5.sh` | Offline host verification suite: SPDX and hygiene checks, `omega-inspector --strict`, 2x deterministic build + `dit=0`, 15 negative controls and CLI safety guards, 5 Rule 24 mutants, plus optional `DORY2_CAPSULE` verification. |

## Build and Verify

Run the offline host verification suite (requires no model weight files):

```sh
sh aienux/pi5/dory2/test_dory2_pi5.sh
```

Build both `dory2_pack` and `dory2_infer` into a caller-specified directory (or omit the directory to emit into a fresh `mktemp` folder):

```sh
sh aienux/pi5/dory2/build.sh all /tmp/dory2-out
```

When a local `dory2-4b.omd2` capsule is available outside the repository, pass `DORY2_CAPSULE` to run tokenizer and fast golden parity verification (or capsule SHA-256 verification when no golden directory is present):

```sh
DORY2_CAPSULE=/path/to/dory2-4b.omd2 sh aienux/pi5/dory2/test_dory2_pi5.sh
```

## Verification Status

| Scope | Status | Evidence |
|---|---|---|
| `HOST_VERIFIED` (offline CI suite) | `PASS` | `sh aienux/pi5/dory2/test_dory2_pi5.sh` on AArch64 host (`seed/out/omc` SHA-256 `b6ae8265fecd11d68bdd55e318cb2cb8e11ed3c5ecb971c8f0698a6a4e93b163`): 17/17 SPDX and hygiene checks clean, 2/2 composed units `omega-inspector --strict CLEAN`, 2x bit-exact ELF64 outputs with `dit=0` (`dory2_pack`: `73,784` bytes, SHA-256 `16080cbe89243e1e90594ef6a112b491c022df72570a44984fd8000b47d97a10`; `dory2_infer`: `76,024` bytes, SHA-256 `c175bd1ceaf6b4c2918ddb2024865d54c0c3ca005b0e31a4df75a3c512d69adf`), 15/15 negative controls and CLI safety guards (`rc=1..9`, `INVALID_LOOPS_PASS k0_rc=1 k5_rc=1`), 5/5 Rule 24 mutants killed (`m1_magic`, `m2_ver`, `m3_hdr_sha`, `m4_loops`, `m5_argcnt`), `weights=NOT_RUN`. |
| `HOST_VERIFIED` (optional local capsule) | `PASS` | `DORY2_CAPSULE=<local-dory2-4b.omd2> sh aienux/pi5/dory2/test_dory2_pi5.sh`: `TOK_TEST_PASS cases=8`, `GOLDEN_CASE_PASS p1_k1 k=1 cos=0.999999 top1=6993 exp1=6993`, `GOLDEN_CASE_PASS p1_k2 k=2 cos=0.999999 top1=6993 exp1=6993`, `FAST_GOLDEN_PASS cases=2` (`weights=VERIFIED`). Weight and golden files stay external and are never committed to git. |
| `PI5_SILICON` | `NOT_RUN` | Physical Raspberry Pi 5 (Cortex-A76) Linux host and bare-metal Aienux execution have not been run yet; remains `NOT_RUN` until executed on physical Pi 5 hardware. |

## Roadmap (Milestones 2 to 5, Planned / `NOT_RUN`)

- **Milestone 2 (Bare-Metal Storage Shim):** Replace `dory2_io_linux.om` with an Aienux UEFI / NVMe / SD block reader for `OMD20001` capsules under `target a64efi`.
- **Milestone 3 (Cortex-A76 Parallel GEMV):** Multi-core AArch64 worker fan-out and NEON vectorization inside `dory2_gemv.om` while preserving `dit=0`.
- **Milestone 4 (Allen Workspace Integration):** Connect `dory2_model.om` and `dory2_tok.om` to the bare-metal Aienux Allen prompt surface on Pi 5 GOP.
- **Milestone 5 (Physical Pi 5 Silicon Qualification):** Run full capsule verification, golden parity, and sustained token-throughput benchmarks on physical Raspberry Pi 5 hardware.
