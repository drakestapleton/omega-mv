# Q36 FP8 failure analysis

The original collapse came from a shared-memory address hazard in the fused Gated DeltaNet (GDN) kernel. A separate dispatch condition made prompt processing slow. A second hazard affected the W4 shortlist. The [main receipt](RECEIPT.md) describes the final executable. [Replay instructions](REPLAY.md) cover the diagnostic programs.

## What failed first

1. On the original prompt, token 248045, its embedding and the first RMS-normalized input were identical across `9883af43a196fa3110c3fe6016d8dfc38292e7c7` and its parent `d6c6e23767dd45f51cb9e231a5b7b992f235c8ff`. The first observed bit difference was kernel 1's FP8 projection. The reduction order changed. Min, max and norm still matched on the first projection. The word digests were `da81faf3` and `eb6a69ec` respectively.
2. The first isolated corrupting operation was the layer 0 output reduction in kernel 21. The old emitter issued four `LDS` instructions through R60, incrementing it by 512 bytes before pending loads had necessarily consumed the address. Both the dot and RMS reductions did this. An end-of-group result wait came too late to protect those address updates. The erroneous RMS output affected the next layers, and recurrent state grew with prompt length.
3. At zero-based input position **2,638** on the original first request, the sequential run first produced a nonfinite final hidden row. Tracing that position found the first nonfinite tensor in layer 8, inside kernel 21. All logged Q, K, V and AB entries were finite. There were 4,224 NaNs in 524,288 recurrent-state values and 128 NaNs in 4,096 outputs.
4. All 248,320 W4 screen logits, 128 rescored logits and 248,320 full BF16 logits became NaN. Comparisons failed to select a valid winner, leaving 0. The asynchronous result was also 0. Decoding that ID as `!` was correct. The old parity check could report success on invalid distributions or after printing a mismatch.

See the [failing tensor extract](failing-state.log) and [isolated experiments](ablation.log). Tensor rows give the element count, finite count, NaN count, infinity count, zero count, min bits, max bits, L2 norm bits and a 32-bit FNV word digest. Extrema and norm use finite entries. The sum of squares accumulates in binary64. The digests are comparison aids. The artifact manifest uses SHA-256.

## GDN repair and competing explanations

[Kernel 21](../../../om/gpu/q36/emit_fast.om) now computes four distinct addresses in R40 through R43 and keeps them live until the loads return. These addresses index four partials per column. State layout is 32 × 128 × 128 FP32 values per layer. The real launch uses 32 blocks of 512 threads with 3,200 shared bytes. The W4 trunk had also launched this FP32 variant with only 128 threads. It now selects 512 for FP32 and retains 128 for the separate packed variant. The full W4 trunk remains unqualified here.

| Intervention | Observed outcome on the original IDs |
|---|---|
| Only give dot reduction separate addresses | Layer 0 state norm bits `431f1843` at 512. Final winner 1675. |
| Only give RMS reduction separate addresses | Layer 0 state norm bits `46892bcf` at 512. The state was already growing abnormally. |
| Retain R60 with explicit waits before its six increments | Same 512-token BF16 digest `469cbedf` and token 1817 as both repairs together. |
| Replace kernel 21 with the parent's two kernels, 11 and 5 | All 5,456 tokens finite. Winner 332, layer 0 state norm bits `430443f4`. |
| Keep fused kernel 21 with both repairs | All 5,456 tokens finite. The same winner and norm as 11 plus 5. Low bits still differ. |
| Unfuse next RMSNorm, change reset or separate Q and V, independently | Same 512-token BF16 digest and winner as the repaired baseline. |
| Use eight attention partitions in place of 48 | The digest changed, the winner remained 1817. |
| Restore the older eight-expert grouping | Winner 15 at 512. The separate direct GEMV comparison below checks the new grouping on identical inputs. |

The dot-only experiment and the RMS-only experiment together show why both sites need the correction. Correcting the dot controls recurrent growth. Correcting the output RMS also changes the otherwise finite model result. The final driver checked both projections of the eight selected experts and the shared expert independently, including their actual offsets and scale blocks. All 10,080 maximum differences were zero. The grouped kernels 62 and 63, fused Q and V, next RMSNorm, 48-partition attention, replay and kernel 64 reset remain enabled.

The isolation windows were `20261217T142526Z-2a1d63` for the parent comparison, `20261217T142741Z-d37e71` for the failing recurrence, `20261217T142958Z-b2ad16` for the parent GDN, `20261217T143237Z-48b1ff` for the repaired recurrence, `20261217T143521Z-53a465` for the individual reductions, `20261217T150419Z-e0bff0` for the other optimizations and `20261217T161238Z-fddbe7` for explicit waits.

## W4 scale address repair

Full BF16 logits reproduced while candidate screens changed. With the input and packed weights fixed, the [eight-pass measurement](shortlist.log) gave eight different screen digests. For example, row 14,977 returned `40322d63` in FP32 bits. The binary64 dot product rounded to FP32 was `4046c993`. Substituting the next row's scale gave `40322d64`, one representable step from the device result. All eight full BF16 winners in this test were still token 846.

The four scale loads in [kernel 3](../../../om/gpu/q36/head/emit_head.om) reused R16:R17 before the GPU was done reading it. An explicit barrier wait before reuse and separate pairs R16:R17, R18:R19, R20:R21, R22:R23 both produced screen digest `cf151aee` eight times, with zero changed words. The direct check sampled 1,940 rows in each of the four row positions per pass and additionally sampled changed rows. The tolerance was `1e-5 + 2e-6 × sum(abs(terms))`. No sampled failure remained. Window `20261217T171918Z-e14c6f`.

The [standalone emitter experiment](native-shortlist.log) in `20261217T172829Z-ef1f39` independently showed eight different screen digests before repair and eight instances of `2528b414` with distinct addresses. Its arithmetic order differs. The final emitters use separate pairs so the four loads can stay in flight. The replay gate compares every screen word, both candidate arrays and all full BF16 logits.

| Kernel image | Before SHA-256 | After SHA-256 |
|---|---|---|
| GDN 21 | `b54abc548a75c2dfaadccabe4113580075efd77cc77558486cc8f576a8971415` | `f2c52c225faef64b6db92304850bffcd16b1e88117d95fb56b0f21c8d7dc4f3f` |
| HTTP W4 screen 3 | `26fef6c5b23ac43d658fc83e367785e19b41b089cf332999d505817793f3a993` | `1fd783f28f66299bf0628d11c0a03fe0bb48e59399fd1d1a82349321b862eb81` |
| Standalone screen 106 | `2f5c08a1781deaf71b69576dac0883c265424082df533f37922152a8f6950309` | `684b39a16c8c27a3c417cb76ce2e5c4b4bba7a2912dd336ee2740703f7037177` |

## Precision and boundary behavior

The following first-token winners use the reconciled prompt IDs. The cut is a prefix of a request, so its next token need not be a useful answer.

| Length | Prompt 1 sequential | Prompt 1 chunked | Prompt 2 sequential | Prompt 2 chunked |
|---:|---:|---:|---:|---:|
| 1 | 846 | 846 | 846 | 846 |
| 2 | 198 | 198 | 198 | 198 |
| 511 | 46 | 15 | 854 | 854 |
| 512 | 220 | 220 | 4800 | 4800 |
| 513 | 248046 | 248046 | 1420 | 1420 |
| 1,024 | 2015 | 2015 | 248046 | 248046 |
| Full, 5,454 or 5,422 | 760 | 760 | 760 | 760 |

Both paths produced the same first three tokens at full length, `760 14689 3790` and `760 1379 8751`. The 511-token discrepancy is real. These experiments isolate contributors without claiming whole-model bit equivalence.

* [Projection](projection.log), `20261217T165432Z-3c3387`. In layer 0 at position 510 of prompt 1, the mean absolute error across 192 sampled rows was 75 billionths for the sequential kernel against its binary64 reference. For the batched path, using its actual BF16 activations, rounding scaled weights to BF16 reduced the error from 1,180,735 to 2,878 billionths. Truncating them instead gave 4,001,357. All 2,048 activation roundings agreed here.
* [Crossover](crossover.log), `20261217T165936Z-f7a952`. For 510 sequential inputs, a final sequential token produced 46 and a batched final row produced 15. After 510 batched inputs, either single-token suffix produced 248046. A single 511-row packet produced 15.
* [Repartitioning](partitions.log), `20261217T170401Z-f2fe6d`. A 1-row tail used the short split-attention path. Forcing regular attention in the same tail restored the 511-row digest `8fa13cf7`. Regular attention also reproduced this digest with tails of 16, 17, 31 and 255. At length 513 the two tail kernels agreed on the winner.
* [Gated attention](attention.log), `20261217T170600Z-de0ae4`. A seeded binary64 reference used the actual packed query, BF16-rounded K and V, causal extent and gate for each last row. Across 40 checks of 4,096 outputs, relative L1 errors ranged from 201 to 445 ppm. At layer 3 the split path gave 251 ppm and the regular path 340 ppm. Both beat a wrong-value-group control. This supports retaining the optimized path. The contribution of each rounding difference to the final 511-token decision remains unresolved.
