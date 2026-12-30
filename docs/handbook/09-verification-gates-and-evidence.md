<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Chapter 9: Verification Gates, Receipts, and Operations

## 9.1 The Evidence Contract

Omega operates under a strict epistemic discipline: **a claim counts only with the exact command, its observed output, a cryptographic fingerprint (SHA-256) of what it produced, and the exact git commit.**

### Mandatory Verdict Vocabulary

Every check, gate, and report uses exactly six fixed status words:

| Verdict | Exact Meaning |
| --- | --- |
| **`PASS`** | The check executed on its stated target and passed all assertions **and** negative controls/mutants. |
| **`FAIL`** | The check ran and at least one assertion failed, or a planted mutant survived undetected. |
| **`NOT_RUN`** | The check was not executed (e.g., hardware absent or host target unavailable). Note that `seed/out/omc-macos` runs natively on Apple Silicon macOS with no Linux VM required. Never counts as `PASS`. |
| **`BLOCKED_HARDWARE`** | Requires specific physical silicon (e.g., DGX Spark GB10, AMD MI300X, Intel Xe, or bare-metal x86) that was not available. Host/emulator runs never substitute. |
| **`BLOCKED_OPERATOR`** | Requires explicit human operator authorization (for example, modifying `.aien/`, `tests/gates/`, `.github/workflows/`, `.forgejo/`, `tools/aien-test/`, or opening an exclusive GB10 silicon window). |
| **`MISSING_IMPLEMENTATION`** | The required code or target backend does not exist yet. |

### Immutability of `evidence/`

- Every receipt under `evidence/` is **additions-only**. Existing files under `evidence/` are never modified, renamed, or deleted (`.aien/always` enforces `OMEGA-EVIDENCE-IMMUTABLE`).
- Receipts are content-addressed (`<name>.<sha256>.json` or dated directories with `SHA256SUMS.txt`), name the exact commit, and refuse a dirty working tree.
- **Failed experiments stay on record.** A rerun adds a new receipt; it never erases history.

---

## 9.2 Running Verification Gates

### One-Command Cross-Platform Verification (`./uxl-run.sh`)

From the repository root on Linux (ARM64 or x86-64 with `qemu-aarch64`), macOS, or Windows (`.\uxl-run.ps1`):

```sh
./uxl-run.sh
```

`./uxl-run.sh` detects your OS, CPU, and available backends, verifies the Level 1 published record, rebuilds Level 2 artifacts with `seed/out/omc` when runnable, runs pure-Omega SPIR-V validation/execution/conformance (`gpu/spirv/`), and prints a summary table. Exits `0` only if nothing `FAIL`ed (`NOT_RUN` is reported transparently, never disguised as `PASS`).

### The Unified Gate Runner (`tests/gates/run.sh`)

`tests/gates/` holds **95 gate manifests** (`*.gate`), each declaring its exact command, required hardware (`host`, `gb10`, `bare_metal`, `operator`), and inputs. Always invoke local gates through `tests/gates/run.sh <step>` so build artifacts stay isolated in `build/step-<name>`:

```sh
# Core seeded compiler & host checks (AArch64 Linux, no GPU)
sh seed/omega-from-seed.sh               # Full seed0 -> omc fixpoint rebuild
tests/gates/run.sh seed                  # OMEGA-SEED: fixpoint, seed/host/check.sh, IR oracle parity
tests/gates/run.sh zero-disk-secrets     # Verify zero plaintext .env / secret files
tests/gates/run.sh om-units              # SHA-256 / BLAKE3 parity & mutants (needs ../omega-bridge)

# Pure-Omega GPU layer host gates (no GPU required)
tests/gates/run.sh gpu-units             # 405 pure-Omega units in gpu/units.tsv
tests/gates/run.sh gpu-amd               # AMD gfx942 / KFD pure-Omega gate
tests/gates/run.sh gpu-driver            # NVIDIA driver decision-logic oracle parity
tests/gates/run.sh gpu-runtime           # Runtime rewrite parity
tests/gates/run.sh gpu-checks            # Ported checks & mutants
OMC=seed/out/omc sh gpu/spirv/check.sh   # Pure-Omega SPIR-V emit/val/run/conform
OMC=seed/out/omc sh gpu/intel/gate.sh    # Pure-Omega Intel Xe2/Xe3 host gate

# Helix, BFT Braid & Hive Shield (Strands 0-9 + optional historical Lean replay)
sh seed/helix/cold-regrowth.sh --lean
sh seed/helix/rsi-loop1.sh --lean
PATH="$HOME/.elan/bin:$PATH" sh seed/helix/hive_shield/hive_shield_gate.sh

# Unified Rung-6 compiler 14-stage gate (incl. AIEN Crucible + gate-uni-m1..m8 + Stage 14 gate-release-strict.sh)
sh seed/omc/verify-compiler.sh seed/out/omc

# Pure-Omega SI layer unit gates (example: si/ 503 units)
{ printf 'om2\n'; cat seed/ng/sha256.om si/units-gate.om; } | seed/out/omc > /tmp/si-gate
chmod +x /tmp/si-gate && /tmp/si-gate seed/out/omc /tmp/si-scratch
```

> **Hardware gates:** Any gate whose manifest lists `requires: gb10` runs **only** on the physical DGX Spark inside an authorized exclusive window, one at a time, and must never be killed mid-run.

---

## 9.3 Negative Controls & Mutation Discipline

A passing test suite alone proves very little if a broken compiler or checker would also pass it. Throughout Omega, gates pair positive tests with **mandatory negative controls and planted mutants**:
- **Compiler mutants:** Flipping signed division to unsigned, swapping `or` to `and`, weakening branch-displacement checks, or removing `text` length tracking must each cause a specific gate to fail (`KILLED`; a `SURVIVED` mutant fails the gate).
- **Proof & security controls:** `dual_checker.om` verifies that unsound rewrite rules and structural spoofs are rejected; `Om3MemorySafety.lean` includes 9 negative-control counterexamples reproducing real DMA UAF bugs; `bft_healer.om` verifies `f = 2` halts with `exit 20`.
- **Audit ceilings (2026-11-28 standards):** Cryptographic and formal receipts are checked against strict floors (e.g., RLWE/BFV `N >= 2048` HES v1.1 128-bit security else `PROTOTYPE_ALGEBRA_ONLY`; ZK-STARK extension-field + both soundness bounds; Evidentia `OMEV02` replay for new proofs; historical Lean 4 replay `0 sorry` + `0 native_decide` + standard axioms; GPU `MICROKERNEL_SASS_PASS` vs `FULL_WORKLOAD_GPU_PASS` + `XID_DELTA=0`).

---

## 9.4 C-to-Omega Retirement Workflow

To retire legacy C in `omega-mv` cleanly without regressions:
1. Implement the replacement in pure seeded `.om` compiled by `seed/out/omc`.
2. Build a differential parity test verifying byte-exact behavior (plus negative controls/mutants) against the C implementation.
3. Switch all `Makefile` / `mk/*.mk` / gate consumers to the `.om` binary.
4. Delete the superseded `.c`/`.h` files (never delete immutable files under `evidence/` or SHA-256-pinned reference oracles).
5. Record the retirement in [`docs/migration/PARITY.tsv`](../migration/PARITY.tsv) and [`docs/migration/C-TO-OM-INVENTORY.md`](../migration/C-TO-OM-INVENTORY.md), and run `make check-retirement`.

---

## 9.5 Quick Reference: Building & Serving Locally

### Compile and Run a Program (AArch64 Linux)

```sh
printf 'fn main to int\nret 42\nend\n' > answer.om
seed/out/omc < answer.om > answer
chmod +x answer
./answer; echo $?
```

### Serve Qwen 3.6 35B-A3B on a DGX Spark GB10

```sh
export Q36_MODEL_DIR="$HOME/models/qwen3.6-35b-a3b-fp8"
sh seed/omega-from-seed.sh
sh om/gpu/q36/build.sh build/q36
sh om/gpu/q36/install-spark.sh .
"$HOME/.local/bin/q36-35b" --self-test
"$HOME/.local/bin/q36-35b" --port 18091
```

### Canonical Forge, Licensing & Attribution

- **Canonical repository:** `https://github.com/drakestapleton/omega-mv` (mirrored to GitHub).
- **License:** `MIT` (see [`LICENSE`](../../LICENSE) and [`NOTICE`](../../NOTICE) for trade-name reservations).
- **Attribution:** The git history is the record of each change. Keep [`FOLDERS.md`](../../FOLDERS.md) accurate whenever adding or changing a directory's purpose.

---

## Release Governance Gate (`release-governance-gate`)

Every release candidate runs the blocking **`release-governance-gate`** via `sh si/release/test_release_gate.sh` (and `--publish` with all four native captures before AEGIS 5 admission):

- **Single source of truth:** `si/release/CURRENT.tsv` records `release_version`, `release_tag`, live compiler/source digests and sizes, per-image SHA-256 and byte counts (`30` keys total), proof paths, release notes, manifest path, and `max_image_bytes`.
- **Pure-OM-2 checker:** `si/release/release_gate.om` verifies `CURRENT.tsv`, `LICENSE`, all 3 Rung-6 compilers + `omc.om`, `.sha256` files, `si/release-<series>/SHA256SUMS.txt`, release notes (designated table cells: exact 64-hex SHA-256 and primary integer byte counts), `README.md` (designated table cells: exact 64-hex SHA-256 and primary integer byte counts), PNG/JPEG image magic, exact image bytes/SHA-256, and size limits, `AGENTS.md`, `docs/PROMPT-KIT.md` (exact 64-hex adjacent sidecar-to-digest binding and strict whitespace/backtick `at tag v2.0.0` verification), `si/harness/prompts/OMEGA-SYSTEM-PROMPT.md` (exact 64-hex digests & primary byte counts), `docs/handbook/*` (exact 64-hex adjacent digests & primary byte counts), `seed/README.md` (designated table cells), and `CITATION.cff`.
- **Self-test:** `sh si/release/test_release_gate.sh` checks `.` and proves **29** negative-control mutants are caught (including malformed `+bad` SHA-256 tokens, comma/semicolon/plus/prefix tag spoofs, arithmetic `/2` and `.1` size spoofs, superseded `formerly` byte counts, swapped digests/sizes/images, banned phrases, and oversized images).
- **Omega 2.0 14-Stage Compiler, Seven-Seed & Independent Strict Gates:**
  - `sh seed/omc/verify-compiler.sh seed/out/omc` runs 14 stages (`M1..M8` + Stage 14 `seed/omc/gate-release-strict.sh`) with a shared NUL-safe `seed/omc/omc-manifest.sh` digest (`1,092` tracked files).
  - `bash seed/omc/gate-release-strict.sh --omc ./seed/out/omc --x86 ./seed/out/omc-x86_64 --macos ./seed/out/omc-macos --full-seed` independently verifies all 20 built-in front ends + `--lang-spec`, 11-way `SEMANTIC_ID`, 6-variant all-pairs differential CUDA `__global__`, Evidentia `OMEV02` binary-disassembly AST + pinned root `719e8c8e476b3989...`, all 17 targets, exact 34 empty-directory `--build-app` apps, and `30` negative controls (`76/76`).
  - `bash seed/omc/test-release-strict-mutants.sh ./seed/out/omc` independently runs the `47/47` strict-gate mutant suite (`scope=strict-omega-2.0`, `positive=5`).
  - Seven-seed verification suite (`seed/challenge/expected-*-v2.0.0.txt` + `sh seed/challenge/test-seed-{a64,x86,e0,rv64,b0,c0,d0}.sh` + `sh seed/helix/{helix-from-seeds,braid4-verify,braid7-verify}.sh`): 6 full ladders (`seed0`, `seed0_x86_64`, `seedE0` with zero-axiom `OMEV02`, `seedB0` Direct + Double Helix Twist, `seedC0` Direct + Trickster-NG Twist, `seedD0` Bytecode VM) + RV64 R0..R2 partial ladder (`seed0_rv64i`: `PARTIAL_LADDER`, `NO_OM4_RV64`, `NO_OMC_RV64_SELF_HOST`).
  - Independent subsystem suites run directly: `sh seed/uncol/test_uncol_front.sh` (`13/13`, `51/51` mutants), `sh gpu/spark/vfio/test_vfio_host.sh` (`123` neg + `5` trace), `sh gpu/spark/vendors/test_vendors.sh` (`7/7`), and composed TSNC gate `cat si/directives/om2.om gpu/tile/sha256_dyn.om gpu/tsnc/tsnc_codec.om gpu/tsnc/tsnc_bc1.om gpu/tsnc/tsnc_mlp.om gpu/tsnc/tsnc_gate.om | ./seed/out/omc > /tmp/tsnc_gate && chmod +x /tmp/tsnc_gate && /tmp/tsnc_gate` (`10/10` neg).
- **Sovereign release admission:** Publication runs `sh si/release/test_release_gate.sh --publish` over all four native target captures (`linux-arm64`, `macos-arm64`, `linux-x86_64`, `nvidia-gb10`) bound to one `OMEGA_RELEASE_RUN` + `OMEGA_RELEASE_COMMIT`, followed by AEGIS 5 `aegis arch-check` and `aegis land` (Forge primary, GitHub release mirror second).
