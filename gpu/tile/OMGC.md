# Compile OMGS01 to SM121 SASS with omgc

`omgc` is a standalone OM-2 program. It compiles one [OMGS01](../../docs/spec/OMGS01.md)
strand from a file or standard input. The default output is raw Blackwell SM121
machine code. Redirect stdout to a file. Diagnostics go to stderr.

## Build and try it

Run from the repository root on Apple Silicon or AArch64 Linux. The build uses
`~/.local/bin/omc` on macOS and `seed/out/omc` on Linux. Set `OMC` to override.
The compiler embeds the SM121 row from [chips.tsv](../../seed/ng/target/chips.tsv)
and runs from any directory without a GPU or a separate Tile installation.

```sh
make -f gpu/tile/omgc.mk check
build/omgc build/check.omg > kernel.sass
build/omgc --hxp < build/check.omg.hex > kernel.hxp
build/omgc --hex build/check.omg > kernel.sass.hex
```

The check target creates both example inputs for `omg_nvfp4_gemm_fwd`.
To build just the compiler, use `make -f gpu/tile/omgc.mk`. To create other
strands, use [tilec](README.md#build--verify) with
`pack-omg --op rope_f32 --out rope.omg`. Add `--hex` for a hex strand.

## Input and output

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
and compares both forms of the sample HXP1 manifest to unified `omc`. These checks cover host compilation.
Physical GPU execution and numerical checks are `NOT_RUN` by this target.
