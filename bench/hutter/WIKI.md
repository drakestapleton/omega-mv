<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Wikipedia structure and online prediction in Omega

This experiment starts with [mix.om](mix.om) from a798f8c44. The [previous results](MEASUREMENTS.md) include the full enwik9 result for the older byte model and the Qwen weight evidence. This experiment uses the same ten independent 10,000,000-byte samples as the earlier bit mixer. The first sample was used in development.

## What changed

[wiki.om](wiki.om) retains the ERC1-derived reverse rANS encoder and forward decoder. The new model predicts each bit with two jointly trained logistic weight vectors. One depends on the previous byte, bit position and presence of a matching continuation. The other shares learning across bytes with the same deepest observed byte context, current bit prefix and match flag. Each gets 15 log odds estimates and a match signal. The added contexts include the current word prefix with the word two positions back, character classes with a two-byte suffix, and the last opening markup delimiter with a three-byte suffix. The delimiter feature resets on closing delimiters and line breaks. It does not parse nested syntax.

The exponential and sigmoid functions come from [Forge's MoE router](../../train/forge/moe/router.om) at 6984253cb. They generate a 1,281-entry quantized activation table at startup. Both directions update integer weights from the observed prediction error. They start with a bias toward consecutive byte contexts and matching continuations. The larger fixed-point scale retains small training updates that previously rounded away. A preliminary lower-precision dual mixer without the transform took 2,270,180 bytes on the first 10 MB. It passed the round trip but lost to mix.om. The final test changes several parameters together. This comparison cannot assign all gains to any one change.

There is no pretrained transformer, external dictionary, downloaded model, GPU inference or AVX2-specific kernel. The reuse of Forge is limited to its activation code. This is an online text predictor.

## Three reversible layouts

Change the single compile-time constant `METHOD` before packing. The decoder reads the method from each member.

* 0 feeds the original bytes to the learned mixer.
* 1 splits at literal `<page>` and then the first `<text` within each part. It places the headers together and the remaining bodies together. Closing XML stays with the body. An unmatched fragment remains a body.
* 2 also groups bodies by a 12-bit SimHash of case-folded English word features. It upweights words between square brackets. This is a lexical proxy for topic similarity. It cannot infer that different words are synonyms. The groups are stable within each bucket. There is no presumption of similarity between neighboring buckets.

Every member starts with five little-endian 32-bit fields. These contain magic 827802455, original length, original CRC-32, segment count and method. The transformed lane starts with two arrays of 24-bit lengths in original order for headers and bodies. Method 2 adds one 16-bit original index per body in emission order. The index list must be a permutation. Method 0 has no descriptors. A member has at most 65,536 segments. Excess pages stay in the final segment. The format preserves arbitrary bytes including partial XML and invalid UTF-8. Descriptor bytes are entropy coded and counted. The model resets every 10,000,000 original bytes. Frames contain up to 100,000 transformed bytes and include a length, compressed size, CRC and rANS final state.

The decoder validates the transformed frames and original CRC before emitting each member. CRCs do not authenticate the stream. Removing a whole trailing member can yield a valid shorter stream. Always check the full output length and compare bytes. The earlier Evidentia result only covers a conditional rANS inverse identity. The new code has empirical round-trip tests and no end-to-end formal proof.

## Rebuild and replay

Use the [OMGC build instructions](README.md#reproduce) with a fresh output directory. From that directory, with the repo two levels above, use these Linux commands. The sample starting at zero is shown.

```sh
(echo 'target x86linux'; cat ../../bench/hutter/wiki.om) >x.om
./omgc --pack-native x.om >x.omg
./omgc --native x.omg >x && chmod +x x
head -c 10000000 enwik9 >sample
/usr/bin/time -v ./x <sample >sample.arc
/usr/bin/time -v ./x d <sample.arc >recovered
cmp sample recovered && wc -c x sample.arc
```

Use the same commands for the first 10,000,000 bytes at each successive 100,000,000-byte offset, ending at 900,000,000. The SHA-256 of those ten original windows in order is `d0e20332a950aa4482e382b930623eaf211675b0f252099b2589f9b6e23cc533`. On Apple Silicon use target a64macos, ad hoc sign the executable with `codesign -fs -` and use BSD time with -l. For a full run use enwik9 directly, or concatenate independent members at 10 MB boundaries and compare the complete reconstructed file. No executable arguments are needed for compression. Decompression takes `d`.

Compile [wiki_score.om](wiki_score.om) the same way and feed [wiki-samples.tsv](wiki-samples.tsv) on stdin. The first row records executable bytes, number of 10 MB members and RSS multiplier. Each subsequent row contains archive bytes, encode duration in mmsscc, encode peak RSS, decode duration and decode peak RSS. The outputs are archive bytes, subtotal including two copies of the executable, combined bytes including d, encode centiseconds, encode peak bytes, decode centiseconds, decode peak bytes and millionths of a bit per original byte. For ten rows only, three more lines compare against mix.om on the same samples. They give the growth flag, absolute byte difference and hundredths of a percent change. The 100-row mode requires full members.

## Layout comparison

Each cell is measured compressed bytes, including descriptors and checksums. The same decoder recovered the original bytes for every variant.

| Original range | Previous mix.om | Method 0, mixer | Method 1, XML | Method 2, grouped |
|---|---:|---:|---:|---:|
| First 1 MB | 241,451 | 222,741 | 223,147 | 223,630 |
| First 10 MB | 2,218,226 | 2,112,322 | 2,112,769 | 2,130,535 |
| 10 MB at 500 MB | 728,048 | 657,832 | 662,883 | 672,989 |

The 1 MB prefix is part of the first 10 MB. It is a development check. Both independent 10 MB comparisons favor the new predictor with no transform. Keep method 0 as the next baseline. Method 2 remains the default of this experiment to reproduce the complete proposed pipeline. No evidence here supports using this form of page sorting by default in a future entry. The descriptors cost space and reordering changes local predictability. This test measures their net effect.

## Reproduction checks

The isolated build used the Mac OMGC from `make -f gpu/tile/omgc.mk OUT_DIR=build/wiki omgc`. The compiler hashes are listed in [the baseline report](MEASUREMENTS.md). Mac OMGC matched direct omc before signing. Omega MCP compilation matched the harness compiler pin `7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7`. Both source units passed strict Omega Inspector. A 500-byte strand prefix failed in OMGC with exit 61. The scorer rejected a malformed time with exit 9.

| Artifact | SHA-256 |
|---|---|
| wiki.om without target | `7098b5c3d6f20689bc463f0c21ea2caa1093213be7a0e978db65dc04e5f6ea75` |
| wiki_score.om without target | `c2350bde14b394ccbcdbc3be5d700a17d4cf2b26f010cd7e7ad13beae1ca33ca` |
| x86 Linux OMGS01 strand | `59cff1e3dd0c3b10f69d43ae4eb0cfe5c468b078acc2729b9ddc5215fdd705f1` |
| x86 Linux static ELF | `172a331812c507cfe8a215b37a093cea25603b049b9fd38894e872c2d178db84` |
| Signed Mac executable | `87d593d55700c104794b0f56471ea337eb2bbf133af74aec600b6022e0c9c36d` |
| First 1 MB archive, method 2 | `120c2b43f254dccb8faa884e2a53e2929b48f7da047319a7f16a922ad55cc430` |

The x86-64 Linux OMGC running under QEMU on a Linux AArch64 host produced the identical strand and ELF. Under QEMU, method 2 encoded the first 1,000,000 bytes in 12.02 s with 294,228 KiB peak RSS and decoded them in 12.10 s with 291,028 KiB peak RSS. RSS includes the emulator. Both the archive and restored bytes matched the Mac. Native AArch64 Linux encoded and decoded a two-member test consisting of the first 10 MB followed by the first 1 MB. Its one-pass archive matched the concatenated independent archives exactly.

Mac controls covered an empty input, concatenation, NUL, a high byte and partial markup. Empty archive input returned 5. An invalid option returned 2. A truncated first frame returned 7 on Mac and under QEMU. A damaged member CRC returned 18 with zero output.

The separate mode 0 x86 binary was 39,456 bytes. On the first 1 MB it reproduced the Mac mode 0 archive under QEMU. The mode 2 x86 executable decoded that archive exactly.

## Ten-sample result

The 100,000,000 bytes were sampled across enwik9. This is neither the contiguous enwik8 file nor the full prize input. All ten method 2 encoder and decoder pairs exited successfully and every reconstruction compared equal. Concatenated recovered SHA-256 matched the sampled originals. The concatenated archive SHA-256 is `4c0f162bc865e6cee915be8ee92fa80d1ca5f013f1393895be327bed9da40324`.

| Metric | Previous bit mixer | New mixer with XML and grouping |
|---|---:|---:|
| Archive bytes | 19,500,135 | 18,703,596 |
| Bits per input byte | 1.560011 | 1.496288 |
| Static Linux x86 executable bytes | 15,453 | 39,474 |
| Sample archive plus two executables and d | 19,531,042 | 18,782,545 |
| Encode wall seconds | 87.52 | 187.26 |
| Decode wall seconds | 82.54 | 174.81 |
| Encode peak RSS bytes | 300,580,864 | 314,589,184 |
| Decode peak RSS bytes | 297,369,600 | 318,062,592 |

The new archive saves 796,539 bytes or 4.08% over the earlier sample. The time cost more than doubled. Each invocation was single-threaded on an Apple M2 with 8 GiB RAM and macOS 26.6.2. Other work including independent controls overlapped some timings. Wall times sum BSD time measurements for the ten processes in each direction. RSS is the largest observed per process. The codec uses no temporary disk. The table charges the x86 executable twice plus the one-character decoder option under the equal-program exception. These are sample costs only. The x86 comparison was limited to the 1 MB prefix.

**NOT_RUN** for this version on full enwik9 and on native x86. The configured Codex RunPod endpoint could not be resolved. Other configured CPU host checks did not yield a usable Linux x86 session. No provisioning or installation took place. The only full score here remains the previous 247,670,801-byte combined result from hutter.om. The [official record](http://prize.hutter1.net/) still listed 100,424,672 bytes at the check. The 1% threshold is 99,420,425. See the [detailed rules](http://prize.hutter1.net/hrules.htm) and [baseline limitations](MEASUREMENTS.md#what-counts). No assertion of prize eligibility, native timing, permission for AI assistance or acceptance of the Omega toolchain. This work remains local and unpublished.
