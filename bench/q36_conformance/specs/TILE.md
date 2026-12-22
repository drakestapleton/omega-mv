<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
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

## Reading the rounding experiment

On a host with no device or checkpoint, build the synthetic suite from this directory's parent. The Makefile uses the native Darwin target on a Mac. On AArch64 Linux it uses the default target.

```bash
make -sf tile.mk OUT="$OUT" check-tile
```

The fixture gives one factor a known effect. Its seven pair rows must match [the expected contrasts](../fixtures/t3-contrast.expect). It exercises the same two-block order as the device. The controls reject a changed zero sign in the last repeat, duplicate expert, false winner, wrong reference and repeated block. The layer tests check bitmaps for the exact set of sites, the row range and synthetic site reports. The anonymous-map conversion control is a separate Linux test.

After each successful device run, verify all input and output hashes and the complete job and ID files. In particular, require the [original fixed-511 raw stream](../../../docs/evidence/q36-tile-t2-20261217/README.md) with SHA-256 `6e9a4602123153140313537483ed3e3693fea898524fbf883e2063f31d0b3193`. The raw files carry no identity frame. Their checksums and the independent checkpoint and ordered ID records are required.

```bash
"$OUT/rounding-report" "$FIXED" "$LOW" "$HIGH" >"$PRIVATE/rounding.tsv"
```

Only read the report after exit 0. The first table has one row per mask. It gives the top two IDs, their gap, competition ranks for 46 and 15 and their signed logit difference. The next fields indicate membership of experts 28 and 232 at zero-based layer 20, their signed routing score difference, the number of top-eight boundary ties across layers and the largest absolute routing-weight residual. The weights use an independent host softmax as a diagnostic. Inverted, duplicated or unordered selections fail the check. The second table compares each of the seven bits across all 64 settings of the other six. The extrema are changes in the 46 minus 15 contrast when the bit is added. A winner change to a third ID is included in the total.

## Follow-up on the GDN output and attention keys

This exploratory experiment was selected after seeing mask 18. It keeps the same checkpoint, IDs, history, sequential kernels, final head and readback checks. It never changes V. At a chosen GDN layer it rounds the gated output before the dense projection. At a chosen attention layer it rounds the indicated rows of the rotated key cache for the split kernel and restores the exact original words before the reducer. The row interval uses zero-based indices.

```bash
make -sf tile.mk "$OUT/focus" "$OUT/focus-report"
printf '1\t511\t0\t1\n' | "$OUT/focus" "$IDS"
printf '1\t511\t0\t2\n' | "$OUT/focus" "$IDS"
```

For the device use the same two job files as the rounding experiment with the `focus` executable, again in empty, separate directories. The wire mode is 41000 plus the tag. Both blocks begin with tags 0 through 3, then run the listed tests in increasing order and repeat the four anchors in reverse order. All anchors must agree byte for byte with the corresponding masks 0, 2, 16 and 18 of the validated low block, including router frames, final hidden vector, logits and selected ID.

| Group | Tags | Enabled sites |
| --- | --- | --- |
| Both | 0, 1, 2, 3 | None, all GDN outputs, all K rows, both |
| 1 | 4, 5 | K rows 0 through 509, without and with all GDN outputs |
| 1 | 6, 7 | K row 510, without and with all GDN outputs |
| 1 | 8 through 47 | Both operations through layer `tag − 8` inclusive |
| 1 | 48 through 87 | Both operations except layer `tag − 48` |
| 2 | 92 through 131 | Only layer `tag − 92` |
| 2 | 132 through 171 | Layer `tag − 132` together with every layer of the other type |

Bind the exact low input to its SHA-256 `2a59c4e35426e74fa548c9a68e3b588ecfd524b2928e4b8284d0bd679fc91792` and require the successful two-block report above before comparing these files. The layer reader checks the shape of the low block and its four anchor values. Other low rows need that separate validation.

```bash
"$OUT/focus-report" "$LOW" "$SITES1" "$SITES2" >"$PRIVATE/sites.tsv"
```

The 92 and 88 rows retain the repeated anchors. The first changed expert set is relative to mask 0 on the same sequential history. Value 40 means all 40 sets agree. Separate columns count layers with changed sets and layers with the same set in a different order. A first change localizes an observed difference. It does not establish that routing alone caused a token change. Adding another rounded layer can reverse a previous switch.

## Paired input precision on the original batch

This exploratory test follows the natural batch path. It asks whether changing the activation used by the expert router on the last input changes the selected token. Layer 13 is the first observed expert set difference across the two untreated paths. Layer 20 has a close contest between experts 28 and 232. Layer and row indices start at zero.

```bash
make -sf tile.mk "$OUT/batch-gate" "$OUT/gate-report" check-tile
printf '1\t511\t1\t2\n' | "$OUT/batch-gate" "$IDS"
```

The command above only validates the schedule. In a permitted device window use the same input with the model directory as the second argument in a fresh private directory. Run the ordinary 511-token prefill eleven times. Each prefill starts from a reset. Read row 510 after the 256-output packet, before the separate shared-gate packet. The hook checks the expert packet addresses, packed activation, batch size and stride, and requires one such packet before each top-eight packet. Read the selected scores back before and after the top-eight packet. All other rows and the shared score keep their ordinary producers. The intervening single-output packet and its addresses depend on the pinned prefill builder. The hook does not check them separately.

| Arm | Scores written at row 510 | Operand |
| --- | --- | --- |
| 0 and 10 | None | Ordinary batch |
| 1 | Original 256 words at all layers | Unchanged write-back |
| 2 and 3 | All 256 at layer 20 | Packed then unpacked |
| 4 and 5 | Only 28 and 232 at layer 20 | Packed then unpacked |
| 6 and 7 | All 256 at layer 13 | Packed then unpacked |
| 8 and 9 | All 256 at all 40 layers | Packed then unpacked |

Within each pair compute both sets of scores with the same BF16 weights, in increasing feature order with FP64 accumulation and a single FP32 output conversion. The even arm uses the actual packed BF16 activation. The odd arm uses its pre-pack FP32 source. Compare the even arm with the device result to measure effects of the substitute accumulation. Compare even and odd arms for the input effect. Later inputs can depend on earlier choices within a run.

Preserve the full ordinary stream and a second file of 440 records of 7176 bytes each. Each has two little-endian 32-bit indices (arm and layer), the 2048 BF16 inputs and three sets of 256 FP32 scores (device, packed, unpacked). Verify the original fixed-511 digest, checkpoint, run order, IDs, sidecar hash and producer identity independently. The ordinary frames have matching headers across arms. Their order must match the run log.

```bash
"$OUT/gate-report" "$FIXED" capture.bin gate.bin >"$PRIVATE/gates.tsv"
"$OUT/gate-verify" capture.bin gate.bin "$MODEL" >"$PRIVATE/verified.tsv"
```

Require exit 0. The reader compares all recorded roles in 0, 1 and 10 with the frozen fourth job. It checks the unchanged prefix of the other runs, the operands, selected words, ordered top eight, reported winner and all logits. Layer 13 columns show the 189 minus 191 score. Layer 20 columns show 28 minus 232. Residuals against the independent host softmax and the largest dot-product differences are diagnostics. They do not certify the device arithmetic. The gate control covers ties to even, the selected rows and layers, packing corruption and nonfinite weights.

Require both checks before interpreting any reported contrast. The report alone trusts unused sidecar values. The second reader uses the independent checkpoint parser and scalar dot product. It checks all 665 frames per arm for consistent offsets, counts, formats and finite values. It requires a nonconstant last hidden vector, exact equality between the separate shared output and the final score word, and bitwise agreement on both full sets of reconstructed scores. The three tab-separated counts must be 112640, 112640 and 440. A changed packed or unpacked score fails even if the arm never used that word.
