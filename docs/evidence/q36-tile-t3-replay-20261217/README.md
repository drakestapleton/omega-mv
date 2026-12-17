# Q36 Tile T3 on GB10

**All 31 frozen cases matched byte for byte.** The separate 16-case state comparison also matched the integration parent. The two execution modes still disagree at 511 tokens. Sequential decode selects token 46 and batched prefill selects 15.

The [device receipt](q36-t3.98b953fbcf030af27ce490e178b5e9d45c183be40d384e53c53cba34457289e1.json) covers the FP8 implementation at `812b10ccfadb4dce5c2ac18e2a4aaeaff9ca85d4`. **FULL_WORKLOAD_GPU_PASS** applies to the 40-layer transformer regression only (`workload_kind=transformer`, F32 logits per case `tensor_bytes=993280`, **XID_DELTA=0**). See [replay and controls](REPLAY.md).

## What changed

The [Q36 Tile lowerer](../../../gpu/tile/q36_ir.om) now drives 27 of the 65 registered SM121 kernel slots. The [T3 registry](../q36-tile-t3-20261217/README.md) adds 15 slots for gated delta recurrence, convolution history, rotary position encoding, key and value cache writes and attention. Both the decoder and server use the registry. The instruction builders preserve the arithmetic of the individual paths.

All 65 instruction images and the original twelve graph records match [T2](../q36-tile-t2-20261217/README.md). Disabling all 27 whole-kernel entry points in a disposable build preserved the images. Forcing the recurrent step through one disabled entry point failed. This distinguishes stage lowering from a fallback to the previous whole kernel. The registry count describes code coverage by slot. It does not count hardware launches. Expert selection, grouped expert projections, the shortlist and optional packed-state and integer-cache producers remain outside the T3 conversion.

The runtime checks nonempty spans before narrowing positions, accepts the final legal position 131071, checks split producer and reducer pointers, batch sizes and partition counts, and invalidates a failed asynchronous read. Reaching 131072 is a valid completion count only. The ordinary prefill limit is 512 per chunk. The speculative save area holds eight rows. Its size and rejection cases were checked on the host.

## Device evidence

The 40-layer FP8 checkpoint was the [same pinned revision](../q36-tile-t01-20261217/checkpoint.sha256) throughout. All 52 file digests matched before and after the runs. The ordered ID lists and job schedules were checked against both prior recordings. Raw inputs and traces remain private. The [input pins](../q36-tile-t01-20261217/private.sha256) distinguish the sealed containers from the raw files below.

The offline server self-test confirmed 19 embedding reads against the raw checkpoint and 18 token choices against its full BF16 head. The four capture processes reproduced the original `2eff4db66c7938976686c67dff5222cad4e628a2` streams and T2. Each case was compared with the same mode, including the final hidden vector, all 248,320 logits and the selected ID. Twenty-two cases included layer traces and nine recorded endpoints only. A separate native scan checked the framing and finite values.

| Recording | Cases | Raw SHA-256 |
| --- | ---: | --- |
| Fixed 511 | 8 | `6e9a4602123153140313537483ed3e3693fea898524fbf883e2063f31d0b3193` |
| Prefix edges | 17 | `59215c73105b6c6c3ddb6d0b40ab555e1ac59e7120b624ce8b38b0a67e9fa591` |
| Full input, 5454 tokens | 3 | `e6a581f4f8624590c76f784c4626fcf4ff2a5f70c696c839f5cecb3a36115155` |
| Full input, 5422 tokens | 3 | `96e2d96d0e1c5c864dc9100ac02ae0819e0866dd219d0d2341dfb469db9a6b5f` |

The state comparison used the same observation code with the parent decoder at `18a0a2cc7499af67daba36e015ba1025d0f6faf5` and the T3 decoder. It exercised both modes at 1, 2, 16, 17, 511, 512, 513 and 1024 tokens. The complete 1,266,524,160-byte state streams matched. So did the 177,998,400-byte ordinary streams. Checks covered FP32 recurrence, convolution history, visible K and V prefixes, the current append, preserved earlier rows and the transition to the next chunk. No device claim extends to a 131072-token prompt or a different checkpoint.

## What the precision experiments establish

These [separate interventions](../../../bench/q36_conformance/specs/TILE.md) changed inputs only inside instrumented test programs. Each block reproduced its own files exactly across five fresh starts. The production arithmetic and the frozen reference were unchanged.

* On the same 510-token sequential history, all seven single changes preserved 46. Of the 128 combinations, 106 selected 46, 13 selected 15 and nine selected 38944. The only two-factor combination selecting 15 rounded the gated GDN output and all visible rotated keys at the final step. Each factor on its own kept 46.
* Restricting that pair to a growing prefix of layers first changed the winner at zero-based layer 11. Omitting any single layer from 0 through 11 from the full treatment restored 46. Removing any one later layer kept 15. Neither rounding only earlier keys nor rounding just the new key reproduced the change with the gated output.
* The successful combinations first changed the selected expert set at layer 12. The unmodified batch first differed at layer 13. Matching the final token therefore does not reproduce the original trajectory.
* A separate test changed only two router scores at layer 20 of the batch. With the same weights and accumulation order, switching from packed BF16 inputs to FP32 changed the eighth selected expert and moved the answer from 15 to 1817. Copying the original scores back preserved the complete frozen batch. An independent checkpoint reader verified both 112,640-word sets of reconstructed scores and all 440 shared-gate copies.

These are conditional results for one forced prefix. They demonstrate precision sensitivity and do not identify a unique cause of the difference between the original modes. They do not establish factual accuracy or qualify an energy comparison. The [original failed cases](../q36-fp8-tile-20261217/COHORTS.md) remain part of the record.

## Health and recovery

The temporary stock NVIDIA 580.173.02 setup check exited 1 when the cumulative NVRM text count rose from 34 to 35. The complete kernel and system logs showed that the one added matching line was the driver-load announcement. That failed check was preserved. The subsequent exclusive windows checked complete kernel-log continuity, the boot ID, process identity, empty compute lists, open handles and distinct sensor samples before and after each job. The checks included a six-second drain. The count stayed 35. No new NVRM errors, Xids, GSP faults or AER events were found. The earlier [router incident](../q36-tile-t01-20261217/README.md) remains separate.

The restoration window closed at 22:21:17 UTC on 17 December 2026. The independent readback at 22:21:58 confirmed the original boot, all 161 original module names, the unbound device and the original null override. Normal removal waited for zero references. There was no forced removal, reboot, VFIO transition or service change.
