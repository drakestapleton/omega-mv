<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Chapter 1: System Architecture & Repository Map

## 1.1 The Big Picture

**Omega** is both a systems programming language (`.om`, also known as **Omegese**) and a self-hosting, vertically integrated compute stack. **Sovereign Intelligence (SI)** is the umbrella name for the complete software stack built in Omega: the compiler, the operating system layer (`aienux`), the multi-vendor GPU layer (`gpu`), the agent/runtime core (`core`), the networking and coordination protocols (`protocol`), the neural training and LLM stack (`train`), the foreign-language compatibility layer (`bridge`), and user-facing applications (`apps`).

Rather than splitting these layers across dozens of disconnected toolchains and languages, `omega-mv` acts as the **unified pure-Omega monorepo** where every forward unit is compiled by one single pinned compiler binary: `seed/out/omc`.

```mermaid
flowchart TD
    subgraph Bootstrap["Layer 0: Trust Anchor & Bootstrap (seed/)"]
        S0["4 Independent Seeds (1,612 B total)<br/>Monk 408B · Predator 396B · Trickster 404B · Ascetic 404B"]
        L1["Seed Ladder: seed0 -> hex1 -> asm2 -> om4"]
        OMC["seed/out/omc<br/>Self-Hosting Compiler (Static AArch64 ELF)"]
        NG["Omega NG (seed/ng/)<br/>Typed SSA ΩIR + Optimizer + Backends"]
        HELIX["Proof-Carrying Helix & Hive Shield (Strands 0-9)<br/>Evidentia OMEV02 · EGP2 Dual-Checker · BFT Quorum"]
        S0 --> L1 --> OMC
        OMC --> NG
        OMC --> HELIX
    end

    subgraph Targets["Layer 1: Direct Code Generation (Zero External Linker)"]
        A64["AArch64 Linux ELF &<br/>macOS ARM64 Mach-O"]
        EFI["UEFI PE32+<br/>a64efi / x86efi"]
        X86["x86-64 Linux ELF<br/>(Qualified / omc-x86_64)"]
        WASM["WebAssembly MVP &<br/>SPIR-V / StableHLO / NKI / RV64"]
        GPUISA["Direct GPU Machine Code<br/>SM121 / SM90 SASS · gfx942 · Intel Xe · WGSL"]
    end

    OMC --> A64
    OMC --> EFI
    OMC --> X86
    OMC --> WASM
    OMC --> GPUISA
    NG --> A64
    NG --> GPUISA

    subgraph Stack["Layer 2: Pure-Omega Sovereign Intelligence Stack (1,575 Gated Units)"]
        GPU["gpu/ (459 units)<br/>NVIDIA · AMD · Intel · SPIR-V · Tile · Drivers"]
        AIENUX["aienux/ (112 units)<br/>OS Kernel · SPARK.EFI · Atlas · Supervisor"]
        CORE["core/ (64 units)<br/>Sovereign Core · Cortex · RSI · Physis · Hive"]
        PROTO["protocol/ (34 units)<br/>omnet · Synapse · Interplane · uor-gpu"]
        TRAIN["train/ (87 units)<br/>Omega LLM (ollm) · Forge M1-M6 · RLVR · BLAS"]
        BRIDGE["bridge/ (176 units)<br/>omega-bridge · ELF shlib · TensorFold · Compat"]
        APPS["apps/ (140 units)<br/>Forge · Sites · FHE · ZK · SAT · VSA · MindMesh"]
        SI["si/ (503 units)<br/>STACK.tsv · MCP · Harness · Rosetta · Editors"]
    end

    A64 --> Stack
    EFI --> AIENUX
    GPUISA --> GPU
    GPU --> TRAIN
    GPU --> APPS
    AIENUX --> CORE
    PROTO --> CORE
```

---

## 1.2 Architectural Layers in Detail

### Layer 0: The Bootstrap & Verification Kernel (`seed/`)

Everything begins in `seed/`. Unlike conventional compilers that depend on a pre-existing C or Rust toolchain, `seed/` builds `seed/out/omc` from scratch:
- **`seed/rung0/` - `seed/rung4/`**: The five-step bootstrap ladder from `seed0.hex` (408 bytes) up to `om4` (`16,200` bytes in the current cold bootstrap; `14,224` bytes in earlier snapshots).
- **`seed/omc/`**: The frozen Rung-5 self-hosting Omega compiler (`omc.om`, `37,839` lines, `991` functions), its Rung-6 unified compiler modules (`seed/omc/uni/` for M1-M6 single-binary multi-frontend/multi-target and mixed host+GPU compilation), and its gates (`gate5.sh`-`gate18.sh`, `gate-uni-m1.sh`-`gate-uni-m6.sh`, `gate-ir.sh`, `gate-pools.sh`, `error-codes.reg`, `verify-compiler.sh` with 11 stages).
- **`seed/ng/`**: **Omega NG**, the next-generation SSA compiler built around `ΩIR` (wire version 9, `omega.ng.ir.v1` / `v2`), featuring an independent validator (`ngcheck`), reference interpreter (`ngrun`), optimizer (`opt.om`), and AArch64 NEON backend (`seed/ng/src/a64.om`).
- **`seed/helix/`**: The **Proof-Carrying Evolutionary Helix** and **9-Strand Hive Shield**, providing multi-seed Byzantine Fault Tolerant (BFT) compiler verification, Evidentia `OMEV02` proofs (with historical Lean 4 modules preserved under `seed/helix/proofs/` for mandatory replay), an equality-saturation e-graph optimizer + dual-checker, an associative prefetching nervous system (Arboris), and an adversarial immune system.
- **`seed/host/`, `seed/net/`, `seed/json/`, `seed/effects/`, `seed/build/`, `seed/agent/`**: Pure-Omega standard system libraries (Linux host syscalls, bounded HTTP/1.1, strict RFC 8259 JSON, seccomp capability manifests, pure-Omega build coordinators, and the `omagent` coding agent).
- **`seed/wasm/`, `seed/spirv/`, `seed/rv64/`, `seed/stablehlo/`, `seed/nki/`, `seed/tensix/`, `seed/sm80/`, `seed/sm121/`**: Standalone target backends and ISA encoders written in `.om`.

### Layer 1: Direct Emission & Zero-Dependency Binaries

A defining architectural property of Omega is that **the compiler is also the assembler and linker**. When `seed/out/omc` compiles a program with `fn main`, it lays out the executable headers (Linux ELF64, macOS Mach-O, or UEFI PE32+) and machine-code sections directly in memory and writes a ready-to-run static binary to stdout.

Consequences:
- **Zero shared libraries:** Running `ldd` on a compiled Omega Linux binary reports `not a dynamic executable`. There is no `libc`, no `ld-linux`, no `libcuda.so.1`, and no C runtime startup code (`crt0.o`).
- **Deterministic bytes:** Compiling the same source produces bit-for-bit identical output regardless of timestamps, environment variables, or host filesystem layout.
- **Small footprint:** A complete 35B-parameter GPU LLM runner (`q36-native`) compiles to a 281 KB static ELF binary; the full OpenAI-compatible HTTP server (`q36-serve`) with a 248K-vocab BPE tokenizer and 128K context compiles to 715 KB.

### Layer 2: The Eight Sovereign Intelligence Layers

All public Sovereign Intelligence repositories are indexed in [`si/STACK.tsv`](../../si/STACK.tsv) and integrated into `omega-mv` as pure-`.om` layers. Each layer follows a uniform convention:
- `README.md`: layout, provenance, and gate command.
- `UNITS.md` & `units.tsv`: the authoritative table of pure-`.om` units in that layer.
- `units-gate.om`: a pure-Omega gate that verifies `seed/out/omc` matches `seed/out/omc.sha256` and compiles every unit deterministically.
- `import/`: immutable provenance records (commit maps and `filter-repo` metadata) for units imported with history.
- `NOT-YET-OMEGA.tsv`: transparent accounting of non-`.om` files that remain upstream until rewritten in Omega.

| Directory | Role | Gated Units | Key Subsystems |
| --- | --- | ---: | --- |
| `gpu/` | Multi-vendor GPU stack | `405` + `54` extra | NVIDIA SM121/SM90 (`gpu/nvidia/`), physics-synthesizing tile compiler (`gpu/tile/`), VFIO/GSP driver (`gpu/driver/`), AMD gfx942/KFD (`gpu/amd/`), Intel Xe2/Xe3 (`gpu/intel/`), pure-Omega SPIR-V (`gpu/spirv/`), hardware manifest (`gpu/hw/`), FORGE (`gpu/forge/`). |
| `aienux/` | Operating system layer | `112` | Pure-Omega kernel modules, bare-metal UEFI `SPARK.EFI`, `atlas` stage-0 boot verifier, `rtl8127` 10GbE driver, `supervisor`, `connector`, `debugger`. |
| `core/` | Runtime & agent core | `64` | Sovereign Core runtime, Cortex memory, Omega Physis (`core/physis/`), Recursive Self-Improvement (`rsi/`), Aegis runtime, Hive geometry/routing, Dream consolidation, OpenClaw. |
| `protocol/` | Networking & coordination | `34` | `omnet` networking, Interplane, Synapse coordination (`map`, `board`, `claims`, `pulse`, `mcp`, `core`), `open-humanity`, `uor-gpu` bundle verifier. |
| `train/` | Neural training & Omega LLM | `87` | `train/omega-llm/` (`ollm` training/inference + frozen 165-task coding benchmark), `train/forge/` (M1-M6 + live GB10/H100/RLVR receipts), `dnn/`, `blas/`, `openaccel-lab/`. |
| `bridge/` | Foreign interoperability | `176` | `omega-bridge` (ABI v2 bindings), `bridge/shlib/` (pure-Omega ELF shared library builder without `gcc`/`ld`), `tensorfold-omega/`, `bridge/cuda/`, `bridge/nvml/`, `ggml/`, `babel/`. |
| `apps/` | User-facing & frontier apps | `140` | Interplane Forge, `aienos.com`/`interplane.io` static generators, `hop`, `omtex`, `om-mod`, plus frontier apps: `omega-fhe` (BFV), `omega-zk` (Goldilocks STARK), `omega-sat` (CDCL+DRAT), `omega-vsa`, `omega-ca`, `omega-chrono`, `omega-mindmesh`, `omega-morph`. |
| `si/` | Front door & tooling | `503` | Master ledger (`STACK.tsv`), `omega-mcp`, `omega-harness`, `omega-rosetta`, `benchmarks/`, `architecture/`, `inquisitor/`, Tree-sitter/VS Code fixtures, Homebrew packaging. |

---

## 1.3 Other Top-Level Directories

Beyond `seed/` and the eight SI layers, the repository contains:

| Directory | Purpose |
| --- | --- |
| `om/` | Pure-Omega units integrated directly with `omega-mv` workflows: `om/gpu/q36/` (Qwen 3.6 35B-A3B native GB10 runner & server), `om/gpu/inkling2/`, `om/gpu/dsv41/`, `om/tls/` (pure-Omega TLS 1.3 client), `om/sha256/`, `om/blake3/`, `om/runtime/`, `om/compiler/`. |
| `spec/` | Normative specifications (OM-2, OM-3, OM-4, OSC binary IR format, program identity, semantic objects, universal translation, runtime R1-R16 contracts). |
| `docs/` | Engineering documentation, architecture decision records, migration inventories, numeric contracts, bare-metal runbooks, immutable `docs/evidence/` receipts, and this `docs/handbook/`. |
| `realizer/` | Pure seeded OM-2 Omega Realizer (`omega-realizer`, `OMRZ01`, unified `CXLOG001` Cortex, Rung 1-4 pipelines, split-class racing lowerer, dual-DSL fusion). |
| `proofs/` | Evidentia `OMEV02` native proofs (`proofs/flow/` 8 proofs, `proofs/word_replay/`) and historical Lean 4 replay modules (`proofs/om3_om4/`). |
| `rtl/` | Verilog hardware specs and testbenches (`artisan_weave_ab*.v`, `bool_dist_cap.v`, `witness_core.v`). |
| `doctrine/` | Ratified Sovereign Semantic Substrate doctrine (`doctrine/README.md`). |
| `examples/` | Standalone sample programs and semantic codebook examples (`om2-tour.om`, `semantic-codebook/`). |
| `tests/` | Gate manifests (`tests/gates/*.gate`, 95 manifests), the unified gate runner (`tests/gates/run.sh`), and subsystem test suites. |
| `tools/` | Build/verification harnesses, `tools/omega/` (the `omega` CLI package), `tools/trit/` (Trinary Doctrine wake signals), `tools/codebook/` (`ocb2:` signed codebook), `tools/uxl/` (one-command cross-platform verifier). |
| `bench/` | Frozen benchmark protocols: `aien_crucible/`, `energy_h2h/`, `omc_perf/`, `omc_efficiency/` (OMC-EFF), `prime_race/`, `q36_conformance/`, `inference_cost/`. |
| `evidence/` | **Additions-only, immutable** content-addressed verification receipts. Never modified or deleted. |
| `src/` | Pure seeded `.om` core, runtime, fabric, tensor, autodiff, and numeric modules (`309` `.om` files). Legacy handwritten C has been retired; only `3` `.c` and `4` `.h` files remain (generated `om-units` C-caller shims and `src/omega_blake3.c` parity oracle). |
| `native/` & `neuralese/` | Handwritten `.om` units outside the seed ladder (`orig4` shadow advisor, `autodiff664` bounded reverse-mode tape, `neuralese` bounded envelopes). |
| `research/` & `calibration/` | Research programs (dirac-oracle, `m15`, `om-bench`, `r14-failure-modes`) and Turing calibration protocols (`EXP-001`, `EXP-001R`). |

---

## 1.4 Pure Omega vs. Legacy C Migration

`omega-mv` began with a C prototype (`src/`) before the seeded `.om` compiler existed. Today, **6,712 `.om` files** make up the vast majority of the repository, while **685 `.c`/`.h` files** remain. Those remaining C/H files fall into distinct, audited categories tracked in [`docs/migration/C-TO-OM-INVENTORY.md`](../migration/C-TO-OM-INVENTORY.md) and [`docs/migration/PARITY.tsv`](../migration/PARITY.tsv):

1. **Immutable historical evidence (`evidence/`):** 164 files frozen by repository law so historical receipts never change.
2. **Intentional cross-language baselines (`bench/`, `research/`):** ~100 files kept as reference baselines for comparing Omega against C/Rust.
3. **Pinned parity oracles & FFI shims:** Files referenced by SHA-256 in committed receipts or used as read-only referees during qualification.
4. **Remaining Stage 2 GB10/runtime C backlog:** Legacy C silicon tests and runtime files awaiting live GB10 cutover to their pure-`.om` replacements.

The migration rule is strict: **implement the `.om` replacement → qualify parity against the C oracle → switch consumers → delete the C file and record the retirement in `PARITY.tsv`.**
