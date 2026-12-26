<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega 2.0: The Realized UNCOL

> **The compiler is the intelligence and it always has been.**

![Omega 2.0 GPU-Native Pure Seeded Omega compiler and NVIDIA DGX Spark Blackwell GB10 driver, hero photograph rendered natively on Blackwell GB10 via Pure Seeded Omega omega-sd-worker-gb10.](docs/img/launch/32-Omega-2-0-Hero.jpg)

In 1958, Melvin Conway and the SHARE committee proposed **UNCOL**: `M` front ends targeting `N` machines through one shared intermediate fabric instead of `M x N` incompatible compiler silos. **Omega 2.0 (`v2.0.4`, `omc`) realizes UNCOL symmetrically on both ends inside one `7.16 MiB` standalone binary on Linux ARM64 (`8.38 MiB` on Linux x86-64, `7.35 MiB` on Apple Silicon macOS) cold-bootstrapped from a 408-byte AArch64 seed** (verified across 6 full-ladder roots including 328-byte x86-64, clean-room `seedE0` with zero-axiom `OMEV02`, and Helix Strands B/C/D, plus the honestly scoped RISC-V RV64 R0..R2 partial ladder):
- **Any Language In (`20` built-in front ends + runtime `--lang-spec <spec.tsv>` + `--print-langs`):** Feed **C, Python, Rust, Go, Zig, JavaScript, CUDA (`__device__` and ordered-cast parsed-AST `__global__`), the [supported Lean subset](docs/COMPATIBILITY.md) (`def` and equational `theorem` inputs), all 12 Omega/IR/MLIR modes, or external languages via TSV (`lua.lang.tsv`, `swift.lang.tsv`)** straight into `omc` -> **11-way byte-identical canonical `OSC1IR` & SHA-256 `SEMANTIC_ID`**.
- **Any Hardware Out (`17` targets + embedded `chips.tsv` + `--print-chips` + `8` single-file GPU drivers + `34` built-in `--build-app` apps):** Compile straight to native CPU/UEFI/RV64/WASM/WGSL/SPIR-V/StableHLO/NKI/GPU machine code, drive all 48 SMs on NVIDIA DGX Spark GB10 directly through the GSP (replacing CUDA), target B300 (`sm_103`), Hopper (`sm_90`), AMD KFD (`gfx942`), and Intel `drm/xe` (`Xe2`/`Xe3`), link bidirectional C `.so` libraries (`bridge-shlib`), or materialize all **34** embedded drivers, Diffusion workers, and LLM engines from an empty folder in `1.56 s` (`1,555 ms`).

**Your coding agent can now write Pure Omega code (or feed C, Python, Rust, Go, Zig, JavaScript, CUDA, or supported Lean syntax) straight into `omc` to talk directly to DGX Spark GB10 through the GSP.**

[Releases](https://github.com/drakestapleton/omega-mv/releases) · [Release notes (v2.0.4)](docs/releases/v2.0.4.md) · [Compatibility](docs/COMPATIBILITY.md) · [What It Is & Agent Setup](#what-it-is-how-we-do-it-and-how-to-set-up-your-coding-agent) · [Spark GPU Driver & UNCOL Guide](docs/SPARK-GPU-DRIVER.md) · [Start in 6 Steps](#start-in-6-steps-users-and-coding-agents) · [Start here](#start-here-how-omega-works-in-3-plain-english-ideas) · [Handbook](docs/handbook/README.md) · [Prompt Kit](docs/PROMPT-KIT.md) · [System Prompt](si/harness/prompts/OMEGA-SYSTEM-PROMPT.md) · [Release Metadata](si/release/CURRENT.tsv)

---

## What It Is, How We Do It, and How to Set Up Your Coding Agent

### What Omega 2.0 Is

Omega 2.0 (`omc`, `v2.0.4`) is one standalone compiler binary (`7.16 MiB` / `7,505,944` bytes on Linux ARM64, `7.35 MiB` on Apple Silicon macOS, `8.38 MiB` on Linux x86-64) cold-bootstrapped from an auditable 408-byte seed. It replaces the multi-gigabyte CUDA compiler, developer toolkit, and userspace driver stack on NVIDIA DGX Spark (Blackwell GB10) while unifying **20 built-in modes** (8 external source modes plus 12 internal Omega/IR/MLIR modes, plus runtime `--lang-spec <spec.tsv>`) with **17 hardware targets** (`--target` plus `--print-chips`), with **34 native applications** built directly inside `omc` so nothing needs to sit next to it. See [docs/COMPATIBILITY.md](docs/COMPATIBILITY.md) for tested syntax, entry points, target coverage, and limits.

### How We Do It (4 Concrete Steps)

1. **Direct 128-bit Blackwell SM121 SASS and compile-time silicon proofs inside `omc`:** Whether you write Pure Seeded Omega or feed C, Python, Rust, Go, Zig, JavaScript, CUDA (`__device__` and parsed-AST `__global__`), the Lean subset, or a runtime `--lang-spec` language, `omc` lowers inputs to canonical `OSC1IR` with an identical SHA-256 `SEMANTIC_ID` and emits raw 128-bit SM121 SASS directly. Before outputting code, `omc` runs compile-time address-WAR checks (`sm121_addresses.om`), enforces hardware latency floors (`>= 6` cyc ALU, `>= 22` cyc BF16 `HMMA`, `>= 29` cyc NVFP4 `OMMA.SF`), and seals every Tile kernel with SHA-256, a 96-byte `OM3C01` certificate, and an `HXP1` capsule.
2. **Mode A (`driver spark`, stock DGX Spark Ubuntu with no reboot):** A single `.om` file compiles host CPU machine code, 128-bit SM121 SASS, a 384-byte `QMDv5` descriptor, the `CB0` constant bank, GPFIFO pushbuffers, and direct Linux NVRM/UVM ioctls to the RISC-V GSP usermode doorbell (`+0x90`) into one `~70-100 KB` static ELF in `5-11 ms`.
3. **Mode B (`omc --build-app spark-vfio-boot` and `spark-vfio-compute`, direct Linux VFIO + ARM SMMUv3 -> GSP-RM):** Uses an opt-in in-memory early-initrd ACPI IORT `RMR_NODE idx=50` override (no UEFI NVRAM or SPI flash writes), binds 9 MSI-X vectors, transmits the 868-byte SEC2 `COTv2` packet booting the host's signed `gsp_ga10x.bin`, drives GSP-RM RPC rings and 5-level Blackwell GMMU VER3 page tables (`PCF=0x11`), and rings BAR0 doorbell `0x00BB0090` directly behind fail-closed anti-FLR checks and shared custody quarantine.
4. **34 embedded apps, multi-vendor GPUs, and bidirectional C `.so` bridge:** Materialize AMD (`driver amd-kfd`, `gfx942`), Intel (`driver intel-xe`, `Xe2`/`Xe3`), Blackwell Ultra B300 (`sm_103`), Hopper (`sm_90`), WebGPU/SPIR-V/WASM, bidirectional ELF64 shared-library linking (`bridge-shlib`), Omega Diffusion (Ultra-HD Image, HyperLoRA, 60fps Cinema Video, 48 kHz Sound), and the native GB10 LLM engine directly from an empty directory via `omc --build-app <name>`.

### What to Do With Your Coding Agent (60-Second Setup)

Works out of the box with **Claude Code, Codex, Gemini CLI, Cursor, or Antigravity (AGY)**.

1. **Give your agent 1 binary + 3 docs already in this repo:**
   - Binary: `seed/out/omc` (Linux ARM64 / DGX Spark), `seed/out/omc-macos` (Apple Silicon), or `seed/out/omc-x86_64` (Linux x86-64 / WSL 2).
   - Docs: [docs/SPARK-GPU-DRIVER.md](docs/SPARK-GPU-DRIVER.md), [docs/PROMPT-KIT.md](docs/PROMPT-KIT.md), and [si/harness/prompts/OMEGA-SYSTEM-PROMPT.md](si/harness/prompts/OMEGA-SYSTEM-PROMPT.md).
   - No IDE plugins, Python virtualenv, or CUDA SDK are required (optional `omega-mcp` is available if you already run MCP servers).
2. **Have your agent run the 4-step self-verification loop on every change:**
   - **(i) Probe silicon safely:** `./omc --gpu-doctor` (read-only check across NVRM/GSP, VFIO/IORT, AMD `/dev/kfd`, and Intel `/dev/dri/renderD*`).
   - **(ii) Compile with structured diagnostics:** `OMC_DIAGNOSTICS=1 ./omc --out prog < prog.om` (use `OMC_DIAGNOSTICS=2` for line/column/span + digests, `OMC_RECEIPT=1` for build receipts, or `--mode cuda|c|python|rust|go|zig|js|lean` / `--lang-spec <spec.tsv>` for UNCOL inputs).
   - **(iii) Inspect emitted GPU machine code:** `./omc --disasm sm121 --pairs < k.sass` and `./omc --inspect-cubin < k.cubin`.
   - **(iv) Prove offline before touching hardware:** Always run `./prog --host-only` (exit `0`, no GPU opens) before running `./prog --run` on physical DGX Spark GB10 with CPU parity checks.
3. **Copy-paste starter prompt (works on both DGX Spark and a Mac/x86 laptop):**

```text
You have the Omega 2.0 compiler binary `omc` (`seed/out/omc`, `seed/out/omc-macos`, or `seed/out/omc-x86_64`).
Read `docs/SPARK-GPU-DRIVER.md`, `docs/PROMPT-KIT.md`, and `si/harness/prompts/OMEGA-SYSTEM-PROMPT.md` first.
1. Run `./omc --gpu-doctor` (read-only) to see whether a live DGX Spark GB10 GPU is attached or if you are offline on a Mac/x86 laptop.
2. Write either a single-file Pure Seeded Omega program (`om2` + `driver spark` + `kernel ... target sm121 chip sm121` or `spark_load_sass`) OR feed `--mode cuda|c|python|rust|go|zig|js|lean` / `--lang-spec <spec.tsv>`.
3. Compile with `OMC_DIAGNOSTICS=1 ./omc --out prog < prog.om` (pass `--target a64macos` on macOS or `--target x86linux` on x86-64 for host tools), and inspect GPU outputs with `./omc --disasm sm121 --pairs` and `./omc --inspect-cubin`.
4. Support `--host-only` (offline verification with exit 0 and no GPU opens) and `--run` (live GB10 execution with exact CPU parity checks). Always pass `--host-only` first; run `--run` only when `--gpu-doctor` reports a ready GB10.
```

4. **What you need on your machine:**
   - **Stock DGX Spark Ubuntu (Mode A):** Nothing extra to install and no reboot. `driver spark` talks directly to `/dev/nvidiactl`, `/dev/nvidia0`, and `/dev/nvidia-uvm` through the GSP.
   - **DGX Spark Direct VFIO (Mode B, opt-in):** Early-initrd `iort.aml` generated by `omc --build-app spark-iort-patch` (in-memory only, no UEFI/SPI flash writes) plus the host's stock `/lib/firmware/nvidia/580.173.02/gsp_ga10x.bin`.
   - **Any Mac, Linux x86-64, WSL 2, or ARM64 laptop:** All 20+ UNCOL front ends, SM121/SM103 SASS emission, `--disasm sm121`, `--cubin`, `--inspect-cubin`, Evidentia `.evp` proof checks, WASM/WGSL/SPIR-V emission, and portable `--build-app` tools (`ommp-morph`, `oxir-check`, `rv64-sim`, plus `bridge-shlib` on Linux) run offline (`HOST_VERIFIED`).

---

## Start in 6 Steps (Users and Coding Agents)

### Step 1: Verify one binary (or cold-build from 408 bytes in `2.80 s` / `2,800 ms`), works straight from an empty folder

The digests below pin the **`omega-mv` monorepo reference build** (`si/release/CURRENT.tsv`). The ARM64 reference binary size is not universal; exact sizes vary by architecture and distribution (see [docs/COMPATIBILITY.md](docs/COMPATIBILITY.md) for supported syntax per language mode, explicit integer `main` entry points, runtime limits, tested target combinations, and measured standalone MIT sizes). Users of the SPDX-normalized standalone MIT `drakestapleton/omega-compiler` distribution verify their distribution's own `seed/out/{omc,omc-macos,omc-x86_64}.sha256` sidecars (source bootstrap) or GitHub Release archive `SHA256SUMS.txt` (prebuilt tarballs).

| Host Binary | Architecture & Format | Monorepo Reference Size (`v2.0.4`) | Monorepo Reference SHA-256 (`si/release/CURRENT.tsv`) |
| --- | --- | ---: | --- |
| `seed/out/omc` | Linux AArch64 static ELF64 (DGX Spark, Pi 5, ARM64) | `7,505,944` B (`7.16 MiB`) | `9f4b27ad09d5f7016b11beb22a0517377d06ab81f6bdfc233c1df297c75a2af7` |
| `seed/out/omc-macos` | Apple Silicon arm64 Mach-O (`LC_CODE_SIGNATURE`) | `7,711,264` B (`7.35 MiB`) | `cf173afa44c843458ad34418be2e700780268edf49b948e2fc10f33133e9e645` |
| `seed/out/omc-x86_64` | Linux x86-64 / WSL 2 static ELF64 | `8,791,419` B (`8.38 MiB`) | `fea6e96eea8d836bc78aaab57445cdaf710821b5d146b59b9cd976ee95e861d8` |
| `seed/omc/omc.om` | Rung-5 self-hosted compiler source | `897,454` B | `e4a1631cd390222ec963aa38b1b2b05c6601b34bab7c006a095e2ec2ca401e6a` |

```sh
# Save checkout root ($REPO) and pick the host compiler + target for your OS/CPU
REPO="$PWD"
case "$(uname -s):$(uname -m)" in
  Linux:aarch64|Linux:arm64) OMC="$REPO/seed/out/omc";        HOST_TARGET="a64linux" ;;
  Darwin:arm64)              OMC="$REPO/seed/out/omc-macos";  HOST_TARGET="a64macos" ;;
  Linux:x86_64)              OMC="$REPO/seed/out/omc-x86_64"; HOST_TARGET="x86linux" ;;
  *) echo "Unsupported host: $(uname -s):$(uname -m)" >&2; exit 1 ;;
esac
mkdir -p /tmp/omc-empty && cp "$OMC" /tmp/omc-empty/omc && cd /tmp/omc-empty
```

### Step 2: Inspect attached silicon (`./omc --gpu-doctor`)

```sh
./omc --gpu-doctor
```

### Step 3: Emit verified SM121 / SM103 SASS, audit with `--disasm sm121`, or lower CUDA `.cu` straight to cubin

```sh
# Binary-only inside /tmp/omc-empty (0 files beside omc; works on all 3 hosts)
./omc --target sm121 --op rope_f32 --out rope.sass < /dev/null
./omc --target sm103 --op vecadd_sm103 --out vec_b300.sass < /dev/null
./omc --disasm sm121 --pairs < rope.sass

# Lower checkout CUDA __global__ .cu straight to SM121 cubin (monorepo $REPO examples/uncol/)
./omc --mode cuda --target sm121 --cubin --out vecadd.cubin < "$REPO/examples/uncol/vecadd.cu"
./omc --inspect-cubin < vecadd.cubin
```

### Step 4: Build any of the 34 built-in apps, drivers, and libraries from an empty folder (`1.56 s` total)

```sh
# Inspect embedded catalog and target chip table on all 3 hosts
./omc --build-app list
./omc --print-chips > chips.tsv

# Portable host apps (pass --target "$HOST_TARGET" so x86-64 builds ELF64 x86-64 and macOS builds arm64 Mach-O)
./omc --build-app ommp-morph --target "$HOST_TARGET" --out ommp-morph && chmod +x ommp-morph
./omc --build-app bridge-shlib --target "$HOST_TARGET" --out bridge-shlib && chmod +x bridge-shlib
if [ "$HOST_TARGET" = "a64macos" ]; then codesign -s - -f ommp-morph bridge-shlib; fi
./ommp-morph selftest --chips chips.tsv

# Linux-hosted GPU runtime apps (run on Linux ARM64 or x86-64; refused on macOS with error 25 due to Linux syscalls)
if [ "$HOST_TARGET" != "a64macos" ]; then
  ./omc --build-app amd-kfd-launch --target "$HOST_TARGET" --out amd-kfd-launch && ./amd-kfd-launch --selftest
  ./omc --build-app intel-xe3-launch --target "$HOST_TARGET" --out intel-xe3-launch && ./intel-xe3-launch --selftest
  ./omc --build-app diffusion-parity --target "$HOST_TARGET" --out diffusion-parity && ./diffusion-parity --audit
fi
```

### Step 5: Digest 20+ languages (plus ANY language via `--lang-spec`) and target 17 machines (plus ANY chip via `--chips`)

```sh
# Return to the monorepo root ($REPO) to run checkout examples across 11 languages
# (standalone MIT omega-compiler distributions ship these fixtures alongside their own sidecar checksums)
cd "$REPO"
"$OMC" --mode c --sem-id < examples/uncol/mix.c
"$OMC" --mode python --sem-id < examples/uncol/mix.py
"$OMC" --mode rust --sem-id < examples/uncol/mix.rs
"$OMC" --lang-spec examples/uncol/lua.lang.tsv --sem-id < examples/uncol/mix.lua
```

For the supported Lean subset, see the [UNCOL examples](docs/SPARK-GPU-DRIVER.md). The compiler can translate equational theorem inputs with `--mode lean --emit-evp`. Verify the output separately with the Evidentia kernel.

### Step 6. Check the shipped compiler and release requirements

Before publication, require a live pass on **each** of Linux ARM64, Apple Silicon macOS, Linux x86-64 and an NVIDIA GPU. The [release instructions](si/release/README.md) explain how each runner records its result and how the publication job checks all four.

```sh
cd "$REPO"
# Monorepo reference verification (standalone MIT users verify their own seed/out/omc*.sha256 or archive SHA256SUMS.txt)
sha256sum -c seed/out/omc.sha256 seed/out/omc-macos.sha256 seed/out/omc-x86_64.sha256 si/release-2.0.4/SHA256SUMS.txt
sh si/release/test_release_gate.sh
# Linux AArch64 full compiler & empty-directory qualification gates:
sh seed/omc/verify-compiler.sh seed/out/omc
bash seed/omc/gate-release-strict.sh --omc ./seed/out/omc --x86 ./seed/out/omc-x86_64 --macos ./seed/out/omc-macos --full-seed
```

---

## What is new in Omega 2.0 (`v2.0.0`)

![Omega 2.0 GSP architecture showing Mode A single-file driver spark and Mode B direct VFIO/SMMUv3 GSP dispatch onto 48-SM Blackwell GB10.](docs/img/launch/35-Omega-2-0-GSP-Architecture.jpg)

1. **Symmetric UNCOL (`20` built-in front ends + runtime `--lang-spec` -> `17` hardware targets + embedded `chips.tsv`):** C, Python, Rust, Go, Zig, JavaScript, CUDA (`__device__` & ordered-cast 6-variant `__global__`), the Lean subset (`def` and equational `theorem` inputs), Lua, Swift, and native OM-2 all produce **11-way byte-identical `OSC1IR` & SHA-256 `SEMANTIC_ID`** (`mix=aa60c27f6fcee62a...`, `gcd=0cea6d588fb2f087...`; `test_uncol_front.sh` `13/13`, `63` neg, `54/54` mutants, `24/24` meta).
2. **Complete DGX Spark GB10 GPU Compiler & Direct GSP Driver Inside `omc`:** Single-file `driver spark[-nvrm|-blas|-dnn|-math|-all]`, `driver amd-kfd`, and `driver intel-xe` plus `kernel ... target sm121 chip sm121` compile host + 128-bit Blackwell SM121 SASS + static address/stall verification (`sm121_addresses.om`) + `OM3C01`/`HXP1` into one static ELF in `5-11 ms`, alongside built-in `--disasm sm121 [--pairs]` (392 forms), `--cubin`, `--inspect-cubin`, `--gpu-doctor`, and Mode B direct VFIO/SMMUv3 -> SEC2 COTv2 -> GSP-RM (`spark-vfio-boot` `247,300` B, `spark-vfio-compute` `294,972` B, `130` neg + `5` trace controls, canonical physical anti-FLR & `O_EXCL|O_NOFOLLOW` dual quarantine custody). See [docs/SPARK-GPU-DRIVER.md](docs/SPARK-GPU-DRIVER.md) and [gpu/spark/LEGAL.md](gpu/spark/LEGAL.md).
3. **34 Built-In Empty-Directory Apps (`--build-app`), Bidirectional C `.so` Bridge & Raspberry Pi 5 Aienux Modules:** Materialize Mode B VFIO drivers (6), Omega Diffusion SDXL/HyperLoRA + 60fps LTX-2.3/OMAV01 Video + 48 kHz BigVGAN Sound workers (5), Native GB10 LLM Engine (1), CUDA compatibility `.so` emitters (4), bidirectional C/FFI/`.so` bridge `bridge-{shlib,native,toc}` (3), GPU dev tools (4), multi-vendor AMD/Intel/SPIR-V launchers (7), and `ommp-morph`/`oxir-check`/`rv64-sim`/`pjrt-x86-emit` (4) directly from memory inside `omc` in `0.37-1.56 s`. Omega 2.0 also folds in Pure Seeded Omega Raspberry Pi 5 Aienux foundations: [`aienux/pi5/hailo/`](aienux/pi5/hailo/README.md) (AI HAT+ Hailo-8/8L/10H PCIe1 ECAM driver & deterministic `BOOTAA64.EFI` probe, `HOST_VERIFIED` / `EMULATOR_VERIFIED`, `PI5_SILICON=NOT_RUN`) and [`aienux/pi5/dory2/`](aienux/pi5/dory2/README.md) (Dory 2.0 4B NVFP4/MXFP8 Milestone 1 packer, tokenizer, and inference engine plus Milestone 2 `aienux/pi5/dory2/m2/` 116 KiB bare-metal `BOOTAA64.EFI` with 48-bit EL1h W^X MMU, pure-MMIO GICv2 `dit=0 icc=0 ich=0 svc0=0`, 4-core Cortex-A76 PSCI SMP, and parallel BF16/MXFP8/NVFP4 GEMV, `HOST_VERIFIED` + `EMULATOR_VERIFIED` QEMU 4-core `3/3 PASS`, `PI5_SILICON=NOT_RUN`, M3-M5 pending).
4. **Fail-Closed Verification All the Way Down (Seven-Seed Matrix & Zero Regression on Frozen Rung-5 `omc.om`):** Preserves Omega 1.7.2's `-53.7%` x86-64 hot-loop codegen (`for_clamp_sound.omev2` `decls=31`, `rg_ubnd_sound.omev2` `decls=20`, `axiom_mask=0`, safety traps `101..109` always on), verifies **6 full-ladder cold-birth seeds** (`seed0` AArch64, `seed0_x86_64` x86-64, clean-room `seedE0` with zero-axiom `OMEV02`, Helix `seedB0` Direct + Double Helix Twist, `seedC0` Direct + Trickster-NG Twist, `seedD0` Bytecode VM) plus the honestly scoped **RISC-V RV64 R0..R2 partial ladder** (`seed0_rv64i`: `PARTIAL_LADDER`, `NO_OM4_RV64`, `NO_OMC_RV64_SELF_HOST`; see [seed/challenge/CHALLENGE.md](seed/challenge/CHALLENGE.md)), and passes `verify-compiler.sh` **`14/14`** (`1,092`-file `composition_manifest_sha256` `2c9f63c61ae0...`, AIEN Crucible 64 MiB baseline parity **`min 138.96 ms` on Final Round 13 `--gb10` / `139.08 ms` on `verify-compiler.sh` vs `139.29 ms` base**), `gate-release-strict.sh --full-seed` **`76/76`** (`30` neg), `test-release-strict-mutants.sh` **`47/47`** strict-gate mutants, `test_release_gate.sh` **`32/32`** governance mutants, `si/seed-challenge/test.om` **`27/27`**, PR #102 `gpu/tsnc/tsnc_gate.om` (`10/10` neg, `11/11` mutants), and Pi 5 `test_hailo_pci.sh` (`5/5` mutants), `test_dory2_pi5.sh` (`5/5` mutants) & `m2/test_dory2_m2.sh` (`5/5` mutants, QEMU 4-core `3/3`).

### Historical Omega 2.0.0 hardware receipts

These results belong to the [earlier build](docs/releases/v2.0.0.md). Each release must meet the [hardware minimum](si/release/README.md) again.

- **Live 48-SM Blackwell GB10 (`--gb10`):** **`82/82 PASS`** (`FULL_WORKLOAD_GPU_PASS`, `workload_kind=gemm`, `payload_bytes=409600`, `gemm_shape=4096x2x16_mxfp4_moe`, `XID_DELTA=0`, window `20261226T023738Z-07576e`, `crucible_ms=138.96`; verifies `01_vecadd_spark` `MICROKERNEL_SASS_PASS` + `02_tile_mxfp4_spark`, `03_bf16_hmma_spark`, and empty-dir `diffusion-parity` `FULL_WORKLOAD_GPU_PASS` with monotonic `sudo -n dmesg` `XID_DELTA=0`).
- **Native Apple Silicon macOS (`arm64`):** `NATIVE_MACOS_FIXPOINT=BIT_EXACT` + `GATE-MACOS-LIB PASS 18/18`.
- **Native x86-64 Linux (GitLab CI `linux-x86_64-seed-verify`):** `ALL_X86_64_SEED_VERIFY_PASS` (`27/27` + `crucible_x86_64 3/3 + 7/7`).

### Honest Seven-Seed Verification Matrix (Pin `0ed6a73bcb7e`)

| Seed | Root Source | Honest Ladder Scope & Verdict | Standalone Gate |
| --- | --- | --- | --- |
| `seed0` (AArch64) | `seed/rung0/seed0.hex` (`408 B`) | `FULL_LADDER_VERIFIED`, `HOST_VERIFIED` (`omc_uni` `b6ae8265fecd...`, `7,285,292` B + 3-host cross-emit; native Apple Silicon `NATIVE_MACOS_FIXPOINT=BIT_EXACT` + `GATE-MACOS-LIB PASS 18/18`) | `sh seed/challenge/test-seed-a64.sh` |
| `seed0_x86_64` (x86-64) | `seed/substrate/m2_multi_isa/seed0_x86_64.hex` (`328 B`) | `FULL_LADDER_VERIFIED`, `HOST_VERIFIED` (native x86-64 GitLab runner `linux-x86_64-seed-verify` `ALL_X86_64_SEED_VERIFY_PASS` `27/27` + `crucible_x86_64 3/3 + 7/7`) + `EMULATOR_VERIFIED` (`qemu-x86_64` on Spark; `omc_uni` `7d543cafbcf8...`, `8,507,035` B) | `sh seed/challenge/test-seed-x86.sh` |
| `seedE0` (Clean-Room AArch64) | `seed/substrate/m1_authorship/seedE0.hex` (`608 B` W^X) | `FULL_LADDER_VERIFIED`, `HOST_VERIFIED`, `OMEV02 axiom_mask=0` (`evidentia_root 5d08d81390b1...`) | `sh seed/challenge/test-seed-e0.sh` |
| `seedB0` (Helix Strand B) | `seed/helix/rung0/seedB0.b0` (`396 B` W^X) | `FULL_LADDER_VERIFIED`, `HOST_VERIFIED` (Direct + Double Helix Twist `omB2 -> ng_B -> A_fast_B` `866,716` B -> `omc_uni`) | `sh seed/challenge/test-seed-b0.sh` |
| `seedC0` (Helix Strand C) | `seed/helix/strand3_trickster/seedC0.c0` (`404 B` W^X) | `FULL_LADDER_VERIFIED`, `HOST_VERIFIED` (Direct + Trickster-NG Twist `omC2 -> ng_C -> A_fast_C` -> `omc_uni`) | `sh seed/challenge/test-seed-c0.sh` |
| `seedD0` (Helix Strand D) | `seed/helix/strand4_ascetic/seedD0.d0` (`404 B` W^X) | `FULL_LADDER_VERIFIED`, `HOST_VERIFIED` (Bytecode VM `hexD1 -> omD2_vm` -> `omc_uni`) | `sh seed/challenge/test-seed-d0.sh` |
| `seed0_rv64i` (RISC-V RV64) | `seed/substrate/m2_multi_isa/seed0_rv64i.hex` (`372 B`) | `PARTIAL_LADDER`, `RUNG0_VERIFIED`, `RUNG1_VERIFIED`, `RUNG2_VERIFIED`, `EMULATOR_VERIFIED`, `SIMULATOR_VERIFIED`, `RTL_SIM_IVERILOG`, `NO_OM4_RV64`, `NO_OMC_RV64_SELF_HOST` (R0..R2 + bounded OSC1IR 32 KiB `--target rv64`; not a full `omc` ladder) | `sh seed/challenge/test-seed-rv64.sh` |

![Omega 2.0 four-layer verification and measured speed infographic across cold seed, single-file compile, native ELF boot, and live 48-SM Blackwell GB10.](docs/img/launch/34-Omega-2-0-Speed-Infographic.jpg)

Full details, hashes, and verification receipts live in [docs/releases/v2.0.4.md](docs/releases/v2.0.4.md) and [docs/COMPATIBILITY.md](docs/COMPATIBILITY.md) (prior [v2.0.3](docs/releases/v2.0.3.md), [v2.0.2](docs/releases/v2.0.2.md), [v2.0.1](docs/releases/v2.0.1.md), [v2.0.0](docs/releases/v2.0.0.md), [v1.7.2](docs/releases/v1.7.2.md), [v1.7.1](docs/releases/v1.7.1.md), [v1.7.0](docs/releases/v1.7.0.md), and [v1.6.0](docs/releases/v1.6.0.md) notes stay frozen).

---

## Start here: How Omega works in 3 plain-english ideas

![How Omega bootstraps from a 408-byte seed to a complete verified computing stack.](docs/img/launch/21-Seed-To-Stack.jpg)

1. **A 408-byte auditable seed solves "trusting trust":** Most software relies on giant binary compilers nobody can inspect by hand. Omega builds its entire unified 3-host compiler (`Linux ARM64`, `Apple Silicon macOS`, and `Linux x86-64`) cold from a human-readable 408-byte AArch64 seed (328 bytes on x86-64). Four independent paths rebuild the exact same compiler binary byte for byte.
2. **Direct-to-silicon compilation:** Omega compiles straight to native CPU machine code and direct GPU instructions (Blackwell SM121, Hopper SM90, AMD CDNA3/RDNA, Intel Xe, and SPIR-V). Cold-start binaries are measured in kilobytes and megabytes instead of tens of gigabytes.
3. **Math-checked verification with bounds checks always on:** Runtime bounds checks never turn off in production. Compiler safety is checked by **67/67** zero-axiom Evidentia `OMEV02` proofs, **102/102** semantic ELF syscall/effect checks, **31/31** OM-2 qualification suites (`1,642` cases, `77` mutants), and Pure-Omega static analysis (`omega-inspector`).

---

## Inside the monorepo: What every folder does

![Historical Omega 1.5 monorepo baseline across 8 verified layers and 178 consolidated repositories.](docs/img/launch/23-Omega-1-5-Ecosystem.jpg)

Every folder in `omega-mv` plays one clear role, with 2,427 registered Pure-Omega units verified 2x-deterministic across all 8 layers:

| Folder | Plain-English Role | Verified Scale |
| --- | --- | --- |
| `seed/` | The 408-byte seed chain, self-hosted compiler (`seed/omc/omc.om`), 3-host binaries (`seed/out/omc*`), effect checker (`seed/effects/`), and OM-2 qualification suites. | Cold Rung-0..6 fixpoint PASS; `102/102` effects; `31/31` OM-2 suites |
| `gpu/` | Direct-to-metal GPU compiler (`gpu/tile/{sm121,spirv,targets}/`), userspace drivers (`gpu/driver/{vfio,stream,synapse}/`), AMD/Intel backends, and head-to-head runners (`gpu/head-to-head/`). | `498` + `79` GPU units PASS; `5/5` stream `OMEV02` proofs |
| `proofs/` | Native Evidentia `OMEV02` proof verifier (`proofs/evidentia/`), cubical `OMRB01` kernel, and whole-stack formal invariants. | `8/8` units PASS; `67/67` repo zero-axiom `OMEV02` replays |
| `core/` | Sovereign core runtime, Omega Droids & 6-view Studio cockpit (`core/droids/cockpit/`), Loom certification, Physis physics, Cortex semantic memory, and Omega Immortal. | `86/86` units PASS; `12/12` live cockpit gate |
| `protocol/` | Sovereign networking and forge protocols: Interplane native landing, Bazinga consensus ledger, Halo, Droid-Net, Telepathy, UOR-GPU, and Pure-OM TLS 1.3 (`om/tls/`). | `56/56` units PASS; `UOR_GPU_GATE_PASS`; Linux + macOS TLS 1.3 |
| `apps/` | Everyday Pure-Omega applications: Omega Studio (`apps/omega-studio/`), Fleet Watch + Manager Droid + Studio Tools (`apps/fleet-watch/`), Mind4D Owl Library (`apps/mind4d/`), Refinery, `omega-play` (`5/5`), Principia, and public web sites. | `199/199` units PASS; `omega-play` `15/15` gate |
| `aienux/` | Bare-metal and userspace OS layer for AienOS: Spark UEFI boot image builder (`mk_qemu_disk.om`), supervisor, immune guard, and NIC drivers. | QEMU + `mk_qemu_disk.om` `HOST_AND_QEMU_VERIFIED` |
| `si/` | Sovereign Intelligence tooling: 32-tool `omega` CLI (`si/harness/om/`), `omega-inspector`, `receipt_lint.om`, native macOS/Linux `execution_guard`, architecture registries (`98` magics), Homebrew & VS Code packages. | `542/542` units PASS; `V15_HARNESS_TOOLS_GATE PASS` |
| `bridge/` | Interop bridges for existing formats and engines (GGML, PyTorch/StableHLO, TensorFold, Babel, llama.cpp). | `183/183` units PASS |
| `research/` | 44 consolidated frontier science, formal math, physics, and algorithmic research packages in Pure Omega. | `776/776` units PASS |

---

## Everyday tools: `omega` CLI & Omega Studio

Since the v1.5.0 monorepo baseline, everyday developer and operator tools live directly in the repository as standalone Pure Seeded Omega binaries:

- **32-tool `omega` CLI (`si/harness/om/`):** Native Pure-Omega coding CLI with Pure-OM-2 RFC 8446 TLS 1.3 `web_fetch` and `web_search`, `--no-web` offline mode, `/web` interactive commands, router model aliases (`default`/`tier2`), and `--trace-file` JSONL audit logging.
- **Unified 6-view Omega Studio Cockpit (`core/droids/cockpit/`):** Local HTTP/SSE studio hub (`studio_ops.om`, `hub_http.om`, `mac_control.om`) with live Loom tool dispatch, 1-click patch apply + byte-exact `OMBTJ01` undo, `OMCG01` safety guardrails, and native macOS AppKit support.
- **Manager Droid & `:18765` Studio Tools Server (`apps/fleet-watch/fleetd/`):** Pure-OM-2 Manager/Status Droid (`manager_droid.om` + HTTP/cron hooks) and loopback `:18765` Studio Tools Server (`studio_tools_core.om`, `studio_tools_main.om`) alongside live `:18500` `fleetd` service health probes and comms deduplication.
- **Pure-OM TLS 1.3 Server & macOS Transport (`om/tls/`):** Standalone RFC 8446 TLS 1.3 client and server compiling to both Linux ARM64 ELF and Apple Silicon ARM64 Mach-O (`OMEGA_TLS13_GATE PASS` and live macOS `curl --cacert` interop `OMEGA_MACOS_TLS13_OK`).

---

## Read your first Omega program & try it in 60 seconds

Omega uses plain, unambiguous words (`fn` starts a function, `to` names the return type, `ret` returns a value, `end` closes a block, and `note` introduces a comment line) with no hidden macros or implicit coercions. Prepend `target a64macos` on Apple Silicon macOS or `target x86linux` on x86-64/WSL 2 (omit for the Linux ARM64 default):

```text
note Define a function taking int `a` and returning int (prefix arithmetic: a + 2)
fn add_two a int to int
  ret add a 2
end
note Program entry point returning exit status 7 to the OS
fn main to int
  ret add_two 5
end
```

**1. Compile and run in one command (returns exit status `7`)**

```sh
# Apple Silicon macOS
printf 'target a64macos\nfn main to int\nret 7\nend\n' > seven.om
seed/out/omc-macos < seven.om > seven && codesign -s - -f seven && chmod +x seven && { ./seven; echo $?; }

# Linux ARM64 (e.g. DGX Spark, Raspberry Pi 5, AWS Graviton)
printf 'fn main to int\nret 7\nend\n' > seven.om
seed/out/omc < seven.om > seven && chmod +x seven && { ./seven; echo $?; }

# Linux x86-64 or Windows WSL 2
printf 'target x86linux\nfn main to int\nret 7\nend\n' > seven.om
seed/out/omc-x86_64 < seven.om > seven && chmod +x seven && { ./seven; echo $?; }
```

**2. Or paste this into your coding agent**

```text
Clone https://interplane.io/drakestapleton/omega-mv (or use the latest release archive).
Verify seed/out/omc-macos.sha256 (or omc.sha256 on ARM64 Linux, omc-x86_64.sha256 on x86-64/WSL 2).
Compile and run hello.om, arrays.om, and contract_requires.om (expect exit 109) from si/harness/examples/ in a temp folder and print the outputs.
```

See the [16-prompt Agent Prompt Kit](docs/PROMPT-KIT.md) for UNCOL, DGX Spark GPU driver, TLS server, and proof verification recipes.

---

## Measured benchmarks (speed, energy & Crucible v1/v2)

### Real-world AI inference (vs vLLM and SGLang)

All numbers below come from full transformer runs on physical GPUs with exact FP8 weights. Deep kernel breakdowns and raw logs live inside each linked receipt.

| Hardware & model | Date | Omega speed | vs vLLM / SGLang | Cold start & footprint | GPU memory |
| --- | --- | ---: | ---: | --- | --- |
| [**NVIDIA H200 SXM**](docs/evidence/do-h2h-h200-tile-sm90-20261216/RECEIPT.md) (`Qwen3.8-27B-FP8`) | Dec 16 | **105.5 tok/s** | vs 102.5 / 102.0 | **12.8 s** (20.3x faster), **25.4 MB** vs 10.0 GB / 16.2 GB | **~30 GiB** vs 136.7 / 120.8 GiB |
| [**DGX Spark GB10**](docs/evidence/spark-gb10-q36-fp8-h2h-20261216/RECEIPT.md) (`Qwen3.6-35B-A3B-FP8`) | Dec 16 | **52.2 tok/s** | vs 51.2 / 50.5 | **6.05 s** first token (3.0x faster); **11.0 s** warm (33.3x), **47.9 s** cold (7.7x); **1.04 MB** binary | Unified 128 GiB host |
| [**AMD MI325X**](docs/evidence/do-h2h-mi325x-vllm-sglang/SUMMARY.md) (`Qwen3.8-27B-FP8`) | Dec 13 | **107.6 / 108.4 tok/s** | vs 39.5 / 93.2 (2.72x / 1.16x) | **7.2 s** cold start (33x-43x faster), **1.01 MB** vs 23.0 / 25.5 GB | **~30 GiB** vs 227.1 / 217.2 GiB |

**Scope:** All three paired runs are `FULL_WORKLOAD_GPU_PASS` (`workload_kind=decode`; `payload_bytes=27520000000` `layers=64` `tokens=256` on H200 `XID_DELTA=0` and `payload_bytes=28991029248` on MI325X `AMD_RAS_DELTA=0`; `payload_bytes=34700000000` `layers=40` `tokens=5379` on Spark GB10 `XID_DELTA=0`). Live v1.5.0 GB10 Tile Wave C ([receipt](docs/evidence/v15-m2b-tile-wavec/RECEIPT.md)) and `omega-helix` `sp2_chord_apply` + `.omk-1024` ([receipt](docs/evidence/v15-gb10-helix-chord/RECEIPT.md)) are also verified `FULL_WORKLOAD_GPU_PASS` with `XID_DELTA=0`.

### Native Ultra-HD Image Generation on Blackwell GB10 (`apps/omega-diffusion/`)

A single **`365 KB` static Pure-Omega binary** compiled from the 408-byte seed executes all **2,406 SDXL tensors** (`586` Dual CLIP + `1,680` UNet + `140` VAE) directly on owned DGX Spark NVIDIA Blackwell GB10 (`SM121`, `HMMA.16816.F32.BF16` Tensor Cores, Linux open kernel modules `580.173.02` + signed GSP firmware). Every PNG carries an IEEE-CRC-32 self-verifying `oMGa` provenance receipt (`--verify <file.png>`).

![1536x1024 Ultra-HD alpenglow sunrise over Torres del Paine granite spires mirrored in a turquoise glacial lake in Patagonia, rendered natively on NVIDIA Blackwell GB10 by our 365 KB Pure-Omega omega-sd-worker-gb10 binary.](apps/omega-diffusion/img/awe-patagonia-1536x1024.jpg)

| Himalayan Snow Leopard (`1536x1024`, `omega_ultra`) | Kyoto Gion Twilight Rain (`1536x1024`, `omega_ultra`) | Lofoten Aurora Borealis (`1536x1024`, `omega_ultra`) |
| :---: | :---: | :---: |
| ![1536x1024 backlit Himalayan snow leopard on a snowy ridge at golden hour rendered natively on GB10.](apps/omega-diffusion/img/awe-snow-leopard-1536x1024.jpg) | ![1536x1024 wet cobblestones and glowing lanterns in Kyoto Gion after autumn rain rendered natively on GB10.](apps/omega-diffusion/img/awe-kyoto-rain-1536x1024.jpg) | ![1536x1024 emerald and violet aurora borealis over Lofoten peaks and glassy Arctic fjord rendered natively on GB10.](apps/omega-diffusion/img/awe-lofoten-aurora-1536x1024.jpg) |

| Icelandic Sea Captain (`1024x1536`, Editorial Portrait) | Hummingbird & Dewy Orchid (`1536x1024`, Macro) | Coastal Dragon Landscape (`1536x1024`, Fantasy Cinema) |
| :---: | :---: | :---: |
| ![1024x1536 natural-light editorial portrait of a weathered Icelandic sea captain rendered natively on GB10.](apps/omega-diffusion/img/awe-captain-1024x1536.jpg) | ![1536x1024 high-speed macro of an iridescent emerald hummingbird hovering beside a dew-covered crimson orchid rendered natively on GB10.](apps/omega-diffusion/img/awe-hummingbird-1536x1024.jpg) | ![1536x1024 Ultra-HD dragon perched on a coastal ocean cliff ledge beside an evergreen forest rendered natively on GB10.](apps/omega-diffusion/img/dragon-1536x1024-s42.jpg) |

- **Speed & quality (`apps/omega-diffusion/`):** **`1.62 s`** (`512x512` 4-step SDXL Turbo `omega`, `21.6x` faster than Grace CPU; Dual CLIP `24 ms`, UNet `791 ms`, VAE `796 ms`), **`1.76 s`** (`omega_pro` Middle-Block Decoder-Only PAG), **`4.17 s`** (`768x768` `omega_hires`), and seamless untiled **`1344x768` / `1536x1024` / `1024x1536` (1.57 MP)** Cinema Ultra-HD (`omega_ultra`, True CLIP Negative-Prompt CFG, `DPM++ 2M`, `gpu_util_mean=87.81%`, `49.24 W` mean GPU power).
- **Scope:** `FULL_WORKLOAD_GPU_PASS` (`workload_kind=sdxl-ultra-hd-transformer-decode`, `layers=2406`, `payload_bytes=6671227648`, `XID_DELTA=0`; CPU-vs-GB10 `cos_sim >= 0.999947` across Dual CLIP, UNet, and VAE; `30/30` `omega-inspector --strict CLEAN`; `30/30` Rule 24 mutants killed; `6/6` `oMGa --verify PASS`). See [apps/omega-diffusion/README.md](apps/omega-diffusion/README.md).

### Energy & efficiency on DGX Spark GB10

![Omega 1.4.0 wall energy per answer on DGX Spark GB10 vs SGLang and vLLM across cold start and steady state.](docs/img/launch/20-Energy-Savings.jpg)

- **Live v1.5.0 GB10 `energy-v2` verification (`q36-serve`, bit-identical `396cff6e` to `omega-1.4`):** Pre-run `bench/energy_h2h/verify.sh` PASS (8/8 binaries, 18/18 hostile reducers rejected). Trial 1 passed (`grounded_ok=10/10`, `cache_off_ok=10/10`, `18.517 s` steady batch, **`99.271 J/ans` GPU board energy**, `XID_DELTA=0`). Trial 2 completed 12 live requests (`XID_DELTA=0`) and honestly refused idle post-window under concurrent Wave E builds ([receipt](docs/evidence/v15-gb10-energy-v2/RECEIPT.md)).
- **Quiet-machine 18-trial baseline (bit-identical binary):** Cold-start energy **5,481 J** (**13.4x less than vLLM** `73,248 J`, **9.6x less than SGLang** `52,823 J`); steady-state wall energy **305.2 J/ans** (**28.2% less than vLLM** `424.8 J/ans`, `1.39x`, `CANDIDATE_SAVES_ENERGY_FULLBIN`; **9.5% lower median than SGLang** `337.1 J/ans`, `INCONCLUSIVE_OVERLAP` on full-bin +/-10 W edges; **80.2% lower than Omega 1.3.0** `1,541.9 J/ans`).

*Scope:* `FULL_WORKLOAD_GPU_PASS` (`workload_kind=transformer`, `layers=40`, `payload_bytes=37463662160`, `XID_DELTA=0`; UPS wall estimates remain uncalibrated, `calibration=UNKNOWN`). Full 18-trial baseline receipt: [docs/evidence/spark-gb10-energy-v2-20261222/RECEIPT.md](docs/evidence/spark-gb10-energy-v2-20261222/RECEIPT.md).

### Compiler speed & memory: AIEN Crucible v1 & v2

Historical v1.5.0 baseline: with runtime bounds checks active on every run, the overflow-safe range-bounds pass speeds up Crucible v1 on both Linux ARM64 (`457.8 MiB/s`, up from `415.5 MiB/s`) and Apple Silicon (`347.1 MiB/s`, up from `327.5 MiB/s`), and passes Crucible v2 `14/14 EXACT` on Apple Silicon at `13,408 KiB` peak RSS (`13.1 MiB`):

| Suite | Host | Status | Wall / p50 (ms) | Throughput / Peak RSS | Build / Bin |
| --- | --- | --- | ---: | ---: | --- |
| Crucible v1 (64 MiB, 3r) | `Linux_aarch64` (DGX Spark) | `EXACT` (`3/3` golden, `7/7` mutants) | **139.80** (min `139.29`) | **457.8 MiB/s** (prior `415.5`) | `3.06 ms` / `15.3 KB` |
| Crucible v1 (64 MiB, 3r) | `Darwin_arm64` (Apple Silicon) | `EXACT` (`3/3` golden, `7/7` mutants) | **184.36** (min `180.00`) | **347.1 MiB/s** (prior `327.5`) | `16.71 ms` / `32.4 KB` |
| Crucible v2 (`pure/standard/ALL`) | `Darwin_arm64` (Apple Silicon) | **14/14 `EXACT`** (`anti_cheat=PASS`) | `2090.90` (p99 `2561.97`) | **13,408 KiB** RSS (`13.1 MiB`) | `182.63 ms` / `297 KB` |
| Crucible v2 (`pure/standard/ALL`) | `Linux_aarch64` (DGX Spark) | `13/14 EXACT` (M07 `OS_HAS_SHM_ATOMICS=0`) | `433.57` (p99 `434.31`) | **9,440 KiB** RSS (`9.2 MiB`) | `41.85 ms` / `228 KB` |

*Paired Apple M2 competitor sweep (`842.30 ms`, `13.1 MiB`, `100.1 ms` cold build vs Clang/Rust) lives in [docs/evidence/rcca-competitor-sweep-20261222/RECEIPT.md](docs/evidence/rcca-competitor-sweep-20261222/RECEIPT.md) and [bench/aien_crucible/README.md](bench/aien_crucible/README.md).*

---

## How we prove every claim

Every binary digest, proof, and benchmark above is reproducible from this repository:

```sh
# 1. Verify shipped compiler binaries and Omega 2.0.4 release manifest
sha256sum -c seed/out/omc.sha256 seed/out/omc-macos.sha256 seed/out/omc-x86_64.sha256 si/release-2.0.4/SHA256SUMS.txt

# 2. Cold-bootstrap the compiler from the 408-byte seed (Linux ARM64)
sh seed/omega-from-seed.sh

# 3. Run Rule 23 14-stage compiler verification, empty-dir strict gate, release governance, semantic effects, and OM-2 suites
sh seed/omc/verify-compiler.sh seed/out/omc
bash seed/omc/gate-release-strict.sh --omc ./seed/out/omc --x86 ./seed/out/omc-x86_64 --macos ./seed/out/omc-macos --full-seed
sh si/release/test_release_gate.sh
sh seed/effects/check.sh            # 102/102 semantic ELF effect checks + 16 mutants
sh seed/qualification/om2/every.sh  # 31/31 OM-2 suites (1,642 cases, 77 mutants)
```

---

## Honest scope: What is not done yet

- **Physical USB `SPARK.EFI` console boot:** `aienux/spark/` QEMU + pure-OM `mk_qemu_disk.om` gate is `HOST_AND_QEMU_VERIFIED`; physical Spark silicon USB boot remains `NOT_RUN` (zero UEFI NVRAM/SPI writes).
- **Calibrated inline wattmeter & idle-host 18-trial energy sweep:** Spark GB10 wall energy uses 10 W-quantized host UPS telemetry (`calibration=UNKNOWN`); an idle-host multi-trial v1.5.0 sweep without parallel compiles remains `NOT_RUN`.
- **Absent external cloud GPUs & native Windows `.exe`:** `H200`, `B200`, `MI325X`, `H100`, `Intel Xe`, and Pascal (`sm_61`) v1.5.0 reruns and a native Windows `.exe` compiler host remain `NOT_RUN` (Windows runs `omc-x86_64` inside WSL 2).
- **Release history & citations:** Release notes live in [docs/releases/v2.0.4.md](docs/releases/v2.0.4.md), [docs/releases/v2.0.3.md](docs/releases/v2.0.3.md), [docs/releases/v2.0.2.md](docs/releases/v2.0.2.md), [docs/releases/v2.0.1.md](docs/releases/v2.0.1.md), [docs/releases/v2.0.0.md](docs/releases/v2.0.0.md), [docs/releases/v1.7.2.md](docs/releases/v1.7.2.md), [docs/releases/v1.7.1.md](docs/releases/v1.7.1.md), [docs/releases/v1.7.0.md](docs/releases/v1.7.0.md), [docs/releases/v1.6.0.md](docs/releases/v1.6.0.md), [docs/releases/v1.5.0.md](docs/releases/v1.5.0.md), [docs/releases/v1.4.0.md](docs/releases/v1.4.0.md), and [docs/releases/v1.3.0.md](docs/releases/v1.3.0.md); compatibility matrix lives in [docs/COMPATIBILITY.md](docs/COMPATIBILITY.md); citation metadata lives in [CITATION.cff](CITATION.cff).

---

## License & contributing

First-party Omega code and documentation are available under the [MIT License](LICENSE), including the compiler, GPU runtimes, applications and training tools. See [NOTICE](NOTICE) for attribution, separately licensed components and prior releases.

Contributions go through [Interplane](https://interplane.io/drakestapleton/omega-mv):

```sh
interplane patch drakestapleton/omega-mv
```

Contact: [Drake@aienos.com](mailto:Drake@aienos.com) · [ORCID 0009-0002-6890-7111](https://orcid.org/0009-0002-6890-7111)
