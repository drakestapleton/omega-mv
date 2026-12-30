<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega 2.1 Agent Prompt Kit

Copy any prompt below into Codex, Claude Code, Gemini, Cursor, or any terminal coding agent. No plugins or custom setup are required. Each prompt tells the agent what to run, what to verify, and what proof to hand back so you never have to guess whether a result is real.

## How to get honest results from any agent

- **Ask for receipts, not claims.** Every prompt below asks for exact commands, exit codes, and SHA-256 digests.
- **Keep hardware scope separate.** Host CPU tests prove CPU behavior only (`HOST_VERIFIED`). GPU hardware tests require a real GPU and report `NOT_RUN` when no GPU is present.
- **Stay in Pure Omega.** First-party Omega programs use `.om` and `seed/out/omc` (`omc-macos` on Apple Silicon, `omc-x86_64` on x86-64 Linux). No C compiler, CUDA, ROCm, or Python scaffolding is needed to build Omega code.
- **Query the compiler directly (`omc --agent`).** Omega 2.1 is self-describing (`omega.agent.v1`): run `omc --agent` for onboarding JSON, `omc --agent lookup WORD` for syntax/types/citations, `omc --agent explain CODE_OR_SITE` for errors/traps/D-sites, and `omc --agent skill` for portable instructions. Bind any cached guidance to `sha256sum /path/to/omc` and invalidate whenever the executable digest changes.
- **Check your compiler digest first.** Compare against `seed/out/omc.sha256` (`952ca536b931865fafb84cb7b38933331daeb1fdb5bf8cafb974f9715a1f621d`), `seed/out/omc-macos.sha256` (`208cf56cb944294dccf4c901723fe13e2a54205a29ed314c304823205a0a4390`), or `seed/out/omc-x86_64.sha256` (`8920a077fe444ae0212c4a32b6e7468daf83d53d6fd39c42ae873fd3cc63721b`).

## Prompt index

| # | Prompt | Platforms | What it unlocks |
| ---: | --- | --- | --- |
| 1 | [Install and run the 5 starter lessons](#1-install-and-run-the-5-starter-lessons) | Mac, ARM Linux, x86-64 Linux | Clone or unpack Omega 2.1.4, check the compiler hash, and run all 5 starter programs |
| 2 | [Verify every byte from the seed](#2-verify-every-byte-from-the-seed) | ARM Linux, x86-64 Linux | Rebuild `omc` from `seed0.hex` (ARM, 408 B) or `seed0_x86_64.hex` (x86-64, 328 B) and run the challenge and gate checks |
| 3 | [Compile a GPU kernel with omgc and mixed host+GPU](#3-compile-a-gpu-kernel-with-omgc-and-mixed-hostgpu) | Mac, ARM Linux, x86-64 Linux | Emit raw NVFP4 SM121 GPU instructions on CPU and inspect single-file mixed host+GPU syntax |
| 4 | [Run the tilec proof-carrying tile compiler across backends](#4-run-the-tilec-proof-carrying-tile-compiler-across-backends) | Mac, ARM Linux | Build `tilec`, run `selftest`, verify `mxfp4_gemv` emission and `rc=72` unsupported-op refusal |
| 5 | [Write a new Omega program with contracts](#5-write-a-new-omega-program-with-contracts) | Mac, ARM Linux, x86-64 Linux | Have your agent write `.om` code with runtime-checked rules and a failing negative control |
| 6 | [Rewind a failing run with Time Portal](#6-rewind-a-failing-run-with-time-portal) | ARM Linux | Reproduce a bounds failure at step 86 and trace it back to step 7 |
| 7 | [Run a local Pure-Omega HTTP and SSE server](#7-run-a-local-pure-omega-http-and-sse-server) | ARM Linux | Build and test a zero-dependency localhost HTTP/1.1 + streaming server |
| 8 | [Benchmark Omega against Rust, GNU sort, or C](#8-benchmark-omega-against-rust-gnu-sort-or-c) | Mac, ARM Linux, x86-64 Linux | Reproduce maze search, 100 MB radix sort, or Crucible timings with parity checks |
| 9 | [Check multi-chip model serving](#9-check-multi-chip-model-serving) | All (inspect), GPU hosts (run) | Review and run Pure-Omega serving across all 7 Tile targets and real GPU/CPU hardware |
| 10 | [Explore Omega Forge training](#10-explore-omega-forge-training) | All (inspect), GB10 (train) | Inspect the 22.9M-parameter Forge training stack and checkpoint receipts |
| 11 | [Replay Evidentia OMEV02 proofs](#11-replay-evidentia-omev02-proofs) | ARM Linux | Verify formal `.evp` proofs and confirm broken controls are rejected |
| 12 | [Audit SPIR-V, Intel Xe UXL, and Aienux](#12-audit-spir-v-intel-xe-uxl-and-aienux) | Mac, ARM Linux, x86-64 Linux | Run offline UXL checks, SPIR-V kernel lint, and Aienux L554 replay |
| 13 | [Contribute a verified patch](#13-contribute-a-verified-patch) | Mac, ARM Linux, x86-64 Linux | Prepare a clean branch, run checks, and prepare a patch to send |
| 14 | [Write compact `short` code with `argview(i)` on 3 ISAs](#14-write-compact-short-code-with-argviewi-on-3-isas) | Mac, ARM Linux, x86-64 Linux | Lower opt-in `short` blocks and zero-copy `argview(i)` with all traps active |
| 15 | [Run the release governance gate and cut a release](#15-run-the-release-governance-gate-and-cut-a-release) | ARM Linux, x86-64 Linux | Verify `si/release/CURRENT.tsv`, prompt packs, and blocking GitLab CI release jobs |
| 16 | [Drive DGX Spark GB10 and UNCOL front ends from one `omc` binary](#16-drive-dgx-spark-gb10-and-uncol-front-ends-from-one-omc-binary) | Mac, ARM Linux, x86-64 Linux | Use `driver spark`, `--mode c\|python\|rust\|cuda\|lean`, `--lang-spec`, `--disasm sm121`, and `--build-app` |

---

## 1. Install and run the 5 starter lessons

**What this unlocks:** Get a working Omega 2.1.4 compiler on your machine and confirm every starter lesson behaves exactly as documented.

**Platforms:** Apple Silicon macOS, AArch64 Linux, x86-64 Linux / WSL 2.

```text
Use the local Omega 2.1.4 candidate. After publication, you can also clone https://github.com/drakestapleton/omega-mv.git at tag v2.1.4 into ./omega-mv.

1. Detect my OS and CPU architecture and pick the right compiler:
   - Apple Silicon macOS: seed/out/omc-macos (check seed/out/omc-macos.sha256, prepend `target a64macos`)
   - AArch64 Linux: seed/out/omc (check seed/out/omc.sha256)
   - x86-64 Linux or WSL 2: seed/out/omc-x86_64 (check seed/out/omc-x86_64.sha256, prepend `target x86linux`)
2. Verify the compiler SHA-256 before running anything. Stop if it does not match.
3. Compile and run all 5 starter lessons into a temp directory:
   - si/harness/examples/hello.om (expect "Hello Humanity", exit 0)
   - si/harness/examples/arrays.om (expect sum 204, length 8, last square 64, exit 0)
   - si/harness/examples/contracts_ok.om (expect silent, exit 0)
   - si/harness/examples/contract_requires.om (expect "before", then exit 109)
   - si/harness/examples/err03_unknown_name.om (expect compile failure: error 3)
4. On macOS, run `codesign -s - -f` on each compiled binary before executing it.
5. Delete the temp directory when finished and report a compact table of file, expected result, observed output, and exit status.
```

**What your agent should show back:** Verified compiler SHA-256, a 5-row table showing exact outputs and exit statuses (`0`, `0`, `0`, `109`, and compile `error 3`), and a clean repo with no leftover binaries.

---

## 2. Verify every byte from the seed

**What this unlocks:** Rebuild the compiler from the hand-written seed on AArch64 Linux or x86-64 Linux and verify every rung against its pinned table.

**Platforms:** AArch64 Linux, x86-64 Linux / WSL 2.

```text
Work in a disposable full clone of Omega. On x86-64 Linux you can also verify the historical pin with `sh seed/challenge/run.sh --expect seed/challenge/expected-x86_64-v2.0.0.txt` and live working tree with `sh seed/challenge/test-seed-x86.sh`. The AArch64 historical challenge needs its pinned commit from a full clone. Do not leave modified files in my main checkout.

On x86-64 Linux / WSL 2:
1. Run `sh seed/challenge/test-seed-x86.sh` (which verifies historical pins `expected-x86_64.txt`, `expected-x86_64-guard16.txt`, and `expected-x86_64-v2.0.0.txt` plus live `--tree .` cold bootstrap and 3-host cross-ISA convergence) and confirm `SEED_X86 PASS` (exit 0) for `seed0_x86_64 -> hex1 -> asm2 -> om4 -> omc_s1 -> omc (stage2 == stage3) -> omc_uni`, plus `r5b_fwd.om` exiting `7`.
2. Confirm cross-arch refusal: `sh seed/challenge/run.sh --expect seed/challenge/expected.txt` prints `CHALLENGE NOT_RUN` and exits `3`.
3. Compile `si/seed-challenge/challenge.om` and `si/seed-challenge/test.om` with `target x86linux` + `seed/out/omc-x86_64` into a temp directory. Verify `challenge.om` accepts `build/seed/challenge/challenge.log` (exit 0), rejects a forged digest, an `aarch64` machine field even when the kernel release contains `x86_64`, and a missing `r5b_fwd.om` result (exit 1), and `test.om` prints `SEED-CHALLENGE TEST SUITE PASS (27/27)`.
4. Delete the temp directory and report exact commands, exit codes, and SHA-256 digests.

On AArch64 Linux:
1. Save a copy of the shipped compiler as /tmp/omc.before and verify `sha256sum -c seed/out/omc.sha256`.
2. Run `sh seed/challenge/run.sh` (auto-selects `seed/challenge/expected.txt`) and confirm `CHALLENGE PASS` (exit 0); confirm `sh seed/challenge/run.sh --expect seed/challenge/expected-x86_64-v2.0.0.txt` prints `CHALLENGE NOT_RUN` and exits `3`.
3. Rebuild from the 408-byte seed (`seed/rung0/seed0.hex`) by running `sh seed/omega-from-seed.sh` and compare `/tmp/omc.before` against the rebuilt `seed/out/omc` with `cmp`.
4. Run the 4-strand bootstrap and fault-injection check: `sh seed/helix/braid4-verify.sh`.
5. Run the 14-stage compiler verification suite: `sh seed/omc/verify-compiler.sh`.
6. Check the Omega 1.0.0 manifest guide at `seed/conformance/README.md` and report how `seed/qualification/om2/manifest-c2-1.0.0.txt` (5,876 cases) replays on this host.
7. Remove `/tmp/omc.before` and any scratch files, and report exact commands, exit codes, and SHA-256 digests. Call out any skipped or NOT_RUN step honestly.
```

**What your agent should show back:** Matching rung and compiler SHA-256 digests, `CHALLENGE PASS` (exit `0`), cross-arch refusal (`CHALLENGE NOT_RUN`, exit `3`), verifier acceptance and negative-control refusals (`27/27` in `test.om` on x86-64; `cmp` exit `0`, `braid4-verify.sh`, and `verify-compiler.sh` on AArch64), and honest status for anything skipped.

---

## 3. Compile a GPU kernel with omgc and mixed host+GPU

**What this unlocks:** Compile a real NVFP4 matrix-multiplication GPU kernel on your laptop CPU directly with standalone `omc`/`omgc` (no GPU or external GPU toolkit required), verify its exact output bytes, and learn how to embed GPU kernels inside a single Pure-Omega file.

**Platforms:** Apple Silicon macOS, AArch64 Linux, x86-64 Linux / WSL 2.

```text
Using this Omega 2.1.4 checkout, compile the NVFP4 Tile example with `omgc` on the CPU (no GPU required) and inspect single-file mixed host+GPU compilation:

1. Read `gpu/tile/OMGC.md` and `gpu/tile/README.md` (section "Unified `omc` Integration (Rung-6 M5/M6)").
2. Pick the host alias: `seed/out/omgc-macos` (Apple Silicon), `seed/out/omgc` (AArch64 Linux), or `seed/out/omgc-x86_64` (x86-64 Linux).
3. Run `<omgc> gpu/tile/nvfp4-gemm.omg.hex > /tmp/kernel.sass` and compute its SHA-256 and byte count.
4. Confirm it is exactly 5,120 bytes with SHA-256 `aba576c8146501ec3948ddb1d1be3986a023ff7ddc947158f5cf1d41738ab71b`.
5. Explain in plain English what `omgc --hxp` adds, and show how Rung-6 M6 embeds a `kernel <name> target <sm121|sm90|gfx942|intel-xe|spirv|wgsl|tile-a64> [chip <id>] ... end` block directly in one `.om` file (inspect `seed/omc/tests/mixed_gb10_m6.om` for a working example).
6. Note clearly whether physical GPU execution was run on this machine (it should say NOT_RUN unless you actually have a GB10 and permission to run it).
7. Delete `/tmp/kernel.sass` when done.
```

**What your agent should show back:** Exact byte count (`5120`), exact SHA-256 (`aba576c8146501ec3948ddb1d1be3986a023ff7ddc947158f5cf1d41738ab71b`), plain-English explanation of `--hxp` and the M6 `kernel ... end` block, and `physical_gpu=NOT_RUN`.

---

## 4. Run the tilec proof-carrying tile compiler across backends

**What this unlocks:** Build `tilec` from Pure Omega, run its self-test (zero-spill checks, 4,368-state proof, and mutant kills), emit proof-carrying GPU/CPU kernels on your laptop, and confirm unsupported operations fail closed with exit code `72`.

**Platforms:** AArch64 Linux, Apple Silicon macOS.

```text
Read `gpu/tile/README.md` (sections "Supported operations", "Build & Verify", and "Fail-Closed Exit Codes").

From the repository root, build and test `tilec` in a temporary directory:

1. Verify the compiler hash first (`sha256sum -c seed/out/omc.sha256` on AArch64 Linux, or `shasum -a 256 -c seed/out/omc-macos.sha256` on macOS).
2. Build `tilec`:
   - AArch64 Linux: `{ printf 'om2\n'; cat $(cat gpu/tile/compiler.units) gpu/tile/tilec.om; } | seed/out/omc > "$d/tilec"`
   - Apple Silicon macOS: `{ printf 'target a64macos\nom2\n'; cat $(cat gpu/tile/compiler.units) gpu/tile/tilec.om; } | seed/out/omc-macos > "$d/tilec" && codesign -s - -f "$d/tilec"`
3. Run `"$d/tilec" selftest` and report the summary.
4. For both `spv` (`--chip spirv-vulkan`) and `a64` (`--chip arm-linux-a64`), emit against `seed/ng/target/chips.tsv`:
   - Supported control `mxfp4_gemv`: confirm exit code `0` and non-empty `.bin` and `.cert` files.
   - Unsupported refusal `fp8_gemv_k5120`: confirm exit code `72` and that NO `.bin` or `.cert` file was created.
5. Delete `$d` when done. Label the result `HOST_VERIFIED` for host emission and refusal only, and report physical GPU execution as `NOT_RUN`.
```

**What your agent should show back:** Passing `tilec selftest`, `mxfp4_gemv` exiting `0` with `.bin` + `.cert`, `fp8_gemv_k5120` exiting `72` with no output files created, and honest `HOST_VERIFIED` vs `NOT_RUN` scope.

---

## 5. Write a new Omega program with contracts

**What this unlocks:** Have your agent write safe, self-checking `.om` programs instead of guessing syntax or falling back to Python/C.

**Platforms:** Apple Silicon macOS, AArch64 Linux, x86-64 Linux / WSL 2.

```text
Before writing any code, read `docs/one_layer/OM2-TUTORIAL.md`, `si/harness/examples/contracts_ok.om`, and `si/harness/examples/contract_requires.om`. Consult `docs/one_layer/OMEGESE.md` for exact syntax and bounds rules.

Build a Pure Seeded Omega (`.om`) program at /tmp/task.om that solves: <DESCRIBE YOUR TASK HERE>.

Requirements:
- Write the complete implementation directly in Pure Seeded Omega (`.om`).
- Add executable contract checks (`requires`, `ensures`, or explicit range checks) for invalid inputs.
- Compile with the matching `seed/out/omc*` binary (prepend `target a64macos` on macOS and `codesign -s - -f`, or `target x86linux` on x86-64 Linux).
- Run one valid test case (must succeed with expected output) and at least one deliberate invalid input or mutant that proves your contract catches bugs with a nonzero exit code.
- Report the exact source, commands, outputs, exit codes, and any limitation.
```

**What your agent should show back:** Working `.om` code, clean compilation, passing valid run, and a failing negative-control run proving the contract fires in standalone Pure Omega.

---

## 6. Rewind a failing run with Time Portal

**What this unlocks:** Reproduce a failure that stops at step 86 and watch Omega rewind to step 84, replay bit for bit, and point straight at the bad write from step 7.

**Platforms:** AArch64 Linux.

```text
Read `seed/ng/replay/README.md` and run the Time Portal replay demo from the repository root on AArch64 Linux inside a temporary directory:

1. Build `ngrun` from `seed/ng/src/ir.om` + `seed/ng/ngrun.om` with `seed/out/omc`.
2. Build `gate` from `seed/ng/src/ir.om`, `seed/ng/sha256.om`, `seed/ng/replay/tok_journal.om`, `seed/ng/replay/slab_ckpt.om`, `seed/ng/replay/cf_fork.om`, `seed/ng/replay/state_stream.om`, and `seed/ng/replay/gate_replay.om`.
3. Run `"$work/gate" "$work/ngrun" "$work/scratch"` and confirm `GATE-REPLAY PASS`.
4. Run `"$work/ngrun" "$work/scratch/prog_bounds.ir" --rewind --ckpt-every 4 --journal "$work/run.otkj"` and confirm exit status `103` with `trap_step=86`, `replay_parity=EXACT`, `cause_step=7`, and `cause_val=99`.
5. Clean up `$work` and summarize how checkpoint replay traced the failure back to step 7.
```

**What your agent should show back:** `GATE-REPLAY PASS`, `trap_step=86`, `replay_parity=EXACT`, `cause_step=7`, `cause_val=99`, and exit status `103`.

---

## 7. Run a local Pure-Omega HTTP and SSE server

**What this unlocks:** Build a localhost HTTP/1.1 + Server-Sent Events server written purely in Omega, verify its endpoints, and stop it cleanly.

**Platforms:** AArch64 Linux.

```text
Read `seed/net/README.md`, then build and test the streaming example in a temporary directory on AArch64 Linux:

1. Compile `om2` + `seed/net/http.om` + `seed/net/notls.om` + `seed/net/examples/sse_server.om` with `seed/out/omc` into `/tmp/omega-sse/events`.
2. Start `/tmp/omega-sse/events` in the background, read the localhost port it prints, and confirm it listens only on `127.0.0.1`.
3. Fetch `http://127.0.0.1:PORT/health` and confirm `{"ok":true}`.
4. Fetch `http://127.0.0.1:PORT/events` with a short timeout and confirm all three streamed messages arrive.
5. Stop the server cleanly, delete `/tmp/omega-sse`, and report the exact responses and HTTP statuses.
```

**What your agent should show back:** `127.0.0.1`-only port, HTTP `200` with `{"ok":true}` on `/health`, three SSE events on `/events`, and confirmed process cleanup.

---

## 8. Benchmark Omega against Rust, GNU sort, or C

**What this unlocks:** Run fair, repeatable side-by-side speed comparisons on your own CPU with identical inputs and output verification.

**Platforms:** Apple Silicon macOS, AArch64 Linux, x86-64 Linux.

```text
Pick the benchmark I want to run (default: `bench/maze_race/README.md`; alternatives: `bench/slow_sort/README.md` or `bench/aien_crucible/README.md`).

1. Read the benchmark README first and list what baseline compilers/tools are installed on this machine (report NOT_RUN for any missing competitor instead of skipping silently).
2. Run the documented reproduce command on identical inputs, warm-ups, and timing scope.
3. Verify output equality/hashes before reporting any timing.
4. Present a compact table with CPU model, exact flags/versions, median time (or throughput), output hash check, and what the timer includes or excludes.
5. Leave the repository clean.
```

**What your agent should show back:** CPU model, tool versions, verified output parity before timings, full comparison table including any `NOT_RUN` competitors, and clean git status.

---

## 9. Check multi-chip model serving

**What this unlocks:** See exactly how Omega targets all 7 Tile backends and serves models natively across NVIDIA, AMD, Apple Silicon, and Linux CPUs, and verify what this machine supports.

**Platforms:** All hosts (inspection), matching GPU/CPU hosts (execution).

```text
Audit Omega's multi-chip model serving and Tile target stack in this repository:

1. Read `docs/evidence/do-m11-moe-35b-122b/SUMMARY.md`, `om/gpu/dsv41/README.md`, `gpu/tile/README.md`, and `apps/om-route/README.md`.
2. Cover all 7 unified Tile targets (`sm121`, `sm90`, `gfx942`, `intel-xe`, `spirv`, `wgsl`, `tile-a64`) and summarize in plain English which physical hardware is verified today (NVIDIA H100/H200/GB10, AMD MI325X, Apple Silicon M2, Linux CPUs) versus host-only or unverified (physical Intel GPU execution is `NOT_RUN`).
3. Inspect what hardware exists on this machine (do not touch any GPU without my explicit permission).
4. List the exact evidence files, model sizes, token-parity results (for example 64/64 exact match and first divergence at token 175 in the longer H200 vs MI325X test), and what is needed to serve a model locally here.
```

**What your agent should show back:** Clear table of chip family / Tile target, serving status, exact receipt path, parity/throughput figures from the repo (no invented numbers), and concrete next step for your machine.

---

## 10. Explore Omega Forge training

**What this unlocks:** Inspect how Omega trains a 22.9M-parameter model in Pure Omega on one Spark, read the checkpoint curve, and verify receipts without starting an expensive training run.

**Platforms:** All hosts (inspection), authorized DGX Spark GB10 window (training).

```text
Read `train/forge/README.md` and `docs/evidence/forge-gb10-overnight/RECEIPT.md`.

1. Summarize what Omega Forge trained (model size, tokens, steps, checkpoint selection where step 20,000 beat later steps on unseen code) in plain English.
2. Identify the exact pure-Omega entry points under `train/forge/` and which host checks can run on CPU without touching a GPU.
3. Do NOT start a GPU training run without my explicit approval. If a CPU-only smoke or host check is documented in `train/forge/README.md`, ask before running anything long or run only the quick host check and report the exact command, exit code, and output.
```

**What your agent should show back:** Plain-English training summary citing `RECEIPT.md`, exact file paths under `train/forge/`, and honest CPU vs GPU (`NOT_RUN` unless authorized) status.

---

## 11. Replay Evidentia OMEV02 proofs

**What this unlocks:** Check Omega's native formal proofs (`.evp` / `.omev2`) and verify that broken negative-control proofs are actively rejected.

**Platforms:** AArch64 Linux.

```text
Inspect Omega's native Evidentia OMEV02 proof artifacts under `seed/omc/proofs/rg_ubnd_sound.evp` (with `.omev2` and weakened negative control `seed/omc/proofs/rg_ubnd_bad.evp`, expected `rc=76`), plus `proofs/g9/residual.evp`, `proofs/l554/channel.evp`, and `proofs/flow/` (`authority.evp` alongside `authority-broken.evp`).

1. List which proof checker or verifier script exists in this repo to replay `.evp` / `.omev2` files. Report honestly if a verifier binary is external or missing rather than faking a replay.
2. Replay at least one valid proof and its matching broken negative control.
3. Verify the valid proof passes with zero axioms/sorry and the broken control fails with a clear rejection code.
4. Report exact commands, exit codes, and what theorem scope each proof actually covers (and what it does not cover).
```

**What your agent should show back:** Exact verifier path, valid replay pass, broken control rejection, theorem scope summary, and honest `NOT_RUN` if the kernel binary is absent.

---

## 12. Audit SPIR-V, Intel Xe UXL, and Aienux

**What this unlocks:** Run Omega's multi-platform UXL check, SPIR-V kernel safety lint, or offline Aienux L554 OS-component replay without needing Intel/NVIDIA hardware or root.

**Platforms:** Apple Silicon macOS, AArch64 Linux, x86-64 Linux.

```text
Run the offline subsystem check I choose (default: `./uxl-run.sh`; alternatives: `docs/SPIRV.md`, `docs/INTEL-UXL-KIT.md` with `docs/uxl-agent-skill/SKILL.md`, or `aienux/gsp/l554/README.md`).

1. Read the matching guide before running commands.
2. Execute only offline host/emulated checks unless I explicitly authorize hardware access.
3. Report PASS, FAIL, or NOT_RUN per step, exact output counts, any negative controls executed, and label host/emulated passes clearly so they are never confused with physical GPU qualification.
```

**What your agent should show back:** Exact commands, per-step `PASS`/`FAIL`/`NOT_RUN` table, negative-control results, and explicit `HOST_VERIFIED` or `EXERCISED_EMULATED` scope label.

---

## 13. Contribute a verified patch

**What this unlocks:** Have your agent prepare a clean, well-tested branch ready for review and sent with exact evidence attached.

**Platforms:** Apple Silicon macOS, AArch64 Linux, x86-64 Linux.

```text
I want to contribute this change to Omega (`https://omegese.com/git/omega-mv.git`): <DESCRIBE YOUR CHANGE HERE>.

1. Check `git status` and create a clean isolated branch from `main` without touching unrelated files.
2. Keep all first-party implementation in Pure Seeded Omega (`.om`). Do not modify `evidence/`, `.aien/`, `tests/gates/`, or `.github/workflows/` unless I explicitly ask.
3. Add or update focused tests, plus at least one deliberate broken control or mutant showing your test actually catches the bug.
4. Run every affected gate (and `sh seed/omc/verify-compiler.sh` if `seed/omc/` changed), plus `git diff --check`.
5. Commit with the exact commands and outputs in the commit message, and write the patch with `git format-patch main` and stop so I can inspect it before I send it.
```

**What your agent should show back:** Clean isolated branch, full diff summary, passing test + mutant-killed evidence, clean `git diff --check`, and patch files awaiting your review.

---

## 14. Write compact `short` code with `argview(i)` on 3 ISAs

**What this unlocks:** Use Omega 1.6.0's compact `short` syntax and zero-copy bounds-checked `argview(i)` across Linux x86-64, Linux ARM64, and Apple Silicon macOS with runtime traps active.

**Platforms:** Apple Silicon macOS, AArch64 Linux, x86-64 Linux.

```text
Load the canonical system prompt in `si/harness/prompts/OMEGA-SYSTEM-PROMPT.md` and read `si/release/CURRENT.tsv`.
Write a small Pure-Omega tool using opt-in `short { ... }` syntax with word operators (`and`/`or`, `to`, `in`, `min`/`max`, `abs`), reductions (`sum`/`count`/`max`/`all`/`any`), and zero-copy `argview(1)`.

1. Verify `seed/out/omc*` against `si/release/CURRENT.tsv` first.
2. Compile natively for `x86linux` (`seed/out/omc-x86_64`), `a64linux` (`seed/out/omc`), or `a64macos` (`seed/out/omc-macos` + `codesign -s - -f`).
3. Verify both a normal input (exit 0) and a missing argument (`argview(argc)`) triggering bounds trap `103` (note: `argview` itself accepts at most `1,048,575` non-NUL bytes, while OS `execve` caps a single argument at `MAX_ARG_STRLEN=131,072` on Linux).
4. Delete scratch binaries and report exact exit codes and byte sizes.
```

**What your agent should show back:** Verified compiler SHA-256, native build size, positive output (exit `0`), negative-control bounds trap (`103`), and clean working tree.

---

## 15. Run the release governance gate and cut a release

**What this unlocks:** Catch stale prompt packs, mismatched compiler digests, oversized images, or banned prose automatically before any release tag ships through GitLab CI.

**Platforms:** AArch64 Linux, x86-64 Linux.

```text
Run the Pure-OM-2 release governance gate and prepare a verified Omega 2.1.4 release check.

1. Read `si/release/CURRENT.tsv` and `si/release/release_gate.om`.
2. Run `sh si/release/test_release_gate.sh`. Require `RELEASE_GOVERNANCE_SELFTEST PASS` and check that every negative control was rejected.
3. Run `sha256sum -c seed/out/omc.sha256 seed/out/omc-macos.sha256 seed/out/omc-x86_64.sha256 si/release-2.1.4/SHA256SUMS.txt`.
   On Linux ARM64 in a clean checkout, run `sh si/release/test_release_gate.sh --guide` and `sh si/release/test_release_gate.sh --rust-scale`. Extract `build/omega-guide.tar.gz` into an empty folder. Verify its REVISION against the checkout and run `sha256sum -c SHA256SUMS.txt` inside that folder. Open GALLERY.md for the artwork and source prompts.
4. Confirm `.gitlab-ci.yml` keeps `release-governance-gate` blocking. Before publication follow `si/release/README.md`. Require at least one live pass each on Linux ARM64, Apple Silicon macOS, Linux x86-64 and NVIDIA GPU for this pipeline and commit.
5. Run `sh si/release/test_release_gate.sh --publish` in the tag job with its fresh artifacts. Hold publication on any missing or failed result.
6. Report the exact gate output, negative controls rejected, target results and clean diff status.
```

Ask for the metadata and publication results separately, including checksums and the GitLab pipeline status.

---

## 16. Drive DGX Spark GB10 and UNCOL front ends from one `omc` binary

**What this unlocks:** Feed C, Python, Rust, Go, Zig, JavaScript, CUDA, Lean 4, Lua, Swift, or Pure Omega straight into `omc`, emit and audit 128-bit Blackwell SM121 SASS / ELF64 cubins, probe attached silicon with `--gpu-doctor`, and materialize any of the 34 built-in apps from an empty directory.

**Platforms:** Apple Silicon macOS, AArch64 Linux, x86-64 Linux (Linux-hosted `driver spark` runtime examples on Linux hosts only; live `--run` on DGX Spark GB10 only).

```text
Read `docs/SPARK-GPU-DRIVER.md` and `docs/COMPATIBILITY.md` and run the Omega 2.1.4 host verification walkthrough:

1. From the repo root (`REPO="$PWD"`), select the matching host compiler and target (`OMC="$REPO/seed/out/omc"` + `HOST_TARGET=a64linux` on Linux ARM64, `omc-macos` + `HOST_TARGET=a64macos` on Apple Silicon macOS, or `omc-x86_64` + `HOST_TARGET=x86linux` on Linux x86-64). On all 3 platforms, verify 9-way unsigned 64-bit identical `SEMANTIC_ID` across C, Rust, Go, Zig, CUDA, Lean, Lua (`--lang-spec examples/uncol/lua.lang.tsv`), Swift, and native OM-2 (plus honest distinct Python signed and JS `f64` `SEMANTIC_ID`s with matching execution), lower `examples/uncol/vecadd.cu` to SM121 cubin (`--mode cuda --target sm121 --cubin`) and inspect it (`--inspect-cubin`), emit Evidentia `.evp` from `examples/uncol/ident.lean` (`--mode lean --emit-evp`), and run `sh examples/spark/04_disasm_and_cubin.sh "$OMC"`.
2. Copy ONLY `"$OMC"` into `/tmp/omc-empty/omc`, `cd /tmp/omc-empty`, and run `./omc --gpu-doctor`, `./omc --build-app list`, `./omc --print-langs`, `./omc --print-chips > chips.tsv`, and `./omc --build-app ommp-morph --target "$HOST_TARGET" --out ommp-morph` (plus `codesign -s - -f ommp-morph` on macOS) and `./ommp-morph selftest --chips chips.tsv` with zero files beside `omc`. On Linux hosts (`a64linux` / `x86linux`), also build with `--target "$HOST_TARGET"` and selftest `amd-kfd-launch`, `intel-xe3-launch`, and `diffusion-parity --audit` (Linux-syscall apps are Linux-only).
3. On Linux hosts (`a64linux` or `x86linux`) only, return to `"$REPO"` and compile `examples/spark/01_vecadd_spark.om`, `02_tile_mxfp4_spark.om`, and `03_bf16_hmma_spark.om` with `"$OMC"` (prepending `target x86linux` on x86-64; these 3 examples embed Linux NVRM/UVM ioctls and `target a64macos` refuses them with `error 25`), verifying `--host-only` exits 0 on all 3. On macOS, report the 3 Linux `driver spark` runtime examples as `NOT_RUN` (platform-scoped to Linux) while keeping all portable Step 1 and Step 2 checks `HOST_VERIFIED`.
4. Only run `--run` on physical DGX Spark GB10 inside an authorized window; otherwise report live GPU execution as `NOT_RUN`.
```

**What your agent should show back:** Identical `SEMANTIC_ID`, passing empty-directory `--build-app` selftests, passing `--host-only` Spark examples + cubin/disasm checks, and honest `HOST_VERIFIED` vs `NOT_RUN` scope.

For large scalar Rust inputs on Linux ARM64, try `seed/out/omc --mode rust --stream --out app < input.rs`. This experimental mode reads standard input once and writes a Linux ARM64 executable. Define helpers before calling them. The compiler packs small constants and reuses a checked layout only when the next helper matches it. Wider constants retain their full value. It supports a limited subset of Rust. Run `sh si/release/test_release_gate.sh --rust-scale` to check both normal and streaming modes.
