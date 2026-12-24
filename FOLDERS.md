<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Folders: what each one is for

These notes were kept from the retired crumb files (Drake, 2026-11-08: "get rid of crumbs",
"keep the parts that worked"). They are plain notes: nothing generates or checks them. If a change
makes a note wrong, fix the note in the same change. Folders with no written note are not listed.
Two crumb files already under evidence/ stay, because existing evidence is never deleted; their notes are still listed here.

## `intelligence/` and `omega-helix/`

[Semantic memory](intelligence/semantic-memory/README.md) owns the host integration and synthetic checks. The catalog indexes the example. The consolidated Omega Helix source uses the repository LICENSE and NOTICE (prior revisions retain their original license). Private histories stay outside Git.

## `aienux/`

Aienux, the OS layer of Sovereign Intelligence (SI), mirroring `gpu/`: pure-Omega units moved here from canonical Aienux (`rad:z2Q6ob2gL6Qo5oUMpyehukayVF7mN`, `1f12818d`) plus its OS-layer siblings `rtl8127-omega`, `spark-supervisor`, and `spark-connector` with full Git history, and pure-Omega conversions of `atlas` (`aienux/atlas/`), `pi-register` (`aienux/pi-register/`), `spark-debugger` (`aienux/debugger/`), `capability`, `store`, `boot`, `argus`, `disk`, `net/core`, `kernel/core`, `kernel/hal`, `kernel/mm`, `kernel/arch`, `kernel/artifact`, `aegis`, and all 21 remaining Wave 4 Rust crates (`aienux/crates/`). `aienux/README.md` gives the layout and `aienux/UNITS.md` describes the unit ledger, including the GPU, Helix and SI2 additions from Aienux `71a521f3` and offline L554 work under `aienux/gsp/l554/`.

Rules:

- only Omega source and the provenance tables describing the move; C, Rust, assembly, Python, shell and other files stay upstream until rewritten in Omega and are listed in `aienux/NOT-YET-OMEGA.tsv` and `aienux/NOT-YET-OMEGA-EXTRAS.tsv`
- every unit is built by this repository's own `seed/out/omc`; no moved unit carries a compiler pin of its own and `aienux/units-gate.om` refuses any other compiler
- `aienux/import/` is the record of each move (`filter-repo` command, `paths.txt`, `commit-map`, `ref-map`); never edited after the landing that wrote it
- existing receipts stay upstream where they were written; new receipts are written in this repository's `evidence/`

## `apps/`

User-facing Sovereign Intelligence applications, Forge, web generators, proof DAG tooling, publishing tools (`interplane-forge`, `aienos.com`, `interplane.io`, `hop`, `omtex` moved with full Git history under `apps/import/`, plus pure-Omega conversions of `omega-projects`, `aien-edge`, `readings-window`, `aien-translate`, `apps/core/`, `apps/site_builder/`, and `apps/lean-opt/`), and standalone pure-OM-2 frontiers (`si2-live`, `omega-morph` `OMMP01`, `omega-chrono`, `omega-symbiote` 20-core Grace NEON, `omega-vsa` `OMVSA1`, `omega-zk` Goldilocks STARK/FRI, `omega-ca` reversible Margolus CA, `omega-mindmesh` 6-stage closed loop + `mindmesh_gb10_run.om`, `omega-sat` CDCL+DRAT, and `omega-fhe` CRT-NTT Ring-LWE BFV, and `omega-noca` native macOS computer-use agent + `:8090` router + Spark GPU router + unified Meta Muse Glimmer 1.5 Blackwell GB10 NVRM text/vision engine, and `omega-diffusion` Pure-Omega SDXL Turbo image diffusion engine (`hot_bufs.om`, `png.om`, `O(1)` hash-indexed `safetensors.om`, `vae_math.om`, `bpe.om`, `clip.om` + `clip_simd_{a64,x86}.om`, `unet.om` + `unet_simd_{a64,x86}.om`, `vae.om` + `vae_simd_{a64,x86}.om`, `sampler.om`, dual-arch `a64linux`/`x86linux` drop-in `sigmapulsar` TSV `worker.om`, and `gpu/` Zero-CUDA Blackwell GB10 SM121 engine (`emit_diff_sm121.om`, `runtime_gb10.om`, `clip_gb10.om`, `unet_gb10.om`, `vae_gb10.om`, `adapter_gb10.om`, `test_gb10_{parity,vae,e2e}.om`))), mirroring `gpu/`: pure-Omega `.om` units only, gated by `apps/units-gate.om` (`OMEGA-APPS-UNITS`, 140 units) plus standalone per-app gates. Remaining non-Omega files stay upstream and are indexed in `apps/NOT-YET-OMEGA.tsv`.

## `bridge/`

Compatibility, conversion and ecosystem bindings of Sovereign Intelligence: existing CUDApp compatibility slices (`bridge/cuda/`, `bridge/nvml/`, `bridge/shlib/`) plus pure-Omega units moved with history from `omega-bridge`, `omega-bridge-kit`, `ggml-omega`, and `babel` (`bridge/import/`) and `bridge/core/`, gated by `bridge/units-gate.om` (`OMEGA-BRIDGE-UNITS`, 176 units). Remaining non-Omega files stay upstream (`bridge/NOT-YET-OMEGA.tsv`).

## `core/`

Runtime, memory, recursive self-improvement, mission orchestration and agent core of Sovereign Intelligence (`aien-sovereign-core-mv`, `aien`, `cortex`, `spark-rsi-mv`, `omega-mission`, `hive-view` moved with full Git history under `core/import/`, plus pure-Omega conversions of `hive-not-swarm`, `spark-dream`, `spark-hive`, `mobhub`, `openclaw-rs`, and `aegis-runtime-mv`, and pure-Omega V2 P-256 RSI promotion gate and Sovereign Core standalone runtime/CLI), mirroring `gpu/`: pure-Omega `.om` units only, gated by `core/units-gate.om` (`OMEGA-CORE-UNITS`, 64 units). Remaining non-Omega files stay upstream (`core/NOT-YET-OMEGA.tsv`).

## `protocol/`

Security networking, wire protocols and Synapse coordination of Sovereign Intelligence (`omnet`, `aien-protocols-mv`, `interplane-mv`, `synapse-map`, `synapse-board`, `synapse-claims`, `synapse-pulse`, `synapse-mcp` moved with full Git history under `protocol/import/`, plus pure-Omega conversions of `rad-id-sync`, `open-humanity` including the exact-byte wire codec and `AITR` v1 consent/export + trace-receiver contract, and `synapse` under `protocol/synapse/core/`, and the pure-Omega UOR/Prism GPU bundle verifier and CLI under `protocol/uor-gpu/` with its historical Lean 4 policy model in `protocol/uor-gpu/proofs/`), mirroring `gpu/`: pure-Omega `.om` units only, gated by `protocol/units-gate.om` (`OMEGA-PROTOCOL-UNITS`, 34 units). Remaining non-Omega files stay upstream (`protocol/NOT-YET-OMEGA.tsv`).

## `si/`

Sovereign Intelligence front-door tools, architecture/benchmark/receipt checkers, Omega MCP server (stdio, plus the `si/mcp/http/` web front for MCP HTTP connectors), harness examples, Rosetta corpus, editor fixtures and master integration ledger (`si/STACK.tsv`), mirroring `gpu/`: pure-Omega `.om` units only (`sovereign-intelligence`, `aien-architecture-mv`, `benchmarks-mv`, `aien-receipts`, `omega-mcp`, `omega-harness`, `omega-rosetta`, `tree-sitter-omega`, `vscode-omega`, `omega-packages` moved with full Git history under `si/import/`, plus pure-Omega conversions of `omega-seed-challenge`, `homebrew-omega`, `harvester`, `aien-harness`, `agent-archive`, and `spark-inquisitor`), gated by `si/units-gate.om` (`OMEGA-SI-UNITS`, 503 units). `si/directives/` holds shared 1-line `.om` directives (`om2.om`, `target-*.om`). Every public SI repository is classified in `si/STACK.tsv`, and remaining non-Omega upstream files are indexed in `si/NOT-YET-OMEGA.tsv`.

## `train/`

Training, neural-network primitives and accelerator kernel labs of Sovereign Intelligence (`aien-train`, with Omega LLM (`ollm`) in `train/omega-llm/` across `aarch64`/`gb10`/`x86linux`/`x86efi`/`a64efi`/`darwin`, `omega-dnn`, `omega-blas`, `openaccel-lab`, `omega-kernel-template`), mirroring `gpu/`: pure-Omega `.om` units only, moved with full Git history (`train/import/`), gated by `train/units-gate.om` (`OMEGA-TRAIN-UNITS`, 87 units). Remaining non-Omega files stay upstream (`train/NOT-YET-OMEGA.tsv`). Omega LLM is developed here since 2026-11-19, so `train/omega-llm/` also holds Omega written in this repository.

## `train/omega-llm/tools/bench/`

The Omega coding benchmark of Omega LLM: `bench.om` (the tool), `tasks.om` (165 tasks, one behaviour each, with their shared inputs) and `expect.txt` (the frozen results of the references). The task set is frozen: a change to `tasks.om` or `expect.txt` makes earlier scores incomparable, and `bench check` must pass after any change. Written here, not imported.

## `train/forge/`

Omega Forge: 100% pure seeded-OM-2 dense, MoE, 5D distributed, cluster, and observability training suite (`core/`, `formats/`, `data/`, `moe/`, `dist/`, `cluster/`, `obs/`, `proofs/`, `tests/`), with zero Python, zero C/GCC, and zero CUDA dependencies, 6 zero-axiom Evidentia `OMEV02` proofs, fail-closed M1 to M6 regression gates (`gate_m1.sh` .. `gate_m6.sh`, `gate_all.sh`), and live GB10 overnight, GB10 RLVR, and 2x H100 receipts (`docs/evidence/forge-*`). See `train/forge/README.md` and `train/forge/UNITS.md`.

## `train/forge/memc/`

Shared library for the unified compiler's `--memory` command, standalone
driver and test programs, including the causal-anchored 4-way 11-bit
rANS v2 backend (`ans.om`, `ans_x86.om`, `ans_a64.om`, `ans_link.om`,
`ans_om.om`). `gpu/tile/memory.mk` compares the generated code and checks
it against synthetic data (with the zero-axiom Evidentia `OMEV02` proof
in `proofs/memc/`). The diskless guest lives in `tests/memory/`. Keep
model data and generated programs out of source control.

## `bench/inference_cost/`

Held-out inference-cost benchmark: evaluate verified programs produced per unit of inference cost; `handover.om` decides from its run records whether a candidate model takes over a job (no real handover decided yet)

## `bench/omc_efficiency/`

OMC-EFF fixed efficiency protocol for the seeded Omega compiler (PROTOCOL.md; PROTOCOL-2.md in-process runtime metric; PROTOCOL-3.md OM-2 source profile; PROTOCOL-4.md Omega drivers and corrected control and exit checks): seven scalar kernels with C twins and committed OM-2 variants, Wolfram-computed expected outputs, the Omega measurement conductor, its coordinator and its self-test

Rules:

- PROTOCOL.md, PROTOCOL-2.md, PROTOCOL-3.md and PROTOCOL-4.md are frozen at their commits; any change to cases, arms, rounds, seeds, metrics or rules is a new protocol version, never an edit
- want/*.out values are computed by Wolfram independently of both compilers; never regenerate them from a compiler's output
- the conductor computes no statistics and never reruns a case to select a result
- kernels/om2/CASE.om is kernels/CASE.om plus one om2 line and out spelled obuf, checked by run.om and never generated at run time
- the drivers are Omega (conductor.om, run.om, selftest.om); a control counts as detected only on a valid run whose output differs, and run exits 1 when any conductor invocation fails

## `bench/q36_conformance/`

Q36 forced-prefix numerical diagnostics in seeded Omega. The host fixtures, scalar checkpoint evaluator, trace importers and Evidentia checks run independently of the optional GB10 probes. Use fresh output directories. Operator captures, private prompts and checkpoints stay outside this tree.

## `bench/prime_race/`

AIEN Prime Drag Race implementation side: the shared protocol helper (command line, timed loop, report, canonical bitmap export) and the conventional CPU baseline sieve that other entries are checked and compared against

Rules:

- canonical bitmap format is the contract; never reuse previous pass results; no CUDA symbols in AIEN binaries

## `bridge/cuda/`

The CUDA compatibility profile slice: one slice of CUDApp `compat/` at `84b524ca` (its `compat/cuda/` profile), written in Omega only: the profile checker (`c0_check.om`), the frozen profiles, the fixture writer that makes the PTX, the link-only `libcuda.so.1` stub and synthetic executables (`fixture.om`), and the gate (`gate.om`, step `bridge-cuda`) that replays CUDApp's `test.sh`. See its README.

Rules:

- the profiles and `c0_check.om` are byte copies of CUDApp's, pinned by `copied.tsv`; v1 and v2 are history and never edited
- `test-sh-84b524ca.txt` and `fixture-*.tsv` are outputs of the old implementation, never retyped; only the oracle tier (CUDApp checkout and old omc given) checks gcc's builds and transcript lines 1 and 2
- no C, Python or shell in this directory; the C test application stays in CUDApp as the foreign program under test

## `bridge/nvml/`

The NVML library slice: one slice of CUDApp `compat/` at `84b524ca` (its `compat/nvml/` files). `libnvidia-ml.c`, `nvml.h` and `libnvidia-ml.map` are omega-bridge output of `gpu/nvidia/native/nvml/api.om`, so they are listed as derived in `derived.tsv` and not stored; the gate (`gate.om`, step `bridge-nvml`) makes them again with a pinned omega-bridge generator and compares digests. See its README.

Rules:

- nothing generated is stored here; a derived file is a row of `derived.tsv` (source, generator and output digests)
- the omega-bridge generator is an input pinned by digest, never a copy in this tree

## `bridge/shlib/`

AArch64 Linux shared libraries written by Omega alone: `shlib.om` turns omc's object-mode output (`OMOBJ001`) and a table into an ELF shared object (no C compiler, assembler or linker), and writes a probe executable that loads it through the system's dynamic loader. Libraries can need other libraries, import C functions, keep state between calls and run every call under a lock. `test.om`, `dep.om` and `imp.om` are the gate's test units; `nvml.om` is CUDApp's libnvidia-ml.so.1 with real bodies over `gpu/nvidia/native/nvml/`, and `nvrmfake.om` with `rmfake.om` (CUDApp's RM fake, unchanged) is the transport the gate runs it against. `ampqmd.om` is archived CUDApp's `omega_ampere_qmd.c` as `libomega-ampere-qmd.so.1`. `README.md` says what works and its limits.

Rules:

- only Omega source and its tables; C and `gcc` checks run outside the tree, and the gate runs `readelf` only as a read-only oracle
- every change keeps `tests/gates/run.sh shlib` passing with all its controls caught

## `docs/autodiff/`

M21 OMEGA_AUTODIFF scope, op and error-contract table, status (not qualified)

## `docs/dual/`

DUAL (ARCH-0031) documents in omega: applicability experiment method and findings (APPLICABILITY_EXPERIMENT.md). Experimental; no production gate.

## `docs/baremetal/`

DGX Spark bare-metal live-boot operator runbook (`SPARK-LIVE-BOOT.md`) covering unified `SPARK.EFI` build, offline `OMFWBND1` bundle packing, and fail-closed `BootNext` staging rules.

## `docs/gpu/`

GPU driver wire-format, bring-up, and silicon benchmark references (`GSP_RPC_REGISTRY_REFERENCE.md`, `PI_DRIVE_27B_SPARK.md`, `Q38_27B_GB10_STRESS_20261119.md`). Documentation only; pure-Omega driver units live under `gpu/driver/`.

## `docs/handbook/`

Complete human-readable formal handbook for Omega (`README.md` index + Chapters 1 to 9 covering system architecture, the seed chain and 4-strand BFT DDC, the OM-1/OM-2/OM-3 language, `omc`/`ng`/`ΩIR`, memory/effects/safety, Zero-CUDA GPU & `q36` inference, the Proof-Carrying Helix & Hive Shield + historical Lean 4 proofs, the Sovereign Intelligence layers, and verification gates/evidence). Informative reference; normative specs (`docs/one_layer/OMEGESE.md`, `spec/omegese-om2.md`, `spec/omegese-om3.md`, `seed/ng/IR.md`) and executable gates remain authoritative.

## `docs/reservoir/`

Reservoir reference and contracts (omega#440): RESERVOIR_REFERENCE.md pins the authors' paper and code, lists discrepancies, declares the Gate 2 contract and benchmark protocol before any run, and reports the results; gate2_config.json is generated by res_qualify config and checked for drift.

## `docs/tensor/`

M20 OMEGA_TENSOR spec and qualification checklist

## `evidence/hosted-x86-aien-abi1/`

Seed0-born exact ABI1 plus hosted-x86 superset CPU qualification; no GPU or driver execution

## `evidence/physics0/learner/`

Immutable receipts of learner development runs (seeds 1..5 per level, HOLDOUT/TRIAL/REP withheld by the harness). New files per cut, never rewritten.

## `gpu/`

Omega GPU, the GPU layer of Sovereign Intelligence (SI) (aien-architecture-mv ADR 0047): one directory per back end (`gpu/amd/`, `gpu/nvidia/`, `gpu/intel/`, `gpu/spirv/`, `gpu/hw/`), moved here from the now-archived `CUDApp` one piece per landing with the history of its Omega files (`gpu/units.tsv`, 405 units, `OMEGA-GPU-UNITS`), plus `gpu/driver/` (including `gpu/driver/aien-gpu/` with provenance in `gpu/import/aien-gpu/`), `gpu/cuda-crack/`, and pure-Omega conversions `gpu/adapters/`, `gpu/head-to-head/`, `gpu/forge/`, `gpu/algebra/`, `gpu/checker2/`, `gpu/rx/`, `gpu/physics0/`, and `gpu/turing/` (gated separately by `gpu/extra-units.tsv` / `gpu/extra-units-gate.om`, 79 units, `OMEGA-GPU-EXTRA-UNITS`). `gpu/README.md` gives the layout.

Rules:

- only Omega source and the data tables its units read; a C, Python, shell or other file is rewritten in Omega first or stays out (Drake, 2026-11-14: "make sure it's pure omega"); for AMD, `gpu/amd/NOT-YET-OMEGA.tsv` lists each such file and its class, generated by `gpu/amd/rest/classify.om`, never typed
- every unit is built by this repository's own `seed/out/omc`; a back end carries no compiler pin of its own and its gate refuses any other compiler
- `gpu/<vendor>/card.tsv` records the bytes the receipts record (what ran on hardware, and host-built references marked `host`), written once from the receipts it names; never regenerated from a build
- `gpu/<vendor>/import/` is the record of a move (command, commit map); never edited after the landing that wrote it
- receipts stay in CUDApp where they were written; new receipts are written in this repository's `evidence/`

## `gpu/tile/` & `gpu/driver/` consolidated layout (v1.5 Wave G)

- `gpu/tile/sm121/`: consolidated SM121 SASS encoders and NVFP4 numerics (`bw_enc_sm121.om`, `cubin_elf.om`, `bw_enc_sm121_v2.om`, `nvfp4_numerics.om`, tests).
- `gpu/tile/spirv/`: SPIR-V optimizer (`spirv_opt.om`), Helix e-graph/dual checker (`helix/`), and `irspirv/`.
- `gpu/tile/targets/{x86,arm}/`: standalone CPU target backend modules (frozen Rung-5 `seed/omc/omc.om` unchanged).
- `gpu/driver/{vfio,stream,synapse}/`: unified userspace GPU drivers (preserving 5/5 Evidentia OMEV02 proofs under `gpu/driver/stream/verification/`).
- `gpu/head-to-head/`: merged paired A/B GPU benchmark and SSE validation harness.
- `gpu/amd/` and `gpu/intel/xe/`: deduplicated AMD GFX942/KFD (`targets.om`, `rdna_profiles.om`) and Intel Xe3 Panther Lake (`xe3_*.om`, `intel_connector.om`) units (redundant `*/om/` copies removed).

## `gpu/tile/` compiler example

`nvfp4-gemm.omg.hex` is the NVFP4 Tile input emitted by `omgc_gate --hex`. Recreate it with `make -f gpu/tile/omgc.mk check` and compare `build/check.omg.hex`.

## `gpu/tile/discovery/`

The G9 compiler emits a scorer, an independent response checker and
optionally one SM121 image or two cooperating images and a marginal
plan. The decoder and warp model run on a host. See
`g9/README.md` for the command, ordering rules and measurement limits.

## `gpu/amd/rest/`

One slice of the AMD back end: the checks that CUDApp `84b524ca` ran in C, Python, shell and LLVM assembly, written in Omega: `gate.om` (step `gpu-amd-rest`) replays the verdicts those checkers recorded against the Omega-built units, `classify.om` writes `gpu/amd/NOT-YET-OMEGA.tsv` from `classes.tsv`. See its README.

Rules:

- the `*-verdicts.tsv` and `llvm18-sections.tsv` tables are outputs of the old checkers, generated by the oracle scripts named in their headers and the README, never retyped; a case not replayed is a `notrun` row with its reason
- `gpu/amd/NOT-YET-OMEGA.tsv` is regenerated by `classify.om` when `classes.tsv` or the CUDApp tree changes; a CUDApp AMD path no rule covers fails it
- no C, Python or shell here; the old checkers stay in CUDApp as the oracles that recorded the tables

## `gpu/amd/bench/barrier/`

Host micro-benchmark for a gfx942 grid barrier against an AQL dispatch barrier. `gate.om` is the program (compiled with `gpu/amd/gfx942/exec/fma.om` by `seed/out/omc`). `seq.s` and `seq.enc` are the data tables that program feeds to `llvm-mc-18` and compares. It does not submit a packet. `README.md` has the command; `CAPABILITY.md` is the list of operations Omega cannot express yet.

## `gpu/nvidia/`

The NVIDIA units of Omega GPU, the GPU layer of Sovereign Intelligence (SI) (aien-architecture-mv ADR 0047), moved from CUDApp with the history of their files. Step 2 brought the five seeded-Omega units Omega NG pins (`seed/ng/cudapp.lock`): the sm_121 encoder ng pins (a different file from the top-level `om/encoder/bw_enc_sm121.om`, which the Makefile uses), the allocator, the cubin writer, the Blackwell launch unit and the nvrm context unit. Step 3 brought the rest of CUDApp's `om/` tree to `gpu/nvidia/om/` and step 4 the rest of its `native/` tree to `gpu/nvidia/native/` (their CUDApp layout kept). `gpu/nvidia/README.md` and `gpu/UNITS.md` say what is here and what is still in CUDApp.

Rules:

- only Omega source (Drake, 2026-11-14: "make sure it's pure omega"); anything else is rewritten in Omega first or stays in CUDApp, listed in the README
- the bytes of the five pinned units are checked by `seed/ng/gpu/gate.cases` against the digests in `seed/ng/cudapp.lock`; a change to one is a re-qualification of that gate, never a silent edit
- `gpu/nvidia/import/` and `gpu/import/` are the records of the moves (command, commit map); never edited after the landing that wrote them
- every unit in `gpu/units.tsv` must compile reproducibly with `seed/out/omc` (`tests/gates/run.sh gpu-units`); the table is written from CUDApp `om/units.sh` and the moved `native/` programs, and changes only with the units it lists

## `gpu/nvidia/driver/`

New Omega for decision logic still written in C in CUDApp `nvrm/` and `m16/` (84b524ca), not a move: card selection, the class-list marshalling, the GPFIFO retire window, the `/proc` readers and failure messages, the M16 marker wait, the enqueue bound and slot search, the extra-channel guard, the copy, allocation-size and VRAM checks. Its gate (`tests/gates/run.sh gpu-driver`) compares it with `oracle-cases.tsv`, printed by a C oracle kept outside the tree. `coverage.tsv` says where the logic of every C function of those directories lives. See its README.

Rules:

- `oracle-cases.tsv` is output of the old C, never retyped; regenerate it with the oracle the README names (sha256) and change it only with that oracle
- the parts are joined in the order of `parts.txt`, not listed in `gpu/units.tsv`
- `coverage.tsv` is generated by the generator the README names, never edited by hand
- no C, Python or shell in this directory; the oracle, its mutation controls and the coverage generator stay outside

## `gpu/runtime/`

One slice of the work on archived CUDApp `src/` (the legacy C runtime, `84b524ca`), not its move: the inventory of every CUDApp `src/` file against this tree (`inventory.om`, its input lists and its committed output `INVENTORY.tsv`), the Omega rewrites done so far of files without an ident record (listed in `rewrites.tsv`; `scanref.om` replaces archived CUDApp's `omega_gpu_scan_ref.c`), and the gate (`gate.om`, step `gpu-runtime`). See its README.

Rules:

- only Omega source and the tables it reads; the old C stays in CUDApp, and the oracle drivers that run it are kept outside the repository by the lane that wrote them, identified by sha256 in the README
- `INVENTORY.tsv` and `check/*.expect.txt` are outputs, never typed: the first is regenerated by `inventory.om`, the second by the oracle
- a rewrite adds its row to `rewrites.tsv` and a `checks.tsv` row whose parts include the Omega file; the gate fails a rewrite with no such row

## `gpu/nvidia/checks/`

Omega checks for part of CUDApp `tests/` and `tools/` (one slice of porting them, not the whole port), each with its table of expected values, their gate `OMEGA-GPU-CHECKS` (`tests/gates/run.sh gpu-checks`), and `INVENTORY.tsv`, which lists every file of CUDApp `tests/` and `tools/` with its status. `README.md` says what each check covers and what it does not.

Rules:

- only Omega, tables and Markdown; the C oracles that wrote the tables are kept outside the repository by the lane, identified by sha256, with their build line in `README.md`
- a table is the output of its oracle at the CUDApp commit its header names; regenerate it, never retype a value
- `ports.tsv` is the only hand-written input; `INVENTORY.tsv` is written by `inventory.om` from it, a CUDApp checkout and the `gpu/` file list, and the gate fails when it disagrees with `ports.tsv` or names a `gpu/` file this tree does not have
- every check has a table control, every row of `mutants.tsv` must compile and be caught, and a FROM must match exactly one line of its part

## `gpu/spirv/`, `gpu/intel/`, and `gpu/hw/`

Seeded-Omega SPIR-V and Intel Xe GPU units: `gpu/spirv/` holds the pure-Omega SPIR-V emitter (`emit.om`), validator (`val.om`), compute executor (`run.om`), bit-exact 0-ulp reference/checker with SHA-256 (`conform.om`), single-instruction float-operation mutant generator (`mut.om`; `om-gpucoord spirv-check` requires every flipped add/sub/mul/div of `rmsnorm` and `fsum16` to be rejected, `spirv-sweep K` runs one kernel), and `omega-run.sh` / `check.sh` (replacing Vulkan/lavapipe, external `spirv-val`, and Python OpenCL/Level Zero runners). The six-fixture Intel host suite (`kit.om`) requires external `spirv-val` and keeps malformed modules in `gpu/spirv/tests/` for lint tests. `gpu/intel/` holds the experimental Xe2/Xe3 `drm/xe` backend (`xe/requests.tsv`, `records.om`, shared `encode.om`, `batch.om`, `isa.om`, `plan.om`, `launch.om`, `xe/tests/`, and `gate.sh`). Direct dispatch is disabled. `gpu/hw/` holds `hwman`, the hardware capability manifest (`gpu/hw/*.om` with `gpu/hw/manifest.tsv`).

## `gpu/kernels/`

The model-kernel registry of the `omega` package (docs/OMEGA-PACKAGE.md "Kernels"): `registry.tsv` maps (op, shape, target) to how `omega kernels` builds the kernel with this repository's own emitters and how it checks it, and `models/*.ops` lists the ops of a model.

- only tables; a row names files that exist in the tree and a BUILD/CHECK kind that `tools/omega/kernels.om` implements
- a GPU row's check is a host check; device execution stays NOT_RUN until that device has a receipt
- an op a device cannot get has no row for that target: `select` names the skip, it never borrows another target's row

## `tools/pascal/`

The [Pascal kit](tools/pascal/README.md) builds standalone x86-64 Linux diagnostics for two sm_61 cards. Its Omega sources generate PTX and a fixed CUDA Driver API call sequence, check the packed fixture and collect a local report. The build uses NVIDIA's assembler. Hardware execution requires the installed NVIDIA driver. Local volunteer reports stay out of the evidence tree.

## `tools/omega/` and `bin/`

The `omega` package: `bin/omega` (the one shell file, choosing lib/<cpu> by `uname -m`), the seeded-Omega command (`driver.om`, `kernels.om`, `main.om`, `arch-<cpu>.om`), its builder (`build.om` with `package.tsv`) and its gate (`gate.sh`).

- every program in the package is seeded Omega compiled by the pinned `seed/out/omc`; `bin/omega` only picks a directory
- `package.tsv` lists every program and shared file; the builder records every hash in MANIFEST.tsv
- a kernel enters the cache only after its check passed, under a key that covers every program the build and check run and every file the build reads

## `native/`

Handwritten .om units of omega-mv that are not part of the seed ladder: the ORIG-4 shadow advisor (native/orig4).

## `native/autodiff664/`

Bounded native .om reverse-mode tape (rank 2, f32, 32 nodes) over M20 metadata-v1; E1-tile reductions and C M21 accumulation order (#664, not qualified)

## `native/orig4/`

ORIG-4 shadow advice for the matvec arm chooser (omega-mv#731, spec/shadow-advice-v0.md): shadow.om advisor unit, shadowmain.om entry, orig4.pin, immutable ORIG-2 candidate images. Default off; advice only, never a decision.

## `native/orig4/candidates/`

Immutable ORIG-2 candidate checkpoints (aien-train evidence/SI19-ORIG2/candidates, byte-identical; SHA256SUMS) scored by the ORIG-4 shadow advisor. Never edited; a new candidate is a new file.

## `neuralese/`

Bounded untrusted representation envelopes and explicit checked Omega decoding; learned extension remains proposed

## `neuralese/fixtures/`

Independent SHA-256 envelope fixtures and exact decoded-source oracles for the native Omega host conductor

## `om/runtime/`

Pure seeded OM-2 runtime units bound through `om/units.sh` into `src/omega_om_units.c` (historically backing retired C runtime facades under `src/runtime/`): `rx_regulate.om`, `rx_mid.om`, `rx_cortex_rec.om`, `rx_plan_core.om`, `rx_projection.om`, `rx_capq_core.om`, `rx_costmodel_core.om`, `rx_route_core.om`, `rx_world_core.om`, `rx_skillroute_core.om`, and `rx_fusion_core.om`.

## `om/tls/`

TLS 1.3 client (chacha20-poly1305, aes-gcm, x25519, P-256/RSA signatures, X.509 path validation) in seeded Omega with its KAT, DNS, interop and mutant suites

## `research/atemporal/` (retired, removed 2026-12-17)

The former `research/atemporal/` AT-0/AT-1 C11/Rust prototypes were retired and removed from the tree during the 2026-12-17 pure-Omega cutover. Active `research/` subdirectories are `research/dirac-oracle/`, `research/m15/`, `research/om-bench/`, and `research/r14-failure-modes/`.

## `research/om-bench/`

om-bench (#653): frozen measurement contract, family-disjoint task splits, oracles, controls and runner for agent-written Omega

## `seed/agent/`

Seeded Omega coding agent omagent (nanobot-style): agent loop, permissioned tools, JSONL session memory, SSE model streaming, CLI; scripted-mock test referee and nanobot benchmark

Rules:

- Every implementation byte is seeded .om compiled by seed/out/omc; Python under tests/ and bench/ is a test-only referee or mock
- The model is untrusted: its output is parsed by json.om/http.om under fixed caps and a malformed reply runs nothing
- Tool permissions come only from the operator's command line; the default is read_file inside the workspace
- The API key appears only in the Authorization header, never in stdout, stderr, the session file or a child environment
- Tests and benchmarks bind 127.0.0.1 with kernel-chosen ports only and never contact port 18091

## `seed/agent/bench/`

Test-only equal-work benchmark of omagent against nanobot reduced to the same four tools: scripted streaming mock, paired interleaved driver, nanobot launcher.

## `seed/build/`

Pure seeded-Omega build, release, and automation coordinators (`common.om`, `birth.om`, `units.om`, `tlsbuild.om`, `sparkefi.om`, `gpucoord.om`, `release.om`, `gate.om`) taking shell and Python out of the delivery path: dynamic run-time pools (`global ... *`), streaming FIPS 180-4 SHA-256, compiler birth & 8-case size-record verification, byte-for-byte `src/omega_om_units.*` regeneration, TLS 1.3 + FIPS stamping, bare-metal `SPARK.EFI` PE32+ build/verification, SPIR-V/Intel Xe/SM121 GPU model builds, lockfile/zero-disk-secrets/Windows-path checks, UXL delivery verification, reproducible release packaging/verification, and the self-qualification gate `OMEGA-BUILD-COORD`.

## `seed/effects/`

Effect-derived capability manifest in seeded Omega: host-word manifest, ELF syscall check, seccomp cBPF, with probe-parity, strace and bwrap oracle gate

## `seed/equiv/`

Seeded Omega exhaustive u8/u16 equivalence checker for OSC IR v1 scalar functions (issue 826)

## `seed/helix/`

Proof-Carrying Evolutionary Helix (Phases 1 to 4): 4-Strand BFT Stem-Cell Braid (`1,612 B` independent AArch64 seeds: Monk `408 B`, Predator `396 B` at `rung0/seedB0.b0` -> `rung1/hexB1` -> `rung2/omB2`, Trickster `404 B` at `strand3_trickster/seedC0.c0`, Ascetic `404 B` at `strand4_ascetic/seedD0.d0`) for cross-OS/ISA Diverse Double Compilation, Four-Wall Loop-1 Helical RSI Containment Gate (`rsi-loop1.sh --lean`), in-process zero-CUDA SM121 Evolutionary JIT (`helix_jit.om`, `helix-build-jit.sh`), Arboris nervous system benchmarks and SM121 Predator (`arboris_predator.om`, `arboris_nervous_bench.om`), pure-Omega RFC 8032 Ed25519 DDC receipt signer (`sign_ddc.om`), 3-host Byzantine DDC quorum (`seed/helix/ddc_mesh/`), Monk SM121 proof-rung verifier (`monk_check.om`), verified GB10 e-graph optimizer (`egraph_opt.om`), standalone Strand A dual-checker (`dual_checker.om`), production `q36` SM121 kernel extractor (`extract_q36_kernels.om`), self-healing `OMDNA1` antibody evolution (`seed/helix/proof_dna/`), `EGP2` structural e-graph + dual-checker, 16-antibody adversarial Immune System (`immune.om`, Antibody `#17a to #17d`), Strand 5 Aegis (`seed/helix/strand5_aegis/`, OM-3 Zero-Pointer Linear Silicon Capabilities + ΩIR v2 + OMEGA-MEMO + `om2` DDC fixpoint), Multi-Strand Hive Shield (`seed/helix/hive_shield/`, Strands 6 to 9 Sentinel/Warden/Notary/Arbiter), dual-seed bootstrap (`helix-from-seeds.sh`), cold-regrowth harness (`cold-regrowth.sh`), preserved historical Lean 4 proofs under `seed/helix/proofs/` (18 files; new proofs use Evidentia `OMEV02`), and the 5-stage Omega LLM closed-loop verified RLVR & SM121 training JIT factory under `seed/helix/ollm_factory/`.

## `seed/json/`

Strict RFC 8259 JSON reader, writer and optional exact binary64 conversion in seeded Omega, with CPython-oracle parity gate (omega-mv #788)

## `seed/net/`

Seeded Omega network protocol libraries: bounded HTTP/1.1 server and client (http.om) with chunked bodies, keep-alive and server-sent events, embeddable examples and a host referee (omega-mv #788)

Rules:

- Every implementation byte is seeded .om compiled by seed/out/omc; Python under tests/ is a read-only referee
- No globals in http.om: connection state and buffers are caller-owned arrays (cs ulong HCSLEN, io uchar)
- Strict framing per RFC 9112: CRLF only, no obs-fold, Content-Length with Transfer-Encoding refused, only chunked transfer coding
- Every read, write and wait is bounded by a cap, a loop bound or a monotonic deadline; no busy wait
- Tests bind 127.0.0.1 with kernel-chosen ephemeral ports only and never contact port 18091

## `seed/ng/`

Omega NG: the next Omega compiler (Hive NG). Its intermediate form ΩIR (IR.md) with validator, text tools and gate; the ng compiler units (src/, ng.units, ngbuild); plus `seed/ng/formal_emit/` (per-binary Lean 4.36 auto-formalizer & W^X `0500 RX` / live GB10 enforcement).

## `seed/ng/front/`

ng-front tools and evidence: the differential gate gate-front.om (front.om against the pinned omc: same refusal line and code, BEYOND_OMC and scope classes, mutants), the ΩIR emission gate gate-front-ir.om (@ng front-ir output through ngcheck and ngrun against the omc binary), the renamer and pruner that made src/front.om from omc.om@943d9555, case lists, fixtures and kernel copies

Rules:

- Every tool here is seeded .om compiled by the historical pinned `seed/out/omc` oracle recorded for this gate (sha256 `5f90edea61bac241398df5036990d899361a5acd9decb37954ce088ec0f6f6df`, earlier than current HEAD `97891cb36`); no shell, C or Python
- gate-front and gate-front-ir refuse (INVALID) unless the oracle omc matches the given sha256; they never edit seed/omc/omc.om
- gate-front-ir passes only when every run case agrees (ngcheck ACCEPT; ngrun equal to the omc binary on exit status and stdout), every refuse case keeps omc's exit and stderr, and every lowering mutant and mode control fails a case
- declared.txt holds only beyond (omc refused with 12, 14, 24 or 25 for a code generator limit, D6) and scope (x86/EFI, IR v1, om2 fmt: exit 64) rows, each with its reason; a declared row no case uses is a FAIL
- Every mutant in mutants.txt must be KILLED by a real case failure; a SURVIVED mutant fails the gate
- No committed copy of the whole omc.om: src/front.om carries only the front end, with no machine code emission

## `seed/ng/front/cases/`

ng-front fixture programs for gate-front: f64 rem/and/or/xor refusals and the gate15 refusal cases that error-codes.reg names (D9)

## `seed/ng/front/kernels/`

ng-front copies of the ten ng-bench kernels, the run cases of gate-front-ir (omc binary against ngrun on ng's @ng front-ir output)

Rules:

- Each .om is a verbatim copy of the ng-bench kernel of the same name; its sha256 is listed in PROVENANCE.md and equals ng-bench's PROVENANCE.md; a changed kernel is a new name

## `seed/ng/front/mutants/`

ng-front mutant pairs for gate-front: NAME.from text that occurs exactly once in src/front.om and the NAME.to text that replaces it; each mutant must be KILLED

## `seed/ng/src/`

The ng compiler units listed in ../ng.units and built into the one ng binary (D1b): ir.om (ΩIR in memory, ng-ir), front.om (Omega source checks, ng-front), main.om (modes, ng-ir)

## `seed/nki/`

Seeded Omega OSC IR v1 elementwise scalar to AWS NKI (nki.isa) kernel emitter with NKI CPU simulator interop-oracle verification

## `seed/node/`

Bounded shared-memory artifact transport for cooperative Omega workers

## `seed/omc/contracts/`

Executable native contract fixtures, C oracle parity, release erasure and enforcement mutant

## `seed/profile/`

Critical source profile (DRA-419) in seeded Omega: Power-of-Ten rules B1 B2 B3 E1 X1 P1 C1 over .om units, fixtures, checker mutants, authority-module check

## `seed/qualification/security673/`

Issue #671 packed-list hostile-ingress campaign: corpus generator, execprog consumer and OM-2 conductor cases run by seed/host/check.sh.

## `seed/qualification/security673/packets/`

Packed-list fixtures for #671: generated packet bytes (proven equal to packet-corpus.om), expected echo output, and exact-once compiler substitutions for the bound mutants.

## `seed/rv64/`

The interpreter accepts bounded standard input only under `--replay`.
See `aienux/gsp/l554/README.md` for the service, simulator and RTL build commands.

Pure Seeded OM-2 RISC-V 64 (`RV64IM`) backend library (`rv64_lib.om`, composed into unified Rung-6 `omc` for `target rv64`) emitting static Linux ELF64 `EM_RISCV=243` `W^X` (`p_flags=5`) executables from `OSC1IR` v1 with full Omega trap semantics, plus standalone ELF64 validator and RV64IM reference interpreter (`rv64_sim.om`).

## `seed/x86_64/`

Native x86-64 Linux seed-chain bootstrap ladder (`hex1_x86_64.{hex,hex1,bin}`, `asm2_x86_64.{hex1,bin}`, `table_x86_64.s2`, `om4_x86_64.{s,bin}`) grown from `seed/substrate/m2_multi_isa/seed0_x86_64.hex` through `omc_s1`, `omc` (stage2 == stage3), and Rung-6 `omc_uni` (`seed/out/omc-x86_64`). Verified by `sh seed/challenge/run.sh` against `seed/challenge/expected-x86_64.txt`. See `seed/x86_64/README.md`.

## `seed/spirv/`

Seeded Omega OSC IR v1 to SPIR-V OpenCL Kernel backend with CPU differential verification and demo

## `seed/stablehlo/`

Seeded Omega OSC IR scalar unit to StableHLO MLIR, verified on IREE and XLA CPU PJRT interop oracles (Google TPU path)

## `seed/tensix/`

Tenstorrent Tensix RV32IM vecadd: seeded Omega emitter irrv32.om (OSC IR v1 -> RV32) and asm2 table, interop-oracle gate (ttsim WH/BH, qemu, two disassemblers)

## `seed/verified/`

Formally verified proof-carrying Omega compiler chain (`omc_v0`, `omc_v1`, `omc_v2`, `omc_v3`, `omc_v4`) plus the independent admission sealer (`om_seal.om`, zero shared code with `omc_v0..v4.om`), all in 100% pure seeded OM-2 (`test_v0..v4.om`, `run_v1..v4.sh`, `seal_v0.sh`, `run_v0.sh`, zero C/Python/Rust/Lean/binary `.omev2`), backed by an 18-slab chained zero-axiom Evidentia `OMEV02` proof suite (`proofs/01_core_semantics` .. `18_v4_ddc_closure`, `3,008` decls, `227/227` headline / `1,213` total proved theorems, `axiom_mask=0`, `pinned_root_18=3e63d3b3...`, `18/18` broken negative controls `rc=76`, 1-byte tamper `rc=74`, pinned in `proofs/SLABS.tsv` `2c905f5c...` and replayed into gitignored `build/verified/proofs/` by `proofs/verify_proofs.sh` `a76d9b1c...`), repo-wide `54/54` `.evp` zero-axiom proof audit (`audit_repo_proofs.sh`, `REPO-PROOFS-AUDIT.md`), dual-ISA lockstep prover documentation (`PROVER.md`), x86-64 host gate report (`HOST-GATES-REPORT.md`), and the cold-seeded master gate (`verify_all.sh` `593e9bbb...`). Normative spec: `docs/VERIFIED-COMPILER-SPEC.md`. See `seed/verified/README.md`.

## `seed/wasm/`

Seeded Omega OSC IR v1 scalar to WebAssembly MVP backend with host differential verification

## `src/ans/`

ANS (Alignment Navigation System), Inertial Alignment v1: frozen reference atoms, drift filter over EST-1, three sensor classes, autonomy tiers, promotion gate. Advisory only: measures and recommends, never grants, revokes or promotes (ARCH-0017 shape); the candidate never receives a mutable reference. No allocation, globals or I/O.

## `src/autodiff/`

M21 OMEGA_AUTODIFF: reverse-mode tape over M20 tensor CPU ops, caller-owned nodes and scratch, per-op error contract, flat float32 gradients for M22 (not qualified)

Rules:

- never edit src/tensor or src/train from here; tensor API needs are filed as change requests in docs/autodiff/M21_OMEGA_AUTODIFF.md
- no heap allocation and no global state in src/autodiff
- every MUT: marker must stay in tools/autodiff_mutations.sh

## `src/dual_experiment/`

DUAL applicability experiment library (ARCH-0031 offline evidence lane): deterministic discrete workload simulator with exact ledger, aggregate flow-balance predictor, heterogeneity measurements, campaign driver, digests. Pure calculator: no I/O, no allocation, no globals; nm -u purity check. EXPERIMENT ONLY, never linked by src/runtime/.

## `src/osh/`

osh (Omega-native shell, arch#158) pure seeded OM-2 core units (`osh_core.om`, `osh_layout.om`, `osh_lex.om`, `osh_parse.om`, `osh_expand.om`).

## `src/osh/host/`

osh Linux host: execution service (request decoder, resolution, builtins, redirections, pipelines), unit loader, driver loop and main for the osh program (arch#158; replaceable scaffolding per ADR 0024)

## `src/physics0/`

PD-0 hidden-equation benchmark (Physics-0 Discovery Engine cut 1): world, oracle, scorer, ladder checker, planner, learner. Generators live only in pd0_gen.c; learner objects must never link it.

## `src/physics0/controls/`

PD-0 controls: see docs on physics main

## `src/physics0/ladder/`

PD-0 ladder: see docs on physics main

## `src/physics0/learner/`

PD-0 learner (Physics-0 Discovery Engine D4): fits compact one-step relations over a bounded monomial vocabulary from FIT/SELECT records only; emits candidates, correlation evidence and preregistered experiments for the independent ladder checker. Links only ladder/pd0_fmt.c and sha256; never the generators, the world, file I/O or a level identity (p0l-isolation).

## `src/physics0/learner_v2/`

PD-0 learner v2 (G3): seal-1 learner plus 20-step SELECT rollout ranking, rollout hidden-state flag and an injectable prior. New version; src/physics0/learner stays frozen.

## `src/physics0/regime/`

Dev-only PD-0 regime switch: redraws the world constants from the declared ranges at an episode boundary. World side, links the generator; never sealed runs.

## `src/physics0/score/`

PD-0 score: see docs on physics main

## `src/reservoir/`

Ionic-droplet reservoir simulator (omega#440): binary32 fixed-step RK4 of the authors' droplet model, refusals instead of silent repair, run receipts, binary64 ridge readout. CPU only; the reference and contract are docs/reservoir/RESERVOIR_REFERENCE.md.

## `src/tensor/`

M20 OMEGA_TENSOR: immutable tensor semantic layer, views, generation-checked storage, CPU realization over E1 (not qualified)

## `tests/ans/`

Tests 1-10 for ANS (docs/ans/INERTIAL_ALIGNMENT_SPEC_V1.md): freeze/digest, hostile reference mutation, drift growth, FIX restore, IMU limit, disagreement, refusals, promotion gate, encodings with golden digests, self-modification. Run with make test-ans (plain + ASan/UBSan).

## `tests/autodiff664/`

Native tape tests: differential checks, refusals, no-FMA control, compiled source mutants of native/autodiff664/tape.om

## `tests/discovery/g9/`

Synthetic G9 inputs, refusal cases, startup comparisons, a diskless Linux guest and offline
comparisons against a separately supplied private archive. The repository
stores the expected digests. Keep the archive and specialized executables
outside the checkout.

## `tests/dual_experiment/`

Tests for the DUAL applicability experiment: determinism (same seed, byte-identical results digest), exact ledger at every step, predictor finite and bounded, shuffled and constant negative controls, pinned parameter digest. Run with make test-dual-applicability (plain + ASan/UBSan + purity).

## `tests/numeric_native/`

Simulated M16 driver for numeric resource-lifecycle tests. No device execution or numeric parity evidence.

Rules:

- Never link this driver into production executables.

## `tests/orig4/`

ORIG-4 shadow advisor tests: shadow-test.om (in-process checks over the SYNTHETIC fixture and the real candidate) and run.sh (POSIX sh glue sequencing pin checks, compile, fixture, refusals, budget, default-off proof; gate omega-orig4-shadow).

## `tests/osh/`

osh lexer host driver, vendored aien-protocols PR#16 draft vectors (5ae5292)

## `tests/osh/e2e/`

end-to-end tests of the osh program: argprint helper plus a runner comparing native and OSH_INTERP=1 (arch#158)

## `tests/osh/host/`

tests for the osh Linux host adapter execution service (hand-built request records, helper-mode test binary)

## `tests/osh/trace/`

Core-only step traces of the osh shell units over fixture scripts (OSH-AIENOS-0 differential fixture); .trace files are generated by make osh-trace-gen

## `tests/physics0/`

PD-0 gates: world self-test, oracle calibration, learner L0/L1/NULL, mutations, OSC differential, isolation check.

## `tests/physics0/learner/`

Learner gates: unit tests (determinism, PDLAW1 round trip, memoriser vs compact theory, null world, withholding), the development harness that drives pd0-world and the test-only truth process over pipes, tags the split, builds the PD0LEDG1 ledger and scores against the truth. The truth process is the only binary here that links the generators.

## `tests/physics0/learner_v2/`

Learner v2 tests and dev drivers: unit tests, byte-level dev world, C1 flag, C2 regime switch and C3 prior dev runs; receipts/ holds the text dev receipts (development evidence only).

## `tests/physics0/verify/`

PD-0 verify: see docs on physics main

## `tests/reservoir/`

Reservoir tests (omega#440): Gate 1 simulator and readout checks against an independent binary64 oracle, and the Gate 2 .mat and inflate reader tests; run by make test-reservoir, plain and ASan/UBSan.

## `tests/reservoir/fixtures/`

Two unmodified CC-BY-4.0 files from the authors' Zenodo archive 10.5281/zenodo.17296788 (Length5.mat, Length50.mat), sha256-pinned in RESERVOIR_REFERENCE.md section 11.6, so CI can test the .mat reader without the archive. Data, never code; do not edit.

## `tools/codebook/`

Signed 3-digit layered codebook (`codebook.om`, `main.om`, `codebook.tsv`, historical Lean 4 proof `proof/CodebookProof.lean`, tests and mutants) for `ocb2:` HMAC-SHA256 inbox authentication (T-002). See `tools/codebook/README.md`.

## `tools/dual_experiment/`

Runner for the DUAL applicability experiment: runs the pre-registered campaign and writes results.csv, params.txt and results.md under evidence/DUAL/applicability/. make dual-applic-run.

## `tools/migration/`

C-to-OM retirement check: `parity_check.sh` (run by `make check-retirement`, mk/migration.mk) checks docs/migration/PARITY.tsv against the C a change deletes or replaces, with `cfuncs.awk` listing each C file's external functions. See REVIEW-LESSONS.md "C to OM migration".

## `tools/reservoir/`

Gate 2 tooling for the reservoir (omega#440): in-house zlib inflate and MAT v5 reader, the archived-reference comparison (res_qualify), benchmarks and timing (res_bench), and qualify_reservoir.sh, which writes the content-addressed receipt under evidence/RESERVOIR. No Python; reads the untrusted archive as data only.

## `tools/trit/`

Trinary Doctrine wake-signal tool (`trit`, T-002) in seeded OM-2 sharing `tools/codebook/codebook.om`, with historical Lean 4 proof `proof/TritSignal.lean`, host/daily tests and mutants (`tests/gates/omega-trinary.gate`). See `tools/trit/README.md`.

## `seed/omc/tests/struct-bool/`

Boolean struct-field execution regressions, exact expected outcomes, scalar controls and deliberate broken-compiler controls. Run by the seeded host gate. Results are kept in unique build directories.

## `om/gpu/dsv41/`

Seeded Omega SM121 kernel emitters, their byte-level ABI, the native final-head executor, and single-Spark numerical checks for the original DeepSeek-V4.1-Flash text checkpoint.

## `om/gpu/glimmer/`

Pure seeded OM-2 SM121 Blackwell multimodal stack for Meta Muse Glimmer 1.5 (30B NVFP4): 9 reference + 9 fast SM121 text kernels (`emit.om`, `emit_fast.om`, `lookup.om`, `native_run.om`, `kernels.list`), full 52-layer real-weight GB10 text and `--image` multimodal decoder (`decoder/{safetensors,tokenizer,decode,decode-cli}.om`), unified 3-binary static AArch64 ELF build (`build.sh` -> `glimmer-native`, `glimmer-decode`, `glimmer-vision`), and live GB10 contrastive multimodal E2E receipts (`README.md`). Zero C, zero CUDA, zero Python.

## `om/gpu/glimmer/vision/`

Pure seeded OM-2 SM121 50-layer ViT-G/14 vision encoder (`glimmer-vision`) for Meta Muse Glimmer 1.5 (30B NVFP4): 12 static-audited SM121 vision kernels (`emit_vis.om`, `lookup_vis.om`), Shard-5 safetensors loader (`safetensors_vis.om`, 1,159 tensors, `1,730,770,120 B`), PPM/BMP reader + bilinear `smart_resize` patchifier (`image_io.om`), 13-test CPU-vs-GPU parity suite + 50-layer encoder (`encode.om`), CLI (`vision_run.om`), standalone build (`build.sh`), and receipts (`README.md`). Zero C, zero CUDA, zero Python.

## `om/gpu/spiral/` (and `om/gpu/{encoder,qmd,blas,dnn}/`)

First-party pure seeded-OM-2 GB10 (`sm_121`) L2-pinned reversible looped spiral compute stack (relocated under `om/gpu/` per DRA-1039 H1 rather than `gpu/nvidia/om/`, leaving CUDApp-imported files, `seed/ng/cudapp.lock`, and `gpu/units.tsv` untouched; gated via `gpu/extra-units.tsv`): SM121 v2 encoder (`gpu/tile/sm121/bw_enc_sm121_v2.om`), NVFP4 numerics (`gpu/tile/sm121/nvfp4_numerics.om`), 24 MiB L2 persistence policy & zero-flush pushbuffer chainer (`om/gpu/qmd/l2_policy.om`), 128x128 BF16/NVFP4/Ternary training BLAS & oracles (`om/gpu/blas/gemm_128x128_{bf16,nvfp4,oracle}.om`), zero-OPA HMMA Flash-Attention-2 & fused RMSNorm+QKV / MLP+Reversible Residual (`om/gpu/dnn/{fa2_hmma_train,fused_norm_mlp}.om`), and the 22 MiB fail-closed L2 working-set / roofline planner, reversible spiral core, independent numerical oracle, and host boundary/test suites (`om/gpu/spiral/{l2_budget,l2_budget_test,spiral_train,spiral_num_oracle,spiral_test}.om`).

## `gpu/nvidia/native/arboris/`

Native Blackwell Arboris arena importer, compute lock, sparse/gated QMD step executors, signed receipt commitment, and query router in seeded Omega.

## `om/compiler/`

Seeded Omega implementations of OSC lexer, parser, semantic/ownership checker, control-flow/IR layout, AArch64 encoding, and artifact emission, bound via `om/units.sh`.

## `seed/authority/`

Seeded Omega capability root, queue, and durable Ed25519 world signer (`arboris-signer.om`) for Arboris step commitments.

## `tests/arboris/`

Host and GB10 silicon qualification probes, SM121 disassembly golden files, compute-lock/capability/signer regressions, and `host.sh` driver for Arboris.

## `seed/ddc/`, `seed/modules/rm6/` & `seed/conformance/`

Omega 1.0 compiler trust, separate compilation, and stability gates in pure seeded OM-2: `seed/ddc/` (`gate_ddc.om` 3-path Wheeler Diverse Double Compilation + Trusting-Trust negative control, `gate_bdisp.om` `#669` imm19/imm26 branch displacement extremes, `INDEPENDENCE.md`); `seed/modules/rm6/` (`modlink.om` digest-addressed module linker + `gate_rm6.om`); `seed/conformance/` (`gate_om_1_0_conformance.om` RM11 C1/C2 conformance suite paired with `docs/OM-1.0-PROFILE.md`).

## `bridge/abi-v2-spec/`, `bridge/rust-trace/` & `bridge/tensorfold-omega/`

RM7 `omega-bridge` ABI v2 formal contract & multi-language qualification (`bridge/abi-v2-spec/`: normative `ABI-V2-SPEC.md`, 22-export `abi_v2_qual.om`, 6-language + C-BTI + FR-7 `shlib`/`dlvsym` `gate_abi_v2.sh` & pure OM-2 `gate_abi_v2.om`), universal byte-traceable `#![forbid(unsafe_code)]` Rust FFI hook (`bridge/rust-trace/` + historical Lean proof `proof/TraceBridge.lean`), and zero-touch Zig ABI v2 TensorFold plugin (`bridge/tensorfold-omega/`).

## `apps/om-codemode/`, `apps/om-route/`, `apps/omega-hive-feed/`, `apps/omega-wattd/` & `apps/om-agent-check/`

Standalone pure seeded OM-2 Sovereign Intelligence applications: `apps/om-codemode/` (`execpure` Landlock+seccomp sub-ms compute sandbox + credential redactor + x86-64 BPF spec), `apps/om-route/` (dual OpenAI + Anthropic loopback router with live Spark thermal admission), `apps/omega-hive-feed/` (zero-JS CSP-safe live public hive pulse & historical model-usage SVG engine), `apps/omega-wattd/` (whole-unit thermal/power Control Barrier Function planner paired with historical `WattCBF.lean`, strictly read-only dry-run on actuators), and `apps/om-agent-check/` (agent-first pure seeded OM-2 compiler diagnostic engine, span mapper, runtime trap decoder, public-example verifier, patcher, and `om2.agent.check.v1` JSON interface across `a64linux` and `a64macos`, gated via `apps/units.tsv`, with the pure-Omega agent tool (`om-agent-tool`: CLI, stdio JSON-RPC, loopback HTTP), the model-server repair harness (`om-repair`) and their gate, all Linux-only; the task suite stays in `tools/om-agent-check/tasks/`).

## `si/release-1.0/`

Sovereign Intelligence 1.0 Umbrella Release Toolkit, Operator Runbook Pack & Launch Media Kit: `MANIFEST-1.0.tsv` + `si_release_gate.om` (fail-closed Big-Bang 1.0 hold until all 10 repos pass), `STANDALONE-REPOS.tsv` + `export_standalone.om`, `install-si-1.0.sh` + `gate_installer.om`, `UMBRELLA-README.md` (with Omega NG & Sovereign Intelligent Agent Manifesto), `aienux_boot_audit.md` + `PHYSICAL-BOOT-RUNBOOK.md` (`DRA-938` console-only checklist), `gate_si_1_0.om`, and `launch-kit/` (`LAUNCH-KIT.md`, `llms.txt`, `orca-automations.tsv`, 6 `< 1 MB` JPEG assets, `SHA256SUMS.txt`, `gate_launch_kit.om`).

## `si/release-2.0/`

Sovereign Intelligence 2.0 release kit: `MANIFEST-2.0.tsv` + `si_release_2_0_gate.om` (fail-closed 2.0-READY stamp), `RECEIPTS-2.0.md`, `UMBRELLA-README.md`, `launch-kit/`, and the installer. `si_install_2_0.om` is the installer and fail-closed bundle verifier in OM-2; `install-si-2.0.sh` is the POSIX bootstrap for hosts that do not have `omc` yet and stays until the OM-2 installer is qualified on each supported host and ships as a verified binary. The two must give the same output: `tests/installer_parity.sh [SI_INSTALL_2_0_BINARY]` runs every case on both and compares them byte for byte. `SHA256SUMS-2.0.txt` lists every file in the folder except itself; regenerate it when a file changes.

## `spec/flow/`, `proofs/flow/`, `seed/ng/flow/`, `core/flow/`, `apps/omega-flow/` & `tests/flow/`

Omega Flow Milestone 0 (executable specification, 100% pure seeded OM-2): `spec/flow/` holds the versioned Flow specifications (`FLOW.md`, `IR.md`, `OWNERSHIP.md`, `SCHEDULING.md`, `REPLAY.md`, `DISTRIBUTED.md`, `REPLACEMENT.md`, `PROMOTION.md`) plus machine-readable `DEPENDENCIES.tsv` and `REQUIREMENTS.tsv` binding Laws F01..F13; `proofs/flow/` holds 8 zero-axiom native Evidentia `OMEV02` proofs (`authority`, `capacity`, `chamber`, `conservation`, `determinism`, `ownership`, `progress`, `replication`; 32 files total = 8 `.evp` + 8 `-broken.evp` + 8 `.goals` + 8 `.omev2`) and their broken negative controls; `seed/ng/flow/` implements the Flow IR, `OMFL01` canonical wire codec, 7 independent blueprint digests, ownership/Lift-FSM checker, authority/effects checker, cycle/progress verifier, and master validator; `core/flow/` holds the permanently isolated M0 single-threaded reference simulator, real Track A (`OI-tiny-1` 0-ULP) and Track B (`gpu/tsnc` f16 + bounded refinement) evaluators, lifecycle/distributed-failure transition semantics, and 6 equivalence comparators; `apps/omega-flow/` provides the `omega-flow` CLI (`omega_flow_main` and `omega_flow_gate` registered in `apps/units.tsv`, `140` units); `tests/flow/` holds the 13 frozen permanent reference factories, 3 permanent application qualification tracks (A: Intelligence, B: TSNC Media, C: Verification), 18 adversarial mutant files, 9 canonical identity fixtures, `trusted_boundary.tsv`, unoptimized CPU baselines, and `gate_flow.om`.

## `seed/substrate/`

Six-Shield Zero-Trust Physical Substrate & Cross-ISA Verification Suite (100% pure seeded OM-2, zero-axiom Evidentia `OMEV02`, Goldilocks `F_{p^2}` STARK `OMZK01`, open-Verilog `RV64IM` gate-level synthesis, and Mind4D `OM4D02` 4D epistemic shards): `m1_authorship/` (`seed0_equiv.{evp,omev2}`, `seedE0.{hex,bin}`, `BLIND-SEED-SPEC.md`, `seed0_formal_verify.om`, `gate_m1_authorship.om`), `m2_multi_isa/` (`seed0_x86_64.{hex,bin}`, `seed0_rv64i.{hex,bin}`, `tb_seed_rv64i.v`, `seed_m2_verify.om`, `m2_efi_seed_check.om`, `gate_m2_multi_isa.om`), `m3_translation_val/`, `m4_mtd_lockstep/`, `m5_observer_stark/`, `m6_open_rtl_quorum/`, and `shards/`. See `seed/substrate/README.md`.

## `seed/omc/uni/`

Unified Rung-6 `omc` M1 to M6 (`omc-uni.units`, `omc_compose.om`, `uni_cli.om`, `uni_dialects.om`, `uni_dispatch.om`, `uni_gpu.om`, `uni_ir.om`, `uni_main.om`, `uni_mix.om`, `uni_targets.om`), composing the Rung-5 `seed/omc/omc.om` core with multi-dialect, multi-target (`seed/rv64/`, GPU/Tile/SPIR-V/WGSL/HSACO), and single-file mixed host+GPU compilation (`verify-compiler.sh` stages 6 to 11; receipts in `docs/evidence/omc-uni-m1..m6-20261218`).

## `realizer/`

Pure seeded OM-2 Omega Realizer (`omega-realizer`, `OMRZ01`, unified `CXLOG001` Cortex): `src/` (13 `.om` files), `spec/` (`CORTEX-UNIFIED.md`, `LANG-STRAND.md`, `OMRZ01.md`), `rung1/` (`r1_pipeline.om`), `race/` (Rung 2 split-class racing lowerer, 5 `.om`), `embed_worker/` (Tier 2 BERT/BGE CPU worker, 4 `.om`), `dsl/` (Rung 4 dual-DSL fusion, 4 `.om`), and `build.sh`. See `realizer/README.md`.

## `proofs/`

In `proofs/g9/`, the residual arithmetic and quotient lemmas support the
Discovery checker. Run `check-g9-proof` from `gpu/tile/omgc.mk` to replay
the Evidentia bytes and reject a broken premise.

In `proofs/l554/`, `channel.evp` and `channel.omev2` check the arithmetic
behind the offline manager's channel generations. Run `check-l554-proof`
from `gpu/tile/omgc.mk` to rebuild the proof and exercise both controls.

Repository-level proof artifacts: `proofs/flow/` (8 native Evidentia `OMEV02` proofs + 8 `-broken.evp` + 8 `.goals` + 8 `.omev2` = 32 files), `proofs/word_replay/` (`m3_word_replay.{evp,omev2}`), and `proofs/om3_om4/` (10 preserved historical `.lean` files for mandatory historical replay; new proofs use Evidentia `OMEV02`).

## `rtl/`

Open Verilog RTL and testbench files (7 `.v` files): `artisan_weave_ab.v`, `artisan_weave_ab_miter.v`, `artisan_weave_ab_neg.v`, `bool_dist_cap.v`, `tb_bool_dist_cap.v`, `tb_witness_core.v`, and `witness_core.v`.

## `calibration/`

Turing calibration framework: `docs/` (9 `.md`), `preregistration/` (`EXP-001.md`, `EXP-001R.md`), `profiles/` (5 `.toml` + 5 `.sha256` sidecars), `schemas/` (3 `.json`), `scripts/` (19 files including `power_simulation.om` and legacy `power_simulation.c`), and `experiments/` (`EXP-001/`, `EXP-001R/`).

## `doctrine/`

Sovereign Semantic Substrate doctrine (`doctrine/README.md`, ratified for Milestone 4).

## `examples/`

Small reference examples: `om2-tour.om` (OM-2 profile tour) and `semantic-codebook/` (`README.md`, `codebook-v0.txt`, `dispatch-v0.om`).

## `bench/`

Benchmarks and evaluation harnesses: `aien_crucible/` (compiler bit-exact + 64 MiB timing gate), `energy_h2h/` (8 files incl. `quantization.evp`), `inference_cost/`, `maze_race/` (Pure Seeded OM-2 11x9 BFS maze solver + SVG replay generator benchmarked vs Rust `1.100.1`, Forge `v0.2.3`, and Rattle `3237c14-1`), `omc_efficiency/`, `omc_perf/`, `prime_race/`, `q36_conformance/`, and `slow_sort/` (Pure Seeded OM-2 MSD-radix string sorter benchmarked vs `tczajka/slow-sort`).

## `native/` (additional subdirs)

In addition to `autodiff664/` and `orig4/` above, `native/` holds `control/`, `ecosystem663/`, `prefetch/`, and `turing/`.

## `research/`

Active research subdirectories: `dirac-oracle/`, `m15/` (`pmu/`), `om-bench/` (measurement contract, splits, oracles, controls), and `r14-failure-modes/`. (`research/atemporal/` was retired and removed 2026-12-17.)

## `tools/` and `tests/`

`tools/` holds 31 tooling subdirectories (including `omega/`, `codebook/`, `dual_experiment/`, `migration/`, `reservoir/`, `trit/`, `uxl/`, `sm121dis/`, `do-gpu/`, `om-agent-check/`) and `tests/` holds 70 gate/test subdirectories (including `gates/`, `gpu_om/`, `flow/`, `arboris/`, `ans/`, `autodiff664/`, `dual_experiment/`, `numeric_native/`, `orig4/`, `osh/`, `physics0/`, `reservoir/`).

## v1.5 Consolidated Monorepo Layers

- `proofs/evidentia/` -- Pure Seeded OM-2 Evidentia `OMEV02` proof kernel & store (unified Linux AArch64 + macOS `a64macos` `pread` build) plus Cartesian cubical `OMRB01` Rumble kernel (`proofs/units.tsv`, provenance in `proofs/import/omega-evidentia/`).
- `si/inspector/` -- Pure Seeded OM-2 `omega-inspector` (dynamic runtime pools, zero 256-fn cap) & `omega-proc` (`ir-lift-evp` native `OMEV02` emitter, `gen_fixtures.om`, provenance in `si/import/omega-inspector/`).
- `si/harness/` -- M1-verified `SRCL-1.3` harness, dynamic `live_pulse.om` + `live_pulse_macos.om`, Pure-OM `receipt_lint.om`, and unified `execution_guard.om` (UEFI + Agy 4x + remote-process safety + Rule #11).
- `si/architecture/` -- Canonical `registry/MAGIC_REGISTRY.tsv` (98 unique magics), `tools/magic_registry_check.om` scanner, and v1.5 Monorepo Master Plan (`AIEN_MASTER_ARCHITECTURAL_PLAN.md`).
- `si/release-1.5/` -- Unified v1.5.0 release manifest (`MANIFEST-1.5.tsv`, zero `rad:` IDs) and multi-platform binary `SHA256SUMS.txt`.
- `core/immortal/` -- Immortal Omega Wave 1-3 pure-OM modules, lifted MCP/IR caps, and 5 zero-axiom Evidentia `OMEV02` proofs (provenance in `core/import/omega-immortal/`).
- `core/loom/` -- Single-source `loom_cert_common.om` fail-closed `cert_prio` + native zero-axiom `loom_bridges.omev2` (provenance in `core/import/omega-loom/`).
- `core/droids/` -- Pure-OM Studio cockpit + train cascade/council wired to `tier2`, `.omk-1024`, live `OLLMSP02` strands, and Cortex `:18080` (provenance in `core/import/omega-droids/`).
- `omega-helix/` -- Pure-OM LLM/RLVR/OLLMSP02 engine with `sp2_chord_apply` on GPU+strand paths and HTTP `.omk-1024` grammar masks (provenance in `omega-helix/import/omega-helix/`).
- `om/gpu/engine/qwen38/` -- Qwen3.8-27B FP8 build/bench/serve wrappers delegating to pure-OM `om/gpu/q38/` (provenance in `gpu/import/omega-qwen38-27b/`).
- `apps/omega-refinery/` -- 14-track pure-OM collider (15/15 pos+neg, bit-exact Linux+macOS 672B `OMSC01` capsule parity) + 37-theorem zero-axiom Evidentia `OMEV02` seal (provenance in `apps/import/omega-refinery/`).
- `apps/mind4d/` -- Pure-OM `OM4D02` `:18140` explorer, dynamic `OMLS01` scope `artisan_slab.om`, and live 634-paper Owl Library (provenance in `apps/import/omega-mind4d/`).
- `apps/omega-studio/` -- Unified Pure-OM Omega Studio server (`serve_core` + `forge/workspace`) wired to live `:18140` Mind4D/Artisan bridge (provenance in `apps/import/omega-verdant/`).
- `apps/principia/` -- Pure-OM `OM4D02` collider, 634-paper `docs/library.json`, and pure-OM `om/sync_library.om` (provenance in `apps/import/omega-principia/`).
- `apps/fleet-watch/fleetd/` -- Pure-OM `:18500` fleet control plane with live service probes and comms deduplication.
- `protocol/{halo,bazinga,droid-net,telepathy,exit}/` -- 5 consolidated public protocol spokes (153 pure `.om` files + native `.evp`/`.omev2` proofs, provenance under `protocol/import/`).

## Wave C Full-Ecosystem Consolidation (73 Additional Repositories)

- `gpu/{drv,synapse,vfio,sm121-encoder,spirv,intel,amd,cpu-x86,cpu-arm}/` -- 9 hardware/accelerator pure-OM repositories (182 `.om` + 12 `.evp/.omev2`, provenance in `gpu/import/`).
- `bridge/{pytorch,llamacpp,tensorfold}/` -- 3 zero-touch pure-OM bridge repositories (34 `.om`, provenance in `bridge/import/`).
- `core/{commons,conductor,aether}/` -- 3 core pure-OM repositories (49 `.om` + 9 verified `OMEV02` slabs, provenance in `core/import/`).
- `intelligence/{resir,proof-ai,competitions}/` -- 3 intelligence pure-OM repositories (186 `.om` + 5 verified `OMEV02` slabs, provenance in `intelligence/import/`).
- `train/{kernel-forge,kernel-smoke}/` -- 2 kernel training/superopt pure-OM repositories (17 `.om`, provenance in `train/import/`).
- `apps/{omega-bio,omega-post,drakestapleton-site,omega-auto,omega-play,omega-stream}/` -- 6 application/site/optimizer repositories (57 `.om`, `accelerated-cure` deduplicated into `omega-bio`, provenance in `apps/import/`).
- `protocol/{edge,interplane-native}/` -- Live TLS 1.3/SNI edge and `ipl-v2`/`zinga` native landing protocol pure-OM sources (71 `.om`, provenance in `protocol/import/`).
- `si/forge-ci/` -- Pure-OM Forge CI sandboxing & fixture suite (30 `.om`, 21/30 standalone 2x-det, provenance in `si/import/omega-forge-ci/`).
- `research/` -- 44 research and frontier collider repositories (996 `.om` imported, 776/776 verified 2x-det in `research/units-gate.om`, provenance in `research/import/`).
