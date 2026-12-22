<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega enwik9 experiment

See the separate [OMAC m10 experiment](omkc/README.md) for the article-aware Re-Pair codec and its per-byte report.

This is a local research candidate for the [Hutter Prize](http://prize.hutter1.net/).
It uses the same executable in both directions. There is no external dictionary,
accelerator, network input, runtime dependency or temporary file. An encoder reads
uncompressed bytes on standard input. The decoder reads an archive and takes the
one-character argument `d`. Check exit status before using output. Decoding can
fail after emitting earlier verified frames.

See [measurements, controls and limitations](MEASUREMENTS.md).
See also the [Wikipedia transform and predictive mixer experiment](WIKI.md).

## Reproduce

Use [OMGC native mode](../../gpu/tile/OMGC.md) to pack a CPU program strand
and compile it to a static x86-64 Linux ELF. The seeded compiler bootstraps
OMGC. Neither compiler is a runtime input. On an x86-64 Linux host, start in
the repository root with the existing seeded compiler.

```sh
make -f gpu/tile/omgc.mk OUT_DIR=build/hutter-replay \
  OMC=seed/out/omc-x86_64 HOST_HEADER="printf 'target x86linux\\n'" omgc
```

On Apple Silicon and AArch64 Linux, the makefile chooses the bootstrap
target for the host. Run `make -f gpu/tile/omgc.mk OUT_DIR=build/hutter-replay omgc`.
All three hosts can generate the Linux x86-64 codec.
Only the data archive is needed from the [corpus page](https://mattmahoney.net/dc/textdata.html).
The following commands assume a fresh working directory under build with space
for the input, archive and reconstructed copy.

```sh
cd build/hutter-replay
curl -fLSs https://mattmahoney.net/dc/enwik9.zip -o enwik9.zip
unzip -p enwik9.zip enwik9 >enwik9
echo '159b85351e5f76e60cbe32e04c677847a9ecba3adc79addab6f4c6c7aa3744bc  enwik9' | sha256sum -c -
(echo 'target x86linux'; cat ../../bench/hutter/hutter.om) >x.om
./omgc --pack-native x.om >x.omg
./omgc --native x.omg >codec && chmod +x codec
/usr/bin/time -v ./codec <enwik9 >archive9.bhm
/usr/bin/time -v ./codec d <archive9.bhm >data9
cmp enwik9 data9 && sha256sum enwik9 data9 archive9.bhm codec
wc -c archive9.bhm codec
```

The Linux commands are replay instructions. See the measurements for actual hosts
and run boundaries. On Apple Silicon use the following native build and BSD
`/usr/bin/time -l`. The local target line is the only difference to the unit.

```sh
(echo 'target a64macos'; cat ../../bench/hutter/hutter.om) >hm.om
./omgc --pack-native hm.om >hm.omg
./omgc --native hm.omg >hm && chmod +x hm && codesign -fs - hm
```

For bounded runs split enwik9 at multiples of 100,000,000 bytes and concatenate
the resulting archives in order. The codec itself handles these boundaries.
No split utility, manifest, shell wrapper or external state is needed to decode
the concatenated stream. Compare the entire result, including length, to the
original. An archive missing a whole final member can be a valid shorter stream.
The format has no authentication and CRC-32 is only an accidental error check.

## Starting point

The [ERC1 source](../../gpu/nvidia/coder/erc.om) and [format](../../gpu/nvidia/coder/FORMAT.md)
came from CUDApp. The archived code at `ecff8cc35075e68ec36c622f9d9796dfdda484ec`
has the same SHA-256 as this checkout's unit,
`891909e444681a3f104224cb998ab1d1be36228eb4c42bb021f879267c6bae08`.
CUDApp commit `eedb8958eaccdd4134c409f470344ea5051d2e30` contains
`evidence/FLASH-NEXT-EXPERT-CODER-OM-20261118/`. See `real.log`,
`real/matrices.tsv`, `real/summary.txt` and `tests/coder/real.sh`.
The log records 36 byte-identical decodes for Qwen3.8 Flash Next FP8
(experts 7 and 311, six layers, three projections). Their total was
58,982,400 bytes raw and 48,746,195 coded, saving 17.35%. The checkpoint
shards were evicted. This is historical sample evidence.

The earlier FX1 implementation at omega-mv `d58717f7f:tools/wpt_fxcodec.c`
Huffman-coded E4M3 exponents and stored the other four bits literally.
See `0bdd93120:docs/speed/WORK_PER_TOKEN.md` section 4. It reports no
mismatches for 400 Qwen3.8-27B FP8 tensors, 24,326,963,200 to
20,812,011,944 bytes, saving 14.45%. The half-sized nibble plane alone
omits exponents, offsets and tables. The old raw TSV was unavailable.
Neither historical experiment establishes 50% lossless savings.
No historical C program is used here.

OMGC's separate `q36-w4` model profile packs FP8 weights as W4 on load.
That quantization does not demonstrate recovery of the original weight bytes.

## How hutter.om works

ERC1 codes rows against one fixed 256-byte alphabet distribution. This version
retains the byte-oriented rANS push and pop, 14-bit frequency scale, state
floor 2^23, little-endian state, final-state check and reflected CRC-32.
It replaces matrix layout, random row access and the static probability table.

1. Predict the next byte from a hashed eight-byte history and a fingerprint.
   A binary model adapts the probability of a hit by consecutive hit count.
2. On a miss, try contexts of 5, 3, 2 and 1 preceding bytes. Longer histories
   use hashed buckets. Each holds up to 7, 15, 32 or 128 recently used symbols,
   respectively. A hit moves the symbol to the front. Halve counts with rounding
   up when the pre-update count sum reaches 254. A missed context learns the
   eventual byte, evicting its least recently used entry when full.
3. Estimate escape probability separately by context order, distinct symbols
   and total counts. A seen byte of count c has weight 4c minus 2. Exclude
   symbols already ruled out by a longer context, and reserve enough integer
   slots for each remaining weight. Use a uniform byte as the final fallback.
4. Generate intervals in forward context order, then push them in reverse
   using ERC1's recurrence. The decoder predicts in forward order, chooses the
   interval containing the low 14 bits and immediately pops it. Model updates
   depend only on decoded history. Hash collisions can cost space.
5. Each frame has a 12-byte header of three little-endian u32 fields for raw
   bytes, coded bytes including state, and raw CRC-32. Frames hold up to 100,000
   bytes. A zero-length header stores member frame count and marker OX21.
   Reset all models every 1,000 frames. Up to ten members are supported.
   A short frame or member ends the stream. Empty input has a terminator.

## Second experiment

[mix.om](mix.om) is an independent, slower bitwise variant. Build and use it
like hutter.om, substituting its name and keeping the archives separate.
It uses the same ERC1 state and frame checks with eight binary intervals per
byte. It has a different terminator and no member resets. Its archives must
be decoded individually.

The mixer indexes twelve nibble trees by consecutive bytes, sparse histories,
case-folded ASCII words, and byte classes. It adds a match from a circular
history. Integer tables approximate log odds and a logistic probability.
Separate weights by previous byte, bit position and active match adapt after
each observed bit. No weights or vocabulary come from outside the stream.
Only samples were tested. That result cannot be extrapolated to enwik9.

## Proof scope

[inverse.evp](inverse.evp) proves the conditional arithmetic identity for
a single rANS pop. It assumes the quotient-remainder relation and correct
recovery of the quotient and remainder from the encoded state. It does not
establish the interval search, normalization, machine arithmetic, model
synchronization, stream integrity or compiler correctness. Empirical round
trips exercise those paths. With omega-evidentia at
`69181258a07e7c653faab8c334f6f02946bd114d`, from a fresh replay directory:

```sh
ev=../../../omega-evidentia
bin=$ev/build/macos
"$bin/evidentia_store" author "$ev/specs/native/induction.evp" types.omev2
"$bin/evidentia_store" author "$ev/specs/native/arithmetic.evp" arith.omev2 types.omev2
"$bin/evidentia_store" author ../../bench/hutter/inverse.evp recover.omev2 arith.omev2
"$bin/evidentia_kernel_v2" --verify-v2 recover.omev2 --no-axioms --require-root 4d44b456ba7c0046c258c229157830c0785fbe10fe547344b21df2fd05e33550
```

## Terms and credit

See [LICENSE](../../LICENSE) and [NOTICE](../../NOTICE) for Apache-2.0 WITH
LLVM-exception. Codex adapted ERC1, wrote the benchmark, and ran the tests
under Drake Stapleton's direction. No claim of eligibility or acceptance is made.
