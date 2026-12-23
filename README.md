<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
![Omega 1.3: One small, fast AI engine you can verify yourself.](docs/img/launch/omega.png)

**Omega 1.3** compiles straight to native CPU and GPU code with zero CUDA, zero ROCm, and zero Python, so your AI and software run faster in a tiny binary you can audit from scratch. It beats vLLM and SGLang on H200, DGX Spark GB10, and AMD MI325X, ranks #1 in speed and memory on Crucible v2, and ships under the open Sovereign Resource Commons License 1.3 (`LicenseRef-SRCL-1.3`).

[Download v1.3.0](https://github.com/drakestapleton/omega-mv/releases/tag/v1.3.0) · [Release notes](docs/releases/v1.3.0.md) · [Verify it yourself](#how-we-prove-it) · [Handbook](docs/handbook/README.md) · [Prompt Kit](docs/PROMPT-KIT.md)

---

## At a glance

| Area | What you have in Omega 1.3 | Learn more |
| --- | --- | --- |
| **Compiler & language** | Self-hosted compiler built from a 408-byte Linux seed (328 bytes on x86-64). Builds static binaries in milliseconds for Apple Silicon, Linux ARM64, and Linux x86-64. | [Seed chain](seed/README.md) |
| **AI inference & GPU wins** | Native model serving with zero CUDA/ROCm runtime. Beats vLLM on H200 SXM, DGX Spark GB10, and AMD MI325X using a fraction of the disk and GPU memory. | [GPU stack](gpu/tile/README.md) |
| **Proof & safety** | Runtime bounds checks stay on at all times. Four independent bootstrap paths produce the exact same compiler, backed by 1,213 zero-axiom math-checked proofs. | [Verified compiler](seed/verified/README.md) |
| **Operating system & web** | Includes a zero-dependency HTTP/SSE server and Aienux, the Omega core for AienOS. | [Aienux](aienux/README.md) |
| **Compression & memory** | Built-in lossless compression, fast search, and local semantic memory tools inside the same pure-Omega tree. | [Semantic memory](intelligence/semantic-memory/README.md) |
| **License & privacy** | Nothing for sale, no accounts, no telemetry. First-party code uses Sovereign Resource Commons License 1.3 (`LicenseRef-SRCL-1.3`). | [LICENSE](LICENSE) |

---

## Real-world AI speed (vs vLLM and SGLang)

All numbers below come from full transformer runs on physical GPUs with exact FP8 weights. Deep kernel breakdowns and raw logs live inside each linked receipt.

| Hardware & model | Date | Omega speed | vs vLLM / SGLang | Cold start & footprint | GPU memory |
| --- | --- | ---: | ---: | --- | --- |
| [**NVIDIA H200 SXM**](docs/evidence/do-h2h-h200-tile-sm90-20261216/RECEIPT.md) (`Qwen3.8-27B-FP8`) | Dec 16 | **105.5 tok/s** | vs 102.5 / 102.0 | **12.8 s** (20.3x faster), **25.4 MB** vs 10.0 GB / 16.2 GB | **~30 GiB** vs 136.7 / 120.8 GiB |
| [**DGX Spark GB10**](docs/evidence/spark-gb10-q36-fp8-h2h-20261216/RECEIPT.md) (`Qwen3.6-35B-A3B-FP8`) | Dec 16 | **52.2 tok/s** | vs 51.2 / 50.5 | **6.05 s** first token (3.0x faster); **11.0 s** warm (33.3x), **47.9 s** cold (7.7x); **1.04 MB** binary | Unified 128 GiB host |
| [**AMD MI325X**](docs/evidence/do-h2h-mi325x-vllm-sglang/SUMMARY.md) (`Qwen3.8-27B-FP8`) | Dec 13 | **107.6 / 108.4 tok/s** | vs 39.5 / 93.2 (2.72x / 1.16x) | **7.2 s** cold start (33x-43x faster), **1.01 MB** vs 23.0 / 25.5 GB | **~30 GiB** vs 227.1 / 217.2 GiB |

**Scope:** All three paired runs are `FULL_WORKLOAD_GPU_PASS` (`workload_kind=decode`; `payload_bytes=27520000000` `layers=64` `tokens=256` on H200 `XID_DELTA=0` and `payload_bytes=28991029248` on MI325X `AMD_RAS_DELTA=0`; `payload_bytes=34700000000` `layers=40` `tokens=5379` on Spark GB10 `XID_DELTA=0`). H200 and MI325X report `c24` decode; GB10 reports cold P1 5.4k-context decode.

---

## Speed & memory: Crucible v2

Across 14 real-world tests on Apple M2 with bounds checks on, Omega 1.3 placed #1 in both runtime speed and peak memory, and built 17x faster than Clang and 31x faster than Rust.

![Omega 1.3 ranked #1 in speed and memory on Crucible v2 across 14 real-world tests on Apple M2.](docs/img/launch/14-Crucible.jpg)

![Omega compiler progression on Crucible v2 from v1.0.0 through v1.3.0: 28% faster and 64% less memory than v1.2.0.](docs/img/launch/16-Version-Progression.jpg)

| Release | Commit | Run time (ms) | Peak memory (MiB) |
| --- | --- | ---: | ---: |
| `v1.0.0` | `cb94cc16f` | 1,145.56 | 36.5 |
| `v1.1.0`* | `15ee8accb` | 1,148.91 | 36.5 |
| `v1.2.0` | `030097f08` | 1,195.05 | 36.5 |
| **`v1.3.0`** | **current** | **863.45** | **13.1** |

*Same-session Apple M2 comparison (2026-12-22); `v1.1.0` shipped the same compiler core as `v1.0.0`. The head-to-head chart above (`842.30 ms`, `13.1 MiB` / `13,456 KiB`, `100.1 ms` cold build) comes from the paired competitor sweep ([full receipt](docs/evidence/rcca-competitor-sweep-20261222/RECEIPT.md) and [Crucible v2 tables](bench/aien_crucible/README.md)).

---

## Energy & efficiency

On live NVIDIA DGX Spark GB10 runs (`Qwen3.6-35B-A3B-FP8`, 9.5K-token prompts, 15 valid trials across 5 arms via the `energy-v2` benchmark harness, measured with host UPS `ups.load * 10 W` estimates):

![Omega 1.3.0 wall energy per answer on DGX Spark GB10 vs SGLang and vLLM across cold start and steady state.](docs/img/launch/20-Energy-Savings.jpg)

- **Cold-start energy to first grounded answer (Omega 1.3.0 win):** Starting cold from NVMe disk, **Omega 1.3.0** (`QMMA.SF` FP8 Tensor Core) used **12,218 J** (`69.4 s`), which is **6.0x less energy than vLLM** (`73,248 J`) and **4.3x less than SGLang** (`52,823 J`). With warm host page cache, Omega 1.3.0 used **8,513 J** (`43.4 s`, **8.6x less than vLLM** and **6.2x less than SGLang**; the prior warm-cache `B=4096` tiled run used **5,957 J** in `33.9 s`).
- **Omega 1.3.0 prefill progression (`B=512` -> `B=4096` -> `QMMA.SF` FP8 Tensor Core):** Moving prefill onto native Blackwell `QMMA.SF` FP8 Tensor Cores with a 48-SM parallel MoE grouper cut steady wall energy per answer by **39.6%** (`2,550.7 -> 1,541.9 J/ans`, `1.65x`, `CANDIDATE_SAVES_ENERGY_FULLBIN`), incremental wall energy by **50.1%** (`756.4 -> 377.5 J/ans`), GPU board energy by **41.9%** (`548.0 -> 318.3 J/ans`, `1.72x`), and 10-answer batch time by **41.6%** (`106.3 -> 62.1 s`) compared with the Omega 1.3.0 `B=512` baseline. Against the intermediate `B=4096` tiled stage (`1,653.5 J/ans`), GPU board energy dropped **13.1%** (`366.2 -> 318.3 J/ans`, zero range overlap) and batch time dropped **9.5%** (`68.6 -> 62.1 s`, zero range overlap), while gross UPS wall energy overlapped within +/-10 W quantization (`-6.8%`, `INCONCLUSIVE_OVERLAP`).
- **Honest steady-state tradeoff:** On the 9.5K-token prefill-heavy steady batch with prefix caching off, SGLang (`337.1 J/ans`, `16.9 s`) and vLLM (`424.8 J/ans`, `20.6 s`) still use **3.6x to 4.6x less** steady-state wall energy per answer than Omega 1.3.0 (`1,541.9 J/ans`, `62.1 s`), narrowed from 6.0x to 7.6x at the `B=512` baseline. Remaining prefill time in Omega 1.3.0 is dominated by non-GEMM attention/GDN recurrence and MoE routing overhead.

*Note:* Scope is `FULL_WORKLOAD_GPU_PASS` (`workload_kind=transformer`, `payload_bytes=37463662160`, `XID_DELTA=0` on all 15/15 trials verified against `journalctl -k`; UPS wall estimates remain uncalibrated, `calibration=UNKNOWN`). Earlier Dec 17 M2 energy attempts failed reduction checks (`reduce.rc=1`) and are excluded. Full 15-trial receipt, comparator outputs, Evidentia `OMEV02` replay, and checksums: [docs/evidence/spark-gb10-energy-v2-20261222/RECEIPT.md](docs/evidence/spark-gb10-energy-v2-20261222/RECEIPT.md).

---

## Try it in 60 seconds

**1. Compile and run a program (returns exit status `7`)**

```sh
# Apple Silicon macOS (for Linux ARM64 omit `target a64macos` and `codesign`; for x86-64/WSL 2 use `target x86linux` + `omc-x86_64`)
printf 'target a64macos\nfn main to int\nret 7\nend\n' > seven.om
seed/out/omc-macos < seven.om > seven && codesign -s - -f seven && chmod +x seven && { ./seven; echo $?; }
```

**2. Or paste this into your coding agent**

```text
Clone https://interplane.io/projects/omega-mv/repo.git (or use the v1.3.0 archive).
Verify seed/out/omc-macos.sha256 (or omc.sha256 on ARM64 Linux, omc-x86_64.sha256 on x86-64/WSL 2).
Compile and run hello.om, arrays.om, and contract_requires.om (expect exit 109) from si/harness/examples/ in a temp folder and print the outputs.
```

Want GPU kernel builds, HTTP servers, or proof checks? See the [13-prompt Agent Prompt Kit](docs/PROMPT-KIT.md).

---

## How we prove it

1. **Tiny seed:** Linux builds start from a readable **408-byte** AArch64 seed ([`seed/rung0/seed0.hex`](seed/rung0/seed0.hex)) or **328-byte** x86-64 seed ([`seed/substrate/m2_multi_isa/seed0_x86_64.hex`](seed/substrate/m2_multi_isa/seed0_x86_64.hex)).
2. **Self-host equality:** Four independent paths rebuild the exact same compiler binary byte for byte.
3. **Math-checked proofs:** **1,213** zero-axiom theorems back the compiler core, with **54 / 54** repo proof checks passing and independent byte-for-byte replay.

```sh
sha256sum -c seed/out/omc.sha256 seed/out/omc-macos.sha256 seed/out/omc-x86_64.sha256
sh seed/omega-from-seed.sh        # AArch64 Linux: rebuild from the 408-byte seed
sh seed/omc/verify-compiler.sh    # Full compiler gate suite
```

---

## What is not done yet

- **NVIDIA H100:** `NOT_RUN` with the Dec 16 2-MiB huge-page fix (older Dec 13 pre-fix run archived in [docs/evidence/do-h2h-h100-vllm-sglang/](docs/evidence/do-h2h-h100-vllm-sglang/)).
- **Steady-state prefill energy:** On 9.5K-token prefill-heavy batches on Spark GB10 with prefix caching off, vLLM and SGLang still use 3.6x to 4.6x less steady-state wall energy per answer than Omega 1.3.0 (`1,541.9 J/ans`), narrowed from 6.0x to 7.6x at the `B=512` baseline.
- **Physical hardware `NOT_RUN`:** Intel Xe and Pascal (`sm_61`) silicon runs remain `NOT_RUN`; Windows runs use `omc-x86_64` inside WSL 2 (no native `.exe` compiler yet).
- **External citations & history:** Older release notes, papers, and compiler hashes live in [docs/releases/v1.3.0.md](docs/releases/v1.3.0.md) and [CITATION.cff](CITATION.cff).

---

## License & contributing

First-party code is licensed under the **Sovereign Resource Commons License 1.3 (`LicenseRef-SRCL-1.3`)**. You can compile, run, modify, and ship commercial apps without opening your app source; commercial network services modifying covered core runtime files and AI models trained on covered materials follow the 30-day reciprocity terms in [LICENSE](LICENSE) (see also [NOTICE](NOTICE) and [CORE-RUNTIME](CORE-RUNTIME)). Prior revisions remain under their original licenses. Zero tracking, zero telemetry, nothing for sale.

Contributions go through [Interplane](https://interplane.io/drakestapleton/omega-mv):

```sh
interplane patch drakestapleton/omega-mv
```

Contact: [Drake@aienos.com](mailto:Drake@aienos.com) · [ORCID 0009-0002-6890-7111](https://orcid.org/0009-0002-6890-7111)
