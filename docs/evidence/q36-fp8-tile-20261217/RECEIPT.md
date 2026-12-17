# Q36 FP8 and Tile verification on 17 December 2026

**The stock-driver token-zero collapse was repaired. M2 remains unranked.** The full-vocabulary reference matched the checked decisions, including genuine stops. All three engines failed factual review on the separate, longer qualification. No repaired Omega energy series or nine-trial follow-up was scored.

| Question | Result | Evidence |
|---|---|---|
| Did the 40-layer FP8 server return finite logits? | PASS for the captured numerical checks | [Failure analysis](NUMERICS.md), [checkpoint trace](checkpoint-trace.log), [machine receipt](q36-gb10.84a9d9367803fcf0cb52559e1cede80fa077a4c83ed472900e3f7729cc9c1f45.json) |
| Is the revised comparison eligible? | FAIL | [Two separate cohorts and exact disqualifiers](COHORTS.md) |
| Did all five Tile kernels run on GB10? | PASS | [Device and host results](TILE.md), [five kernels](tile-sm121.fb11078d5375e06555b242b4141b2c2ac3ac4ab1e9b529668b6fa39092cfbcd8.json), [refinement timing](tile-refinement.08eca241c341dac4c5df9e0dfe40afdd81787a2786a9a219ae5511cbd4419613.json) |
| Did Hopper run on a device? | BLOCKED_HARDWARE | [Disassembly and static checks](TILE.md#host-checks-and-hopper) |
| Can the checks be replayed? | Source, build recipes, diagnostics and proof bytes included | [Reproduction](REPLAY.md), [file hashes](SHA256SUMS.txt) |

## Controlled comparison

The archived failing executable and the rebuilt baseline matched exactly. On the first request of the failed run `20261217T132430Z-a8da9a` the server reported 5,456 input tokens, 256 output tokens, 97,953 ms prefill and 4,978 ms decode. All twelve streams contained 256 individual exclamation marks. The checkpoint maps that spelling to ID 0.

The staged server differed only in the chunk-dispatch condition. The two emitters, prefill host, earlier tokenizer and head emitter matched. The current decoder also had a loop bound. The two historical VFIO executables both hashed to `44a55e558e472c0ff0701073d793c254dc431a09dbd83f101094949296cf15b5`. They were inspected as files only. All device results here used the stock NVIDIA kernel driver.

The first two rows form the single-change experiment. Their request bodies matched byte for byte, model and compiler were identical and each launch began at 0.0% checkpoint residency. The third row is a subsequent diagnostic with the same earlier tokenization. Values are server-reported prefill milliseconds for the two original requests. These are single observations from separate quiet windows.

| Build and window | Prompt 1 | Prompt 2 | Outcome at 256 |
|---|---:|---:|---|
| A, original FP8 sequential, `20261217T141845Z-4d5b46` | 96,295 | 94,879 | Repeated ID 0, false stop |
| B, chunk guard only, `20261217T142334Z-73fa75` | 5,402 | 5,377 | Began coherently, then degraded, false stop |
| Repaired GDN and termination, `20261217T162231Z-c7cfea` | 5,786 | 5,784 | Coherent output, length |

`qsPrefill` now dispatches from two tokens onward. `qdPreEmitAll40` already selected the appropriate precision. This removed the long sequential prefill. Kernel 21 still needed the separate reduction repair during decode. Further work fixed a distinct W4 scale-load race and reconciled the actual prompt IDs.

## Final build and numerical checks

`verdict=PASS` · `workload_scope=FULL_WORKLOAD_GPU_PASS` · `workload_kind=transformer` · `layers=40` · `tokens=5454` for the first prompt · `tensor_bytes=1017118720` for the BF16 vocabulary projection alone · `XID_DELTA=0`

Commit `c1f86c136db7f0b8f2590855cba5f64b60b087b6`, clean archive, Linux AArch64, physical NVIDIA GB10 SM121, `nvidia.ko` 580.173.02, checkpoint `95a723d0`. The driver uses native NVRM and UVM. No OS or driver independence is implied.

* Window `20261217T173016Z-c02fe4` completed the [Paris and arithmetic self-test](short.log), both full prompts and the standalone synthetic nine-kernel test. All three programs returned 0. The self-test compared 18 decisions with the full BF16 head. The audit had 103 finite vocabulary checks and 10,080 exact expert projection checks. A preceding full run at `cb3774628` in `20261217T172212Z-7a1e55` produced the same tensor and token trace.
* The same 512 IDs were run as one replayed packet, one newly constructed packet and two 256-row packets. Both prompts matched on every W4 and BF16 logit, candidate ID and candidate score. Eight additional head submissions per prompt held the hidden row fixed. The separate 511-token exception and the limits of cross-path agreement are documented in [the numerical analysis](NUMERICS.md#precision-and-boundary-behavior).
* The [controls](controls.log) rejected a wrong winner, NaN, infinity, a flat distribution, corrupt hidden values, invalid or duplicate candidates, absent and stale output, and invalid input. Mapped-word perturbations after a completed grid were restored before any resubmission. A supported token 0 still emits `!`. The optional `--verify` checks the full vocabulary at each decision. The ordinary fast path checks the hidden row, candidate results, completion position and asynchronous winner. A finite shortlist cannot by itself guarantee global agreement on unseen inputs.
* The earlier greedy tokenizer used IDs `15656 354` for `[run`. The shared native tokenizer uses `58 5917`, authenticates the checkpoint, applies normalization and ranked byte-pair merges and trims the benchmark's ASCII whitespace. The independent CLI and the server matched all IDs. Prompt 1 changed from 5,456 to 5,454 tokens and prompt 2 from 5,423 to 5,422. The recorded template scope is the frozen disabled-thinking request format.

## Final HTTP replay

The [request table](http.tsv) lists timing, finish reason, token counts and SHA-256 of the concatenated response content. `a1` and `a3` use the original cap. `long1` through `long4` are the two qualifying prompts, answer 11 and its excluded repeat at 1,024. Both launches used the exact final executable with 0.0% initial model residency. The clients exercised the same requests in different orders. Each window closed with a quiet-machine verdict and no driver errors.

| Check | Observation |
|---|---|
| `--fp8 --verify`, `20261217T173611Z-9c09c6` | The full BF16 winner matched all 2,165 generated IDs across the six requests, including EOS. The two caps contributed 1,333 decisions on the primary prompts. |
| Ordinary `--fp8`, `20261217T173927Z-648b7a` | Content, usage and completion reasons matched verification mode on all six. The 256-token prefill times were 5,432 and 5,421 ms. The 1,024-token requests used 313 and 508 completion tokens and stopped naturally. |
| Cache and state | The identical 416-token repeat matched the first answer 11. Its ordinary time to first token was 5,433 ms after 5,409 ms. The Paris response also repeated after intervening work. |
| Disconnect | After a 90 ms client timeout, health returned OK and a new request answered Paris. Each server received a targeted termination signal after the checks. Exit 143 records that shutdown. |
| Termination | Both capped primary requests and a one-token control reported `length`. Empty messages and a zero budget returned HTTP 400 and `invalid_generation`. Computation errors have separate GPU and numerical classifications. |
| UTF-8 | The earlier encoder sent partial byte tokens as invalid JSON. The host test for IDs 9008, 100 and 103 now produces one complete scalar. An incomplete EOS is invalid. A length cap preserves the valid prefix and counts the generated tokens. |

These are correctness checks. Verification mode performs extra work. Neither mode supplies energy scores. The final 1,024-token content also matched the saved qualification, so the previously identified citation errors still apply.

## Hardware handback

The NVIDIA driver was temporary. The device and process lists were empty after each final server stopped. The isolated network namespace was removed. The persistence handles and stock modules were released under `20261217T174322Z-c3fa12`. The remaining idle driver dependencies were removed under `20261217T174420Z-8e9334`. The PCI function returned to its unbound state and all 161 pre-run module names matched. Both sorted lists hashed to `d6248e679576882960ce1df3343b40412e8ab329f5a1dc39f95673f42a80a884`. The boot ID was unchanged. The first cleanup attempt exited before making any module change and its log was retained.

## Artifact identity

The original compiler was recovered from `67a26bb1be47f8f3af0eb03d22da56092f8408cf` at `seed/out/omc` after the default compiler link advanced. Both A and B reproduced byte for byte with that pinned compiler. The release compiler is pinned to Omega `f5a2f96e8c092fcc1264fe2714d3c7c5c8810a6c`. The normal seeded build, direct compilation of the assembled units, the matching Omega MCP release and the Mac cross-build agreed on the Linux program bytes. The largest assemblies exceed the MCP transport limit. A seeded host tool removed comments and shortened selected internal symbols for the RPC check. The comparison required the same executable SHA-256 as the unmodified full unit. Earlier attempts that changed the binary were discarded as evidence and retained in the work area.

| Artifact | SHA-256 |
|---|---|
| A and B compiler | `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` |
| A assembly | `76d87700eef8e0ac37ee7d9ec7f22d1cca60856705ce80c8924b18b369954c09` |
| A and original executable | `73ba88fa7197872128f061aa3c566680d866c71995e77872ab0cbc21a1f7ad12` |
| B assembly | `a21cfe9b45491b914e263e8c8e8e179a32e98b72fba6465547bbbba030806c78` |
| B executable | `33a5e80c840cb3186dd90ebc77f09a90e65a74c2b200611945d350e5a788d287` |
| First corrected executable, `783d46ae3` | `accc56662457477eabf710c6f195bd7b8fecfa05564418264679f3c6b5d12005` |
| Pinned Linux compiler | `df7fc6588cb997b19993179271e9563af0fbc75ca4e87d600138fd0c57a0e26b` |
| Apple Silicon compiler | `31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72` |
| Final server assembly | `6c23bc69dfa3f1f06804ef47340d8f2efbda6d85ad51a7a04b208ce98540e98c` |
| Final server, 1,337,844 bytes | `bef5d07c50cafdf58b331976e1fd1ed025fba12a10f28fa79730fdf780d4d409` |
| Final audit assembly | `a8a7f1d03f494cf70e72831cd2e6cedcfcbd19062a2a916defbc5c62ab17d1ce` |
| Final audit executable | `fe0a9059eb64d093fe70f1acdc948e23df0a12472554f4dcd8d1d027eebe14ec` |
| Host controls executable | `b2570a0ed6141d7e1d0dc2b4f9efc808a6deaa75368bd59f71d37969f7511a73` |
| Native synthetic test executable | `c8518eb9a215d35418f429ac743914f2febe44e0b66ff02f1b852e2bba53956c` |
| Manifest of the 52 checkpoint files | `96c64deb232afa67ca0133ce0fb52a87a408ad967913e84b3596e02619952df0` |
| Authenticated tokenizer | `5f9e4d4901a92b997e463c1f46055088b6cca5ca61a6522d1b9f64c4bb81cb42` |
| Prompt 1 IDs, one decimal ID per line | `c916cedb9a9ea46e59c522dbdcdc05ad4c45b35e4928d6fe1ab5c3c93e44c1c3` |
| Prompt 2 IDs, one decimal ID per line | `7835ead3c97d9f7eeb11a1e73943462047d906b031b1b98dbaaff4d8036c27b3` |
| Original failed-run manifest | `6bcc25ba580116685301dcc89695d0bd1f5510cc39da31d325faaf9798dfcc3d` |
| Final full checkpoint log | `014c4b1f548e0c32335f55b2acf961d42444a1613ab4bf521dc58714fb67adaf` |

## Verification boundaries

[The address proof](REPLAY.md#address-assignment-proof) was independently replayed by Evidentia kernel v2 with no axioms. The separate kernel executable SHA-256 was `c67e9f1498eeacaec47315fc9113022805a9ac28a2b9bdfdbd10fb4446554bdc`. Historical [energy arithmetic](quant.verified) and [Xe rules](xe.verified) replays also succeeded, with corrupted artifacts rejected at code 74. Neither historical result certifies the current GPU computation.

Omega Inspector returned advisories including `ZEON_RETRY_TRAP` on the assembled server and on some component or diagnostic sources. The commit checks had zero blocked files. The result is scoped to the specified driver, hardware, code and inputs. No VFIO execution, firmware work, reboot or M3 experiment was performed.
