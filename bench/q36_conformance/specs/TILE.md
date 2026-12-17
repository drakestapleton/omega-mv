# Q36 state and rounding checks

GPU verdict=NOT_RUN for this protocol. Record each run against an exact commit and its own inputs.

These optional diagnostics build the actual decoder with extra observations. Use the same compiler, checkpoint, ID list, startup checks, shutdown checks and private output discipline as [the forced-prefix protocol](TRACE.md). No service is needed. A command with IDs and a job file only parses inputs. Adding a model directory opens the device and requires a separate authorized GB10 window. Never continue from a failed execution or merge its partial output.

## Build and host checks

From `bench/q36_conformance` on AArch64 Linux, set `OMC` to the qualified compiler and `OUT` to a fresh absolute directory. Use the same T3 fragment with a clean parent checkout at `18a0a2cc7499af67daba36e015ba1025d0f6faf5` for the paired baseline. Set `TILE_MK` to the absolute path of the candidate's `tile.mk` in both builds. Each checkout must pass its own registry preflight.

```bash
set -euo pipefail
umask 077
make -sf "$TILE_MK" "$OUT/state"
# On the candidate only
make -sf tile.mk "$OUT/state-check" "$OUT/rounding" "$OUT/rounding-check"
"$OUT/state-check"
"$OUT/rounding-check"
"$OUT/state" "$IDS" < fixtures/t3-state.jobs
printf '1\t511\t0\t1\n' | "$OUT/rounding" "$IDS"
printf '1\t511\t0\t2\n' | "$OUT/rounding" "$IDS"
```

The checker exercises stale and missing history, bad tail shifts, nonfinite words, ties, signed zero and subnormal rounding. The rounding check with one extra argument feeds NaN and must exit 143. With two extra arguments it supplies the largest finite binary32 value and must exit 144 on conversion overflow. Neither check opens a GPU.

## State replay

Run the parent and the candidate in distinct empty working directories. Use `"$OUT/state" "$IDS" "$MODEL" < "$JOBS"` with the exact [state schedule](../fixtures/t3-state.jobs). This covers sequential and chunked execution at lengths 1, 2, 16, 17, 511, 512, 513 and 1024. Check the ordered slot sequence in each layer of the final token or chunk. Retain all ordinary capture frames in `capture.bin`. In `state.bin`, emit two additional F32 frames per layer at the final-row barrier. The header is the normal eight-word frame header. GDN stages 80 and 81 hold 524288 recurrent values and 8192 three-element convolution tails. Attention stages 82 and 83 hold the visible prefix of K and V, each with 512 values per token.

Require whole-file equality of each output with its matching parent. Compare like modes and identical IDs. Also run `"$OUT/state-check" capture.bin state.bin` on each recording. It checks the schedule, dimensions and finite state, the newest convolution sample against the projection, initial zero padding, the latest key and value against the append trace and V against its original projection. For sequential prefixes it checks exact prior KV retention and the two surviving tail samples when lengths differ by one. It emits job, length, mode and cumulative state bytes. An incomplete file or trailing byte fails. The ordinary capture and its IDs must be verified separately against the recorded hashes.

## Precision intervention

Use two fresh directories with `"$OUT/rounding" "$IDS" "$MODEL" < "$JOB"`. The two single-line jobs above choose the low and high halves of a seven-factor design. They run the same 510-token sequential prefix and snapshot the complete GDN state and tails before replaying position 510. The initial token embedding and first 510 KV entries come from that prefix and ID list. Each replay overwrites its current cache entry. It uses no activations from the batched run.

| Mask bit | Round binary32 to BF16, then widen exactly |
| --- | --- |
| 1 | Normalized input to each layer's projections, including the GDN coefficients |
| 2 | Gated GDN output before output projection |
| 4 | Gated attention output before output projection |
| 8 | Rotated query |
| 16 | All 511 keys visible to each attention kernel |
| 32 | All 511 values visible to each attention kernel |
| 64 | Normalized inputs to the router and expert projections |

The intervention uses `rpBf` with ties to even. Each transfer is read back. K and V are restored after the attention kernel and before reduction. No layer rounds the final language-head input. The decoder's full-head parity check stays active. Save the seven counts of changed elements in the log, the router frames and the complete hidden, logit and winner frames. The wire mode is 40000 plus the mask. Each block begins with 0 and 127, exercises its 64 masks in order, then repeats 127 and 0. Check both anchors within and between blocks. Require exact reproduction of the ordinary sequential baseline before interpreting treatments.

Compare masks differing in one bit at a time. Report the winner and the signed logit contrast for 46 minus 15 separately. A change can be sufficient under these conditions even when a different mask also changes the winner. This intervention leaves the original reduction order, recurrent history and temperature unchanged. It cannot identify which implementation is more faithful to a real-valued model or establish a unique cause for the full batched history.
