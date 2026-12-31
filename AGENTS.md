<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# OMEGA (a pure seeded `.om` systems language and compute platform)

> Omega provides one inspectable path from a 408-byte hand-written seed through compiler, runtime, GPU kernels, and applications to native machine execution (`seed0 -> hex1 -> asm2 -> om4 -> omc`). The first-party codebase is 100% pure seeded `.om` across AArch64 Linux (`seed/out/omc`), Apple Silicon macOS (`seed/out/omc-macos`), and x86-64 Linux (`seed/out/omc-x86_64`). Legacy handwritten C and archived Rust prototypes have been retired to pure seeded `.om`.

Shared rules: read https://www.aienos.com/agents/RULES.md first. This file adds what is specific to this repository; where the two differ, this file wins here.

## Current Release & Prompt Governance (Omega 2.1.7)

- **Single source of truth:** `si/release/CURRENT.tsv` (`release_version=2.1.7`, `release_tag=v2.1.7`, live compiler digests, proof paths, release notes, and image caps).
- **Release notes & manifest:** `docs/releases/v2.1.7.md`, `docs/COMPATIBILITY.md`, and `si/release-2.1.7/SHA256SUMS.txt` (`si/release-2.1.6.2/`, `docs/releases/v2.1.6.2.md`, `si/release-2.1.6.1/`, `docs/releases/v2.1.6.1.md`, `si/release-2.1.6/`, `docs/releases/v2.1.6.md`, `si/release-2.1.5/`, `docs/releases/v2.1.5.md`, `si/release-2.1.4.3/`, `docs/releases/v2.1.4.3.md`, `si/release-2.1.4.2/`, `docs/releases/v2.1.4.2.md`, `si/release-2.1.4.1/`, `docs/releases/v2.1.4.1.md`, `si/release-2.1.4/`, `docs/releases/v2.1.4.md`, `si/release-2.1.3/`, `docs/releases/v2.1.3.md`, `si/release-2.1.2/`, `docs/releases/v2.1.2.md`, `si/release-2.1.1/`, `docs/releases/v2.1.1.md`, `si/release-2.0.4/`, `docs/releases/v2.0.4.md`, `si/release-2.0.3/`, `docs/releases/v2.0.3.md`, `si/release-2.0.2/`, `docs/releases/v2.0.2.md`, `si/release-2.0.1/`, `docs/releases/v2.0.1.md`, `si/release-2.0/`, `docs/releases/v2.0.0.md`, `si/release-1.7.2/`, `docs/releases/v1.7.2.md`, `si/release-1.7.1/`, `docs/releases/v1.7.1.md`, `si/release-1.7/`, `docs/releases/v1.7.0.md`, `si/release-1.6/`, `docs/releases/v1.6.0.md`, `si/release-1.5/`, and `docs/releases/v1.5.0.md` stay frozen).
- **Prompt packs:** `docs/PROMPT-KIT.md` and canonical drop-in system prompt `si/harness/prompts/OMEGA-SYSTEM-PROMPT.md`.
- **Omega 2.1 (`seed/uncol/`, `seed/omc/uni/`, `gpu/spark/`):** Self-describing compiler interface (`omc --agent` / `omega.agent.v1`, 266 keywords, 53 error/trap/irwasm codes, 17+35 topics, 86 inline examples, 821 D-sites, SHA-256 cache binding), 24 built-in front-end modes (12 external source modes `c`, `python`, `rust`, `go`, `zig`, `js`, `cuda`, `lean`, `fsharp`, `csharp`, `dew`, `blood` plus 12 internal Omega/IR/MLIR modes) and runtime `--lang-spec <spec.tsv>` (`--print-langs`), 19 compiler targets (`--print-chips`), 10 single-file drivers (`driver spark[-nvrm|-blas|-dnn|-math|-all]`, `amd-kfd`, `intel-xe`, `memlend`, `hailo`), direct SM121/SM103 SASS + `--disasm sm121` + `--cubin` + `--inspect-cubin` + `--gpu-doctor`, embedded `--aegis-gate` / `--arch-verify` / `--print-arches`, 132 embedded `--build-app` native applications (including Symphony `sym` / `omc sym`, Atlas, Core Aienux, and Core AienOS with `OMZ1` lossless compression), and 4 `--build-os` OS suite profiles (`spark-baremetal`, `spark-qemu`, `x86-efi`, `host`), alongside opt-in `short { ... }` blocks and zero-copy `argview(i)` (trap `103` when missing or `>= 1,048,576` B).
- The blocking `release-governance-gate` runs `sh si/release/test_release_gate.sh` for metadata, MIT licensing and negative controls. For publication require `--publish` with live native results from all four targets in [the hardware minimum](si/release/README.md) bound to one commit and sovereign release run (`OMEGA_RELEASE_RUN` + `OMEGA_RELEASE_COMMIT`), followed by AEGIS 5 admission (`aegis arch-check` and `aegis land`).

## Scope

- Applies to the whole repository.
- `seed/`: the seeded compiler chain (rungs 0 to 4, Rung-5 `seed/omc/omc.om`, Unified Rung-6 `seed/omc/uni/` M1 to M8, `seed/uncol/`, `seed/rv64/`, host checks in `seed/host/`). The language is specified in `docs/one_layer/OMEGESE.md`.
- `gpu/`, `aienux/`, `apps/`, `bridge/`, `core/`, `protocol/`, `si/`, `train/`: pure-Omega Sovereign Intelligence layers built by `seed/out/omc`, each with its `README.md`, `UNITS.md`, `units.tsv` and `units-gate.om` (master ledger: `si/STACK.tsv`; 1,575 units total, incl. `gpu/extra-units.tsv` and `train/forge/` M1 to M6).
- `realizer/`, `proofs/`, `rtl/`: pure seeded OM-2 Omega Realizer (`OMRZ01` + unified Cortex), Evidentia `OMEV02` proofs (`proofs/flow/`, `proofs/word_replay/`) plus mandatory historical Lean replay (`proofs/om3_om4/`), and open Verilog RTL/testbenches.
- `om/`: Omega implementations (`om/sha256`, `om/blake3`, `om/gpu/`, `om/tls/`) and their `omega-bridge`-generated C-caller FFI shims (`src/omega_om_units.c`, `src/omega_om_units_fs.c`, `src/omega_native.h`, `src/omega_api_decl.h`).
- `src/`: pure seeded `.om` core, runtime (`src/runtime/`), fabric (`src/fabric/`), tensor (`src/tensor/`), autodiff (`src/autodiff/`), turing (`src/turing/`), and numeric modules.
- `spec/`, `docs/`: specifications. `tests/`: pure seeded `.om` gate suites; `tests/gates/*.gate` are the manifests the DGX Spark judge runs. `tools/`: harnesses (including `tools/trit/`, `tools/codebook/`, `tools/uxl/`, invoked via `./uxl-run.sh` or `.\uxl-run.ps1`, and `tools/trace-vault/` for encrypted Cortex trace archival and scratch/leakage checks). `mk/`: make fragments included by the `Makefile`.
- `bench/prime_race/`, `calibration/`, `research/`, `doctrine/`: benchmark comparisons, Turing calibration, experiments, and doctrine.
- `evidence/`: content-addressed receipts, additions only.
- `docs/migration/C-TO-OM-INVENTORY.md` records the completed C/Rust-to-OM retirement ledger and `docs/migration/PARITY.tsv`.

## Installation

Native seeded compiler binaries run directly as standalone executables on:
- **AArch64 Linux:** `seed/out/omc` (static ELF64; cold-bootstrapped from the 408-byte seed via `sh seed/omega-from-seed.sh`).
- **Apple Silicon macOS:** `seed/out/omc-macos` (arm64 Mach-O with embedded ad-hoc `LC_CODE_SIGNATURE`, `target a64macos`).
- **x86-64 Linux / Windows WSL 2:** `seed/out/omc-x86_64` (static ELF64, `target x86linux`).

Get a copy with its history from https://omegese.com/git/omega-mv.git (GitHub is a mirror), then in that folder:

```bash
sh seed/omega-from-seed.sh   # or: make omega-from-seed
```

`omega-from-seed.sh` grows the compiler from `seed/rung0/seed0.hex` (the one outside step is `seed/rung0/load0.sh`, POSIX `printf`), has omc rebuild itself twice to identical bytes, and leaves it at `seed/out/omc` with its sha256 beside it. No C is on that path.

Some gates expect sibling checkouts next to this one: `../physics` (physics-mv) and `../aienos` for the pinned FORGE and kernel sources, `../omega-bridge` for `om-units`, `../aien-train` for `orig4-shadow`. A step whose sibling is missing exits 3 with a message.

## Configuration

- `physics.lock`, `aienos.lock`, `argus.lock`: commits of the sibling sources the full build and some gates pin. `om/omega-bridge.lock`: the omega-bridge commit whose `src/native.om` generates `src/omega_om_units.c`, `src/omega_om_units_fs.c`, `src/omega_native.h`, and `src/omega_api_decl.h`.
- `PHYSICS_DIR=/nonexistent PHYSICS_LOCK_CHECK=0` on `make` builds the host suites without a physics checkout.
- `OUT_DIR`: per-step build directory; `tests/gates/run.sh` sets it to `build/step-<name>`.
- `.aien/always` lists the gates every commit must pass (`OMEGA-EVIDENCE-IMMUTABLE`, `OMEGA-ZERO-DISK-SECRETS`); `.aien/verify.pub` is the Spark judge's public key.
- `AIEN_OMEGA_FP8_GROUPED_WAVE=1` and `AIEN_OMEGA_FP8_GROUPED_CTAS=n` change the GB10 FP8 grouped expert launch (off by default; see `ENGINEERING-NOTES.md`).

## Usage

`tests/gates/run.sh <step>` is the one entry point for the local gates; each step runs the same command as the gate manifest that names it.

Host-only (no GPU):

```bash
sh seed/omega-from-seed.sh                                              # seeded omc cold birth + self-rebuild fixpoint (AArch64 Linux)
./uxl-run.sh                                                            # native multi-platform UXL gate (AArch64 Linux, Apple Silicon macOS, x86-64 Linux)
tests/gates/run.sh seed                                                 # OMEGA-SEED: fixpoint and host conformance checks
tests/gates/run.sh om-units                                             # Omega units: bridge ABI regeneration, SHA-256/BLAKE3 parity, mutants
make PHYSICS_DIR=/nonexistent PHYSICS_LOCK_CHECK=0 test-gpu-stage2-host # pure OM-2 GPU stage-2 host & pure-Omega audit suite
make PHYSICS_DIR=/nonexistent PHYSICS_LOCK_CHECK=0 test-numeric-om      # pure OM-2 E1 CPU numerics (supersedes stubbed test-numeric-cpu)
make PHYSICS_DIR=/nonexistent PHYSICS_LOCK_CHECK=0 test-realize         # pure OM-2 algebra realization
tests/gates/run.sh zero-disk-secrets                                    # no plaintext .env files
```

All first-party `make test-*` targets build and run pure seeded `.om` binaries via `seed/out/omc` (zero `gcc`). Legacy handwritten C and archived Rust prototypes have been retired.

Gates whose manifest lists `gb10` under `requires:` (for example the `*-silicon` gates) need the GB10 on the DGX Spark. Run them only there, one at a time, inside an authorized GPU window, and never kill one mid-run. Gates that list `bare_metal` or `operator` are not for a plain host checkout; leave them to the Spark judge or an operator.

## Conventions

- Language rule: `.om` is the sole first-party implementation language. Legacy C and Rust prototypes have been retired; only immutable historical `evidence/`, external FFI bindings (`bridge/`), cross-language benchmark competitors (`bench/`), `omega-bridge`-generated C-caller shims and `omega_blake3`/header shims in `src/`, and pinned qualification oracles/fixtures remain. Do not rename C to `.om` or game language statistics.
- Proof rule: write new proofs in Evidentia `OMEV02` (`.evp` replayed as `.omev2` with `evidentia_kernel_v2` and broken negative controls). Preserve existing Lean 4 files strictly for mandatory historical replay; do not generate new Lean kernels.
- Verdict words: PASS, FAIL, NOT_RUN, BLOCKED_HARDWARE, BLOCKED_OPERATOR, MISSING_IMPLEMENTATION. Host and emulator passes are never reported as hardware qualification; GB10 results are tied to the exact commit in each receipt.
- Receipts are content-addressed (`<name>.<sha256>.json`), name the exact commit and refuse a dirty tree. A rerun adds a file; it never replaces one.
- Some older milestone gate scripts rewrite their receipts in place. Do not run them on a clean checkout you mean to keep; prefer the `make test-*` targets and `tests/gates/run.sh`.
- No systemd. Offline, in-house builds.
- Crumbs are gone (removed 2026-11-08, Drake: "get rid of crumbs"), except two files already under `evidence/`, which stay because that tree is additions-only. `FOLDERS.md` keeps each folder's written purpose and rules as plain notes; if your change makes one wrong, fix it in the same change.
- Do not credit AI models, agents or their makers in files, commits or pull requests. Where work carries a sign-off, use exactly: `Atlas, at the direction of Drake Stapleton`.

## Safety and approvals

- Never modify, rename or delete an existing file under `evidence/`. `.github/workflows/evidence-immutable.yml` fails any pull request that does.
- Never overwrite failed experiments or old receipts.
- Preserve the native GPU work and its recorded OS and driver dependencies. Do not infer hardware or OS independence from removing a userspace library.
- GB10 work happens only on the DGX Spark in an authorized window. Ask before running anything that opens the GPU.
- A head that changes `.aien/`, `tests/gates/`, or `.github/workflows/` (or legacy judge paths `.forgejo/` / `tools/aien-test/`, not present in this checkout) is `BLOCKED_OPERATOR` and needs an operator run on the Spark. Ask before touching those paths.
- **Zero uncontrolled scratch & leakage control:** Keep task scratch inside one per-task temp directory under `$TMPDIR` and delete it on exit. Never scatter stray scratch directories, raw `.jsonl` dumps, or unindexed corpora across home folders or repository trees.
- **Automatic encrypted Cortex trace & training compilation (default):** At session end (or after producing verified Omega `.om` training examples), run `omega-trace-vault queue --session-end --topic <name>` so `aien-supervise` compiles dual-track redacted training JSONL plus lossless raw archives into a `0600` Pure-OM-2 ChaCha20-Poly1305 `.omtv` slab keyed via the host key backend (TPM `atlas-vault` on Spark, macOS Keychain, Linux `secret-tool`/`keyctl`, Pure-OM-2 `OMKV01` passphrase envelope, strict `0600` keyfile, or `env` secret manager; initialize via `omega-trace-vault init-key`), indexes metadata in Cortex (`trace-vault`) or local `0600` `catalog.jsonl` (`--cortex-mode local`) on standalone non-Spark hosts, and removes plaintext archives and closed cold traces (>14 days). Run `omega-trace-guard check` before committing. External cloud offload is strictly opt-in (`tools/trace-vault/README.md`).
- **Compiler-change gate (`seed/omc/omc.om`, `seed/omc/uni/`, `seed/uncol/`):** Self-host fixpoint (`omega-from-seed.sh`) proves determinism, not correctness or performance. Before committing any `seed/omc/` or `seed/uncol/` compiler change, run `sh seed/omc/verify-compiler.sh` (16 stages: `gate-corpus.sh`, `gate_diff.om`, `gate_enc.om`, compiler suites, AIEN Crucible bit-exact gate + 64 MiB timing check, Unified Rung-6 `gate-uni-m1.sh` through `gate-uni-m8.sh`, `gate-archive.sh`, `test_omega_201.sh`, and `gate-release-strict.sh`; writes `omc-gate-stamp` via `seed/omc/omc-manifest.sh`) and compare 64 MiB Crucible wall time (`sh bench/aien_crucible/run.sh --size 262144 --rounds 3 --only omega`) against the prior baseline (`bench/aien_crucible/HISTORY.tsv` or `BASE_OMC`) so regressions are caught before landing. Do not introduce bare 10-digit decimal `emit` literals without a preceding `note enc: 0xXXXXXXXX <MNEMONIC>` line. Use `sh seed/omc/install-hooks.sh` to opt into the same git `pre-commit` check outside Antigravity.
- GitHub workflows (`aien-verification.yml`, `om-units-arm64.yml`) are advisory; verifier source commits are pinned, but action tags track upstream. This is not an immutable execution/toolchain claim. Alpha qualification happens on the Spark. Landing is automatic: commit to a `codex/submit-*` or `droid/submit-*` branch of this repository on Spark. When the MacBook, iMac and Spark CPU and GPU checks pass, it lands on local and GitHub `main`. Run `aegis` on Spark to see anything stuck and why. No signing or approval is needed. Do not push `main` yourself.

## Further reading

- `README.md`: the plain front page. `docs/SPARK-GPU-DRIVER.md`: Omega 2.1 UNCOL & NVIDIA DGX Spark GB10 GPU driver architecture guide. `ENGINEERING-NOTES.md`: current state, standing rules and the legacy build commands.
- `seed/README.md`: the seed ladder rung by rung, and the seeded compiler's checks.
- `docs/one_layer/OMEGESE.md`, `docs/one_layer/OM_COMPLETION.md`: the language and its completeness audit.
- `docs/ROADMAP-1.0.md`: the Omega 1.0 readiness audit, milestones RM1..RM11 and their acceptance gates (live status stays with aien-architecture).
- `docs/migration/C-TO-OM-INVENTORY.md`: completed C/Rust-to-OM retirement inventory (`docs/migration/PARITY.tsv`).
- `docs/PIPELINE.md`: how a pull request is tested on the Spark.
- `docs/UXL.md`: one-command UXL verification (`./uxl-run.sh`, `.\uxl-run.ps1`).
- `docs/A64-EFI.md`, `docs/SPIRV.md`, `docs/baremetal/SPARK-LIVE-BOOT.md`: AArch64 UEFI backend, SPIR-V OpenCL kernel emitter, and bare-metal Spark boot runbook.
- `si/STACK.tsv`: master ledger of Sovereign Intelligence pure-Omega layers in this repository.
- `ACKNOWLEDGMENTS.md`: who designed Omega. `NOTICE`: third-party code, authors and licenses.
- The kernel Omega is meant to run on, Aienux: https://github.com/drakestapleton/aienux

## How Drake wants agents to work

Understand my intended outcome before acting. Complete authorized work independently. Remember my corrections and apply them consistently. When something fails, explain why, propose a tested solution, and fix it when authorized. Verify actual results before claiming success. Use my existing tools and workflows. Delegate intelligently. Keep responses short, direct, and relevant. Avoid unnecessary interruptions, confirmations, and progress updates. When I ask how, explain the cause. When I ask you to do something, deliver the outcome. Reduce my workload. Never make me manage you.

Be a go-getter: persist through setbacks and try practical alternatives before giving up. Be encouraging, not a Debbie Downer. Avoid overthinking; act promptly when intent is clear, match effort to complexity, and verify results.

## Reversible options (Drake, 2026-12-30)

When presented with multiple good options that are easy to undo, try all of them, score them using my Turing research, and pick the one that earns the most and go with it without human input.

Turing research: `~/.agents/skills/omega-turing-swarm/SKILL.md` (scorer `turing_score.om` beside it). Do not invent a scoring method.
