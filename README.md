# ![Omega 1.0. The language of Open Intelligence. Grown from 408 bytes. Engineered by one human for AI. Built for independent verification. Don’t trust me. You can check it yourself. Every. Single. Byte.](docs/img/launch/omega.png "Don’t trust me. You can check it yourself. Every. Single. Byte.")

<p align="center">
  <a href="#try-omega"><b>Try Omega</b></a> ·
  <a href="#compile-a-gpu-kernel-with-omgc"><b>omgc</b></a> ·
  <a href="#learn-omega"><b>Learn</b></a> ·
  <a href="#time-portal"><b>Time Portal</b></a> ·
  <a href="#inference-and-training"><b>Inference and training</b></a> ·
  <a href="#omega-http"><b>HTTP</b></a> ·
  <a href="#speed-and-optimization"><b>Speed</b></a> ·
  <a href="#meet-the-four-strands"><b>Four strands</b></a> ·
  <a href="#check-it-yourself"><b>Verify the build</b></a> ·
  <a href="docs/handbook/README.md"><b>Handbook</b></a>
</p>

**Omega is a systems programming language for building AI software and controlling the hardware it runs on.** You can write a sorting algorithm, train a language model, or change how a GPU executes a model operation, all in Omega.

I wanted to know where my compiler came from. Then I wanted to know what built *that* compiler. So I wrote the first [408 bytes](seed/rung0/seed0.hex) of machine code by hand. Today, Omega compiles itself. You can follow every step from that seed to the compiler.

## Time Portal

**The program stopped at step 86. The value that caused it came from step 7.**

In [this example](seed/ng/replay/gate_replay.om), the program stores `99`, loops 12 times, reads the value back and adds one. The resulting index is out of bounds. With `ngrun --rewind`, Omega goes back to the checkpoint at step 84, replays the failure and follows the index back to the original write. The replay matched bit for bit.

| Try it | What happens |
| --- | --- |
| [Rewind a failure](seed/ng/replay/README.md) | See the failing instruction, the checkpoint and the earlier operation that supplied the value. |
| [Try three ways to run the same code](apps/omega-chrono/README.md) | Chrono starts from one snapshot and tests the original code, an algebraic rewrite and a lower-power schedule. |
| [Check the rollback](evidence/ALIEN-CHRONO-FORGE-20261127/RECEIPT.txt) | See how Chrono checks the restored state against the starting snapshot and rejects a damaged checkpoint. |

<details>
<summary><b>Reproduce the step 86 failure on AArch64 Linux</b></summary>

Run this from the repository root. The replay test builds its own small programs, including the one with the bad index.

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

Look for `GATE-REPLAY PASS`, then `trap_step=86`, `replay_parity=EXACT`, `cause_step=7` and `cause_val=99`. The final command deliberately trips the bounds check and exits with status `103`.

</details>

## Inference and training

**Bring your own weights. Build custom kernels for your model.** A kernel is the code that runs one operation on a chip. With Omega, you can start with any model, pick an operation and write a kernel for the hardware you have. The [tile compiler](gpu/tile/README.md#supported-operations) checks what the target supports and whether the work fits. New operations may need a new implementation for that chip.

<p align="center">
  <a href="docs/evidence/do-m11-moe-35b-122b/SUMMARY.md"><img width="49%" src="docs/img/launch/12-TwoChips.png" alt="Inference. Omega ran Qwen3.6-35B-A3B on an NVIDIA H200 and an AMD MI325X. All 64 token IDs matched in one test."></a>
  <a href="docs/evidence/forge-gb10-overnight/RECEIPT.md"><img width="49%" src="docs/img/launch/07-Forge.png" alt="Training. Omega Forge processed 819.2 million tokens in 200,000 steps on a DGX Spark."></a>
</p>

| Hardware | What Omega can do |
| --- | --- |
| NVIDIA | [Build native GPU kernels](gpu/tile/README.md) and [write text decoding kernels for GB10](om/gpu/dsv41/README.md). |
| AMD | [Run 35B and 122B models on MI325X](docs/evidence/do-m11-moe-35b-122b/SUMMARY.md). |
| Apple | [Train and decode neural textures on the M2 GPU](docs/evidence/tsnc-studio-202612/RECEIPT.md) through WebGPU and Metal. |
| Intel | [Generate and check Xe GPU instructions](gpu/intel/README.md). Host checks passed. Physical GPU execution is unverified. |

In the [two-GPU example](docs/evidence/do-m11-moe-35b-122b/SUMMARY.md), Omega ran the same FP8 weights on both chips. All 64 token IDs matched in one test. In a longer test, the first 175 matched before the outputs diverged.

**Train a model on Omega code.** [Omega Forge](train/forge/README.md) trained a 22.9 million parameter model on one Spark. Training loss kept falling, but the model did best on unseen code at step 20,000. Forge saved that checkpoint and continued to step 200,000. [See the checkpoint results](docs/evidence/forge-gb10-overnight/RECEIPT.md).

## Try Omega

If you downloaded the 1.0 candidate, start in the extracted folder and skip the clone. The [public repository](https://interplane.io/drakestapleton/omega-mv) tracks the latest signed revision. Check the compiler digest below before comparing results across revisions.

```sh
git clone https://interplane.io/projects/omega-mv/repo.git omega-mv
cd omega-mv
```

Choose your machine below. Each example compiles a program that returns `7`. The shell prints its exit status.

<details>
<summary><b>Apple Silicon macOS</b></summary>

```sh
printf 'target a64macos\nfn main to int\nret 7\nend\n' > seven.om
seed/out/omc-macos < seven.om > seven && chmod +x seven && { ./seven; echo $?; }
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

### Compile a GPU kernel with omgc

`omc` and [`omgc`](gpu/tile/OMGC.md) use the same executable. Given a Tile kernel, `omgc` writes raw SM121 instructions. `omc` writes a record that includes the launch information. Use `omgc --hxp` to request that record explicitly.

Try the [NVFP4 matrix multiplication example](gpu/tile/nvfp4-gemm.omg.hex) on Apple Silicon. On Arm Linux, replace `omgc-macos` with `omgc`. On x86-64 Linux, use `omgc-x86_64`.

```sh
seed/out/omgc-macos gpu/tile/nvfp4-gemm.omg.hex > kernel.sass &&
shasum -a 256 kernel.sass
```

The 5,120-byte file should have SHA-256 `aba576c8146501ec3948ddb1d1be3986a023ff7ddc947158f5cf1d41738ab71b`. This command runs entirely on the CPU. In a separate [hardware check](gpu/tile/check_gb10.om) at commit `e5999687b`, the same instructions ran on a DGX Spark GB10. All 4,096 outputs matched the CPU reference bit for bit.

## Learn Omega

Start with the [step-by-step tutorial](docs/one_layer/OM2-TUTORIAL.md). Then read each example below and predict what will happen before you run it.

| Lesson | What to check |
| --- | --- |
| 1. [Print a message](si/harness/examples/hello.om) | Find the line that writes `hello, world` and the check that all the bytes were written. |
| 2. [Work with arrays](si/harness/examples/arrays.om) | Square the numbers 1 through 8. The program prints the sum (`204`), length (`8`) and last square (`64`). |
| 3. [Set rules for a counter](si/harness/examples/contracts_ok.om) | Follow what must hold before a call, after it returns and during each loop. Success is silent. |
| 4. [Break a rule](si/harness/examples/contract_requires.om) | The function accepts even numbers. Passing `7` prints `before`, then stops with status `109` before the function body runs. |
| 5. [Catch a typo](si/harness/examples/err03_unknown_name.om) | Find the undeclared name `q`. The compiler reports error 3 before the program can run. |

<details>
<summary><b>Run a lesson on Apple Silicon or AArch64 Linux</b></summary>

From the repository root, set `lesson` to the example you want. Try changing `arrays` to `contract_requires` and compare the exit status.

```sh
lesson=si/harness/examples/arrays.om
work=$(mktemp -d)
```

**Apple Silicon**

```sh
{ printf 'target a64macos\n'; cat "$lesson"; } | seed/out/omc-macos > "$work/example" &&
chmod +x "$work/example" && { "$work/example"; echo "Exit status $?"; }
```

**AArch64 Linux**

```sh
seed/out/omc < "$lesson" > "$work/example" &&
chmod +x "$work/example" && { "$work/example"; echo "Exit status $?"; }
```

</details>

[How the compiler works](docs/handbook/04-compiler-and-ir.md) · [Memory and safety](docs/handbook/05-memory-effects-and-safety.md) · [Read the specification](docs/one_layer/OMEGESE.md) · [Run the UXL checks](docs/UXL.md)

## Omega HTTP

Omega has its own [HTTP/1.1 server and client](seed/net/README.md). You can handle requests, keep connections open and stream events as they happen. Explore the standalone [omega-httpd](https://interplane.io/drakestapleton/omega-httpd) project or build the [streaming example](seed/net/examples/sse_server.om) below.

<details>
<summary><b>Run a local HTTP server on AArch64 Linux</b></summary>

From the repository root, run the following commands.

```sh
{ printf 'om2\n'; cat seed/net/http.om seed/net/notls.om seed/net/examples/sse_server.om; } | seed/out/omc > events &&
chmod +x events &&
./events
```

The server prints a port number. Open `http://127.0.0.1:PORT/health` in a browser, replacing `PORT` with that number. Expect `{"ok":true}`. Open `/events` on the same port for three messages. The example listens only on your machine and exits after 30 seconds without a new connection.

</details>

## Beyond language models

<p align="center">
  <a href="bench/maze_race/README.md"><img width="49%" src="docs/img/launch/13-Maze.png" alt="A 30-move shortest path through a 99-cell maze, traced from Omega’s output on Apple Silicon."></a>
  <a href="docs/evidence/om-agent-check-m4-20261217/RECEIPT.md"><img width="49%" src="docs/img/launch/11-Counterexample.png" alt="Omega reduced a failing array index from 1,000 to 8 in 11 steps."></a>
</p>

| Try it | What to look for |
| --- | --- |
| [Solve the maze](bench/maze_race/README.md) | Follow a breadth-first search from the first cell to the shortest route. |
| [Find a bug](docs/evidence/om-agent-check-m4-20261217/RECEIPT.md) | An array has eight elements. Watch Omega isolate the first invalid index. |
| [Sort 100 MB of text](bench/slow_sort/README.md) | See how a radix sorter handles long strings with common prefixes. |
| [Write a GPU operation](gpu/tile/README.md) | See how the tile compiler checks whether an operation fits the target chip before emitting instructions. |
| [Reuse a calculation](seed/ng/memo/README.md) | Learn when Omega can safely reuse a saved result for a function with no side effects. |
| [Target multiple chips](apps/omega-morph/README.md) | Follow a signed program from a portable description to target-specific code. |
| [Route local models](apps/om-route/README.md) | Use a model table to send requests to different local inference servers. |
| [Explore the playground](apps/omega-playground/README.md) | See how the browser workbench sends Omega programs to the compiler. |

## Speed and optimization

### Omega vs vLLM + PyTorch

**Which engine generated tokens faster?** In the December 13, 2026 runs, vLLM led on both NVIDIA GPUs. Omega led on the AMD MI325X. Select a GPU to see the individual runs.

| GPU | Omega (tokens/s) | vLLM + PyTorch (tokens/s) | vLLM backend |
| --- | ---: | ---: | --- |
| [NVIDIA H100](docs/evidence/do-h2h-h100-vllm-sglang/results-h2h-vllm/summary.log) | 49.189 | **84.174** | CUDA |
| [NVIDIA H200](docs/evidence/do-h2h-h200-vllm-sglang/results-h2h/summary.log) | 53.985 | **102.354** | CUDA |
| [AMD MI325X](docs/evidence/do-h2h-mi325x-vllm-sglang/results-h2h-vllm/summary.log) | **104.165** | 39.168 | ROCm |

Each row pairs the engines on the same machine with the same Qwen3.8-27B-FP8 checkpoint, a 30-token prompt and one stream generating 256 tokens. Each figure is the median decode rate across three runs.

**What the timers cover.** Omega timed internal decode steps. The vLLM client timed streamed output. These rates exclude startup and time to first token. Omega repeated its own 256 tokens exactly. The logs do not establish a full 256-token match between engines.

<details>
<summary><b>GPU test records and hardware checks</b></summary>

All three records report `PASS` for the full 64-layer transformer workload (`workload_kind=transformer payload_bytes=28991029248 workload_scope=FULL_WORKLOAD_GPU_PASS`). The [H100](docs/evidence/do-h2h-h100-vllm-sglang/SUMMARY.md) and [H200](docs/evidence/do-h2h-h200-vllm-sglang/SUMMARY.md) recorded no new GPU errors (`XID_DELTA=0`). The [MI325X](docs/evidence/do-h2h-mi325x-vllm-sglang/SUMMARY.md) recorded `AMD_RAS_DELTA=0`. For the paired rates above, use the three `lh_r` runs from the same machine as vLLM.

</details>

### Sorting and search

**How fast can Omega sort 25 million lines?** The [Omega sorter](bench/slow_sort/omega_sort.om) and two other single-threaded programs sorted the same 100 MB random text file. These are individual wall times including output verification. The programs use different algorithms.

| CPU | Omega | GNU sort | Rust sort_unstable |
| --- | ---: | ---: | ---: |
| DGX Spark | **1.74 s** | 6.54 s | 5.78 s |
| Apple M2 | **2.23 s** | 10.03 s | 7.05 s |

Take `omega/train`, `omega/tile` and `omega/test`. All three start with `omega/t`. Omega’s radix sorter [scans past the shared prefix](bench/slow_sort/omega_sort.om#L251) and groups the strings by the next byte that differs. For groups of 32 or fewer, it switches to merge sort. [See the inputs, timings and output hashes](bench/slow_sort/README.md).

**How fast can it solve the maze above?** Each batch repeats the search 250,000 times with bounds checks enabled. The solver stores neighbors in a flat array and uses fresh stack space for each search. The test checks the full sequence of visited cells and the final 30-move path.

| CPU | Omega | Rust 1.100.1 | Forge 0.2.3 |
| --- | ---: | ---: | ---: |
| DGX Spark, Cortex-X925 | 80.97 ms | 114.59 ms | **76.57 ms** |
| Apple M2 | 89.98 ms | 85.94 ms | **85.78 ms** |
| AMD EPYC 7B12, Google Colab | 245.81 ms | 216.25 ms | **195.56 ms** |

Each median covers 12 interleaved runs after two warm-ups. [Track B](bench/maze_race/README.md) compares implementations using the same graph layout and allocation strategy. [Run the benchmark](bench/maze_race/README.md#reproduce).

## Meet the four strands

What happens if you build the same compiler four different ways? Each strand starts with a different small program, called a seed. Each builds its own tools to compile the same [compiler source](seed/omc/omc.om).

<p align="center">
  <a href="seed/rung0/seed0.hex"><img width="49%" src="docs/img/launch/01-Monk.png" alt="Monk. The reference path starts with 408 bytes and uses 16 registers."></a>
  <a href="seed/helix/rung2/omB2.b1"><img width="49%" src="docs/img/launch/02-Predator.png" alt="Predator. A 396-byte seed leads to a stack machine. Its optimizer searches for faster GPU code."></a>
</p>
<p align="center">
  <a href="seed/helix/strand3_trickster/omC2.c1"><img width="49%" src="docs/img/launch/03-Trickster.png" alt="Trickster. A 404-byte seed leads to a three-address compiler. This strand tests whether faulty changes slip through."></a>
  <a href="seed/helix/strand4_ascetic/omD2_vm.d1"><img width="49%" src="docs/img/launch/04-Ascetic.png" alt="Ascetic. A 404-byte seed builds a virtual machine that interprets bytecode."></a>
</p>

**Four different first builds. One byte-identical bootstrap compiler.** In two separate tests, Omega detected a damaged strand and rebuilt it from its seed. When two strands were damaged at once, Omega stopped. All four could still share a bug in the source they compile.

[Read the experiment](evidence/HELIX-BRAID4-RSI-JIT-20261121/README.md) · [Inspect the test](seed/helix/braid4-verify.sh) · [Explore Helix](seed/helix/README.md)

## Check it yourself

The 1.0 candidate corrects a loop bug. The compiler used to assume the index was inside the loop even when the loop was about to stop. That could skip the final invariant check. [This example](seed/omc/contracts/forcarry.om) now exits with `110` when the invariant fails. [A valid loop](seed/omc/contracts/forbodyrange.om) exits with `0`.

On AArch64 Linux, `sha256sum -c seed/out/omc.sha256` checks your copy. The repaired compiler has SHA-256 `7a1069718f5cefff5affae888a74d5b0514619864b59a9bec27673bedf931b19`. [Run the complete Omega 1.0.0 manifest](seed/conformance/README.md#full-c2-manifest) or [inspect all 5,876 cases](seed/qualification/om2/manifest-c2-1.0.0.txt).

On AArch64 Linux, run either check from a fresh Git clone.

| Command | What it checks |
| --- | --- |
| `sh seed/challenge/run.sh` | Rebuilds a [pinned historical compiler](seed/challenge/CHALLENGE.md) and compares each stage with published fingerprints. |
| `sh seed/helix/braid4-verify.sh` | Compares the four bootstrap compilers and injects faults. Replaces `build/braid4`. |

The [unified compiler](seed/omc/uni/) adds more components after the four paths converge. To test whether your checkout reproduces the shipped Linux Arm compiler, save a copy before rebuilding.

```sh
cp seed/out/omc omc.before &&
sh seed/omega-from-seed.sh &&
cmp omc.before seed/out/omc
```

A silent `cmp` with exit status zero means the files match. The [language conformance suite](seed/conformance/README.md) separately tests program behavior, diagnostics and expected output bytes.

<details>
<summary><b>What matched in the December 20 AArch64 Linux checks?</b></summary>

The four bootstrap paths agreed at both revisions. The unified compiler reproduced the checked-in binary at [ce23834aa](https://github.com/drakestapleton/omega-mv/commit/ce23834aaf7ede1361accc99569d9092551738b4). At [6984253cb](https://github.com/drakestapleton/omega-mv/commit/6984253cbcd79ae9135530a2afabc4af68a03db6), the rebuilt compiler reproduced itself but differed from the checked-in binary.

The original suite stopped at step 24 on both revisions. The bytes for [x-two.om](seed/omc/om2/s4/x-two.om) differed from the [original expectation](seed/conformance/gate_om_1_0_conformance.om#L94).

The candidate reproduced its own binary from the seed and passed 50 contract tests, 52 language checks and all 5,876 cases in the [Omega 1.0.0 manifest](seed/qualification/om2/manifest-c2-1.0.0.txt). The December 17 compiler independently passed the same 5,876 cases. The [historical manifest](seed/qualification/om2/manifest-c2.txt) still reports 74 differences. Five earlier amendments and the [unified amendment](seed/qualification/om2/manifest-c2-unified.txt) account for all 74. The updated expectations still require compatibility review.

</details>

## Explore the project

| Topic | Start here |
| --- | --- |
| Compiler and runtime | [Seed chain](seed/README.md) · [Program identity](spec/program-identity.md) · [Migration history](docs/migration/C-TO-OM-INVENTORY.md) |
| Hardware | [GPU stack](docs/handbook/06-gpu-and-inference-stack.md) · [SPIR-V](docs/SPIRV.md) · [UEFI](docs/A64-EFI.md) |
| Verification | [Checks and evidence](docs/handbook/09-verification-gates-and-evidence.md) · [Evidentia proofs](proofs/flow/) · [Crucible](bench/aien_crucible/README.md) |
| Source map | [All folders](FOLDERS.md) · [Sovereign Intelligence](si/README.md) · [Engineering notes](ENGINEERING-NOTES.md) |
| Operating system | [Aienux](aienux/README.md) is the core of AienOS. [Replay L554 offline](aienux/gsp/l554/README.md) or inspect the original evidence in the [upstream repository](https://interplane.io/drakestapleton/aienux). |

<details>
<summary><b>Papers and citation</b></summary>


- [Omega: A Programming Language Built for Verified Programs](https://doi.org/10.5281/zenodo.23547810)
- [The Token Is the Instruction](https://doi.org/10.5281/zenodo.23644702)
- [A Call to Humanity: Breaking the CUDA Stranglehold on the Hardware Market](https://doi.org/10.5281/zenodo.23614483)

Drake Stapleton, [ORCID 0009-0002-6890-7111](https://orcid.org/0009-0002-6890-7111). To cite this
work, use [CITATION.cff](CITATION.cff).

</details>

## Contributing

Send changes through [Interplane](https://interplane.io/drakestapleton/omega-mv). Install the [workstation client](https://interplane.io/forge/#download), create a branch in your clone, then test your changes. Include the test command and its output in your commit message. Run this command from the project folder.

```sh
interplane patch drakestapleton/omega-mv
```

Check the destination, commits and files in the preview. Type `yes` to sign and send the patch.

[Review proposed changes](https://interplane.io/drakestapleton/omega-mv/patches) · [Browse issues](https://interplane.io/drakestapleton/omega-mv/issues) · [Drake@aienos.com](mailto:Drake@aienos.com)

## Licence

Apache License 2.0 with LLVM Exception (`Apache-2.0 WITH LLVM-exception`). See [LICENSE](LICENSE) and [NOTICE](NOTICE).
