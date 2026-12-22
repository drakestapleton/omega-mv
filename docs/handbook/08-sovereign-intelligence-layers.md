<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Chapter 8: The Sovereign Intelligence Stack

Beyond the compiler (`seed/`) and GPU layer (`gpu/`), `omega-mv` integrates the complete **Sovereign Intelligence (SI)** ecosystem as pure-`.om` layers. Every public SI repository is classified in [`si/STACK.tsv`](../../si/STACK.tsv): **46 repositories integrated** with full pure-`.om` Git history and **25 active non-Omega repositories converted** to pure `.om`, all built exclusively by `seed/out/omc`.

---

## 8.1 `aienux/`: The Operating System Layer (`112` Gated Units)

**Aienux** is the operating system kernel and bare-metal substrate Omega is designed to run on.
- **Bare-metal UEFI (`SPARK.EFI`):** Compiled directly by `seed/out/omc` using `target a64efi` (`docs/baremetal/SPARK-LIVE-BOOT.md`), packing offline firmware bundles (`OMFWBND1`) and booting cleanly on DGX Spark without touching UEFI NVRAM.
- **Stage-0 Boot & Hardware Control:** `aienux/atlas/` (stage-0 SHA-256 boot verifier), `aienux/net/rtl8127/` (pure-Omega 10GbE driver), `aienux/supervisor/`, `aienux/connector/`, `aienux/debugger/`, `aienux/pi-register/`.
- **Kernel Subsystems:** Pure-Omega conversions of `capability`, `store`, `boot`, `argus`, `disk`, `net/core`, `kernel/{core,hal,mm,arch,artifact}`, `aegis`, and all 21 Wave 4 kernel crates (`aienux/crates/`).

---

## 8.2 `core/`: Runtime, Memory, Physis, RSI & Agent Core (`64` Gated Units)

- **Sovereign Core (`core/sovereign-core/`) & Aegis (`core/aegis/`):** Standalone pure-Omega runtime loop, DAG scheduler, heartbeat monitor, policy allowlist, SHA-256 append-only journal, and gateway engine.
- **Cortex (`core/cortex/`) & Dream (`core/dream/`):** Authoritative structured memory store and dynamic dream-cycle session memory consolidation.
- **Recursive Self-Improvement (`core/rsi/`):** Sealed evaluation judge (`core/rsi/om/eval/`) and V2 ECDSA P-256 governance promotion ratchet (`core/rsi/om/governance/v2_main.om`) wired into Wall 3 and Wall 4 of the Helix RSI gate.
- **Omega Physis (`core/physis/`):** Pure-OM-2 physical optimization engine (`9` mirrored units in `core/units.tsv`).
- **Hive & Mission (`core/hive/`, `core/hive-not-swarm/`, `core/hive-view/`, `core/mission/`, `core/openclaw/`, `core/mobhub/`):** Axial hexagonal hive geometry, exact rational concurrency modeling, task leasing, and mission orchestration.

---

## 8.3 `protocol/`: Security Networking, Wire Protocols & Coordination (`34` Gated Units)

- **Networking & Identity:** `protocol/omnet/` (Omega networking stack), `protocol/interplane/` (Interplane forge/strand exchange protocols), `protocol/rad-id-sync/` (Radicle identity anchor & quorum validator), `om/tls/` (pure-Omega TLS 1.3 client with ChaCha20-Poly1305, AES-GCM, X25519, P-256/RSA, and X.509 path validation).
- **Synapse Coordination (`protocol/synapse/`):** Pure-Omega multi-agent coordination suite (`map`, `board`, `claims`, `pulse`, `mcp`, `core` changeset/DAG/lease/SHA-256 ledger).
- **Bundle & Consent Protocols:** `protocol/uor-gpu/` (pure-Omega UOR/Prism GPU bundle verifier with historical Lean 4 policy model `UorGpuWorld.lean`) and `protocol/open-humanity/` (opt-in peer assistance protocol, personal data firewall, and `AITR` v1 consent/export codec).
- **Compact Agent Wire Protocols (`tools/trit/`, `tools/codebook/`):** Trinary Doctrine wake signals (`trit`, T-002) and signed 3-digit layered codebook (`ocb2:` HMAC-SHA256) with historical Lean 4 replay (`TritSignal.lean`, `CodebookProof.lean`; new proofs use Evidentia `OMEV02`).

---

## 8.4 `train/`: Training, Omega LLM (`ollm`), Forge & Closed-Loop RLVR (`87` Gated Units)

- **Omega LLM (`train/omega-llm/`):** Pure-Omega language model training and inference engine (`ollm`) targeting `aarch64`, `gb10`, `x86linux`, `x86efi`, `a64efi`, and `darwin`.
- **Omega Forge (`train/forge/`):** Pure-OM-2 training stack milestones M1-M6 (`6` registered units in `train/units.tsv`), with archived receipts for M1-M6, 2x DigitalOcean H100 (`docs/evidence/forge-do-h100/`), 200K-step overnight GB10 (`docs/evidence/forge-gb10-overnight/`), and 26/165 GB10 RLVR (`docs/evidence/forge-gb10-rlvr/`).
- **Frozen Coding Benchmark (`train/omega-llm/tools/bench/`):** `165` frozen `.om` coding tasks (`tasks.om`, `expect.txt`, `bench.om`) used to measure model coding accuracy without benchmark drift.
- **5-Stage Closed-Loop Verified RLVR Factory (`seed/helix/ollm_factory/`):** Generates synthetic `.om` tasks, compiles and verifies solutions through `seed/out/omc` with zero leakage, trains 15.8M Merkle-chained `OLLMSP01` specialist checkpoints on GB10 using the pure-Omega SM121 training JIT (`ollm-helix-gb10`), and evaluates against the frozen benchmark.
- **Primitives:** `train/dnn/`, `train/blas/`, `train/openaccel-lab/`, `train/kernel-template/`.

---

## 8.5 `bridge/`: Foreign Compatibility & Pure-Omega Shared Libraries (`176` Gated Units)

- **`bridge/omega-bridge/`:** Generates ABI v2 (`omega2_`) bindings so C, Rust, or Python hosts can call compiled `.om` function-mode units safely with explicit ownership and capability checks.
- **`bridge/shlib/`:** Builds standard AArch64 Linux ELF shared libraries (`.so`) **directly from Omega without `gcc`, an assembler, or `ld`** (`shlib.om` converts `omc`'s `OMOBJ001` object output into a dynamic `.so`, supporting inter-library dependencies, C imports, persistent state, and mutex serialization, including a pure-Omega `libnvidia-ml.so.1` and `libomega-ampere-qmd.so.1`).
- **Ecosystem Adapters:** `bridge/tensorfold-omega/`, `bridge/cuda/` (CUDA compatibility profile checker), `bridge/nvml/`, `bridge/ggml/`, `bridge/babel/`, `bridge/kit/`.

---

## 8.6 `apps/`: User-Facing Systems & Frontier Pure-OM-2 Applications (`140` Gated Units)

- **Web, Forge & Publishing:** `apps/interplane-forge/`, `apps/aienos-site/`, `apps/interplane-site/`, `apps/hop/`, `apps/omtex/`, `apps/om-mod/`, `apps/edge/`, `apps/translate/`, `apps/readings-window/`, `apps/lean-opt/`.
- **Frontier Pure-OM-2 Engines:** Standalone zero-dependency cryptographic, formal, and compute engines compiled by `seed/out/omc` (Evidentia `OMEV02` for new proofs; historical Lean 4 modules preserved for mandatory replay):
  - `omega-fhe`: CRT-NTT Ring-LWE BFV homomorphic encryption.
  - `omega-zk`: Goldilocks-field ZK-STARK / FRI prover & verifier.
  - `omega-sat`: CDCL SAT solver with DRAT proof verification.
  - `omega-vsa`: Vector Symbolic Architecture (`OMVSA1`).
  - `omega-ca`: Reversible Margolus cellular automata.
  - `omega-mindmesh`: 6-stage closed-loop cognitive mesh + GB10 runner.
  - `omega-symbiote`: 20-core Grace NEON parallel compute engine.
  - `omega-chrono`, `omega-morph` (`OMMP01`), `si2-live`.

---

## 8.7 `si/`: Front Door, Tooling, Ledger & Editors (`503` Gated Units)

- **Master Ledger (`si/STACK.tsv`):** Canonical index of every SI repository, Radicle/Interplane ID, commit hash, and integration status.
- **Developer & Agent Tooling:** `si/mcp/` (Omega MCP server), `si/harness/` & `si/aien-harness/` (workflow/eval gates), `si/inquisitor/` (code gatekeeper & secrets scanner), `si/agent-archive/` (hash-chained provenance archive), `si/harvester/`.
- **Corpus, Packaging & Editors:** `si/rosetta/` (367-file Rosetta corpus), `si/benchmarks/`, `si/architecture/`, `si/receipts/`, `si/packages/` (including deterministic Homebrew formula generation), `si/editors/tree-sitter/`, `si/editors/vscode/`.
