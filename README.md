# Omega, the language of *Open Intelligence.*

![Omega logo: braided strands forming the Omega symbol above the word OMEGA](docs/img/omega-logo.png) ![Sovereign Intelligence wordmark: a small ember square before the name](docs/img/sovereign-intelligence-logo.png)

**Write a model operation once. Inspect the instructions a machine will run.**

Omega grows its own compiler from a small seed. Its [tile compiler](gpu/tile/README.md) turns model operations into code for CPUs and GPUs. It checks the schedule against the target's resources and emits a certificate you can inspect. [Open Intelligence](https://interplane.io/drakestapleton/open-intelligence) uses Omega to let people choose which computers can work together in a private pool.

## Compiler and migration status

The [legacy C and Rust migration](docs/migration/C-TO-OM-INVENTORY.md) closed on 2026-12-17. Omega builds its compiler from the seed. The repository retains C interfaces, comparison programs, test fixtures and historical evidence.

On AArch64 Linux, `seed/out/omc` emits its own canonical program fingerprint and effect receipt when you set `OMC_RECEIPT=1`. The compiler writes the receipt to stderr and the compiled bytes to stdout. Try this from the repository root.

```sh
printf 'fn main to int\nt = monons\nexit 0\nend\n' | OMC_RECEIPT=1 seed/out/omc > /dev/null
```

The `omc-receipt 1` line includes `program_id`, `effects=20`, `effect_sites=2` (clock and exit), `output_sha256` and `receipt_id`. These describe the compilation. The example never runs the compiled program.

[Tile backend checks](gpu/tile/README.md#supported-operations) reject unsupported kernels before writing code or certificates. Both SPIR-V and AArch64 reject `fp8_gemv_k5120` with exit code 72.

## Model server measurements

Omega also compiles a model server into a single static executable. These measurements come from the linked runs on one NVIDIA GB10.

| What you get | What was measured | Record |
| --- | --- | --- |
| **No more out-of-memory** | The server takes its memory once, at startup. The Inkling-2-Mini server holds a fixed table of 8 stream slots and no heap. In its live self-test on one NVIDIA GB10 the 9th concurrent request was answered with HTTP `503 server_busy`, and a retired slot was reused. | [om/gpu/inkling2/README.md](om/gpu/inkling2/README.md) |
| **A 35B model up in about a minute** | The 34.7 GB Qwen 3.6 35B-A3B model loaded cold in 43 to 72 seconds, in three recorded windows on one GB10. | [evidence/OLLM-HELIX-CLOSED-LOOP-20261121](evidence/OLLM-HELIX-CLOSED-LOOP-20261121/README.md) |
| **Speed on real weights** | The same 35B model decoded at 67.71 tokens per second with real weights (a 24-token run; five kernel variants produced the same 24 tokens). | [evidence/HELIX-BRAID4-RSI-JIT-20261121](evidence/HELIX-BRAID4-RSI-JIT-20261121/README.md) |
| **One small file** | The 35B runner is one 281 KB statically linked AArch64 ELF. `ldd` reports `not a dynamic executable`. | [om/gpu/q36/README.md](om/gpu/q36/README.md) |

![Four coloured strands wound into one rope](docs/img/omega-strands.svg)

## What you do not need

No CUDA. No HIP or ROCr. No Vulkan. No OpenCL. No PyTorch. No Python. No libc.

The GPU programs load no shared library, so none of those is in the process. On NVIDIA GB10 the program
opens `/dev/nvidiactl`, `/dev/nvidia0` and `/dev/nvidia-uvm` itself. What stays in place below it is NVIDIA's
open kernel modules and signed GSP firmware ([om/gpu/q36/README.md](om/gpu/q36/README.md)). On one AMD
Instinct MI300X an Omega launcher ran a 27B model with no HIP, no ROCr and no PyTorch in its process; a Python
script prepared the dispatch plan beforehand on the CPU
([the run record](https://interplane.io/drakestapleton/CUDApp/blob/main/evidence/amd-qwen38-native-refusal-20261113/README.md)).

## Why it is different: four strands

Omega does not ask you to trust one compiler binary. It grows four compilers, each from its own hand-written
seed of about 400 bytes of machine code. The four strands must arrive at the same compiler, bit for bit.

![Four seeds, the Monk, the Predator, the Trickster and the Ascetic, wind into one helix and close on one compiler, omc](docs/img/omega-four-strands.svg)

| Strand | Seed | What it is for |
| --- | --- | --- |
| The Monk | 408 B, `seed/rung0/seed0.hex` | The skeleton: the reference compiler and the proof verifier. It refuses on one wrong bit. |
| The Predator | 396 B, `seed/helix/rung0/seedB0.b0` | The muscle: an optimizing compiler that hunts for faster GPU kernels. |
| The Trickster | 404 B, `seed/helix/strand3_trickster/seedC0.c0` | The immune system: it attacks the proof gate. Its checks are twelve host adversarial controls and three guards that came from failures observed on silicon. |
| The Ascetic | 404 B, `seed/helix/strand4_ascetic/seedD0.d0` | The discipline: zero-swap scheduling with warp-yield pacing. |

The four converge on the Rung-5 `seed/omc/omc.om` line (37,839 lines, 769,774 B, 991 functions, SHA-256
`2da855ad72af473b2ea1ccdf040545e2bcfb2674a096cf07a7b44e342722f6b4`), and Unified Rung-6 (`seed/omc/uni/`, M1 to M6)
builds the current `seed/out/omc` (2,463,124 bytes, SHA-256
`7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7`), alongside `seed/out/omc-macos` (2,576,032 B,
`6bd89bf668eedaaa854965cb4dbae398a7cea462f089da1397a1675fab6b7cf4`) and `seed/out/omc-x86_64` (5,118,359 B,
`8c1be04509e56faf54863b5a6c2f2663c5ad8dfce3b0b91f9682349a877a30f8`). One faulty strand is quarantined and
regrown from its seed. When fewer than three of the four agree, the build stops. The commands and the records are in
[seed/helix/README.md](seed/helix/README.md).

## Serve a model yourself

`q36-35b` is an OpenAI-compatible HTTP server for Qwen 3.6 35B-A3B. You need an NVIDIA GB10 (a DGX Spark)
running 64-bit Arm Linux, and the model weights. Run these from the root of this repository, with
`Q36_MODEL_DIR` set to the folder that holds your copy of the weights:

```sh
export Q36_MODEL_DIR="$HOME/models/qwen3.6-35b-a3b-fp8"
sh seed/omega-from-seed.sh
sh om/gpu/q36/build.sh build/q36
sh om/gpu/q36/install-spark.sh .
"$HOME/.local/bin/q36-35b" --self-test
"$HOME/.local/bin/q36-35b" --port 18091
```

[om/gpu/q36/README.md](om/gpu/q36/README.md) has what each step does and what was verified.

## What these numbers are, and are not

They were measured on real silicon, each in the run its record names (NVIDIA GB10, H100, H200, and AMD MI325X). The compiler in this repository ships native binaries for **64-bit Arm Linux** (`seed/out/omc`), **Apple Silicon macOS** (`seed/out/omc-macos`), and **64-bit x86-64 Linux / WSL 2** (`seed/out/omc-x86_64`), all built deterministically from the same `seed/omc/omc.om` source. The website also has prebuilt installers: [interplane.io/omega](https://interplane.io/omega/).

## What Omega is

Omega provides the language, runtime, and GPU layer used by AienOS and Sovereign Intelligence (SI). People and agents can follow an operation from its source through the compiler to the machine instructions and the checks that accompany them.

The aim is one path a person can inspect from start to finish. A hand-written seed of a few hundred bytes grows, one small step at a time, into the compiler. That compiler builds the entire first-party stack directly from `.om` source, with zero handwritten first-party C or Rust left in the active implementation tree (only immutable historical records in `evidence/`, external FFI bindings in `bridge/`, cross-language benchmark competitors in `bench/`, `omega-bridge`-generated `om-units` C-caller shims and `omega_blake3`/header shims in `src/`, and pinned qualification oracles/fixtures remain).

## UXL one command

```sh
git clone https://interplane.io/drakestapleton/omega-mv.git && cd omega-mv && ./uxl-run.sh
```

On Windows, the same clone, then `.\uxl-run.ps1`. If WSL 2 is installed, that script runs `./uxl-run.sh` natively inside it using `seed/out/omc-x86_64` or `seed/out/omc`.

`./uxl-run.sh` detects the OS, CPU, and native compiler automatically (`seed/out/omc` on AArch64 Linux, `seed/out/omc-macos` on Apple Silicon macOS, `seed/out/omc-x86_64` on x86-64 Linux) and runs `omc` natively with zero QEMU. On `Linux-aarch64` with zero CLI arguments it invokes the pure seeded-Omega coordinator (`seed/build/release.om uxl`) directly with zero Python; on macOS, x86-64 Linux, or when CLI flags are passed, it dispatches through `tools/uxl/run_all.py` (and `.\uxl-run.ps1` hands off to WSL 2 when present, falling back to Python otherwise). SPIR-V validation, execution (`cl` and `vk`), and conformance checking run directly in pure seeded Omega (`gpu/spirv/emit.om`, `val.om`, `run.om`, `conform.om`) with no `spirv-tools`, OpenCL ICD, Level Zero, Vulkan, or lavapipe dependency. The process exits 0 when nothing FAILed. NOT_RUN is not a failure. What the run checks is in [docs/UXL.md](docs/UXL.md).

## Where it stands

| Part | Where it stands | Read more |
| --- | --- | --- |
| The compiler, written in Omega | Production-verified across three native hosts: AArch64 Linux (`seed/out/omc`), Apple Silicon macOS (`seed/out/omc-macos`, 3-stage bit-exact self-hosting fixpoint), and x86-64 Linux (`seed/out/omc-x86_64`), all emitting bit-identical cross-target outputs. Unified Rung-6 `omc` M1 to M6 (`seed/omc/uni/`, `seed/rv64/`, 11-stage `seed/omc/verify-compiler.sh`) shipped, including single-file mixed host+GPU compilation and live GB10 qualification. | [seed/README.md](seed/README.md), [multiplatform-native-qual-20261217](docs/evidence/multiplatform-native-qual-20261217/RECEIPT.md), [omc-uni-m6-20261218](docs/evidence/omc-uni-m6-20261218/RECEIPT.md) |
| Omega Forge training suite | Pure seeded OM-2 dense, MoE, 5D distributed, cluster, and observability training (`train/forge/`, M1 to M6 gates) with live GB10 overnight, GB10 RLVR, and 2x H100 receipts. | [train/forge/README.md](train/forge/README.md), [forge-m6](docs/evidence/forge-m6), [forge-do-h100](docs/evidence/forge-do-h100), [forge-gb10-overnight](docs/evidence/forge-gb10-overnight), [forge-gb10-rlvr](docs/evidence/forge-gb10-rlvr/RECEIPT.md) |
| Omega Realizer | Pure seeded OM-2 realizer (`realizer/`), `OMRZ01` contract, dual-DSL fusion, and unified `CXLOG001` Cortex. | [realizer/README.md](realizer/README.md) |
| Native x86-64 Linux & datacenter GPUs | Hardware-qualified on native x86-64 Linux droplets (H100, H200, MI325X: 27B, 35B-A3B, and 122B-A10B single-GPU, beating vLLM and SGLang on MI325X at 108.4 tok/s) and bare-metal Intel x86-64 iMac. | [do-m12-final-qualification](docs/evidence/do-m12-final-qualification/SUMMARY.md), [docs/X86-LINUX.md](docs/X86-LINUX.md) |
| Programs for 64-bit Arm & x86-64 UEFI firmware (`target a64efi`, `target x86efi`) | Implemented and exercised on physical DGX Spark, physical Intel iMac, and QEMU/EDK2. | [docs/A64-EFI.md](docs/A64-EFI.md), [docs/X86-EFI.md](docs/X86-EFI.md) |
| WebAssembly and SPIR-V | Pure seeded Omega emitters, validators, and host conformance executors (`seed/wasm/`, `gpu/spirv/`, `gpu/tile/`). | [docs/SPIRV.md](docs/SPIRV.md), [intel-unified-qual-202612](docs/evidence/intel-unified-qual-202612/RECEIPT.md) |
| The GPU layer, "Omega GPU" | 100% pure seeded Omega in `gpu/` and `om/gpu/` (NVIDIA Blackwell/Hopper, AMD CDNA3, Intel Xe2/Xe3, SPIR-V, Tile IR). Legacy CUDA++ is retired. | [gpu/README.md](gpu/README.md), [gpu/tile/README.md](gpu/tile/README.md) |
| Sovereign Intelligence pure-Omega layers | Integrated as pure `.om` units built by `omc`, indexed in [si/STACK.tsv](si/STACK.tsv). | [si/README.md](si/README.md) |
| Legacy C/Rust migration | Complete in `omega-mv`: all 55 legacy GPU C tests (`STAGE2-GPU-AUDIT.tsv`), handwritten `src/` C modules, legacy runtime/tool C, and archived `research/atemporal` Rust prototypes (removed from tree) are retired to pure seeded `.om`. | [docs/migration/C-TO-OM-INVENTORY.md](docs/migration/C-TO-OM-INVENTORY.md) |
| Earlier runtime and numeric results | History. Each one is tied to the exact version in its receipt, the saved record of a check. | [ENGINEERING-NOTES.md](ENGINEERING-NOTES.md) |

The road to version 1.0 is in [docs/ROADMAP-1.0.md](docs/ROADMAP-1.0.md).

## Get a copy

The [project page on Interplane](https://interplane.io/drakestapleton/omega-mv) shows the files, the history
and how to get a copy on your machine.

## Try it

Works natively on **AArch64 Linux** (`seed/out/omc`), **Apple Silicon macOS** (`seed/out/omc-macos` with `target a64macos`), and **x86-64 Linux / WSL 2** (`seed/out/omc-x86_64` with `target x86linux`). This writes a three-line program, compiles it, and runs it:

```sh
# AArch64 Linux:
printf 'fn main to int\nret 7\nend\n' > seven.om
seed/out/omc < seven.om > seven && chmod +x seven && { ./seven; echo $?; }

# Apple Silicon macOS (embedded ad-hoc signature, no codesign required):
printf 'target a64macos\nfn main to int\nret 7\nend\n' > seven.om
seed/out/omc-macos < seven.om > seven && chmod +x seven && { ./seven; echo $?; }

# x86-64 Linux / WSL 2:
printf 'target x86linux\nfn main to int\nret 7\nend\n' > seven.om
seed/out/omc-x86_64 < seven.om > seven && chmod +x seven && { ./seven; echo $?; }
```

It prints `7`, the number the program returns.

To rebuild a fixed, published version of the compiler from the seed on your own machine, and check every step
against published fingerprints without changing any tracked file (this needs a git copy that contains the one
commit the challenge pins; a normal clone has it, a zip download does not):

```sh
sh seed/challenge/run.sh
```

[seed/challenge/CHALLENGE.md](seed/challenge/CHALLENGE.md) names that version and explains what the run
proves. It is an earlier version than the `seed/out/omc` used above. The command that rebuilds today's
compiler from the seed is `sh seed/omega-from-seed.sh`; run it in a spare copy, because it writes into the
project folder.

- The language: [docs/one_layer/OMEGESE.md](docs/one_layer/OMEGESE.md)
- The newer language profile and what it guarantees (detailed, for engineers):
  [docs/one_layer/OM2-TUTORIAL.md](docs/one_layer/OM2-TUTORIAL.md)
- One small program, explained line by line (written for an older version of the compiler):
  [docs/TEACH_OMEGA.md](docs/TEACH_OMEGA.md)

## Core ideas

These are what the project is built toward. The notes under each say how far it has come.

- **Smart is not trusted, and intelligence is not authority.** Trust comes from checks that passed, never from
  how capable something is.
- **Meaning is permanent; the way it is written is disposable.** A program is named by a fingerprint of its canonical form (`SEMANTIC_ID` / `ΩIR` digest in pure seeded `.om`), so respellings such as spacing and names share one identity. [spec/program-identity.md](spec/program-identity.md) documents the identity contract.
- **Pure computation is kept apart from effects.** Anything that changes the outside world requires explicit capability boundaries and produces verifiable receipts.

## Rules I keep (Non-Negotiable Epistemic Floor)

- **100% pure seeded `OM-2` first-party implementation:** All first-party compiler, runtime, GPU, and Sovereign Intelligence layers are written in `.om` (zero handwritten first-party C or Rust remains; only immutable `evidence/`, external FFI bindings in `bridge/`, cross-language benchmark competitors in `bench/`, generated `om-units` C-caller shims and `omega_blake3`/header shims in `src/`, and pinned qualification oracles/fixtures stay on disk).
- **Evidentia `OMEV02` proof floor (with historical Lean replay preserved):** New machine-checked proofs are written in Evidentia (`.evp` source compiled to `.omev2`, e.g. `proofs/flow/` and `proofs/word_replay/`) and independently replayed with `evidentia_kernel_v2`, with dependencies, axioms, code correspondence, and load-bearing broken-model negative controls verified. Existing Lean 4 artifacts (such as `proofs/om3_om4/` and `seed/helix/proofs/`) are preserved strictly for mandatory historical replay (`0 sorry`, `0 native_decide`, standard core axioms, and broken-model refutations); new Lean kernels are not generated or published.
- **Deterministic silicon & multi-node parity:** A claim counts only with the exact command, its result, a SHA-256 fingerprint of what it produced, multi-node bit-exact parity where applicable, and `XID_DELTA=0` on live Blackwell GB10 silicon.
- **Immutable receipts & honest boundaries:** Evidence is never edited or overwritten; failed experiments stay. A result from a run that did not use the target chip, or from an emulator, is never reported as a hardware result.
- **Fixed status vocabulary:** `PASS`, `FAIL`, `OPEN`, `NOT_RUN` (the check was not run), `NOT_QUALIFIED` (not qualified for target hardware/security claims), `BLOCKED_HARDWARE` (target chip unavailable), `BLOCKED_OPERATOR` (needs operator decision), `MISSING_IMPLEMENTATION` (code does not exist yet).
- **Offline, zero-ask builds:** No SaaS lock-in, no telemetry, no external runtime dependencies; builds run offline and in-house.

## What is in each folder

| Folder | What it holds |
| --- | --- |
| `seed/` | The compiler chain, from the hand-written seed through Rung-5 `omc.om` and Unified Rung-6 `omc` (`seed/omc/uni/`, `seed/rv64/`). |
| `gpu/` | Omega GPU: the pure-Omega GPU layer (AMD, NVIDIA, Intel, SPIR-V, Tile IR, HW, driver and runtime slices) and its checks. |
| `aienux/`, `core/`, `bridge/`, `protocol/`, `train/`, `apps/`, `si/` | Pure-Omega Sovereign Intelligence layers (OS, runtime/agent core, compatibility, networking/protocols, training/Omega LLM and `train/forge/`, apps/sites, front-door/ledger), each gated by its `units-gate.om` (1,575 units total across `units.tsv` ledgers including `gpu/`). |
| `realizer/`, `proofs/`, `rtl/` | Pure seeded OM-2 Omega Realizer (`OMRZ01`), native Evidentia `OMEV02` proofs (plus historical Lean replay), and open Verilog RTL/testbenches. |
| `spec/`, `docs/` | The language and its documents. |
| `tests/` | The gates. A gate is a check that must pass before a change lands. |
| `evidence/` | Receipts, each tied to an exact version. |
| `src/` | Pure seeded `.om` core, runtime, fabric, tensor, autodiff, and numeric modules (plus generated `omega-bridge` `om-units` C-caller FFI shims). |

[FOLDERS.md](FOLDERS.md) covers every folder and the rules each one keeps.

## How it fits with the other projects

- [CUDApp (archived)](https://interplane.io/drakestapleton/CUDApp) is the retired historical GPU archive; all active GPU execution lives in pure seeded Omega under `gpu/` and `om/gpu/`.
- [Omega Bridge](https://interplane.io/drakestapleton/omega-bridge) is the compatibility layer. It lets
  programs in other languages call compiled Omega.
- [aien-architecture-mv](https://interplane.io/drakestapleton/aien-architecture-mv) holds the decision records
  and the order of the work.
- [Aienux](aienux/README.md) is the core of AienOS. Its Omega units live here,
  including the [offline L554 work](aienux/gsp/l554/README.md). The
  [upstream repository](https://interplane.io/drakestapleton/aienux) retains
  the original evidence and components awaiting migration.

## Papers

- [Omega: A Programming Language Built for Verified Programs](https://doi.org/10.5281/zenodo.23547810)
- [The Token Is the Instruction](https://doi.org/10.5281/zenodo.23644702)
- [A Call to Humanity: Breaking the CUDA Stranglehold on the Hardware Market](https://doi.org/10.5281/zenodo.23614483)

Author: Drake Stapleton, [ORCID 0009-0002-6890-7111](https://orcid.org/0009-0002-6890-7111). To cite this
work, use [CITATION.cff](CITATION.cff).

## Human-Directed Agentic Engineering

I set the goals, the architecture, the limits, what counts as done and where to stop. AI agents write the
code, run the checks, find what failed and fix it inside those limits. I stay responsible for every claim and
every release. [CONTRIBUTORS.md](CONTRIBUTORS.md) lists which model did what.

The method is described by Gregory M. Kurtzer in
[*Ginux: Building an Independent Kernel That Runs Linux Userspace through Human-Directed Agentic Engineering* (2026)](https://doi.org/10.5281/zenodo.23682548).
I cite it for the method only. It does not change authorship or the qualification of earlier experiments.

## Contributing

The way to send a change to this project through Interplane is still being built. Until it is ready, write to
aien@aienos.com. Bring the exact command you ran and what it printed, for the exact version you changed.
Receipts name the exact commit and refuse a dirty tree, and existing evidence is never edited in place.
Someone who did not write the change reviews it before it lands.

## Licence

Apache License 2.0 with LLVM Exception (`Apache-2.0 WITH LLVM-exception`). See [LICENSE](LICENSE) and [NOTICE](NOTICE).

## For engineers

[Engineering notes](ENGINEERING-NOTES.md) cover subsystem status, migration history and host checks on a busy machine.
