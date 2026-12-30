<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega 2.1 (v2.1.4)

**Omega MV is the full public monorepo.** Explore the stack and [open pull requests in this repository](https://github.com/drakestapleton/omega-mv/pulls), including changes to the compiler.

For the standalone compiler distribution, use [Omega Compiler](https://github.com/drakestapleton/omega-compiler).

Omega is an independent, self-hosted computing stack built from a 408-byte AArch64 seed (and a 328-byte x86-64 seed) using only POSIX `sh` and `printf`. It brings together one compact compiler (`omc`), native CPU and GPU code generation, hardware drivers, verification tools, and the AienOS operating system layer in a single inspectable repository.

Omega is designed for quiet technical independence: a clear, self-contained foundation that anyone can verify from first byte to final binary and carry forward on their own hardware.

[Releases](https://github.com/drakestapleton/omega-mv/releases) · [Release notes (v2.1.4)](docs/releases/v2.1.4.md) · [Compatibility](docs/COMPATIBILITY.md) · [Spark GPU Driver](docs/SPARK-GPU-DRIVER.md) · [Handbook](docs/handbook/README.md) · [Prompt Kit](docs/PROMPT-KIT.md) · [Release Metadata](si/release/CURRENT.tsv)

---

## Overview

`omc` (`v2.1.4`) is a single self-hosted compiler executable. It compiles Omega source, along with bounded fail-closed subsets of several common source syntaxes (`--mode` incl. Dew and Blood 0.0.22, plus runtime `--lang-spec <spec.tsv>`), directly to 19 targets (`--target`, `--print-chips`), with 132 built-in applications (`--build-app`, including Symphony `sym`, Atlas, Core Aienux, and Core AienOS) and 4 full OS suite profiles (`--build-os`).

- **Seeded bootstrap:** Cold-bootstraps from `seed/rung0/seed0.hex` (408 bytes on Linux AArch64) or `seed/substrate/m2_multi_isa/seed0_x86_64.hex` (328 bytes on Linux x86-64) through four minimal stages to a bit-exact self-hosted fixpoint on Linux AArch64.
- **Direct Blackwell GB10 execution:** Compiles host CPU machine code, 128-bit SM121 SASS, compile-time address-WAR and latency checks, and GPU submission into a single static ELF binary. Mode A (`driver spark`) runs on stock DGX Spark Ubuntu through the GSP; opt-in Mode B (`--build-app spark-vfio-*`) drives the GSP over Linux VFIO and ARM SMMUv3 using an in-memory early-initrd ACPI IORT patch.
- **Standalone MIT compiler distribution:** A standalone MIT-licensed compiler mirror is published at [drakestapleton/omega-compiler](https://github.com/drakestapleton/omega-compiler) with its own build checksums.

See [docs/COMPATIBILITY.md](docs/COMPATIBILITY.md) for tested syntax, entry points, target coverage, and explicit limits.

---

## Quick Start (`v2.1.4`)

### 1. Monorepo reference binaries (`si/release/CURRENT.tsv`)

Use `omc --build-app list` to see the embedded tools. The [agent prompt kit](docs/PROMPT-KIT.md) and [handbook](docs/handbook/README.md) describe the compiler and its checks.

[Compiler illustrations](apps/omega-diffusion/img/compiler-cover.jpg) · [First program](apps/omega-diffusion/img/compiler-add2.jpg) · [Kingfisher gallery](apps/omega-diffusion/img/compiler-kingfishers.jpg) · [Render requests](apps/omega-diffusion/img/compiler.tsv)

| File | Target | Bytes | SHA-256 |
| --- | --- | ---: | --- |
| `seed/out/omc` | Linux AArch64 ELF64 | `14,000,328` B (`13.35 MiB`) | `952ca536b931865fafb84cb7b38933331daeb1fdb5bf8cafb974f9715a1f621d` |
| `seed/out/omc-macos` | Apple Silicon Mach-O with LC_CODE_SIGNATURE | `12,285,120` B (`11.72 MiB`) | `208cf56cb944294dccf4c901723fe13e2a54205a29ed314c304823205a0a4390` |
| `seed/out/omc-x86_64` | Linux x86-64 ELF64 | `9,806,717` B (`9.35 MiB`) | `8920a077fe444ae0212c4a32b6e7468daf83d53d6fd39c42ae873fd3cc63721b` |
| `seed/omc/omc.om` | Rung-5 compiler source | `1,122,433` B (`1.07 MiB`) | `46847894a976f0f52438a53dbf315a08c4ad8dbf6edec38525aca347bf0b111c` |

The [series artwork](docs/img/launch/32-Omega-2-0-Hero.jpg), [performance illustration](docs/img/launch/34-Omega-2-0-Speed-Infographic.jpg) and [GSP architecture diagram](docs/img/launch/35-Omega-2-0-GSP-Architecture.jpg) are from Omega 2.0. The [2.1.4 artwork](docs/img/launch/37-Omega-2-1-4-Hero.jpg) shows a measured result; the [release notes](docs/releases/v2.1.4.md) give its conditions.

### 2. Compile and run a first program

```text
target a64macos          # omit on Linux ARM64; use `target x86linux` on x86-64/WSL 2
fn add_two a int to int
  ret add a 2
end
fn main to int
  ret add_two 5
end
```

```sh
# Apple Silicon macOS
printf 'target a64macos\nfn main to int\nret 7\nend\n' | seed/out/omc-macos --out seven && codesign -s - -f seven && chmod +x seven && { ./seven; echo "exit=$?"; }

# Linux ARM64
printf 'fn main to int\nret 7\nend\n' | seed/out/omc --out seven && chmod +x seven && { ./seven; echo "exit=$?"; }

# Windows x86-64: a native .exe, written on any host (run under Wine so far, not yet on Windows itself)
printf 'fn main to int\nret 7\nend\n' | seed/out/omc --target x86win --out seven.exe

# Linux x86-64 or Windows WSL 2
printf 'target x86linux\nfn main to int\nret 7\nend\n' | seed/out/omc-x86_64 --out seven && chmod +x seven && { ./seven; echo "exit=$?"; }
```

### 3. Probe hardware, emit SM121 SASS, and run built-in tools

```sh
REPO="$PWD"
case "$(uname -s):$(uname -m)" in
  Linux:aarch64|Linux:arm64) OMC="$REPO/seed/out/omc";        HOST_TARGET="a64linux" ;;
  Darwin:arm64)              OMC="$REPO/seed/out/omc-macos";  HOST_TARGET="a64macos" ;;
  Linux:x86_64)              OMC="$REPO/seed/out/omc-x86_64"; HOST_TARGET="x86linux" ;;
  *) echo "Unsupported host: $(uname -s):$(uname -m)" >&2; exit 1 ;;
esac

mkdir -p /tmp/omc-empty && cp "$OMC" /tmp/omc-empty/omc && cd /tmp/omc-empty

# Read-only hardware probe
./omc --gpu-doctor

# Offline SM121 SASS emission, disassembly, and cubin inspection
./omc --target sm121 --op rope_f32 --out rope.sass < /dev/null
./omc --target sm121 --op rope_f32 --cubin --out rope.cubin < /dev/null
./omc --disasm sm121 --pairs < rope.sass
./omc --inspect-cubin < rope.cubin

# List embedded tools and target table
./omc --build-app list
./omc --print-chips > chips.tsv
```

### 4. Serve a model

Qwen chooses how much to reason on each turn. Omega builds the local gateway, timing client and proof tools. A compatible `llama-server` runs the Qwen weights.

Start in the repository root. Follow the [Linux build](tools/qwen-auto/START.md#optional-source-build) and [local setup](tools/qwen-auto/START.md#connect-a-local-model). In a third terminal, set `bin` to the build directory or use the extracted starter as shown below.

```bash
bin=${bin:-"bin/$(uname -m)"}
run=$(mktemp -d)
"$bin/qwen-check" --report 8081 < tools/qwen-auto/examples.jsonl > "$run/results.csv"
```

**Verified on 2026-12-27 (UTC)** · [Shared Spark run and proof](docs/evidence/qwen-auto-210-20261227/README.md) · [CSV](docs/evidence/qwen-auto-210-20261227/results.csv)

```text
Case / decision       TTFT   Visible     Read   Decode     Total   Match
                         s         s    tok/s    tok/s         s
copy direct         65.694    65.694   173.33     9.43    66.224   PASS
count check         35.920    36.042   308.02    33.47    36.070   PASS
exception check      1.224     1.976   215.72    35.72     2.344   PASS
order check          1.207    15.881   368.89    13.48    16.113   PASS
recall direct        0.973     0.973   312.89    35.14     1.030   PASS
switch direct        4.507     4.507   347.21    33.37     4.537   PASS
```

**TTFT** measures the wait for the first generated text, including reasoning. It includes the decision and queue time. **Visible** ends at the first answer text. **Read** and **Decode** are the backend's prompt and generation rates for the answer call. **Match** checks each answer exactly.

This Omega 2.1.0 run used NVIDIA GB10 and Qwen4-35B-A3B Q8_0. Other jobs shared the GPU. The [first run](docs/evidence/qwen-auto-210-20261227/first/terminal.txt) had two driver allocation warnings. Both runs are in the [measurement record](docs/evidence/qwen-auto-210-20261227/README.md). See the [decision rule and its limits](tools/qwen-auto/README.md#decision-rule).

<details>
<summary>GPU checks for the terminal run above</summary>

Every row covers a full model request. The driver logged no new Xid errors or allocation warnings during this run. The size below comes from the server’s model metadata. GPU memory use varies with the serving configuration.

`FULL_WORKLOAD_GPU_PASS, workload_kind=transformer, tensor_bytes=59982224896, XID_DELTA=0`
</details>

---

## Inside the Monorepo

| Directory | Contents |
| --- | --- |
| `seed/` | 408-byte AArch64 and 328-byte x86-64 bootstrap chains, self-hosted `omc`, multi-language front ends (`seed/uncol/`), semantic effects, and conformance suites. |
| `gpu/` | Tile compiler, SM121/SM103/SM90 SASS emitters, DGX Spark Mode A/B GSP drivers (`gpu/spark/`), AMD KFD (`gfx942`), Intel Xe, and SPIR-V/WGSL backends. |
| `core/` | Runtime libraries, Evidentia `OMEV02` proof kernel, physics engine (`core/physis/`), and studio tooling. |
| `apps/` | Native applications including `apps/omega-diffusion/` (SDXL, HyperLoRA, LTX-2.3 video, BigVGAN v2 audio), `apps/om-route/`, and `apps/omega-playground/`. |
| `aienux/` | Firmware and userspace OS layer for AienOS, including the Spark UEFI boot image builder (`mk_qemu_disk.om`) and supervisor. |
| `si/` | Developer CLI (`si/harness/om/`), `omega-inspector`, release manifests (`si/release/`), and documentation. |
| `bench/` | AIEN Crucible v1/v2 and sorting/search benchmark suites. |
| `docs/` | Architecture guides, handbook, compatibility matrix, release notes, and immutable evidence receipts. |

---

## Earlier performance and hardware runs

Recorded directly from physical hardware runs on Omega 2.0.x builds with linked receipts:

### Native GPU inference

| Hardware & Model | Date (UTC) | Throughput | Cold Start & Binary | Memory & Telemetry |
| --- | --- | ---: | --- | --- |
| [NVIDIA H200 SXM](docs/evidence/do-h2h-h200-tile-sm90-20261216/RECEIPT.md) (`Qwen3.8-27B-FP8`) | 2026-12-16 | `105.5 tok/s` | `12.8 s` cold start, `25.4 MB` binary | `~30 GiB`, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=decode`, `payload_bytes=27520000000`, `layers=64`, `tokens=256`, `XID_DELTA=0` |
| [DGX Spark GB10](docs/evidence/spark-gb10-q36-fp8-h2h-20261216/RECEIPT.md) (`Qwen3.6-35B-A3B-FP8`) | 2026-12-16 | `52.2 tok/s` | `6.05 s` first token (`11.0 s` warm, `47.9 s` cold), `1.04 MB` binary | Unified 128 GiB host, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=decode`, `payload_bytes=34700000000`, `layers=40`, `tokens=5379`, `XID_DELTA=0` |
| [AMD MI325X](docs/evidence/do-h2h-mi325x-vllm-sglang/SUMMARY.md) (`Qwen3.8-27B-FP8`) | 2026-12-13 | `108.4 tok/s` | `7.2 s` cold start, `1.01 MB` binary | `~30 GiB`, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=decode`, `payload_bytes=28991029248`, `layers=64`, `tokens=256`, `AMD_RAS_DELTA=0`, `XID_DELTA=0` |

### Native diffusion on DGX Spark GB10 (`apps/omega-diffusion/`)

A single static Omega binary executes all 2,406 SDXL tensors (Dual CLIP, UNet, VAE) directly on DGX Spark Blackwell GB10 (`SM121`, `HMMA.16816.F32.BF16`) with self-verifying `oMGa` PNG receipts (`--verify <file.png>`): `1.62 s` at `512x512`, `1.67 s` with 722-layer rank-32 HyperLoRA, `4.17 s` at `768x768`, and untiled `1536x1024` (`FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer`, `layers=2406`, `payload_bytes=6671227648`, `XID_DELTA=0`).

### Compiler speed and memory (AIEN Crucible v1 & v2)

Measured with runtime bounds checks enabled on every run ([bench/aien_crucible/README.md](bench/aien_crucible/README.md)):

| Suite | Host | Status | Wall / p50 (ms) | Throughput / Peak RSS | Build / Binary |
| --- | --- | --- | ---: | --- | --- |
| Crucible v1 (64 MiB, 3 rounds) | `Linux_aarch64` (DGX Spark) | `EXACT` (`3/3` golden, `7/7` mutants) | `139.80` (min `138.96`) | `457.8 MiB/s` | `3.06 ms` / `15.3 KB` |
| Crucible v1 (64 MiB, 3 rounds) | `Darwin_arm64` (Apple Silicon) | `EXACT` (`3/3` golden, `7/7` mutants) | `184.36` (min `180.00`) | `347.1 MiB/s` | `16.71 ms` / `32.4 KB` |
| Crucible v2 (`pure/standard/ALL`) | `Darwin_arm64` (Apple Silicon) | `14/14 EXACT` (`anti_cheat=PASS`) | `2090.90` (p99 `2561.97`) | `13,408 KiB` RSS (`13.2 MiB`) | `182.63 ms` / `297 KB` |
| Crucible v2 (`pure/standard/ALL`) | `Linux_aarch64` (DGX Spark) | `13/14 EXACT` (`OS_HAS_SHM_ATOMICS=0`) | `433.57` (p99 `434.31`) | `9,440 KiB` RSS (`9.2 MiB`) | `41.85 ms` / `228 KB` |

---

## Independent Verification

Run the release checks below in a disposable checkout of the matching release. The cold bootstrap replaces compiler binaries.

```sh
# 1. Verify v2.1.4 compiler binaries and release manifest
sha256sum -c seed/out/omc.sha256 seed/out/omc-macos.sha256 seed/out/omc-x86_64.sha256 si/release-2.1.4/SHA256SUMS.txt

# 2. Cold-bootstrap the compiler from the 408-byte seed (Linux ARM64)
sh seed/omega-from-seed.sh

# 3. Run compiler qualification, empty-dir strict gate, release governance, semantic effects, and OM-2 suites
sh seed/omc/verify-compiler.sh seed/out/omc
bash seed/omc/gate-release-strict.sh --omc ./seed/out/omc --x86 ./seed/out/omc-x86_64 --macos ./seed/out/omc-macos --full-seed
sh si/release/test_release_gate.sh
sh seed/effects/check.sh
sh seed/qualification/om2/every.sh
```

---

## Scope and What Is Ahead

- **Physical USB `SPARK.EFI` console boot:** `aienux/spark/` QEMU and `mk_qemu_disk.om` checks are `HOST_AND_QEMU_VERIFIED`; the image also boots from an emulated USB stick (`run_usb_boot_qemu.sh`); physical Spark USB boot remains `NOT_RUN` (zero UEFI NVRAM or SPI flash writes).
- **Calibrated inline wattmeter sweep:** Spark GB10 wall power uses 10 W-quantized host UPS readings (`calibration=UNKNOWN`); an idle-host calibrated sweep remains `NOT_RUN`.
- **Additional GPU hardware:** `H200`, `B200`, `MI325X`, `H100`, `Intel Xe`, and `sm_61` v2.0 reruns remain `NOT_RUN`.
- **Native Windows:** `--target x86win` writes a Windows `.exe`, and the compiler itself builds as `omc.exe` ([docs/X86-WIN.md](docs/X86-WIN.md)). Both are `EMULATED`: they pass under Wine and are `NOT_RUN` on Windows itself, which can also run `omc-x86_64` inside WSL 2.
- **Release history and citations:** Release notes live in [v2.1.4](docs/releases/v2.1.4.md), [v2.1.3](docs/releases/v2.1.3.md), [v2.1.2](docs/releases/v2.1.2.md), [v2.1.1](docs/releases/v2.1.1.md), [v2.0.4](docs/releases/v2.0.4.md), [v2.0.3](docs/releases/v2.0.3.md), [v2.0.2](docs/releases/v2.0.2.md), [v2.0.1](docs/releases/v2.0.1.md), [v2.0.0](docs/releases/v2.0.0.md), [v1.7.2](docs/releases/v1.7.2.md), [v1.7.1](docs/releases/v1.7.1.md), [v1.7.0](docs/releases/v1.7.0.md), [v1.6.0](docs/releases/v1.6.0.md), [v1.5.0](docs/releases/v1.5.0.md), [v1.4.0](docs/releases/v1.4.0.md), and [v1.3.0](docs/releases/v1.3.0.md). Compatibility details live in [docs/COMPATIBILITY.md](docs/COMPATIBILITY.md), and citation metadata lives in [CITATION.cff](CITATION.cff).

---

## License & contributing

First-party Omega code and documentation are available under the [MIT License](LICENSE), including the compiler, GPU runtimes, applications and training tools. See [NOTICE](NOTICE) for attribution, separately licensed components and prior releases.

The home of this code is [omegese.com](https://omegese.com) (`git clone https://omegese.com/git/omega-mv.git`). GitHub is a mirror. To contribute, [open a pull request on the mirror](https://github.com/drakestapleton/omega-mv/pulls), or email the output of `git format-patch` to the address below.

Contact: [Drake@aienos.com](mailto:Drake@aienos.com) · [ORCID 0009-0002-6890-7111](https://orcid.org/0009-0002-6890-7111)
