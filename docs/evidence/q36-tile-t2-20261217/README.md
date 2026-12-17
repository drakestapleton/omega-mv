# Q36 Tile T2 on SM121

The Q36 decoder and server now lower twelve projection, normalization, packing and embedding kernels through [Tile IR](../../../gpu/tile/q36_ir.om). The integration preserves the [T1](../q36-tile-t01-20261217/README.md) instruction images and adds a single-token device gather. The acceptance test compares each arithmetic path against its own frozen output with zero tolerance.

## What runs through Tile

| Q36 slots | Operation | Lowering |
|---|---|---|
| 0, 1, 24 | Dense BF16 and block-scaled FP8 decode projections | Stage input, unpack and accumulate, reduce in warp order |
| 29, 60 | BF16 and FP8 prefill projections | Prepare operands, run BF16 matrix instructions in 32 × 64 × 32 tiles, store |
| 10, 26 | Residual RMS normalization | Load or add, reduce and scale |
| 23, 40 | Normalization after expert combination | Fold nine contributions, reduce and scale |
| 27 | Prefill conversion | Read F32, pack BF16 pairs |
| 41, 25 | Embeddings | Gather by token ID or select the next ID, widen BF16 to F32 |

The [builder](../../../seed/build/gpucoord.om) shares the instruction stages between the production registry and the host manifest. The graph drives the order and shape of the instructions. Each stage must emit code. The lowerer checks the predecessor chain separately because OXIR1 does not encode it. The 62-register reservation models existing fixed registers. There is no new register allocation or spill guarantee. Launch checks include packet size, shared memory, block dimensions and operation-specific bounds. A direct caller remains responsible for buffer validity and ID ranges.

Sequential input and the alternate embedding destination now use slot 41 with an extra device submission. The old raw checkpoint read remains an independent test oracle. The portable Tile catalog is unchanged. Attention, recurrent updates, routing, grouped expert projections and the W4 shortlist retain their existing implementations. The graph and image checks cover registered code. They do not count individual kernel executions.

## Frozen reference and device checks

The implementation commit is `6d49c07693a53674691b53ed26d18b7704e94f46`, based on `755763547fcb6402d9a5745d78a0d741effae61a`. The frozen capture used `2eff4db66c7938976686c67dff5222cad4e628a2` and [Q36 FP8 revision 95a723d0](../q36-tile-t01-20261217/checkpoint.sha256). The [T0 pins](../q36-tile-t01-20261217/private.sha256) identify both input streams and the sealed OIMS containers. The digests below refer to raw capture streams before sealing. The inputs, instrumentation and raw tensors stay private.

**FULL_WORKLOAD_GPU_PASS** (`workload_kind=transformer`, F32 logits per case `tensor_bytes=993280`). [Device receipt](q36-t2.3d5c42a63da7222e218b4f6ba7426cd8fcbc50620a9ffc352e13770a36aa8ffb.json) for frozen-trace replay of the 40-layer, 35-billion-parameter Q36 transformer on GB10. All 52 checkpoint files passed the pinned SHA-256 check. **XID_DELTA=0**. Window `20261217T193214Z-f7e80d` used exclusive FIFO access and the stock NVIDIA 580.173.02 driver. The offline server and four capture processes returned 0. Each had the same boot, empty compute-client lists before and after, unchanged persistence handles, complete kernel-log prefixes, no new NVRM, Xid, GSP or AER messages and distinct sensor samples with unchanged error counter 34. The last log check followed a six-second drain after each process. The window closed cleanly. OIMS retained driver restoration ownership.

All 31 cases matched. The ID files and job lists matched the originals. Whole-stream byte comparisons covered every frame header and payload, including the final hidden vector, 248,320 logits and selected ID. A separate seeded Omega scan rejected truncated data and found no nonfinite floating-point values. Each of the 22 traced cases had the expected 332 selected frames containing 886,696 values across the embedding, initial normalization, dense projections, residuals, normalization outputs and diagnostics. The other nine cases recorded endpoints. The 31 executions reuse two prompts. The test covers recorded boundaries, without an assertion about every intermediate operand.

| Frozen job list | Cases | Layer traces | SHA-256 of both raw streams |
|---|---:|---:|---|
| fixed-511 | 8 | 6 | `6e9a4602123153140313537483ed3e3693fea898524fbf883e2063f31d0b3193` |
| edges1 | 17 | 12 | `59215c73105b6c6c3ddb6d0b40ab555e1ac59e7120b624ce8b38b0a67e9fa591` |
| full1 | 3 | 2 | `e6a581f4f8624590c76f784c4626fcf4ff2a5f70c696c839f5cecb3a36115155` |
| full2 | 3 | 2 | `96e2d96d0e1c5c864dc9100ac02ae0819e0866dd219d0d2341dfb469db9a6b5f` |

The offline server self-test checked 19 embedding rows, including repeated checks, both vocabulary endpoints and asynchronous decode. Every widened row matched all 2,048 checkpoint values bit for bit. The test refused the first invalid ID and caught a one-bit mutation in the last element. The two-pass W4 head and full BF16 head agreed on 18 token decisions.

## Interpreting token 511

At 511 tokens sequential decode still chooses **46** and batched prefill chooses **15**. The frozen hybrid modes also reproduced their own outputs, including 248046. At lengths 1, 2, 512, 513 and 1,024 the sequential and batched winners agreed at 846, 198, 220, 248046 and 2015 respectively. Both paths chose 760 for each full prompt (5,454 and 5,422 tokens).

OIMS independently reported that evaluating the dequantized weights in FP64 gives 46, 220 and 248046 at lengths 511, 512 and 513. That is a separate arithmetic profile. OIMS also reported that substituting only the batched rotated query or gate at layer 31 or 35 can change the sequential decision to 15. These interventions identify sensitivity. They do not establish a unique cause or implicate the router store. The older failed router health check remains in the [T1 record](../q36-tile-t01-20261217/README.md).

## Controls and limits

[All twelve graphs](graphs.tsv) and [all 65 kernel images](images.tsv) matched on the Mac and on AArch64 Linux. The entire image manifest matched T1. Disabling the twelve legacy whole-kernel routines preserved it. A forced bypass returned 90 and a missing gather stage returned 4. Neither produced a manifest. The shared Tile gate passed, including SM121 5/5 and the OMGN01 regression checks. The Tile CLI passed 57 positive tests and 23 controls. Q38 was build-tested only. The [Evidentia proof](gather.evp) covers eight local gather positions. Its scope and broken controls are in [REPLAY.md](REPLAY.md).

This is a regression check on the captured inputs. It does not establish accuracy against real arithmetic for all inputs, cure the [factual failures](../q36-fp8-tile-20261217/COHORTS.md) or qualify energy measurements. M2 remains paused. M3 remains on hold.
