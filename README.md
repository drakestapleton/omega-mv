<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# ![New in Omega 1.2: One Compiler. 39 Chips. Zero CUDA. WebGPU WGSL + Vulkan 1.3 SPIR-V. Blackwell, 7-Arch AMD & Intel Xe2. 408 B AArch64 & 328 B x86-64 Seeds. Check every single byte yourself.](docs/img/launch/omega.png "Check every single byte yourself.")

<p align="center">
  <a href="#why-omega"><b>Why Omega</b></a> ·
  <a href="#use-omega-with-your-coding-agent"><b>Use Your Agent</b></a> ·
  <a href="docs/PROMPT-KIT.md"><b>Prompt Kit</b></a> ·
  <a href="#one-model-many-chips"><b>Many Chips</b></a> ·
  <a href="#built-so-bugs-and-trust-do-not-hide"><b>Time Portal</b></a> ·
  <a href="#real-systems-and-measured-speed"><b>Speed</b></a> ·
  <a href="#verify-it-yourself"><b>Verify</b></a> ·
  <a href="#what-is-not-done-yet"><b>What Is Not Done Yet</b></a> ·
  <a href="docs/handbook/README.md"><b>Handbook</b></a>
</p>

## Why Omega

**Omega is the language of intelligence. You can trace its compiler from hand-written machine code to the instructions that run on your CPU or GPU.**

On Linux, the first program is [408 bytes on AArch64](seed/rung0/seed0.hex) or [328 bytes on x86-64](seed/substrate/m2_multi_isa/seed0_x86_64.hex). Each program builds the next stage until the compiler can rebuild itself.

[Download Omega 1.2.0](https://github.com/drakestapleton/omega-mv/releases/tag/v1.2.0) · [Rebuild on x86-64 Linux or WSL 2](seed/x86_64/README.md) · [Verified compiler proofs](seed/verified/README.md) · [Stack ledger](si/STACK.tsv) · [Test two GTX 1080 Ti cards](tools/pascal/CHECKLIST.md)

Omega 1.2.0 adds multi-architecture GPU targets across a 39-row chip table ([`seed/ng/target/chips.tsv`](seed/ng/target/chips.tsv)): WebGPU WGSL core ops 1..8 ([`gpu/tile/emit_wgsl.om`](gpu/tile/emit_wgsl.om)), Vulkan 1.3 GLCompute SPIR-V with 8x16x16 BF16 MMA ([`gpu/tile/emit_spv.om`](gpu/tile/emit_spv.om)), 7-architecture AMD HSACO/KFD support ([`gpu/amd/gate_multiarch.om`](gpu/amd/gate_multiarch.om)), and Blackwell `sm_120`/`sm_121` plus Intel Lunar Lake Xe2 admission ([`gpu/qual/gate_tier1_unlock.om`](gpu/qual/gate_tier1_unlock.om)), alongside dual-arch GitLab CI (`linux-arm64-phase1a` + zero-C `linux-x86_64-seed-verify`).

Run [Omega semantic memory](intelligence/semantic-memory/README.md) with `make semantic-memory-check` to follow synthetic records through OMK01 compression, CPU training, verified retrieval, the meaning graph and a Turing comparison.

Today, AI runs on a fragile pile of Python glue, C++ wrappers, proprietary CUDA and ROCm binaries, and massive C toolchains that almost nobody can audit end to end. Every time you switch chip vendors, you rebuild the stack from scratch.

Omega replaces that stack with one self-hosted language. One executable (`omc` for host programs, `omgc` for GPU kernels) compiles your code straight to native CPU and GPU instructions with zero CUDA, zero ROCm, zero LLVM, and zero C runtime.

This repository is the foundation for **AienOS** (an operating system written in Omega, with [Aienux](aienux/README.md) as its core) and **Sovereign Intelligence**: intelligence you own, run on hardware you own, and can check yourself byte for byte.

| Pillar | What it replaces | What lives here |
| --- | --- | --- |
| **Auditable compiler** | Opaque multi-million-line C/C++ toolchains | [Four AArch64 bootstrap paths](seed/helix/README.md) and a [native x86-64 bootstrap](seed/x86_64/README.md) for the self-hosted compiler (`seed/omc/`) |
| **One compiler, many chips** | Separate CUDA, ROCm, and vendor SDK stacks | Unified `omc`/`omgc` and the [proof-carrying Tile compiler](gpu/tile/README.md) targeting `sm121`, `sm90`, `gfx942`, `intel-xe`, `spirv`, `wgsl`, and `tile-a64` |
| **Trust built into the runtime** | Silent UB, uncheckable crashes, trust-me claims | Executable contracts (`requires`/`ensures`), [Time Portal checkpoint rewind](seed/ng/replay/README.md), and native Evidentia proofs (`proofs/flow/`) |
| **Real AI and OS systems** | Python-only demos that stop at toys | [35B and 122B model serving](docs/evidence/do-m11-moe-35b-122b/SUMMARY.md), [Forge training](train/forge/README.md), [Omega HTTP/SSE](seed/net/README.md), and [Aienux](aienux/README.md) |

**Nothing for sale.** No login, no email wall, no waitlist, no telemetry, and no tracking. First-party code is licensed under the Sovereign Resource Commons License 1.3 (`LicenseRef-SRCL-1.3`).

---

## Use Omega with your coding agent

You do not need to memorize Omega syntax or compiler flags. Copy any prompt below straight into Codex, Claude Code, Gemini, Cursor, or any terminal coding agent.

**1. Install Omega 1.2 and run the 5 starter lessons**

```text
Use the Omega 1.2.0 source folder, or clone https://github.com/drakestapleton/omega-mv.git at tag v1.2.0 into ./omega-mv.
Pick my host compiler: seed/out/omc-macos (Apple Silicon, check seed/out/omc-macos.sha256, prepend `target a64macos`, codesign compiled outputs), seed/out/omc (AArch64 Linux, check seed/out/omc.sha256), or seed/out/omc-x86_64 (x86-64 Linux/WSL 2, check seed/out/omc-x86_64.sha256, prepend `target x86linux`).
Verify the SHA-256 first. Compile and run hello.om, arrays.om, contracts_ok.om, contract_requires.om (expect exit 109), and err03_unknown_name.om (expect compile error 3) from si/harness/examples/ in a temp folder, then clean up and show a table of outputs and exit codes.
```

**2. Compile an SM121 GPU kernel on your laptop CPU**

```text
Read gpu/tile/OMGC.md. Run the matching omgc alias (seed/out/omgc-macos, seed/out/omgc, or seed/out/omgc-x86_64) on gpu/tile/nvfp4-gemm.omg.hex into /tmp/kernel.sass.
Confirm it is 5,120 bytes with SHA-256 aba576c8146501ec3948ddb1d1be3986a023ff7ddc947158f5cf1d41738ab71b.
Explain what `omgc --hxp` adds, report physical GPU execution as NOT_RUN unless a GB10 is authorized here, and delete /tmp/kernel.sass.
```

**3. Rebuild from the 328-byte seed (x86-64 Linux or WSL 2)**

```text
In a fresh Omega 1.2.0 source folder, run `sh seed/challenge/run.sh --tree .`. Check for CHALLENGE PASS, then compare build/seed/challenge/b/uni_stage2 with seed/out/omc-x86_64 using cmp. Report the digest and both exit codes.
```

**4. Verify every byte from the 408-byte seed (AArch64 Linux)**

```text
In a disposable clone of https://interplane.io/projects/omega-mv/repo.git, copy seed/out/omc to /tmp/omc.before, verify sha256sum -c seed/out/omc.sha256, rebuild via `sh seed/omega-from-seed.sh`, and check byte equality with `cmp`.
Then run `sh seed/helix/braid4-verify.sh` and `sh seed/omc/verify-compiler.sh`. Report exact exit codes, SHA-256 digests, and any NOT_RUN step honestly.
```

**[Open the full 13-prompt Agent Prompt Kit](docs/PROMPT-KIT.md)** for `tilec` across backends (including fail-closed `rc=72` refusal checks), writing new programs with contracts, Time Portal rewind, local HTTP/SSE servers, benchmarks, multi-chip serving, Forge training, Evidentia `OMEV02` proofs, SPIR-V/Intel Xe UXL/Aienux audits, and submitting patches through Interplane.

---

## One model. Many chips.

**Bring your own weights. Compile native kernels for the hardware you own.** `omc` and [`omgc`](gpu/tile/OMGC.md) are the same executable. Under the hood, the [Tile compiler](gpu/tile/README.md) embeds seven targets (`sm121`, `sm90`, `gfx942`, `intel-xe`, `spirv`, `wgsl`, and `tile-a64`) and supports single-file mixed host+GPU compilation using `kernel <name> target <gpu> ... end` blocks.

<p align="center">
  <a href="docs/evidence/do-m11-moe-35b-122b/SUMMARY.md"><img width="49%" src="docs/img/launch/12-ManyChips.png" alt="Inference. One model, many chips: Zero CUDA, zero ROCm native serving across NVIDIA H100, H200, GB10, AMD MI325X, Apple Silicon, and Linux CPUs."></a>
  <a href="docs/evidence/forge-gb10-overnight/RECEIPT.md"><img width="49%" src="docs/img/launch/07-Forge.png" alt="Training. Omega Forge processed 819.2 million tokens in 200,000 steps on a DGX Spark."></a>
</p>

| Hardware | What Omega can do today | Status |
| --- | --- | --- |
| **NVIDIA (H100, H200, GB10)** | [Native SM90/SM121 Tile kernels](gpu/tile/README.md), [Qwen3.8-27B and 35B MoE serving](docs/evidence/do-m11-moe-35b-122b/SUMMARY.md), and [GB10 decoding kernels](om/gpu/dsv41/README.md) | 27B/35B serving verified (`XID_DELTA=0`); GB10 1.0.0 `MICROKERNEL_SASS_PASS` |
| **AMD (MI325X)** | [Run Qwen3.6-35B-A3B and Qwen3.5-122B-A10B](docs/evidence/do-m11-moe-35b-122b/SUMMARY.md) on one 256 GB GPU with zero ROCm/HIP | 35B/122B serving verified (`AMD_RAS_DELTA=0`) |
| **Apple Silicon (M2)** | [Train and decode neural textures on Metal/WebGPU](docs/evidence/tsnc-studio-202612/RECEIPT.md) and native ARM64 NEON CPU execution | `HOST_VERIFIED` + WebGPU/Metal receipt |
| **Intel Xe (Xe2/Xe3/Xe3P)** | [Generate and check Xe GPU instructions](gpu/intel/README.md) and [offline UXL kit](docs/INTEL-UXL-KIT.md) | `HOST_VERIFIED` emission; physical GPU `NOT_RUN` |
| **Linux CPUs (AArch64, x86-64)** | Static zero-C binaries, [128-bit NEON SIMD](gpu/tile/README.md), and [local model routing](apps/om-route/README.md) | `HOST_VERIFIED` |

In the [H200 vs MI325X test](docs/evidence/do-m11-moe-35b-122b/SUMMARY.md), Omega ran the exact same FP8 weights on both chips: all 64 token IDs matched on the short prompt (`c24`), and the first 175 tokens matched on the 256-token prompt before rounding diverged.

**Train a model in Pure Omega.** [Omega Forge](train/forge/README.md) trained a 22.9 million parameter model over 819.2 million tokens on one DGX Spark. Training loss kept falling, while unseen-code performance peaked at step 20,000. Forge preserved that checkpoint and finished step 200,000. [Read the receipt](docs/evidence/forge-gb10-overnight/RECEIPT.md).

<details>
<summary><b>Compile an NVFP4 SM121 GPU kernel on your CPU right now</b></summary>

`omc` and [`omgc`](gpu/tile/OMGC.md) share one executable. On Apple Silicon, run the command below (replace `omgc-macos` with `omgc` on Arm Linux or `omgc-x86_64` on x86-64 Linux). Use `omgc --hxp` to include the launch record.

```sh
seed/out/omgc-macos gpu/tile/nvfp4-gemm.omg.hex > kernel.sass &&
shasum -a 256 kernel.sass
```

Expect `5,120` bytes with SHA-256 `aba576c8146501ec3948ddb1d1be3986a023ff7ddc947158f5cf1d41738ab71b`. That command runs purely on CPU. In a separate [GB10 hardware check](gpu/tile/check_gb10.om) at `e5999687b` (same compiler binary digest as 1.0.0), all 4,096 outputs matched the CPU reference bit for bit (`XID_DELTA=0`).

</details>

---

## Built so bugs and trust do not hide

### Time Portal: rewind a failure to its root cause

**The program stopped at step 86. The bad value came from step 7.**

In [this example](seed/ng/replay/gate_replay.om), a program writes `99`, loops 12 times, reads it back, and adds one. The resulting index goes out of bounds. With `ngrun --rewind`, Omega rolls back to step 84, replays bit for bit, and traces the failing index straight back to the write at step 7.

| Try it | What happens |
| --- | --- |
| [Rewind a failure](seed/ng/replay/README.md) | See the failing instruction, the checkpoint, and the earlier write that supplied the bad value. |
| [Try three ways to run the same code](apps/omega-chrono/README.md) | Chrono branches from one snapshot to test original code, an algebraic rewrite, and a lower-power schedule. |
| [Check the rollback](evidence/ALIEN-CHRONO-FORGE-20261127/RECEIPT.txt) | See how Chrono verifies restored state and rejects a damaged checkpoint. |

<details>
<summary><b>Reproduce the step 86 failure on AArch64 Linux</b></summary>

```sh
work=$(mktemp -d) &&
mkdir "$work/scratch" &&
cat seed/ng/src/ir.om seed/ng/ngrun.om | seed/out/omc > "$work/ngrun" &&
cat seed/ng/src/ir.om seed/ng/sha256.om seed/ng/replay/tok_journal.om \
    seed/ng/replay/slab_ckpt.om seed/ng/replay/cf_fork.om \
    seed/ng/replay/state_stream.om seed/ng/replay/gate_replay.om |
    seed/out/omc > "$work/gate" &&
chmod +x "$work/ngrun" "$work/gate" &&
"$work/gate" "$work/ngrun" "$work/scratch" &&
"$work/ngrun" "$work/scratch/prog_bounds.ir" --rewind --ckpt-every 4 --journal "$work/run.otkj"
```

Look for `GATE-REPLAY PASS`, `trap_step=86`, `replay_parity=EXACT`, `cause_step=7`, and `cause_val=99`. The final command intentionally trips the bounds check and exits `103`.

</details>

### Executable contracts and five starter lessons

Start with the [step-by-step tutorial](docs/one_layer/OM2-TUTORIAL.md), then run these five examples and predict each exit code first.

| Lesson | What to check |
| --- | --- |
| 1. [Print a message](si/harness/examples/hello.om) | Writes `hello, world` and checks that every byte was written. |
| 2. [Work with arrays](si/harness/examples/arrays.om) | Squares `1..8`, printing sum (`204`), length (`8`), and last square (`64`). |
| 3. [Set rules for a counter](si/harness/examples/contracts_ok.om) | Enforces rules before a call, after return, and across each loop. Silent on success. |
| 4. [Break a rule](si/harness/examples/contract_requires.om) | Requires even numbers. Passing `7` prints `before`, then stops with status `109`. |
| 5. [Catch a typo](si/harness/examples/err03_unknown_name.om) | Undeclared name `q` is rejected at compile time with `error 3`. |

<details>
<summary><b>Run a lesson on Apple Silicon or AArch64 Linux</b></summary>

```sh
lesson=si/harness/examples/arrays.om
work=$(mktemp -d)
```

**Apple Silicon**

```sh
{ printf 'target a64macos\n'; cat "$lesson"; } | seed/out/omc-macos > "$work/example" &&
codesign -s - -f "$work/example" &&
chmod +x "$work/example" && { "$work/example"; echo "Exit status $?"; }
```

**AArch64 Linux**

```sh
seed/out/omc < "$lesson" > "$work/example" &&
chmod +x "$work/example" && { "$work/example"; echo "Exit status $?"; }
```

</details>

[Compiler guide](docs/handbook/04-compiler-and-ir.md) · [Memory and safety](docs/handbook/05-memory-effects-and-safety.md) · [Language spec](docs/one_layer/OMEGESE.md) · [UXL checks](docs/UXL.md)

### Four independent AArch64 bootstrap paths

What happens if you build the same compiler four completely different ways? Each strand starts from its own ~400-byte seed and builds independent tools to compile the same [compiler source](seed/omc/omc.om).

<p align="center">
  <a href="seed/rung0/seed0.hex"><img width="49%" src="docs/img/launch/01-Monk.png" alt="Monk. The AArch64 reference path starts with 408 bytes and uses 16 registers."></a>
  <a href="seed/helix/rung2/omB2.b1"><img width="49%" src="docs/img/launch/02-Predator.png" alt="Predator. A 396-byte seed leads to a stack machine. Its optimizer searches for faster GPU code."></a>
</p>
<p align="center">
  <a href="seed/helix/strand3_trickster/omC2.c1"><img width="49%" src="docs/img/launch/03-Trickster.png" alt="Trickster. A 404-byte seed leads to a three-address compiler. This strand tests whether faulty changes slip through."></a>
  <a href="seed/helix/strand4_ascetic/omD2_vm.d1"><img width="49%" src="docs/img/launch/04-Ascetic.png" alt="Ascetic. A 404-byte seed builds a virtual machine that interprets bytecode."></a>
</p>

**Four different first builds. One byte-identical bootstrap compiler.** When one strand was damaged in testing, Omega detected it and rebuilt it from its seed. When two strands were damaged at once, Omega stopped. All four could still share a bug in the source they compile.

[Read the experiment](evidence/HELIX-BRAID4-RSI-JIT-20261121/README.md) · [Inspect the test](seed/helix/braid4-verify.sh) · [Explore Helix](seed/helix/README.md)

---

## Real systems and measured speed

### Omega vs vLLM + PyTorch

In the December 13, 2026 paired runs (`Qwen3.8-27B-FP8`, 30-token prompt, 1 stream generating 256 tokens, median of 3 runs), vLLM led on both NVIDIA GPUs and Omega led on AMD MI325X.

| GPU | Omega (tokens/s) | vLLM + PyTorch (tokens/s) | vLLM backend |
| --- | ---: | ---: | --- |
| [NVIDIA H100](docs/evidence/do-h2h-h100-vllm-sglang/results-h2h-vllm/summary.log) | 49.189 | **84.174** | CUDA |
| [NVIDIA H200](docs/evidence/do-h2h-h200-vllm-sglang/results-h2h/summary.log) | 53.985 | **102.354** | CUDA |
| [AMD MI325X](docs/evidence/do-h2h-mi325x-vllm-sglang/results-h2h-vllm/summary.log) | **104.165** | 39.168 | ROCm |

**Timing scope:** Omega timed internal decode steps; the vLLM client timed streamed output. Rates exclude startup and time to first token. Omega repeated its own 256 tokens identically; cross-engine full 256-token equality is not established by these logs.

<details>
<summary><b>GPU test records and hardware checks</b></summary>

All three records report `PASS` for the full 64-layer transformer workload (`workload_kind=transformer payload_bytes=28991029248 workload_scope=FULL_WORKLOAD_GPU_PASS`). [H100](docs/evidence/do-h2h-h100-vllm-sglang/SUMMARY.md) and [H200](docs/evidence/do-h2h-h200-vllm-sglang/SUMMARY.md) recorded `XID_DELTA=0`. [MI325X](docs/evidence/do-h2h-mi325x-vllm-sglang/SUMMARY.md) recorded `AMD_RAS_DELTA=0`.

</details>

### Sorting and search

**Sorting 100 MB (25 million lines):** Single-threaded wall times including output verification on the same random text file ([inputs, timings, and hashes](bench/slow_sort/README.md)). Omega's radix sorter [skips shared prefixes](bench/slow_sort/omega_sort.om#L251) and switches to merge sort at 32 items or fewer.

| CPU | Omega | GNU sort | Rust sort_unstable |
| --- | ---: | ---: | ---: |
| DGX Spark | **1.74 s** | 6.54 s | 5.78 s |
| Apple M2 | **2.23 s** | 10.03 s | 7.05 s |

**Maze search (250,000 repeats, bounds checks on):** Median of 12 interleaved runs after 2 warm-ups ([Track B](bench/maze_race/README.md)).

| CPU | Omega | Rust 1.100.1 | Forge 0.2.3 |
| --- | ---: | ---: | ---: |
| DGX Spark, Cortex-X925 | 80.97 ms | 114.59 ms | **76.57 ms** |
| Apple M2 | 89.98 ms | 85.94 ms | **85.78 ms** |
| AMD EPYC 7B12, Google Colab | 245.81 ms | 216.25 ms | **195.56 ms** |

<p align="center">
  <a href="bench/maze_race/README.md"><img width="49%" src="docs/img/launch/13-Maze.png" alt="A 30-move shortest path through a 99-cell maze, traced from Omega’s output on Apple Silicon."></a>
  <a href="docs/evidence/om-agent-check-m4-20261217/RECEIPT.md"><img width="49%" src="docs/img/launch/11-Counterexample.png" alt="Omega reduced a failing array index from 1,000 to 8 in 11 steps."></a>
</p>

| Explore more | What to look for |
| --- | --- |
| [Omega HTTP/1.1 & SSE](seed/net/README.md) | Zero-dependency server/client and standalone [omega-httpd](https://interplane.io/drakestapleton/omega-httpd). |
| [Solve the maze](bench/maze_race/README.md) | Breadth-first shortest path with full trace verification. |
| [Find a minimal bug](docs/evidence/om-agent-check-m4-20261217/RECEIPT.md) | Shrunk a failing array index from `1,000` to `8` in 11 steps. |
| [Reuse pure calculations](seed/ng/memo/README.md) | Safe memoization for functions with no side effects. |
| [Target multiple chips](apps/omega-morph/README.md) | Portable signed programs lowered to target-specific code. |
| [Route local models](apps/om-route/README.md) | Table-driven routing across local inference servers. |
| [Browser playground](apps/omega-playground/README.md) | Compile and inspect Omega in the browser. |

<details>
<summary><b>Run a local Omega HTTP + SSE server on AArch64 Linux</b></summary>

```sh
{ printf 'om2\n'; cat seed/net/http.om seed/net/notls.om seed/net/examples/sse_server.om; } | seed/out/omc > events &&
chmod +x events &&
./events
```

Open `http://127.0.0.1:PORT/health` for `{"ok":true}` and `/events` for three streamed messages. Listens on localhost only and exits after 30 seconds idle.

</details>

---

## Try Omega manually

Start in the extracted [Omega 1.2.0 source archive](https://github.com/drakestapleton/omega-mv/releases/download/v1.2.0/omega-1.2.0.tar.gz). You can also clone the [canonical repository](https://interplane.io/drakestapleton/omega-mv) to follow development.

```sh
git clone https://interplane.io/projects/omega-mv/repo.git omega-mv
cd omega-mv
```

Each snippet compiles a program that returns exit status `7`.

<details>
<summary><b>Apple Silicon macOS</b></summary>

```sh
printf 'target a64macos\nfn main to int\nret 7\nend\n' > seven.om
seed/out/omc-macos < seven.om > seven && codesign -s - -f seven && chmod +x seven && { ./seven; echo $?; }
```

</details>

<details>
<summary><b>AArch64 Linux</b></summary>

```sh
printf 'fn main to int\nret 7\nend\n' > seven.om
seed/out/omc < seven.om > seven && chmod +x seven && { ./seven; echo $?; }
```

</details>

<details>
<summary><b>x86-64 Linux or WSL 2</b></summary>

```sh
printf 'target x86linux\nfn main to int\nret 7\nend\n' > seven.om
seed/out/omc-x86_64 < seven.om > seven && chmod +x seven && { ./seven; echo $?; }
```

</details>

---

## Verify it yourself

Do not take our word for any build or benchmark. Check the exact digests below:

| Platform | `omc` | `omgc` alias | SHA-256 |
| --- | --- | --- | --- |
| Linux AArch64 | `seed/out/omc` | `seed/out/omgc` | `0ca853b6af366b294d3835640bac81b4251b15e42c6f174e9576cf262585a1d8` |
| macOS Apple Silicon | `seed/out/omc-macos` | `seed/out/omgc-macos` | `37d646cb756142a0e9b1fc639a2e2979890e41cc0f1fbc4c71cf081756abcae9` |
| Linux x86-64 | `seed/out/omc-x86_64` | `seed/out/omgc-x86_64` | `cbffc17ce01858c85bde3e6fca477e3c269a26a9ee595b612755efaf7ab41d55` |

On x86-64 Linux or WSL 2, rebuild from the 328-byte seed and compare the result with the shipped compiler. Use the full source archive. The `--tree .` option checks the files in that directory without requiring Git history.

```sh
(cd seed/out && sha256sum -c omc-x86_64.sha256) &&
sh seed/challenge/run.sh --tree . &&
cmp build/seed/challenge/b/uni_stage2 seed/out/omc-x86_64
```

On AArch64 Linux, rebuild from the 408-byte seed and compare the result with the shipped compiler.

```sh
sha256sum -c seed/out/omc.sha256 &&
cp seed/out/omc omc.before &&
sh seed/omega-from-seed.sh &&
cmp omc.before seed/out/omc
```

| Check | What it verifies |
| --- | --- |
| `sh seed/omc/verify-compiler.sh` | 11-stage gate: corpus, differential oracle, encodings, Crucible, and unified Rung-6 M1 to M6 fixpoint. |
| `sh seed/challenge/run.sh` | Rebuilds a [pinned historical compiler](seed/challenge/CHALLENGE.md) and checks published stage fingerprints. |
| `sh seed/helix/braid4-verify.sh` | Compares all four bootstrap strands and verifies fault injection detection. |
| [Omega 1.0.0 manifest](seed/conformance/README.md#full-c2-manifest) | All 5,876 conformance cases in [manifest-c2-1.0.0.txt](seed/qualification/om2/manifest-c2-1.0.0.txt). |
| `sh seed/verified/verify_all.sh` | Cold-seeded verified compiler core (`omc_v0`), 7 zero-axiom Evidentia `OMEV02` proof slabs + broken controls, and proof-carrying ELF sealing. |

Omega 1.0.0 also fixed the loop-invariant bug where the compiler assumed an index stayed inside the loop even at exit. [forcarry.om](seed/omc/contracts/forcarry.om) now exits `110` on failure; [forbodyrange.om](seed/omc/contracts/forbodyrange.om) exits `0`.

<details>
<summary><b>What matched in the December 20 AArch64 Linux checks?</b></summary>

The four bootstrap paths agreed at both revisions. The unified compiler reproduced the checked-in binary at [ce23834aa](https://github.com/drakestapleton/omega-mv/commit/ce23834aaf7ede1361accc99569d9092551738b4). At [6984253cb](https://github.com/drakestapleton/omega-mv/commit/6984253cbcd79ae9135530a2afabc4af68a03db6), the rebuilt compiler reproduced itself but differed from the checked-in binary.

The original suite stopped at step 24 on both revisions. The bytes for [x-two.om](seed/omc/om2/s4/x-two.om) differed from the [original expectation](seed/conformance/gate_om_1_0_conformance.om#L94).

The 1.0.0 release reproduced its own binary from the seed, passed 50 contract tests, 52 language checks, and all 5,876 cases in [manifest-c2-1.0.0.txt](seed/qualification/om2/manifest-c2-1.0.0.txt). The December 17 compiler independently passed the same 5,876 cases. The [historical manifest](seed/qualification/om2/manifest-c2.txt) still reports 74 differences accounted for by five earlier amendments and [manifest-c2-unified.txt](seed/qualification/om2/manifest-c2-unified.txt).

</details>

---

## What is not done yet

The following limits apply to Omega 1.2.0.

- **Pascal GPU execution** remains `NOT_RUN`. The [standalone validation kit](tools/pascal/README.md) uses the NVIDIA driver to check kernels and transfers on two `sm_61` cards. It requires the CUDA assembler to rebuild. Full Omega model inference on Pascal remains unverified.
- **Physical Intel Xe GPU execution:** `NOT_RUN` (host instruction emission and offline UXL kit checks pass; real silicon run is pending).
- **Native Windows `.exe` compiler:** not built. Windows users run `seed/out/omc-x86_64` inside WSL 2.
- **Pre-existing Turing stream bug:** `src/turing/tc_pstream.om` line 637 hits `error 21` on both `6984253cb` and `cb94cc16f` (unchanged by 1.0.0).
- **General-purpose OS and ecosystem:** [Aienux](aienux/README.md) runs offline/simulated and targeted hardware bring-up; full multi-node training and a broad consumer app ecosystem remain active roadmap work.
- **Consolidated stack boundaries:** 27 pure-Omega repositories were consolidated into this tree (tracked in [si/STACK.tsv](si/STACK.tsv)); 24 standalone spoke repositories remain separate and are not bundled in the release compiler archives.
- **Historical C2 manifest expectations:** 74 differences remain in [manifest-c2.txt](seed/qualification/om2/manifest-c2.txt) relative to `manifest-c2-1.0.0.txt` and still await compatibility review.

---

## Explore the project

| Topic | Start here |
| --- | --- |
| Compiler and runtime | [Seed chain](seed/README.md) · [Program identity](spec/program-identity.md) · [Migration history](docs/migration/C-TO-OM-INVENTORY.md) |
| Hardware | [GPU stack](docs/handbook/06-gpu-and-inference-stack.md) · [Tile compiler](gpu/tile/README.md) · [SPIR-V](docs/SPIRV.md) · [UEFI](docs/A64-EFI.md) |
| Verification | [Checks and evidence](docs/handbook/09-verification-gates-and-evidence.md) · [Evidentia proofs](proofs/flow/) · [Crucible](bench/aien_crucible/README.md) |
| Source map | [All folders](FOLDERS.md) · [Sovereign Intelligence](si/README.md) · [Engineering notes](ENGINEERING-NOTES.md) |
| Operating system | [Aienux](aienux/README.md) is the core of AienOS. [Replay L554 offline](aienux/gsp/l554/README.md) or browse the [upstream repository](https://interplane.io/drakestapleton/aienux). |

<details>
<summary><b>Papers and citation</b></summary>

- [Omega: A Programming Language Built for Verified Programs](https://doi.org/10.5281/zenodo.23547810)
- [The Token Is the Instruction](https://doi.org/10.5281/zenodo.23644702)
- [A Call to Humanity: Breaking the CUDA Stranglehold on the Hardware Market](https://doi.org/10.5281/zenodo.23614483)

Drake Stapleton, [ORCID 0009-0002-6890-7111](https://orcid.org/0009-0002-6890-7111). To cite this work, use [CITATION.cff](CITATION.cff).

</details>

## Contributing

Send changes through [Interplane](https://interplane.io/drakestapleton/omega-mv). Install the [workstation client](https://interplane.io/forge/#download), create a branch in your clone, test your changes, and include the test command and output in your commit message.

```sh
interplane patch drakestapleton/omega-mv
```

Check the destination, commits, and files in the preview. Type `yes` to sign and send the patch.

[Review proposed changes](https://interplane.io/drakestapleton/omega-mv/patches) · [Browse issues](https://interplane.io/drakestapleton/omega-mv/issues) · [Drake@aienos.com](mailto:Drake@aienos.com)

## Licensing

First-party code is licensed under the Sovereign Resource Commons License 1.3 (`LicenseRef-SRCL-1.3`). Prior revisions retain the licenses under which they were originally published.

- **Commercial use and linking:** You may build, sell, license, support, host products and services, and manufacture hardware without revenue caps, royalties, or profit sharing. Under the Compiled Runtime Linking Exception, you may keep proprietary Independent Modules (such as business logic, firmware, or service code) private, including inside a single shipped binary.
- **Core Runtime SaaS boundary (Section 11):** If you modify code listed in [CORE-RUNTIME](CORE-RUNTIME) and deploy it to serve the public or paying external customers over a network (including paid private APIs or services bundled with a paid product), you must publicly release those Core Runtime changes within 30 days. Internal operations for your own personnel and contractors, private testing, hosting an unchanged runtime, and standalone hardware or binary-only sales do not trigger this duty.
- **AI training reciprocity (Section 12):** Covered AI training on this Work (even one line, proof step, figure, or excerpt) triggers a 30-day public release of either **Option A** (the entire training dataset) or **Option B** (complete model materials, including initial checkpoints, final checkpoints, and any intermediate checkpoints retained after the run, used for external evaluation or deployment, or used to branch downstream runs, in full available training precision). Routine automated rotation or pruning of transient crash-recovery checkpoints during active training is not treated as evasion under Section 12(d). Under the Public Input Exception, you may reference unmodified, pre-existing public weights by exact hash and instructions only when anyone could lawfully download the exact files without payment, registration, approval, or private access; gated, proprietary, or API-only inputs require full release or Option A. Good-faith accidental intake has a 30-day isolate, discard, and restart cure under Section 12(e) if no affected result entered production or left the coordinated run.
- **Text and data mining reservation (Section 13(d)):** Rights holders reserve text and data mining rights with `TDM-Reservation: 1` and machine-readable metadata in [.well-known/tdmrep.json](.well-known/tdmrep.json).

See [LICENSE](LICENSE), [NOTICE](NOTICE), [CORE-RUNTIME](CORE-RUNTIME), [ACKNOWLEDGMENTS.md](ACKNOWLEDGMENTS.md), the [adoption guide](docs/srcl/ADOPTION.md), and the [community charter](docs/srcl/COMMUNITY.md).
