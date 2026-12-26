<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# One Omega compiler for native hosts, SM121 and RV64

`omc` and `omgc` are two names for the same executable. The
[Rung-6 manifest](../../seed/omc/uni/omc-uni.units) assembles the compiler
once. Both names accept the explicit native, model, Discovery and RV64 commands below.
Use `omc` for automatic input detection. Use `omgc` for the existing
default of raw Blackwell SM121 machine code from a Tile strand.

| Input | Command | Output |
|---|---|---|
| Host source | `omc < app.om` | Native program |
| Host or RV64 source with a target header | `omgc --pack-native app.om` | [OMGS01](../../docs/spec/OMGS01.md) PROGRAM |
| PROGRAM | `omc < app.omg` or `omgc --native app.omg` | Executable for its declared target |
| Tile | `omc < kernel.omg` or `omgc --hxp kernel.omg` | HXP record |
| Tile | `omgc kernel.omg` | Raw SM121 instructions |
| [Discovery G9](discovery/g9/README.md) | `omgc --pair g9 a64macos --sm121-reuse < training.tsv > scorer.omg 3> checker.omg 4> images 5> edges` | Two PROGRAM strands, two SM121 images and the marginal plan |
| [Finite row function](../../train/forge/memc/README.md) | `omgc --memory --emit-om FIRST ROWS WIDTH < rows` | Exact OM-2 program for the given rows |
| RV64 source | `omc --target rv64 < service.om` or `omgc --rv64 service.om` | Linux ELF, RV64IM plus F/D for floating-point operations |

Redirect stdout to a file. For a pair, also open fd 3 and, with
`--sm121`, fd 4. Use the outputs only after successful exit. The programs
contain the specialized case data. Keep them with the input.
Diagnostics go to stderr. The build leaves
the installed bootstrap compiler alone.

## Build and try it

The [provided binaries](../../seed/out/) use `omgc` for AArch64 Linux,
`omgc-macos` for Apple Silicon and `omgc-x86_64` for x86-64 Linux.
[Compile the sample](../../README.md#compile-a-gpu-kernel-with-omgc) without a build.

Run from the repository root on Apple Silicon or AArch64 Linux. The build uses
`~/.local/bin/omc` on macOS and `seed/out/omc` on Linux. Set `OMC` to override.
The compiler embeds the SM121 row from [chips.tsv](../../seed/ng/target/chips.tsv)
and runs from any directory without a GPU or a separate Tile installation.
Both names use that row for default OMGS01 Tile input. `omc --chips PATH`
uses the chosen table and refuses a missing or invalid file. Other chip
names still need a matching table. The standalone check
`check-unified-strands` exercises the Forge R7 acceptance and rejection
cases from an empty directory.

```sh
make -f gpu/tile/omgc.mk check-unified check-rv64-front
build/omgc build/check.omg > kernel.sass
build/omgc --hxp < build/check.omg.hex > kernel.hxp
build/omgc --hex build/check.omg > kernel.sass.hex
```

The unified check runs the Tile checks, recompiles the compiler with itself,
compares all six Forge test builds against the pinned compiler and runs
the Forge M1 CPU oracle. It creates both inputs for `omg_nvfp4_gemm_fwd`.
To build just the compiler, use `make -f gpu/tile/omgc.mk`. To create other
strands, use [tilec](README.md#build--verify) with
`pack-omg --op rope_f32 --out rope.omg`. Add `--hex` for a hex strand.

## Bootstrap a standalone OM-2 compiler

```sh
make -f gpu/tile/omgc.mk bootstrap
build/omgboot < build/omgc.host.om > rebuilt.raw
cmp build/omgc.raw rebuilt.raw
```

The pinned `omc` builds the standard source composer and the initial `omgc`.
Both compilers use the [seeded Rung-5 core](../../seed/omc/omc.om). The
composer assembles it with different entry points. `omgc` accepts strands
and retains the GPU backend. `omgboot` accepts a complete OM-2 host source
on stdin and emits a native executable on stdout. Each compiler runs
independently, with no external compiler invocation.

The bootstrap target uses `omgc --pack-native` to put the full source of
`omgboot` into `build/omgboot.omg`. It compiles that strand with
`omgc --native`, runs the result on the full source of `omgc`, compares
the raw binaries before any Mac signing, then runs `build/omgc-rebuilt`.
It checks another pass through a hex strand, the self-build of `omgboot`,
GPU output parity and negative controls. The comparison establishes
reproducibility with a shared compiler core.

To repeat the native compilation manually from the repository root, run

```sh
cd build
./omgc --pack-native --hex omgboot.host.om > program.omg.hex
./omgc --native program.omg.hex > program
chmod +x program
# On Apple Silicon, also run codesign --force --sign - program
```

Packing stores the exact source bytes. Compilation checks the
[PROGRAM section](../../docs/spec/OMGS01.md#15-native-program-source)
and parses a single unit containing `fn main`. Start the file with `om2`
and a line feed for AArch64 Linux. For Apple Silicon or x86-64 Linux, put
`target a64macos` or `target x86linux` on its own line before `om2`.
The compiler itself uses the exact line `om2 stack256 oom` in place of
`om2`. The bootstrap check also packs and recompiles this source.
`omgc` accepts a filename or stdin for either mode. `--hex` selects hex
output when packing. Native compilation returns the core's diagnostics and
exit codes on source errors. Neither mode launches the compiled program.

## Linux AArch64 executable pages

The [native backend](omgc_wx.om) provides two OM-2 program words.
`wxseal h bytes` checks a private anonymous 4 KiB RW handle, drops
write permission, validates the fixed ADD and RET leaf with zero padding,
then enables RX. It returns long zero. `wxcall h x y z` invokes the
sealed entry with three unsigned 64-bit arguments and returns X0.
The current leaf adds x and y modulo 2^64. Other targets reject these
words. Invalid handle state, wrong bytes or a failed protection change
trap with exit 103. These operations confer no signing authority.

On the first eligible allocation the compiler checks the whole unit for
either spelling, including code that appears later. If both are absent
it emits the ordinary mapping sequence. A mention in a comment or string
can retain the generation checks. Inputs over 1 GiB always retain them.
The compiler refuses either operation if it previously omitted a tag.
`check-unified` compares both Linux training programs that use private
mappings with the pinned compiler, through direct and PROGRAM input.

See [SI2](../../aienux/si2/README.md) for the authenticated consumer,
the Linux guest test and limitations. The ordinary `omc-core` build and
the installed compiler do not acquire these operations.

## RV64 programs

These modes read assembled source, a binary PROGRAM or its hex encoding
from a file or stdin. To package a service, prepend `target rv64` and
`om2`, each on its own line, then use `--pack-native`. Its target
identifies the processor. The launch environment is chosen at emission.
The same source and strand give identical output within each mode.
Build with `make -f gpu/tile/omgc.mk`. The
[offline Aienux service](../../aienux/gsp/l554/README.md) exercises all
four modes.

* `--rv64` emits a static Linux ELF with a single read-execute segment.
  It uses standard input, standard output and exit only. Integer programs
  use RV64IM. Scalar floating-point instructions require the F/D extensions.
  The [RV64 backend](../../seed/rv64/README.md) describes the supported IR.
* `--rv64-virt` emits a freestanding ELF for QEMU's RISC-V virt machine,
  one CPU, 128 MiB RAM and no BIOS. This image boots at the RAM base.
* `--rv64-virt-uart` uses the same virtual board and reads requests from
  its UART. The loader supplies only the byte limit. Use
  [the two-way test](../../aienux/gsp/l554/README.md#two-way-serial-session)
  to exercise the service with a peer that waits for each reply.
* `--rv64-rtl program.om [input.bin]` emits a byte-oriented `$readmemh`
  image with optional input for Omega Immortal's 2 MiB testbench.

### Supported subset

Start with scalar source and a parameterless `main`. Linux accepts scalar
OSC1IR v1 and the v7 subset with floats and bitcasts. The virt, UART and
RTL paths use the integer profile and refuse floating-point source.
Linux source also accepts fixed `f32` and `f64` globals and scalar `fma`.
The compiler lowers `fma` to a single FMADD.S or FMADD.D with round-to-nearest,
ties-to-even. The private instruction stays inside the source compiler.
Public binary IR, explicit `ir`, `--emit-ir` and `--sem-id` refuse it.
An `om2` line enables lowercase hexadecimal scalar literals in Linux
source. The packed PROGRAM header keeps the scalar keyword set so that
existing programs can still use identifiers such as `field`.

Use LF or CRLF and a space or tab between tokens. The added operations
cover fixed `global` arrays of `uchar` and `ulong`, `get`, `put`, byte
`read 0` and `write 1`, `text` literals, `len`, and fixed `new ulong N 0`
local arrays passed to `view ulong N` or `edit ulong N` parameters.
Declare storage before use. Names beginning
with `ogv` belong to the compiler. Source is limited to 1 MiB. There are
64 descriptors, a 32 KiB aligned arena and 128 private functions including
up to 31 internal helpers. Decoded literals share a 4 KiB limit and
cannot be written or used as input buffers. The private linker checks
up to 256 virtual registers per function. The ledger's host build remains the source type
check. This restricted front end is intended for reviewed Omega units.

The `omgc-core` composition mode wraps the shared expression parser so
nested calls save and restore the enclosing call's six argument registers.
Otherwise the last `word` in `dispatch word 0 word 8 word 16 word 24`
overwrites the first argument with 24. This composition mode also enlarges
the private function tables. The public OSC1IR reader keeps its original
32-function limit.

The [front end](omgc_rv64_front.om) emits typed internal calls with
trapping bodies. The [linker](omgc_rv64.om) uses the existing OSC1IR
validator, then emits the RV64 implementations and re-emits the validated
callers. It resolves calls after the final layout, including calls to array
helpers. Globals occupy the low end of the arena. Each active call reserves
its own local arrays from the high end and releases them on return. Each
`new` clears its array. A reference identifies the array and its offset so
a nested call can still access a caller's array. Exhausting the arena
traps with status 103 before any live storage is overwritten. Before writing an
image, the linker checks reference origins, shapes, edit rights and aliasing
against the decoded calls. It rejects scalar arguments in array positions,
reference arithmetic and writes through read-only views. Invalid accesses trap
with status 103. These build modes contain no vendor firmware or GPU loader.

## GPU input and output

Binary and ASCII hex are detected by content. A tile kernel or model bundle
must contain exactly one raw Tile IR section. The compiler verifies the
container, then compares the section with the complete canonical recipe for
the operation. The [SM121 backend](emit_sm121.om) regenerates its schedule
from that recipe. A different graph carrying the same operation ID is
rejected. Other sections are covered by the container checks but do not
participate in code generation. A weight file alone has no kernel to compile.

`--hxp` selects the HXP1 manifest with instruction indices and hashes.
`--hex` encodes either output as hex. There is no GPU launch step.
Do not use the input path as the shell redirection destination.

| Exit | Meaning |
| --- | --- |
| 0 | Success |
| 2 | Invalid arguments |
| 11 | Input or output failure |
| 61 | Invalid strand, ambiguous kernel or noncanonical recipe |
| 72 | Unsupported operation or SM121 backend refusal |
| 73 | Invalid embedded chip description |

## Host checks

`make -f gpu/tile/omgc.mk check` exercises the Tile operation catalog,
rejects altered graphs even after their checksums are recomputed, and
checks wrong kinds, duplicate sections, wrong codecs and digest corruption.
It checks fixed SASS digests for the sample and operations 25 through 30,
and compares both forms of the sample HXP1 manifest to unified `omc`.
These checks cover host compilation.
Physical GPU execution and numerical checks are `NOT_RUN` by this target.

## Omega Model Compiler

The `--model` mode specializes a supported model to a native AArch64 Linux
program. Its input is a checkpoint plus a trusted runtime source assembled
by the Makefile. Its intermediate representation is an OMGS01 PROGRAM
with a generated OM-2 translation unit. The executable needs neither
`omgc` nor an external interpreter. The Qwen executable still uses the
NVIDIA kernel driver on GB10.

| Profile | Input | Executable |
| --- | --- | --- |
| `ollm` | Omega LLM CK01, byte vocabulary 256, context and width 16, 2 heads, FFN 32, batch 1, 1 to 8 blocks | CPU, embedded F64 parameters, greedy byte sampling |
| `q36` | Qwen3.6-35B-A3B FP8, native split checkpoint | GB10, FP8 layer weights and the full BF16 output head |
| `q36-w4` | Same FP8 files | GB10, W4 packing at load time |

### Build and inspect

Run in the repository root. Set `Q36_DIR` to the native checkpoint directory.
The path must fit in 249 bytes. The example commands through `--check`
are host-only. Run the compiled programs on AArch64 Linux.

```sh
make -f gpu/tile/omgc.mk model-q36
build/omgc --model format
build/omgc --model inspect q36-w4 "$Q36_DIR"
build/omgc --model graph q36-w4 "$Q36_DIR"
build/omgc --model plan q36-w4 "$Q36_DIR"
build/omgc --model build q36-w4 "$Q36_DIR" build/q36-runtime.om > build/qwen.tmp &&
  chmod 755 build/qwen.tmp && mv build/qwen.tmp build/qwen
build/qwen "$Q36_DIR" --check
build/qwen --image > build/qwen.sass
```

Replace `build` after `--model` with `source` or `strand` to inspect generated
OM-2 or save the binary strand. Compile the latter with `omgc --native`.
Treat backend files and program strands as source code. The backend marker
checks the profile family. It does not authenticate supplied source.

The Qwen layout check covers the config, sizes and complete headers of
`outside.safetensors` and `layers-0.safetensors` through
`layers-39.safetensors`. It intentionally allows payload changes within this
layout. Verify the weight bytes separately against a trusted manifest.
The native tokenizer authenticates `tokenizer.json`. No weights are copied
into the Qwen executable. The native split layout and its exact config
serialization are required. Generic Hugging Face shards are unsupported.

The compiler uses the GDN and full attention block order to assign state
indices and unroll prefill and decode. It computes slab and scale offsets.
The production Q36 Tile registry supplies 65 precompiled SM121 images.
The host build compares image and graph manifests with the pinned fixtures.
The executable checks the combined image digest before opening the GPU.
The native decoder provides the numerical kernels, cache, router, loaders
and driver calls. The model mode does not synthesize new kernels from
arbitrary model graphs.

### Run inside a GB10 window

```sh
build/qwen "$Q36_DIR" 64
build/qwen "$Q36_DIR" 24 'What is the capital of France?'
```

Omitting the prompt selects the native runner's 17-token benchmark.
A supplied prompt uses the service chat template, which includes additional
newlines. For parity use the default prompt on both sides and pass
`64 w4` after the weight directory to the native `q36-decode`.
One process handles one turn with 1 to 512 prompt tokens and 1 to 64
generated tokens. The default generation count is 24. Token IDs include
the whole fixed-length run. Display text stops at the first turn or text
terminator. Both profiles score every vocabulary row in BF16 before partition
selection and BF16 rescoring. The standard CLI checks the first decision
against a second full BF16 projection with a different kernel. A mismatch
stops generation. W4 layer packing does not change final-head precision.

### CPU example and regression tests

```sh
make -f gpu/tile/omgc.mk model-ollm
build/omgc --model build ollm "$CK" build/ollm-runtime.om > build/tiny.tmp &&
  chmod 755 build/tiny.tmp && mv build/tiny.tmp build/tiny
build/tiny Omega 64 > build/sample.bin
make -f gpu/tile/omgc.mk check-model
make -f gpu/tile/omgc.mk check-model-q36 Q36_DIR="$Q36_DIR"
```

Both check targets run on AArch64 Linux without opening the GPU.
The first initializes one and three block fixtures and checks the generated
bytes against the original Omega LLM sampler. These fixtures exercise the
inference path and have no trained language ability. The second checks both
Qwen profiles, graph counts, native strand replay and backend rejection.

The compiler and first-party model backend code use the [MIT License](../../LICENSE).
Keep the copyright and license text with redistributed copies. See the
[component notices](../../NOTICE) for separately licensed material. Checkpoint
terms are separate.
