<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Pascal validation kit

The [checklist for Hans](CHECKLIST.md) covers the first run and what to
send back. The prebuilt kit needs two visible compute capability 6.1 cards,
a Pascal-compatible NVIDIA driver with `libcuda.so.1`, and x86-64 Linux
with glibc 2.34 or newer. WSL2 uses the Windows driver. Run from a writable
Linux directory with execute permission.

```sh
./omega-pascal
```

The program uses the adjacent `pascal-device` binary. It checks that binary's
hash before launch. Keep both files together. No root privileges or network
access are required. The main test uses synthetic data, so no GGUF or toolkit
is required. `./omega-pascal --host-only` checks the CPU fixture and negative
controls without querying a GPU. `./omega-pascal --help` lists the options.

## What the test measures

Omega generates PTX for four kernels and a fixed x86-64 CUDA Driver API call
sequence. NVIDIA's CUDA 12 assembler produces the native `sm_61` cubin.
The device helper embeds the cubin and the checked input and reference
bytes. The helper uses the installed NVIDIA user-space driver and libc.
The external PTX and cubin in this kit are inspection copies. There is
no dependency on the separate CUDA runtime library or cuBLAS in the kit.

| Check | Data and acceptance |
|---|---|
| Discovery | Require exactly two visible devices, both compute capability 6.1, before creating contexts. Record names, PCI IDs when available, SM counts and memory per card. |
| Signed DP4A | Compare every packed signed-byte dot product to the scalar CPU result, including signed extremes. |
| Q4_K and Q6_K matvec | Each warp processes a row of GGML weights against a Q8_K vector. Require bitwise FP32 agreement on every row and intact tail bytes before and after timing. |
| Local copy | Verify the complete 16 MiB destination on each card against that card's input pattern. |
| Host-staged transfer | In both directions, copy via host memory, synchronize, and compare all bytes. The host timer includes context changes, both copies and the destination fence. |
| Peer transfer | Query the consumer's access to the producer. When advertised, enable access, check and time `cuMemcpyPeerAsync`, compare all bytes and disable access. A zero peer capability result is logged as `NOT_RUN`. A failed advertised route fails the run. |

Each operation gets an untimed correctness check before its timed batches.
The three raw timing lines per operation report the **total** elapsed time
for the stated iteration count. CUDA events time kernel and peer batches.
Host-staged batches use the monotonic host clock. Decimal GB/s counts the
payload once, including for a two-leg transfer. Timings include submission
effects. They do not establish a physical bus route or a sustained DRAM
ceiling. Idle or post-run `nvidia-smi` snapshots are context only. WSL2 may
omit topology and telemetry fields.

The 257-row, 768-column fixture exercises partial thread blocks, signed
scales, packed high bits, a zero row and successive 210-byte Q6_K blocks
with alternating alignment. Each row uses three 256-element blocks. The
activation and weight scales are chosen so the test sums are exactly
representable. The scalar reference reads columns independently of the
warp addressing. Q8_K uses the GGML CPU block layout, including block
sums. These small tests establish functional agreement on this corpus.
They cannot establish arbitrary-weight accuracy or end-to-end model speed.

## Reading the report

Each diagnostic is created exclusively as `omega-pascal.<sha256>.json` in
the current directory. The digest covers the file bytes. The source
revision, compiler, device helper, cubin and fixture digests identify the
build. The log records host and device details and measurement lines in
execution order. A mismatch gives the first differing byte within the
compared region. A CUDA error gives the function and numeric driver code.

| Exit | Meaning |
|---|---|
| 0 | Requested required checks passed. Read individual optional peer status lines. Host-only runs leave device tests at `NOT_RUN`. |
| 1 | A check, requested benchmark, launch, integrity check or report write failed. |
| 2 | Invalid arguments. |
| 3 | Hardware blocked, including missing driver, empty mask, wrong card count or wrong compute capability. |

The report includes kernel and distribution, CPU model and RAM, PCI
identifiers, optional NVIDIA telemetry and topology, and optional benchmark
hashes and rates. The runner omits model paths, full environment variables,
prompts and subprocess stderr. Review the file before sharing. These are
volunteer diagnostics. Formal hardware qualification requires independent
review and the project's platform gates.

## Optional b13448 baselines

Use the [llama.cpp b13448 source](https://github.com/ggml-org/llama.cpp/tree/3ea58b123c87a5a9f414fd9cd7476092655e6b8f)
and [Hans Kaufmann's Second Wind instructions](https://github.com/Hans-Kaufmann/Second-Wind/tree/e79bb086206458bf5c48c61cad7fdaa122b13715)
for separate CUDA 12.x builds with `-DGGML_CUDA=ON -DCMAKE_CUDA_ARCHITECTURES=61`.
The [discussion](https://github.com/ggml-org/llama.cpp/discussions/31092#discussioncomment-20596095)
identifies the original GGUF by SHA-256
`44ee825ebc26640e81a751ea9333701dc21166eb4e96e2e0dc59ffff93860182`.
Use the same file on both systems. The harness accepts other GGUF files
and records the actual digest. Only run trusted local executables.

```sh
./omega-pascal --bench MODEL.gguf /stock/bin/llama-bench /wind/bin/llama-bench
```

This mode needs `/usr/bin/sha256sum`. Use complete build directories with
the CUDA backend next to each executable, or static builds. Each process
gets its own library search path. The runner checks for the two Second
Wind switch names in the adjacent CUDA library or executable. Presence
identifies the switches, without proving which path executed. Stock runs
receive neither switch. Second Wind receives
`GGML_CUDA_GRAPHS_PASCAL=1 GGML_CUDA_STAGED_MATVEC=1`.

All cases run `-ngl 99 -p 512 -n 128 -r 5 -t 4 -ts 1/1 -o jsonl`.
Comparing stock `-sm layer` and stock `-sm tensor` isolates split choice.
Compare stock and patched `-sm tensor` to hold split mode fixed. The parser
expects b13448's CUDA JSONL with both tests and five samples each. A failed
case is retained and the remaining cases are tried. The server workload,
first-token latency, logit divergence and Omega model integration are
outside this kernel test. Do not compare the synthetic rates directly
with the longer server request from the discussion.

## Rebuild and test offline

The archive includes sources under `src/`. In a checkout use
`tools/pascal/`. Start in the relevant directory. Set `OMC` to an
executable x86-64 Omega compiler. The packaged build uses
[the x86-64 compiler at 2c51b2a44](https://github.com/drakestapleton/omega-mv/blob/2c51b2a44e31d41e3c457988eabd048268cd6fe0/seed/out/omc-x86_64),
SHA-256 `bba1237726646b8fc24dc585f96c01578eec8f638a109077b0a3bcd197a481b7`.
The host test needs GNU Make and standard Linux command-line tools.
The full build also needs GNU assembler and linker via `cc`, CUDA 12.x
`ptxas`, and `nvdisasm` for the disassembly check. The tested assembler
is 12.9.86 and the disassembler is 12.9.88.

```sh
export OMC=/path/to/omc-x86_64
make host-test
export CUDA_HOME=/usr/local/cuda-12.9
export PATH="$CUDA_HOME/bin:$PATH"
make test
```

The link step uses `$CUDA_HOME/lib64/stubs/libcuda.so` if available or
the system driver. Set `CUDA_LIB=/path/to/stubs/libcuda.so` to use
another link-only stub. Never put a stub on the runtime search path.
To check binary reproducibility with the same compiler, linker, assembler
and CUDA libraries, run this in the extracted `src/` after `make test`.

```sh
for file in omega.ptx omega.cubin pascal-device omega-pascal; do
    cmp "../$file" "build/$file" || exit 1
done
```

Build output is under `build/` in the extracted sources or
`build/pascal-sm61/` at repository root. `make run` explicitly runs
the hardware test. `make kit` packages a clean repository checkout only.

- `fixtures.om` generates packed inputs and independent scalar answers.
  The host test checks the entire fixture hash and input mutation controls.
- `kernels.om` emits the four PTX entries. `check-ptx.om` executes the
  emitted subset on the CPU and checks memory alignment, bounds, lane
  reductions and single output writers. It uses the same row count for a
  short copy test. It models neither driver behavior nor physical timing.
- `abi.om` and `device.om` generate the fixed SysV call sequence. The
  assembler and linker consume generated assembly. The helper is internal
  and expects binary input from the runner.
- `runner.om`, `process.om`, `report.om` and `bench.om` use the repository's
  `seed/build/common.om` for host I/O, SHA-256 and process support.
- `make test` includes the PTX mutation controls, native disassembly check,
  benchmark parser tests, CPU-only run, masked device and usage checks.
  It never requires a GPU.

See [verification notes](VERIFICATION.md) for source references and test limits.
