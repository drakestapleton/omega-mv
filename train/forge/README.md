<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Forge (`train/forge/`)

## GB10 runner and host checks

Build from the repository root. Set `OMEGA_HELIX` to a local Git repository containing commit `1e1f30018e1070f1d5fc3b8a31bcffb43e96a9ee`. The default is `~/git/omega-helix.git`. The builder extracts that tree and applies a [parser fix](r7/helix-syntax.patch) and [Forge adapter](helix.patch) in a temporary directory. It leaves both source trees alone. The parser fix splits a predicate for the AArch64 register limit. The adapter renames the CLI entry point, caps the aggregate BF16 error threshold at the existing per-tensor relative ceiling, and changes the optimizer launch arguments. Never mix the patched launch code with an old kernel image.

```sh
sh train/forge/gate_gb10_host.sh
sh train/forge/build_gb10_runner.sh
build/forge_gb10_train forge-selftest /path/to/checkpoint.ck
```

The optional checkpoint test loads and verifies a host checkpoint and prints its step and parameter count. Use a separate copy for each training attempt. The training loop writes the latest and best paths, evaluates the starting state as a candidate, and starts new histories in the output directory. A best checkpoint at step zero means the starting weights won on held loss. Compare task results independently.

The existing `forge-run` command accepts three optional trailing unsigned integers together, in parts per million, in order `beta1 beta2 weight_decay`. Defaults are `900000 990000 0`. Betas must be below one million. Decay can be at most one million. The host computes bias corrections and decoupled weight retention from the scheduled learning rate. Keep these settings with a checkpoint when resuming. The runner records the settings and best step in run JSON. Only FP32 and BF16 AdamW configurations are supported. CK05 device checkpoints are excluded.

The runner flushes JSONL, offline WandB history and TensorBoard events in pages. The summary retains the last value of every key. A single OMTR01 trace and its SHA-256 are finalized at shutdown. Trace storage grows with the event count. The trace format uses a 32-bit count. The inspector capsule covers the runner source. The external host gate compares two full builds. Neither check qualifies a GPU.

The following milestone libraries are tested on the host. M3 exercises backend selection and packet layout. Helix owns the GB10 workload launch. M4 uses in-process collective simulations. Both M5 and M6 link a TLS test double on Linux as well as other hosts. Physical network and distributed training qualification remain NOT_RUN.

## One training build through OMGS01

The default build assembles one Forge source with pinned Helix. The standalone compiler packages it with `omgc --pack-native` and compiles the PROGRAM strand with `omgc --native`. The builder compares the result with direct `omc` output before replacing the runner. Set `FORGE_OMGC` to check an existing compiler entry point. The default builds it from this tree in a temporary directory. No new compiler flag or model format is required.

Run from the repository root on Linux AArch64.

```sh
sh train/forge/r7/check_training.sh
FORGE_CHECK_192=1 sh train/forge/r7/check_training.sh
sh train/forge/r7/check_strands.sh /path/to/unified/omc /path/to/omgc
build/forge_gb10_train forge-graph INPUT.ck
build/forge_gb10_train forge-step INPUT.ck TRAIN.bin NEW.ck
```

The strand gate requires the unified candidate with strict Tile validation. The older seed accepts some altered recipes. The gate checks binary and hex inputs, HXP bytes and refusal behavior. It never submits kernels.

The graph command reads CK01, CK02 or CK03 with the Helix loader. Header fields after `FORGE_GRAPH 1 CPU_F64` give checkpoint version, step, parameters, V, T, D, H, F, L, B and gradient blocks. Forward and backward lists name physical layers in execution order. Repeated numbers identify shared weights. Each block computes loss and gradients for B/G sequences. The first fold copies and the rest accumulate. The last nodes clip, run Adam and advance the counter. A completed checkpoint ends in `complete`.

The step command runs that single-worker CPU schedule once and prints `T STEP LOSS_MICRO` after saving. Use a private output directory with no concurrent writers. Existing output and scratch paths are refused before the step. Return codes include 89 for unsupported CK05 or oversized schedules, 90 for an exhausted or invalid step and 91 for an unavailable output path. A CPU result does not qualify the BF16 GPU path.

The training gate builds a separate Helix reference with only the parser fix. It checks loss records and entire checkpoints including optimizer moments after each restart. A reduced Corpus-2 case retains V=4096, B=64, G=16 and three passes through layers 2 to 5. The gate uses temporary inputs, never the staged corpus or its stop file.

Set `FORGE_CHECK_192=1` for an extended synthetic CK03 test. Forge restarts at every step. Each checkpoint and loss must match a separately built Helix reference. The final checkpoint and full loss history must also match a single uninterrupted Helix run. This checks continuation on a small deterministic CPU fixture. It cannot establish improvement on unseen tasks.

## Architecture by Milestone (M1 to M6)

| Milestone | Modules (`train/forge/`) | Key Capabilities |
|---|---|---|
| **M1: Core & Oracle** | `core/{strand_io,model_dense,optim,sched,loss,loss_scale}.om`, `formats/{toml_cfg,bpe_train}.om`, `tests/oracle_m1.om` | `OMGS01` strands (`rc=61` tamper kill), strict TOML validator, native BPE + HF `tokenizer.json`, RoPE/GQA/SwiGLU/RMSNorm/QK-Norm/Looped Core/MTP Transformer, AdamW/Muon/Lion/Schedule-Free, 6 LR schedules, CE/z-loss, dynamic loss scaler |
| **M2: Data & Neuro** | `formats/npy_npz.om`, `data/stream_mix.om`, `core/hooks_neuro.om`, `tests/test_m2.om` | `.npy`/`.npz` <-> `.omg` conversion (`CRC32` + `rc=61`), zero-copy reservoir shuffler + doc-boundary packing + 64B mid-epoch resume, TP-aware `qk_norm` refusal, `OLLMFH01` frozen-core cache, KT MDL Turing scorer |
| **M3: MoE & Zero-CUDA** | `moe/{router,compact_mrmoe,rev_feistel}.om`, `core/gpu_dispatch.om`, `tests/test_m3.om` | DeepSeek-V3 sigmoid routing + hierarchical node routing, 128-wide causal MR-MoE compaction, 0-ULP OM4 reversible Feistel layers, NVRM/VFIO-PCI backend policy + Tile IR recipes 26..30 |
| **M4: 5D Distributed** | `dist/{mesh_omnet,fsdp_tp_pp_ep,cp_ring,zero_offload,grad_compress}.om`, `tests/test_m4.om` | 5D DeviceMesh and in-process collective tests, FSDP2, TP with mandatory `qk_norm` sync, 1F1B/GPipe PP + MoE, Striped Causal Ring Attention, CPU ZeRO-Offload, error-feedback Top-K + 4-bit PowerSGD |
| **M5: Cluster & Cloud** | `formats/safetensors.om`, `cluster/{ckpt_mgr,cloud_sync,elastic_rdzv,prom_nvml}.om`, `tests/{tls_loopback_stub,test_m5}.om` | Safetensors with explicit FP8 E4M3/E5M2 scales, `OLLMCK01/02/03` + 4->8 layer partial-shape grow, TLS test double + SigV4 + `FGCS01` multipart resume, lease elastic rendezvous + SLURM preemption + NaN rollback, Prometheus `/metrics` |
| **M6: Observability & Seal** | `obs/{event_log,flamegraph,principia_seal}.om`, `tests/test_m6.om` | Structured JSONL + WandB/TensorBoard offline export + `OMTR01` trace, pure-OM SVG flamegraph + profiler, Principia bundle sealing all 6 OMEV02 proof roots + `OMSC01` 672B capsule (`rc=61` tamper kill) |

See [UNITS.md](UNITS.md) for the full module-by-module dependency table.

## Six Zero-Axiom Evidentia `OMEV02` Proofs

The [shared proof checks](proofs/check.mk) replay all six pinned roots with
`evidentia_kernel_v2 --verify-v2 --no-axioms`. They rebuild each proof from
source and require a byte-for-byte match with the checked-in certificate.
Each `*_bad.evp` must also encode successfully. The kernel must then reject
its theorem with code 76. Changing one bit of the valid certificate must
give code 74. A missing tool or a source error fails the check.

Run the proof checks alone from the repository root. They use the tools
in `$HOME/.local/bin` by default. Set `EVIDENTIA_STORE` and
`EVIDENTIA_KERNEL_V2` to override their paths.

```sh
work=$(mktemp -d)
make -s -f train/forge/proofs/check.mk PROOF_OUT="$work" check
```

| Milestone | Proof (`train/forge/proofs/`) | Decls | Verified `slab_merkle_root` |
|---|---|---|---|
| M1 | `loss_scale_progress.omev2` | 64 | `4b5798a7b9a69fdb7ff658353929195a5c3a17db4a0764282efdccef8843efa6` |
| M3 | `mrmoe_prefix_causality.omev2` | 50 | `e9d77a099a2e9fbb8a0428a59826efe0c7b5dafa559366ca13c3c293bdf2861a` |
| M3 | `om4_feistel_exact_inv.omev2` | 58 | `5fddd9c9b2485e5bd697ecded86d3adde4fc960362ad0a17fd44925833757ab0` |
| M4 | `cp_ring_online_softmax.omev2` | 44 | `0fb9d2019126aa82f224122785cd84d8a04ab3f588fd562689ad0f11e6709e6f` |
| M4 | `grad_ef_residual_bound.omev2` | 23 | `908cfc51a1123f9f3a33ab71715fd52cf0ac57400a195919aa46616df9b74351` |
| M5 | `elastic_epoch_mono.omev2` | 71 | `a6edf2b87222bfa772848a3e6dfaf795d5e9a5b905426c6e127f8416ec643dbe` |
| Track 3 geom | `geom_opt_invariance.omev2` | 29 | `1b9c8346f2debade13fb1c44707f5a94b0ef7007ba5dc2c54ab81d0c90375392` |

## Verification Gates

Set the local tool paths to include inspection and proof replay.

```sh
export OMEGA_INSPECTOR="$HOME/.local/bin/omega-inspector"
export EVIDENTIA_KERNEL_V2="$HOME/.local/bin/evidentia_kernel_v2"
export EVIDENTIA_STORE="$HOME/.local/bin/evidentia_store"
sh train/forge/gate_all.sh
```

| Gate Script | Scope Covered | Latest Verified Result |
|---|---|---|
| `train/forge/gate_m1.sh` | M1 inspector + 672B `OMSC01` (`rc=61`), `oracle_m1` (72 checks), `loss_scale_progress.omev2` + neg controls | `GATE_M1 PASS` (`a64macos`, Spark `a64linux`, `qemu-x86_64`) |
| `train/forge/gate_m2.sh` | M2 inspector + 672B `OMSC01` (`rc=61`), `test_m2` (247 checks) | `GATE_M2 PASS` (`a64macos`, Spark `a64linux`, `qemu-x86_64`) |
| `train/forge/gate_m3.sh` | M3 inspector + 672B `OMSC01` (`rc=61`), `test_m3` (53 checks), `gpu/tile/gate.om`, 2 OMEV02 proofs + 4 neg controls | `GATE_M3 PASS` (`a64macos`, Spark `a64linux`, `qemu-x86_64`) |
| `train/forge/gate_m4.sh` | M4 inspector + 672B `OMSC01` (`rc=61`), `test_m4` (90 checks), 2 OMEV02 proofs + 4 neg controls | `GATE_M4 PASS` (`a64macos`, Spark `a64linux`, `qemu-x86_64`) |
| `train/forge/gate_m5.sh` | M5 inspector + 672B `OMSC01` (`rc=61`), `test_m5` (199 checks), `elastic_epoch_mono.omev2` + 2 neg controls | `GATE_M5 PASS` (`a64macos`, Spark `a64linux`, `qemu-x86_64`) |
| `train/forge/gate_m6.sh` | M6 observability, SVG flamegraph, Principia seal (`rc=61` tamper), all 6 OMEV02 proofs | `GATE_M6 PASS` (`a64macos`, Spark `a64linux`, `qemu-x86_64`, `test_m6` 71 checks) |
| `train/forge/gate_geom.sh` | Geometric optimizers inspector + 672B `OMSC01` (`rc=61`), `test_geom` (57 checks, 200-step A/B), `geom_opt_invariance.omev2` + neg controls (`rc=76`, `rc=74`) | `GATE_GEOM PASS` (`a64macos`, `x86linux` cross-ELF) |
| `train/forge/gate_all.sh` | Fail-closed M1 to M6 + geom regression runner (`gate_m1.sh` .. `gate_m6.sh`, `gate_geom.sh`) | `GATE_ALL PASS milestones=7 (M1..M6+geom)` |

## Historical hardware and execution scope

These results predate the Helix adapter. New GPU execution is NOT_RUN.

- `host_cpu_macos_a64=HOST_VERIFIED`: Apple Silicon M2 (`gate_m1.sh` .. `gate_m6.sh` PASS).
- `host_cpu_spark_a64=HOST_VERIFIED`: DGX Spark Grace ARMv9 (`gate_m1.sh` .. `gate_m6.sh` PASS; `train/units-gate.om` `forge_m1_oracle` .. `forge_m6_test` PASS).
- `qemu_x86_64=EXERCISED_EMULATED`: `qemu-x86_64` on Spark (`gate_m1.sh` .. `gate_m6.sh` PASS); native `Linux/x86_64` branches are wired into `gate_m1.sh` .. `gate_m6.sh` via `seed/out/omc-x86_64`.
- `physical_gb10_gpu=MICROKERNEL_SASS_PASS`: M3 `run_gb10` 4096-tile `mxfp4_moe_gemm` x 100 launches on 48-SM Spark GB10 SM121 (`XID_DELTA=0`; M1/M2/M4/M5/M6 pure-CPU gates `NOT_RUN` on GPU).
- `multi_droplet_h100_do=HOST_VERIFIED` (native `Linux/x86_64` `gate_all.sh` + `TILE_UNIFIED_GATE` `sm90=7/7` PASS on 2x `NVIDIA H100 80GB HBM3` droplets in `nyc2`, `XID_DELTA=0`; see [forge-do-h100/RECEIPT.md](../../docs/evidence/forge-do-h100/RECEIPT.md); `cross_droplet_omnet_tcp_probe=NOT_RUN`, `full_workload_h100_gpu=NOT_RUN`).
- `physical_intel_gpu=NOT_RUN`, `physical_amd_gpu=NOT_RUN`.
