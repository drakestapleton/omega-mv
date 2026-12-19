# Omega Forge Uncapped Streaming & Closed-Loop GB10 RLVR Receipt (`26 / 165`, `99.4%` Compile)

## What This Unlocks for You

Following the 200,000-step overnight Forge pretraining run (`e48c54004`), this milestone delivers two concrete breakthroughs in 100% pure seeded `OM-2` (zero Python, zero C/GCC, zero CUDA):

1. **Removed Corpus & Step Caps:** [gb10_runner.om](../../../train/forge/gb10_runner.om) now removes both the `999,999`-step loop cap (supporting multi-billion-step runs via outer chunking) and any `32 MiB` corpus cap, mechanically gated by `forge-streamtest` in [gate_gb10_host.sh](../../../train/forge/gate_gb10_host.sh) over a `40 MiB` (`41,943,040`-byte / `20,971,520`-token) `.tok` stream past `ODCAP = 32 MiB`.
2. **New Pure-Omega Coding Record (`26 / 165 pass`, `99.4%` compile, `seen = 0`):** Three fast closed-loop Pure-OM RLVR + self-play + Arboris rehearsal rounds (`5,500` total BF16 Tensor-Core steps, ~`8` minutes of GB10 GPU time) lifted our overnight `22.91M`-parameter `16`-effective-layer Looped-Core (`OLLMCK03`) base model from **`0 / 165` (`39.4%` compile)** to **`26 / 165 pass` (`0 passcut`, `seen = 0`, `164 / 165` = `99.4%` compile rate, `1.071 bpb` held-out)**, surpassing the prior 15.8M champion (`21 / 159` from 57 APU rounds) while retaining held-out repo fluency.

## Honest Hardware and Execution Scope

- **GPU Verdict:** `FULL_WORKLOAD_GPU_PASS` (`workload_kind=training`, `payload_bytes=550502400`, `gemm_shape=4096x384x1536`, `model=22.91M-looped-core-ollmck03`, `layers=12`, `tokens=22528000`, `XID_BEFORE=0`, `XID_AFTER=0`, `XID_DELTA=0`).
- **Hardware & Driver:** Owned NVIDIA DGX Spark (`spark-b87b`), `NVIDIA GB10` (Blackwell SM 12.1, 48 SMs), NVIDIA open kernel modules `580.173.02` via raw Zero-CUDA NVRM ioctls (`FG_BACKEND_NVRM_IOCTL`, `allow_libcuda=0`), inside exclusive `spark-window` leases (`20261219T101636Z-ac4296`, `20261219T102757Z-d82581`, `20261219T103246Z-ae403f`, all closed cleanly with `XID_DELTA=0` and `0` NaN skips).
- **Zero-Leakage Audit:** Every RLVR round verified `SEENSUM tasks 165 seen 0` prior to training; final Round 3 benchmark scoring (`bench/score.txt`) audited against the combined pretraining + RLVR corpora (`seen 0`).
- **Host Gates & Mutation Controls:** `omega-inspector scan --strict train/forge/gb10_runner.om` returned `CLEAN` (672-byte `OMSC01` capsule `tamper_rc=61`), `FORGE_GB10_SELFTEST PASS checks=28`, `FORGE_STREAMTEST PASS bytes=41943040 tokens=20971520`, and `M5_reintroduce_32mib_cap` caught (`rc=91`, `FORGE_ERR code=91`).
- **Out-of-scope / `NOT_RUN`:** Cloud Colab/H100 distributed execution (`physical_h100_gpu_kernels=NOT_RUN`), `physical_amd_gpu=NOT_RUN`, `physical_intel_gpu=NOT_RUN`.

## Complete Chronological Progression Ladder (Frozen 165-Task Coding Benchmark, Temp=0)

| Stage | Steps (GPU) | Held-Out FP32 Loss / BPB (`W=128`) | Frozen 165-Task Pass (`seen=0`) | Compile Rate | Notes |
|---|---:|---:|---:|---:|---|
| **Base (`best.ck`, step 20k)** | `20,000` (pretrain) | `1.506426` / `1.057671` | `0 / 165` | `39.4%` (`65/165`) | Raw pretrained base (no `\x00` per-fn EOS) |
| **RLVR Round 1 (`r1/latest.ck`)** | `+2,000` (`1.5e-4 -> 1.5e-5`) | `1.698018` / `1.192189` | **`26 / 165`** | `98.2%` (`162/165`) | 10-family `rlvr_broad` + 25% Arboris (`40,541` docs); passes in all 10 families |
| **Pure-OM Self-Play (20-core CPU)** | `0` (CPU) | - | - | `98.75%` verified | `474 / 480` candidates passed `rlvr_sp_worker` + `omc` 5-shape equivalence (`seen=0`) |
| **RLVR Round 2 (`r2/latest.ck`)** | `+2,000` (`1.0e-4 -> 1.0e-5`) | `1.601007` / `1.124078` | `25 / 165` | `98.8%` (`163/165`) | 28% Arboris + `474` self-play winners (`68,010` docs); solved 5 new tasks (`31` unique); proved exact mid-run step-1000 resume (`1.578097 == 1.578097`) |
| **Weight Soup (`soup_r1r2.ck`)** | `0` (`ck_merge` 50/50) | `1.622068` / `1.138865` | **`26 / 165`** | `98.8%` (`163/165`) | Pure-OM `ck_merge` LERP (`fnv1a=0xae5a5f22cdb8158a`) |
| **RLVR Round 3 (`r3/latest.ck`, Promoted Champion)** | `+1,500` (`6.0e-5 -> 6.0e-6`) | **`1.525824` / `1.071291`** | **`26 / 165`** | **`99.4%` (`164/165`)** | 30% Arboris (`74,554` docs); solved 3 more new tasks (`34` unique across R1-R3); only `1` `nocompile`; `OMPS01` sealed (`1,402` B, `tamper_rc=61`) |
| **Weight Soup (`soup_r123.ck`)** | `0` (`ck_merge` 50/50) | - | `26 / 165` | `98.8%` (`163/165`) | Retained `r3/latest.ck` as champion (`99.4%` compile, best held-out `bpb`) |

## Checkpoint Hashes (Retained on Spark `~/work/forge-gb10-overnight/rlvr/`)

- Promoted champion `champ_22.9m_p26_c994.ck` (`r3/latest.ck`, `525 MiB`): SHA-256 `02ac8806f97f03942a91b839d6ceb192aa8abeb83990d054ae28d66512d8a8e4`
- `r1/latest.ck`: `fc52da020b1720fd86d9ccf634dea0d79f89746de6af8e22115e45208bf0fc49`
- `r2/latest.ck`: `856f09f4f73693e64fd03d6931efe79d25e382e14875e79e81e2c81282b57b0b`
- `soup_r1r2.ck`: `b12c7a4f91fbdd6482cf5c043feaed9c793d0af8fa21a943dc3f91ca6fbf9066`
- `soup_r123.ck`: `7b44a0441111b438fb54d0d005baa36a7bae7684d20cc56fbe2ceab79fff08bb`
