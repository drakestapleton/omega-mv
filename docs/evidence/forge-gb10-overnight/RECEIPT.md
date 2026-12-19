# Omega Forge First Live Overnight DGX Spark GB10 Training Receipt

## What This Unlocks for You

Today's Omega Forge (`train/forge/`) M1 to M6 training suite moved from CPU host verification and a micro-kernel probe to its **first full-workload overnight live silicon training run** on all 48 Blackwell SMs of the owned NVIDIA DGX Spark GB10. Think of it as taking a newly certified jet engine off the bench and running a continuous 5-hour full-throttle endurance flight: zero crashes, zero GPU faults, zero numerical overflows, real held-out perplexity collapse, and a tamper-evident flight recorder (`OMPS01` Principia bundle + 6 zero-axiom `OMEV02` proofs + 672-byte `OMSC01` capsule + live SVG flamegraph) sealed automatically on landing.

**Concrete outcome:** A 100% pure seeded `OM-2`, zero-Python, zero-C/GCC, zero-CUDA training engine (`train/forge/gb10_runner.om`, `624,820`-byte static AArch64 ELF64, bit-identical across macOS cross-compile and Spark Linux native `seed/out/omc`) trained a **22.91M-parameter, 16-effective-layer Looped-Core (`OLLMCK03`) BF16 Tensor-Core Transformer** for **200,000 steps (`819.2M` tokens)** in **4h 53m 19s (`17,599 s`)** at **`46,571 tok/s`** sustained (`XID_DELTA=0`), reducing held-out FP32 loss from **`8.342` (`5.649 bpb`)** to **`1.608` (`1.089 bpb`)** and generating well-formed Pure Seeded `OM-2` code from scratch.

## Honest Hardware and Execution Scope

- **GPU Verdict:** `FULL_WORKLOAD_GPU_PASS` (`workload_kind=training`, `payload_bytes=550502400`, `gemm_shape=4096x384x1536`, `model=22.91M-looped-core-ollmck03`, `layers=12`, `tokens=819200000`, `XID_BEFORE=0`, `XID_AFTER=0`, `XID_DELTA=0`).
- **Hardware & Driver:** Owned NVIDIA DGX Spark (`spark-b87b`), `NVIDIA GB10` (Blackwell SM 12.1, 48 SMs, 121 GiB unified LPDDR5x), Linux `7.0.0-1019-nvidia` (`aarch64`), NVIDIA open kernel modules `580.173.02` via raw Zero-CUDA NVRM ioctls (`FG_BACKEND_NVRM_IOCTL`, `allow_libcuda=0`). No CUDA toolkit, `nvcc`, `cuBLAS`, `cuDNN`, or `libcuda.so` was used.
- **Window & Telemetry:** Exclusive `spark-window` `20261219T040129Z-f2a51f` (390-minute lease, closed cleanly with `exit_rc=0`), sustained SM clock `2,424` to `2,470 MHz`, `P0`, peak GPU temperature `73 C`, `0` NaN/Inf gradient skips, `XID_DELTA=0`.
- **Pre-Run Hardware Kernel Gate:** `GBFRAG PASS` (`GFS 0`) verified all 10 BF16 Tensor-Core kernels (`HMMA.16816.F32.BF16` + `F2FP.BF16.F32.PACK_AB`, slots 27..36, short + 16K long-K + NaN padding checks) on the live GB10 before training.
- **Host Verification & Mutation Controls:** `omega-inspector scan --strict train/forge/gb10_runner.om` returned `CLEAN` (672-byte `OMSC01` capsule `0abc70a1f4576bbad30da8dc16bdf222da80b23c0f9854d450149d465ed831ee`, 1-bit tamper `rc=61`); `FORGE_GB10_SELFTEST PASS checks=28`; 4/4 injected source mutants caught (`M1_sched_cosine_to_const` fail check 7, `M2_skip_gnorm_inf_check` fail check 15, `M3_allow_libcuda` fail check 17, `M4_skip_tamper_flip` fail check 28).
- **Out-of-scope / `NOT_RUN`:** Multi-node 5D distributed training (`physical_h100_gpu_kernels=NOT_RUN`, `cross_droplet_omnet_tcp_probe=NOT_RUN`), `physical_amd_gpu=NOT_RUN`, `physical_intel_gpu=NOT_RUN`.

## Run Configuration & Zero-Leakage Corpus

| Field | Value |
|---|---|
| **Base Commit** | `76a0c6fbd1bea46ad9003d8a676e2ceacf0c8161` (`omega-mv` `main`) |
| **Runner Binary** | `train/forge/gb10_runner.om` (`624,820`-byte ELF64, SHA-256 `1db5a651b40438d67721c7704547f8c07063b90813b5befb20e8110f36c85918`, bit-identical Darwin cross-build & Spark Linux native build) |
| **Model Shape** | `V=4096, T=256, D=384, H=6 (E=64), F=1536, L=12, LP=2, LC=4, NP=2` (`16` effective layers, `P=22,914,432` params, `525 MiB` `OLLMCK03`) |
| **Precision & Schedule** | BF16 Tensor-Core GEMMs (`HMMA.16816.F32.BF16`), FP32 master weights & exact FP32 held-out eval; Forge `sched.om` Cosine (`lr = 3.0e-4` to `3.0e-5`, `warmup = 2,000`, `max_steps = 200,000`, `B=16`, `4,096` tok/step) |
| **Corpus & Zero-Leakage** | Deterministic 90/10 file-level split of `7,258` Pure-Omega `.om` files (`omega-mv` + `omega-droids`, 3 incidental AST collisions pruned), verified **`SEENSUM tasks 165 seen 0 functions 50785`** against `train/omega-llm/tools/bench/tasks.om`; fresh native `V=4096` BPE (`train.tok` = `12,768,665` tokens, `held.tok` = `1,904,320` tokens) |

## Training Progression & Flamegraph Breakdown

| Step | Tokens Trained | Train Loss | Held-Out FP32 Loss (`W=256` / `65,536` tok) | Held-Out BPB | LR (`nLR`) | Sustained Throughput | Notes |
|---:|---:|---:|---:|---:|---:|---:|---|
| `0` | `0` | - | `8.341744` | `5.648776` | - | - | Random init baseline |
| `4,000` | `16.4M` | `1.880017` | `1.917423` | `1.298420` | `299,932` | `46,282 tok/s` | `best.ck` updated |
| `8,000` | `32.8M` | `2.116446` | `1.676667` | `1.135388` | `299,388` | `46,347 tok/s` | `best.ck` updated |
| `12,000` | `49.2M` | `1.175365` | `1.613734` | `1.092771` | `298,304` | `46,326 tok/s` | `best.ck` updated |
| `16,000` | `65.5M` | `1.193514` | `1.613717` | `1.092760` | `296,683` | `46,347 tok/s` | `best.ck` updated |
| `20,000` | `81.9M` | `1.199707` | **`1.608168`** | **`1.089003`** | `294,532` | `46,361 tok/s` | **Global best held-out (`best.ck`)** |
| `80,000` | `327.7M` | `0.398398` | `2.227477` | `1.508380` | `209,156` | `46,552 tok/s` | Multi-epoch memorization onset (`best.ck` preserved) |
| `160,000` | `655.4M` | `0.208309` | `3.270292` | `2.214542` | `56,289` | `46,568 tok/s` | Rock-solid `72 C`, `0` Xids |
| `200,000` | `819.2M` | **`0.168612`** | `3.493163` | `2.365464` | **`30,000`** | **`46,571 tok/s`** | Clean Cosine landing + `OMPS01` seal (`tamper_rc=61`) |

### Native Pure-OM Flamegraph Profile (`out/flamegraph.collapsed`, `17,594.1 s` profiled)

| Phase | Total Time (s) | Share | Per-Call Cost |
|---|---:|---:|---:|
| `train_step;gpu_fwd_bwd` | `16,494.40 s` | `93.75%` | `82.47 ms/step` (BF16 SM121 Tensor Cores) |
| `train_step;gpu_adam` | `931.20 s` | `5.29%` | `4.66 ms/step` (GPU SQN + AdamW) |
| `train_step;batch` | `12.67 s` | `0.07%` | `0.063 ms/step` |
| `ckpt_save` | `126.18 s` | `0.72%` | `2.80 s/save` (45 atomic `525 MiB` `fsync` saves) |
| `gpu_eval` | `29.51 s` | `0.17%` | `0.57 s/eval` (52 FP32 evals, `256` windows each) |

## Principia Verification Bundle (`OMPS01`) & Checkpoint Hashes

- Sealed bundle: `docs/evidence/forge-gb10-overnight/out/principia_bundle.omps01` (`1,408` bytes, SHA-256 `3d667aa433656ab8a8e0b100b4c06105ec936d6ca5a4a024a9aa5cfef6f58b76`, verified in-run with `fg_ps_verify == 0` and 1-bit tamper control `tamper_rc=61`).
- Seals all 6 zero-axiom Evidentia `OMEV02` proof roots (`loss_scale_progress`, `mrmoe_prefix_causality`, `om4_feistel_exact_inv`, `cp_ring_online_softmax`, `grad_ef_residual_bound`, `elastic_epoch_mono`) + 672-byte `OMSC01` capsule + run payload + artifact checksums.
- Spark checkpoints (not committed to git due to size; retained on Spark under `~/work/forge-gb10-overnight/run/`):
  - `best.ck` (`step=20,000`, `525 MiB`, `eval_loss=1.608168`, `eval_bpb=1.089003`): SHA-256 `642600fff487d2285ab7f38933b9b553e0ddb5c4bb3331c867abbea3856d3200`
  - `latest.ck` (`step=200,000`, `525 MiB`, `train_loss=0.168612`): SHA-256 `bc73e76bae47c7dfad8ca2e0eb4bb235e449b8ff5ebaaac7e243d54cbbe93011`

## Reproduction Commands

```sh
# 1. Host-only gate (opens no GPU; macOS cross-build or Spark Linux native + selftest)
sh train/forge/gate_gb10_host.sh

# 2. Live Spark GB10 build + run (inside exclusive spark-window)
sh train/forge/build_gb10_runner.sh build/forge_gb10_train build/forge_gb10_train.omsc01
build/forge_gb10_train gbfrag run/init.ck
build/forge_gb10_train forge-run \
  docs/evidence/forge-gb10-overnight/overnight.toml \
  run/latest.ck run/best.ck data/train.tok data/held.tok data/merges4096.bin \
  run/out 200000 1000 4000 5000 build/forge_gb10_train.omsc01 21600 256
```
