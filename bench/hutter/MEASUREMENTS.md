<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# enwik9 measurements, 20 December 2026

The full-corpus codec is [hutter.om](hutter.om), source commit
`3c38976475d5314f5565645238de9c4047bc6712`. Its archive occupies
**247,632,342 bytes**. All 1,000,000,000 reconstructed bytes compared equal.
The measured archive uses 1.981059 bits per input byte, saving 75.24%.
This falls well short of a prize result.

## What counts

The [main page](http://prize.hutter1.net/) lists L = 100,424,672 bytes and
a €5,000 minimum claim against the €500,000 fund. At least 1% improvement
allows at most floor(99 L / 100) = **99,420,425 bytes**. The stale approximate
116 MB heading on the [detailed rules](http://prize.hutter1.net/hrules.htm)
is superseded by the exact main-page record for this comparison.

| Accounting under the separate archive relaxation | Bytes |
|---|---:|
| Archive with all states, frame headers, CRCs and member terminators | 247,632,342 |
| Compressor, static x86-64 Linux ELF | 19,229 |
| Identical decoder, counted once more under the equal-program exception | 19,229 |
| Subtotal | 247,670,800 |
| Required decoder argument `d` | 1 |
| Combined S under this reading | **247,670,801** |
| Excess over the 1% cutoff | **148,250,376** |

This counts the literal option, excluding the shell separator. The candidate
is an executable plus archive with source documented separately. No source ZIP
discount, self-extraction or external model is assumed. The normal route counts
a compressor and a self-extracting archive. The separate-file route counts a
compressor, twice a distinct decoder and an archive, with the reduced multiplier
for identical programs. Required execution or compilation options count.

The main page says about 50 hours on a single core. The active detailed rule
specifies less than 70,000 / T hours **per program** for Geekbench 5 score T,
at most 10 GB RAM, 100 GB temporary disk and no GPU. Its historical 100-hour
single-core text is an HTML comment. The [FAQ](http://prize.hutter1.net/hfaq.htm#cpucore)
also contains older figures. Use a single CPU thread and the tighter resource
interpretation. Programs must run on x86 Windows or Linux, 32 or 64 bit,
without extra installations or auxiliary data. Entrants must make source,
algorithm, instructions and relevant files available under an OSI license.
The [license FAQ](http://prize.hutter1.net/hfaq.htm#license) mentions Apache.
The repository also includes the LLVM exception. The source ZIP alternative
explicitly names C++, Python and assembler, with other languages discretionary.
Acceptance of this toolchain, licensing details and AI assistance is unconfirmed.
No native x86 hardware qualification, Geekbench 5 score or organizer ruling.
No publication, submission or contact.

## Files and verification

The [corpus page](https://mattmahoney.net/dc/textdata.html) lists MD5
`e206c3450ac99950df65bf70ef61a12d` and SHA-1
`2996e86fb978f93cca8f566cc56998923e7fe581`. Both matched. The ZIP had one
member, enwik9. Downloaded the data only. SHA-256 values follow.

| File | SHA-256 |
|---|---|
| enwik9 and data9 | `159b85351e5f76e60cbe32e04c677847a9ecba3adc79addab6f4c6c7aa3744bc` |
| archive9.bhm | `ae13fc7dfc0cde6ebe667141b6c86e988481cf59e80b6cc2bb12b4a77c937f61` |
| hutter.om without target | `b9b5ba653cc2ad650a7e7ae42d69c5d4fba4b28e1f2d396790986dffa92a1a94` |
| x86linux source | `23d27bf060dbecb2699177f0ddb5608a05133c2c25faa37b55d322d37f019bed` |
| x86linux OMGS01 strand | `a065373b352560d1cf6a3c0a155ecb3b8147d26cb5352554b04d036c2df87365` |
| x86linux executable | `ecbcbdd671d846998b6d1abe0077fa2ed68721c292a6234e7da908f252f35d12` |
| a64macos OMGS01 strand | `20c5d6aebda3cf46a520bbbb53c096972407f763a1a9066e6cd4462c57e5c3f0` |
| a64macos executable before local signing | `9b52fb763cb48fb9cfb509207cf0d7f3ec4a818b9495163eb9ed056eb0fbfc27` |
| a64macos signed as hm | `996eb763308a065f948cd6f7ff4ceae6183806e57464ad4cdfd876ea7dfc0ecd` |
| score.om | `87b9cd0d367a156ba109ebd96873980df25bef0e26ab9537eb00c85e35d6f2de` |

## Compiler chain

From the isolated worktree at base `6984253cbcd79ae9135530a2afabc4af68a03db6`,
ran `make -f gpu/tile/omgc.mk OUT_DIR=build/hutter/native omgc`. Used
`native/omgc --pack-native hx.om >native/hx.omg` then
`native/omgc --native native/hx.omg >native/result/hx` in build/hutter.
The executable bytes matched the original direct omc build by cmp. The Mac
build matched both before and after ad hoc signing with the same basename.
The pinned Linux compiler and Omega MCP returned the same ELF SHA-256.
These compilers share the seeded backend, so this checks parity across paths.
An independent implementation of the codec was not tested.

| Bootstrap or compiler | SHA-256 |
|---|---|
| Linux AArch64 omc, Harness PIN 83b1deb9 | `7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7` |
| Apple Silicon omc | `6bd89bf668eedaaa854965cb4dbae398a7cea462f089da1397a1675fab6b7cf4` |
| Linux x86-64 omc | `8c1be04509e56faf54863b5a6c2f2663c5ad8dfce3b0b91f9682349a877a30f8` |
| Composed omgc.om | `78cacfde469a1add5ec7afbb37cfe65e5dab6e51ce85d0286e956c50dc3fb5d3` |
| Mac OMGC | `fad383bbca9762b9db19dad20469f00cc628c005096de65f0ec3f07ed82fa07f` |
| Linux AArch64 OMGC | `37da72f47a17195e531327846e47d49a7df9a42036910c949c967736ad96dc3d` |
| Linux x86-64 OMGC | `5d27dd37129155c59d449cc2a76e2e9a4a8ff900487957d5deee12e851d37a72` |

The Linux hosts reused the composed source from the Mac make step. Under
QEMU the existing x86 omc compiled that unit prefixed with `target x86linux`.
The x86 OMGC then packed and compiled the x86 source. Both strand and ELF
matched the Mac outputs. Linux AArch64 OMGC also reproduced the ELF from the
strand. The native x86 make invocation in the README is a replay recipe.

## Baseline and controls

The unmodified ERC1 program, prefixed with `target a64macos`, ran as
`./base encode enwik9 0 100000 10000 full.erc` then
`./base decode full.erc base.out`. Both exited 0. Full cmp and SHA-256
matched. Archive 645,925,581 bytes, stream 645,325,029, matrix CRC f39e3afb,
archive SHA-256 `a53ac25a9c5d804527d1546d4158e7f3cfb275ae57c24184b1456d7d3a7d50ae`.
Mac encode took 16.16 s and 703,758,336 peak RSS bytes. Decode took 13.73 s
and 563,757,056 peak RSS bytes. OMGC reproduced the baseline executable.

The first adaptive version used 17,557,762 bytes on the first 50,000,000
bytes. Recency and learned escape models with a history tag reached 15,282,743.
Excluding already rejected bytes reached 13,888,393. A development build
trapped with exit 104 at its first 100-million-byte reset. Explicit bounds
on the two large clearing loops fixed it. No failed run was counted.

- Empty input, 99,999, 100,000 and 100,001 byte cases, random data,
  500,000 zero bytes and repeated encoding of the first million bytes passed.
- A 5,000-byte archive prefix exited 7. Changing the first CRC byte to zero
  exited 10 with zero output. Appending a byte after a short member exited 13.
  Missing archive exited 5. Unsupported option exited 2.
- OMGC rejected a 500-byte strand prefix with exit 61 and zero output.
  Strict Omega Inspector scans were CLEAN. The scorer refused a malformed
  time field with exit 9.
- Mac and Linux Evidentia kernels independently replayed the conditional
  proof with 39 declarations, axiom mask 0, no declared axioms and root
  `4d44b456ba7c0046c258c229157830c0785fbe10fe547344b21df2fd05e33550`.
  The proof bytes hashed to `ccab95b8afb1d655261a5d28e54d341376821d5519b19bb8f9db57f783dd0d63`.
  Replacing the conclusion's x with q was rejected by both kernels, exit 76.

## Run protocol

Each codec process ran one thread with ordinary OS scheduling. No affinity
or exclusive host reservation. No GPU, temporary codec files or network
reads during compression or decompression. Standard input, standard output,
test copies, timing logs and build products were outside the codec's temporary
storage. These were shared machines. Wall times sum individual processes
and exclude compilation, transfers, splitting, concatenation, hashing and
comparison. Peaks are maxima across processes. Resource figures are observed,
not upper bounds. Other local checks overlapped some timed processes.

On the Mac (Apple M2, 8 GiB, macOS 26.6.2) split the original with
`split -b 100000000 -a 1 enwik9 src.`. Combine adjacent pairs in order,
as in the following first pair. Repeat for cd, ef, gh, ij. Run sequentially.

```sh
cat src.a src.b >in.ab
/usr/bin/time -l native/result/hm <in.ab >native/arc.ab 2>native/enc.ab
/usr/bin/time -l native/result/hm d <native/arc.ab >native/out.ab 2>native/dec.ab
cmp in.ab native/out.ab
cat native/arc.?? >native/archive9.bhm
cat native/out.?? >native/data9
cmp enwik9 native/data9
shasum -a 256 native/data9 native/archive9.bhm
```

Concatenate only after all five pairs pass. Compared each pair and the
assembled files byte for byte. The codec resets its model within each pair.
The measured runs did not exercise all ten members in a single process.
A separate 1,000,000,000-byte zero input exercised all ten members in one
process per direction, produced 500,240 bytes and round-tripped exactly.
A complete concatenation may lose an entire member without a CRC error,
so preserve the expected size and SHA-256 alongside any test output.

| Apple Silicon build | Encode s | Decode s | Encode peak bytes | Decode peak bytes |
|---|---:|---:|---:|---:|
| [OMGC](mac-omgc.tsv) | 150.66 | 131.05 | 142,196,736 | 141,590,528 |
| [Initial direct omc](mac.tsv) | 153.83 | 141.74 | 142,196,736 | 141,606,912 |

Both builds are byte-identical. The timing differences are run variation.

The [scorer](score.om) takes a header with executable size, row count and
RSS unit multiplier (1 for bytes or 1024 for KiB). Each row records archive
bytes, encode time, encode RSS, decode time and decode RSS. Durations are
minute, second and centisecond digits with punctuation removed. Build like the
codec via OMGC and feed the table on stdin. Output lines are archive, subtotal,
combined, cutoff, excess, encode centiseconds, encode peak bytes, decode
centiseconds, decode peak bytes, millionths of a bit per byte, savings in
hundredths of a percent for enwik9, ERC1 weights and FX1 weights.
The sample table uses only lines 1 and 6 through 9. Score and enwik9
ratio lines are inapplicable to samples.

## Bitwise challenger

Each row below is the first 10,000,000 bytes of a different 100,000,000-byte
member, with fresh models for every sample. The first sample was used for
development. All twenty decodes compared equal. No scaling to a full archive.
Use `head -c 10000000 src.a >native/s.a` and the same two commands per
sample as above for each OMGC-built executable, hm and mix.

| Start in enwik9, bytes | hutter.om bytes | mix.om bytes |
|---:|---:|---:|
| 0 | 2,819,198 | 2,218,226 |
| 100,000,000 | 2,773,609 | 2,177,280 |
| 200,000,000 | 2,783,865 | 2,183,229 |
| 300,000,000 | 2,794,551 | 2,195,429 |
| 400,000,000 | 2,679,236 | 2,086,629 |
| 500,000,000 | 1,321,670 | 728,048 |
| 600,000,000 | 2,722,726 | 2,130,202 |
| 700,000,000 | 2,717,049 | 2,130,576 |
| 800,000,000 | 2,397,316 | 1,829,636 |
| 900,000,000 | 2,372,232 | 1,820,880 |
| Sum of independent sample files | 25,381,452 | 19,500,135 |

The [mix sample measurements](mix-samples.tsv) total 87.52 s encode,
82.54 s decode, with 300,580,864 and 297,369,600 peak RSS bytes respectively.
An expanded 20-context mixer won on the first million bytes but lost at
ten million (2,288,094 bytes versus 2,218,226). Retained the 12-context
version. Its 15,453-byte x86 ELF round-tripped the first million bytes
under QEMU with the same 241,451 archive bytes as on Mac. A truncated
stream exited 7. The Mac build also rejected a damaged CRC with exit 10.

| File or concatenation in sample order | SHA-256 |
|---|---|
| mix.om | `c1a9ca7316e736bb5d0176f3dd683adee3ca69832478226b9cfb29c013dab926` |
| mix x86 ELF | `9ce920db5b6695dfc5a50f5f88ad08b48c67d69864ee466f067560ff2c65345d` |
| mix signed Mac | `9af299a3b1ab14c4d62c1610300c190340e734cf6c8a6ceacbb02cfbe5893d62` |
| Raw samples | `d0e20332a950aa4482e382b930623eaf211675b0f252099b2589f9b6e23cc533` |
| Byte-context sample archives | `6e9fed038a41c70332073b833e1448c43a16fd3725babb528e4bd9e591185a42` |
| Mixed sample archives | `0f4c110ef0a8db03cf7e6e6137f5058039c66682e8e36e01a5d4ea5627a0ceda` |

## Linux x86-64, emulated

The existing QEMU user emulator 8.2.2 ran the static x86-64 ELF on a
DGX Spark CPU (Ubuntu 24.04.5 LTS, Linux AArch64). Its [ten rows](x86.tsv)
are in enwik9 order. Each input was 100,000,000 bytes. The first four
members used the initial omc build and the final six used OMGC's output
directly. Both files passed cmp against each other and their hashes matched
before and after timing. Reproduce with the identical OMGC binary for all
ten. For example, for the fifth member run the following commands.

```sh
/usr/bin/time -v qemu-x86_64 ./native/hx <src.e >arc.e 2>xe.e
/usr/bin/time -v qemu-x86_64 ./native/hx d <arc.e >dx.e 2>xd.e
cmp src.e dx.e
```

All twenty exits were zero. All ten individual comparisons passed. The
first output was named dx. After the last run, `cat dx dx.[b-j] >data9`
and `cat src.? | cmp - data9` passed. The 1,000,000,000-byte reconstruction
and the 247,632,342-byte concatenation from `cat arc.? >archive9.bhm`
had the same SHA-256 digests as on Apple Silicon.

| Process under QEMU | Total wall s | Maximum RSS bytes including emulator |
|---|---:|---:|
| Encode | 565.22 | 149,295,104 |
| Decode | 538.74 | 148,803,584 |

Native x86 execution and contest-machine resource checks are NOT_RUN.
Neither a normalized contest time nor a prize claim follows from these tests.
The complete x86 archive also passed a streamed byte comparison with the
Mac OMGC archive.
