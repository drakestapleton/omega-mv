<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `train/forge/` Units and Dependencies

Omega Forge is written in 100% pure seeded OM-2 (`.om` library units using the `fg_` / `FG_` symbol prefix, no `om2` header and no `fn main`, plus standalone test/oracle program units). All units compile directly with `seed/out/omc` (Spark AArch64), `~/.local/bin/omc` (`target a64macos`), and `seed/out/omc-x86_64` (`target x86linux`).

## Shared Base Dependencies

Every `train/forge/` build composes after the following repository units (in order):

| Order | File | Role |
|---|---|---|
| 0 | `si/directives/om2.om` | `om2` mode directive (used in `train/units.tsv`; `gate_m*.sh` prepends `om2` directly) |
| 1 | `gpu/tile/sha256_dyn.om` | Dynamic-length FIPS 180-4 SHA-256 and HMAC-SHA-256 |
| 2 | `seed/ng/target/target_desc.om` | Target architecture descriptors |
| 3 | `seed/ng/target/chips_tsv.om` | Chip capability table loader (`SM90`/`SM121`/CPU targets) |
| 4 | `seed/ng/target/regalloc.om` | Register allocation metadata |
| 5 | `gpu/tile/ir.om` | Tile IR nodes, budgets, and lowering helpers |
| 6 | `gpu/tile/omg_strand.om` | `OMGS01` signed strand container pack/unpack/verify |

## Module Inventory by Milestone

### Milestone 1: Core, Formats, Oracle & Loss-Scale Proof

| Module | Role | Direct Dependencies |
|---|---|---|
| `train/forge/core/strand_io.om` | `OMGS01` Forge helpers (`FG_CODEC_FP8_E4M3=7`, `FG_CODEC_FP8_E5M2=8`, `FG_SEC_FORGE_META=5`, `rc=61` tamper kill) | Shared base (`omg_strand.om`, `sha256_dyn.om`) |
| `train/forge/formats/toml_cfg.om` | Typed TOML parser + strict cross-field validator; emits signed `.omg` schedule strands | `strand_io.om` |
| `train/forge/formats/bpe_train.om` | Sharded native BPE trainer exporting `.omg` tokenizer strands and HF `tokenizer.json` | `strand_io.om` |
| `train/forge/core/model_dense.om` | Decoder-only Transformer fwd/bwd (RoPE, GQA, SwiGLU, RMSNorm, QK-Norm, Sliding-Window, Looped Core, MTP) | Shared base |
| `train/forge/core/optim.om` | Optimizers: AdamW, Muon (Newton-Schulz), Lion, Schedule-Free AdamW | Shared base |
| `train/forge/core/sched.om` | Learning-rate schedules: `none`, `constant`, `linear`, `cosine`, `wsd`, `rex` | Shared base |
| `train/forge/core/loss.om` | Cross-entropy, chunked CE, router/logit z-loss (fwd/bwd) | Shared base |
| `train/forge/core/loss_scale.om` | Dynamic FP16/BF16 loss scaler with deterministic rank-agreed Inf/NaN backoff and growth | Shared base |
| `train/forge/tests/oracle_m1.om` | Independent `f64` reference oracle (`ORACLE_M1 PASS checks=72`) | M1 library units |

### Milestone 2: Data Pipeline, `.npy`/`.npz`, Neuro Hooks & Turing MDL

| Module | Role | Direct Dependencies |
|---|---|---|
| `train/forge/formats/npy_npz.om` | Native `.npy` (v1.0/v2.0) and uncompressed `.npz` (ZIP STORE + IEEE CRC32) <-> `.omg` conversion | `strand_io.om` |
| `train/forge/data/stream_mix.om` | Zero-copy ring-buffer reservoir shuffler, `MixtureDataset`, curriculum phases, doc-boundary packing, 64B resume state | `strand_io.om`, `toml_cfg.om` |
| `train/forge/core/hooks_neuro.om` | Layer activation hooks, TP-gather-aware `qk_norm` refusal, `ActivationStore`, `OLLMFH01` frozen-core cache, KT MDL scorer | `model_dense.om`, `npy_npz.om` |
| `train/forge/tests/test_m2.om` | M2 verification suite (`TEST_M2 PASS checks=247`) | M1 + M2 library units |

### Milestone 3: MoE, 128-Wide MR-MoE, OM4 Reversible Feistel & Zero-CUDA Dispatch

| Module | Role | Direct Dependencies |
|---|---|---|
| `train/forge/moe/router.om` | Softmax top-k, DeepSeek-V3 sigmoid routing + adaptive bias, shared/fine-grained experts, z-loss, aux loss, hierarchical routing | `model_dense.om` |
| `train/forge/moe/compact_mrmoe.om` | 128-wide causal prefix-sum compaction, async causal-lag scheduler (`FG_COMPACT_ERR_ACAUSAL=2`), static-shape PP+MoE packer | `router.om` |
| `train/forge/moe/rev_feistel.om` | Exact integer OM4 reversible Feistel residual layers (0-ULP drift across 1,024 steps) and 4/3 iso-FLOP accounting | `model_dense.om` |
| `train/forge/core/gpu_dispatch.om` | Zero-CUDA NVRM ioctl / VFIO-PCI primary dispatch on Spark GB10 + optional x86_64 `libcuda.so.1` fallback | Shared base (`gpu/tile/ir.om`) |
| `train/forge/tests/test_m3.om` | M3 verification suite (`TEST_M3 PASS checks=53`); `gate_m3.sh` also runs `gpu/tile/gate.om` | M1..M3 library units |

### Milestone 4: 5D DeviceMesh/`omnet`, FSDP2/TP/PP/EP, Ring Attention & Compression

| Module | Role | Direct Dependencies |
|---|---|---|
| `train/forge/dist/mesh_omnet.om` | 5D DeviceMesh (`dp`, `tp`, `pp`, `ep`, `cp`) + Pure-Omega `omnet` collectives (`AllReduce`, `AllGather`, `ReduceScatter`, `AllToAll`, async `isend`/`irecv`) | Shared base |
| `train/forge/dist/fsdp_tp_pp_ep.om` | FSDP2 shard step, TP col/row + mandatory `qk_norm` AllReduce sync, GPipe/1F1B PP (dense + MoE), async EP dispatch/combine | `mesh_omnet.om`, `compact_mrmoe.om` |
| `train/forge/dist/cp_ring.om` | Striped Causal Ring Attention with online-softmax `(m, l)` rescaling and double-buffered KV ring exchange | `mesh_omnet.om` |
| `train/forge/dist/zero_offload.om` | Multi-worker pinned-memory CPU ZeRO-Offload optimizer worker with bit-exact parity vs `optim.om` | `optim.om` |
| `train/forge/dist/grad_compress.om` | Deterministic error-feedback Top-K and 4-bit PowerSGD gradient compression with residual conservation | `mesh_omnet.om` |
| `train/forge/tests/test_m4.om` | M4 verification suite (`TEST_M4 PASS checks=90`) | M1..M4 library units |

### Milestone 5: Safetensors FP8, Checkpoints, Cloud Sync, Elastic Rendezvous & Prometheus NVML

| Module | Role | Direct Dependencies |
|---|---|---|
| `train/forge/formats/safetensors.om` | Native safetensors reader/writer with explicit FP8 E4M3/E5M2 scale metadata (`FG_ST_ERR_FP8_SCALE`) + `.omg` round-trip | `strand_io.om` |
| `train/forge/cluster/ckpt_mgr.om` | `OLLMCK01/02/03` sharded save/load, 4->8 layer partial-shape grow, `ck_merge`, bounded weight edit, step retention | `safetensors.om`, `strand_io.om` |
| `train/forge/cluster/cloud_sync.om` | Pure-OM TLS 1.3 (`om/tls`) + HMAC-SHA256 SigV4 + `FGCS01` multipart upload/download with interrupt-resume | `sha256_dyn.om`, `om/tls/*.om` (or `tls_loopback_stub.om`) |
| `train/forge/cluster/elastic_rdzv.om` | Lease-based elastic rendezvous, monotonic epoch barrier, SLURM preemption supervisor, NaN detector + rank-agreed rollback | `mesh_omnet.om` |
| `train/forge/cluster/prom_nvml.om` | `bridge/nvml`-aligned NVML/Xid/ECC/thermal/MFU scraper, threshold alerts, Prometheus `/metrics` HTTP responder | Shared base |
| `train/forge/tests/tls_loopback_stub.om` | Pure OM-2 loopback TLS stub matching `om/tls/tls.om` signatures for non-Linux targets | None (test stub) |
| `train/forge/tests/test_m5.om` | M5 verification suite (`TEST_M5 PASS checks=199`) | M1..M5 library units + `tls_loopback_stub.om` |

### Milestone 6: Observability, Flamegraphs & Principia Seal

| Module | Role | Direct Dependencies |
|---|---|---|
| `train/forge/obs/event_log.om` | Structured JSONL event log, WandB/TensorBoard offline exporter, and `OMTR01` trace emitter | `strand_io.om` |
| `train/forge/obs/flamegraph.om` | Pure-OM collapsed-stack SVG flamegraph renderer + step/kernel timing profiler | `event_log.om` |
| `train/forge/obs/principia_seal.om` | Seals training run + all 6 OMEV02 proof roots + `OMSC01` 672B capsule + `SHA256SUMS.txt` (`rc=61` on 1-bit tamper) | `sha256_dyn.om`, `strand_io.om` |
| `train/forge/tests/test_m6.om` | M6 verification suite (JSONL/WandB/TB/`OMTR01`, SVG flamegraph, Principia seal + `rc=61` tamper) | M1..M6 library units |

### Geometric Optimizers (Track 3: Symmetry Teleportation, Eigen-SWA, RMS-65)

| Module | Role | Direct Dependencies |
|---|---|---|
| `train/forge/core/sym_teleport.om` | Self-contained MLP symmetry teleportation (`ReLU^2` degree-2 + bias, `SwiGLU`/`ReLU` degree-1, `ROW_COL`/`COL_ROW`, covariant optimizer/EMA/Gram transport, `model_dense.om` wrappers skipping `wo[8]`) | None (local Cody-Waite `exp`/`log`; dense wrappers use `model_dense.om`) |
| `train/forge/core/eigen_swa.om` | Self-contained Eigen-SWA (diagonal, right `Q_R`, Kronecker `Q_L,Q_R`), RMS-65 row-norm restoration, deterministic cyclic Jacobi `fg_eswa_sym_eigh`, 64K-chunked loops | None (local Cody-Waite `exp`/`log`/stable `sigmoid`) |
| `train/forge/tests/test_geom.om` | Geometric optimizer verification suite (`TEST_GEOM PASS checks=57`, 200-step synthetic LM A/B) | M1 + `sym_teleport.om` + `eigen_swa.om` |

### Track 3 GPT-2 Reference & FineWeb10B Data Pipeline (Milestone M2.1)

| Module | Role | Direct Dependencies |
|---|---|---|
| `train/forge/data/fineweb_bin.om` | Pure-OM-2 FineWeb10B `.bin` shard reader (256-int32 header, chunked LE `uint16` decode, strict refusals, rank slicing, multi-shard wrap) | None |
| `train/forge/t3/model_t3_ref.om` | Configurable FP64 CPU reference of Track 3 `GPT(50304, 12, 768)` (`162354816` params, half-truncate RoPE, `scale=0.12`, `ReLU^2`, softcap, FD-verified bwd, `sym_teleport.om` meta helper) | None (`t3_tp_fill_meta` pairs with `sym_teleport.om`) |
| `train/forge/t3/test_m21.om` | M2.1 verification suite (`TEST_M21 PASS checks=363`, `sym_teleport.om` invariance `<= 1e-14`, 18/18 FD grads) | M1 + `sym_teleport.om` + `eigen_swa.om` + `fineweb_bin.om` + `model_t3_ref.om` |
| `train/forge/t3/test_m21_parity.om` | Pure-OM-2 PyTorch H200 `track2_golden.tar.gz` parity verifier (`mini`, `mini2h`, `Eigen-SWA`) | Same as `test_m21.om` |

### Track 3 `#424`/`#434` Optimizer Stack (Milestone M2.4)

| Module | Role | Direct Dependencies |
|---|---|---|
| `train/forge/t3/eigh_fast.om` | EISPACK `tred2` + `tql2` symmetric eigensolver with descending sort (`bound 65536`, zero static BSS globals, scales to `768x768` and `3072x3072`) | None |
| `train/forge/t3/optim_v9.om` | Pure-OM-2 `#424`/`#434` optimizer stack (`ov9_ns5`, `ov9_soap_eigh`, `ov9_soap_apply`, `ov9_kls_invsqrt_{eigh,cans}`, `ov9_normuon`, `ov9_neu_rotate_ip`, `ov9_right_polar_blend`, `ov9_gain_step_{softplus,head_md}`, `ov9_muon_radial_step`, `ov9_eman_{before_fwd,after_step}`, `ov9_anchor_update`, `ov9_xkfac_{row_weights,blend_cov}`, `ov9_bimaxwell_step`, `ov9_rownorm_embed_eig_cov`) | `eigh_fast.om` |
| `train/forge/t3/test_m24_optim.om` | M2.4 verification suite (`TEST_M24 PASS checks=139`, 5/5 PyTorch golden dumps, 64x64 `eigh`, `sym_teleport.om`/`eigen_swa.om` interop) | M1 + `sym_teleport.om` + `eigen_swa.om` + `eigh_fast.om` + `optim_v9.om` |

## Registered `train/units.tsv` Targets

| Unit Name | Gate Target | Status in `train/units.tsv` |
|---|---|---|
| `forge_m1_oracle` | `train/forge/tests/oracle_m1.om` | Registered (M1) |
| `forge_m2_test` | `train/forge/tests/test_m2.om` | Registered (M2) |
| `forge_m3_test` | `train/forge/tests/test_m3.om` | Registered (M3) |
| `forge_m4_test` | `train/forge/tests/test_m4.om` | Registered (M4) |
| `forge_m5_test` | `train/forge/tests/test_m5.om` | Registered (M5) |
| `forge_m6_test` | `train/forge/tests/test_m6.om` | Registered (M6) |
| `forge_geom_test` | `train/forge/tests/test_geom.om` | Registered (Track 3 geom) |
