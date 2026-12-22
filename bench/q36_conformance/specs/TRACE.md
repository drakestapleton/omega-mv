<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Q36-C1 trace and adapter contract

Each comparison starts with a fixed, ordered prefix. Token counts alone cannot establish input equality. Save the original HTTP body, rendered template, detokenization settings, tokenizer and config hashes, full numeric ID list, selected prefix, stop IDs, mask and position conventions, checkpoint manifest, build, hardware and cache policy. Record which values were observed, provided by an operator or unknown. Fix the system version before a run. Use fresh processes for cold comparisons and repeat the designated prefixes. Keep instrumented runs separate even if the winners agree.

All row numbers and job indices in the tools start at zero. A prefix length counts input tokens. The reported winner is the next token. Job and plan files are LF-terminated, unsigned canonical decimal fields separated by single tabs. There is no header. Use trusted files in a fresh private directory, and capture every return code, including failed controls. Never consume partial stdout after an error.

## Checkpoint and prefix

The supported input consists of 1 to 8,192 token IDs below 248,320, one per line. The model has 40 layers, hidden width 2,048 and a full-attention block at every fourth layer. The other layers use a convolution and gated delta state. The profile assumes a fresh state, positions beginning at zero, no padding and a causal text prefix. Internal cache state and masks of an opaque server remain unknown unless observed separately.

Use `fixtures/forced.tsv` as an example of the fixed prompt and prefix pairs. The first eight rows are distinct cases. The last three are repeated measures. `request IDS` takes length and request kind on stdin and writes a JSON body. Send that body only through the operator's authorized adapter. These programs do not start or contact a service.

| Kind | One-token request |
|---:|---|
| 0 | vLLM completions with prompt IDs and top ten |
| 1 | SGLang native scores |
| 2, 5 | SGLang native hidden states, with or without routes, when supported |
| 3, 4 | vLLM and SGLang generation-only controls |
| 6, 7 | SGLang completions with hidden states, with or without routes |
| 8 | SGLang native scores and routes |

The **response** selector is independent. `response IDS JSON` reads length and parser kind. Use 0 for vLLM scores, 1 for native SGLang scores, 2 for a counted tokenizer response and 3 or 4 for the generation controls. Kinds 5, 6 and 7 check a bare ID array, a prompt field and an input-ID field. The ordered echo must match the prefix. Status 84 is incomplete echo coverage, even if an observed ID was printed. An ID of 248,320 is invalid. Zero can be a real winner. Verify the finish reason against the stop set. Retain a failure if a server does not expose the required interface.

## Hardware traces

`verdict=NOT_RUN` for device qualification of the instrumented code at this revision. The checks described here exercise the host. Earlier captures from other builds remain tied to their own sources and receipts.

Build the optional probes on the qualified Linux host with the exact Tile tables for the evaluation revision. The Makefile assembles a private instrumented copy of the Q36 modules, then checks hook counts. Do not link it into production. Run `make -s "$OUT/capture"` from the source directory. With only the ID path and the job list on stdin, `"$OUT/capture" "$IDS" <fixtures/first.tsv` validates the plan without opening the device. A second argument, the model directory, enables device execution and creates `capture.bin`. Use only an authorized, exclusive GB10 window. A successful plan parse conveys no hardware result.

Each row contains prompt, length, execution mode and trace role. At most 96 jobs fit one capture. Paths 0 and 1 are sequential decode and ordinary packet prefill. Path 2 feeds a one-row packet after the packet prefix. Path 3 forces regular attention for that final packet. Paths 4 and 5 cross sequential and packet prefixes with the other final path. Modes 6 through 35 change which full-attention layers use the split path. See `qcSplit` in [capture.om](../capture.om). Every job starts from reset state.

Use an external operator receipt. Check the boot identity, client ownership, modules, PCI binding and override, kernel-log access and fault baseline before launch. Keep same-boot monotonic logs across context teardown and a drain interval. Reject log gaps, lost access, unexpected NVRM, Xid, GSP or AER messages, resets and ambiguous sensor coverage. Require distinct bracketing samples for a sensor delta. Record any service or driver changes and verify restoration after release. A hashable trace from a run with a failed close or health check is ineligible.

Full-head parity is tested before final rows are written. Successful hardware traces are conditional on it. Preserve the failed run and any `parity-failure.bin` separately. Frames 32 through 34 are diagnostic only. Codes 98 and 99 mean the failure record could not be opened or closed successfully. An explicit error attempts orderly teardown. An abnormal exit or signal still requires independent cleanup checks.

For interventions, use the plan accepted by the corresponding probe. The `bridge` probe substitutes saved states at the last position, `pulse` varies individual projection inputs, and `factor` changes the source of attention operands. Validate the raw jobs with `transfers`, `pulseplan` or `factorplan` respectively, preserving diagnostics on stderr. Compare both parent endpoints and the restored control. Preserve all intermediate winners, including an unexpected third winner. The first differing intermediate along an artificial substitution path can depend on the order of substitutions.

## Raw and imported jobs

Every frame begins with eight little-endian 32-bit words. In order they contain magic 826495825, prompt, prefix length, wire mode, layer, stage, type and element count. Types 1, 2, 3 and 4 are FP32, BF16, unsigned 32-bit and FP64. A job ends at stage 18. A projection-only file is the explicit exception. [frames.om](../frames.om) specifies sizes and duplicate exclusions.

| Stage | Quantity |
|---|---|
| 0 | Import metadata, once per sealed job |
| 1, 2 | Initial embedding and first normalized row |
| 3, 4 | Attention or GDN projections, then GDN convolution where applicable |
| 5, 6 | Attention or GDN output and projected result |
| 7, 8 | Residual and normalized router input |
| 9 | Numeric router scores plus the shared gate |
| 10, 11 | Eight selected expert slab ranks and weights |
| 12, 13, 27 | Expert activations and either weighted contributions or unweighted outputs |
| 14, 15 | End-of-layer residual and normalized row |
| 16, 17, 18 | Final norm, complete vocabulary scores and selected ID where available |
| 19 through 24 | Full attention keys and values at separate boundaries, optionally including both histories |
| 25, 28 | Shared gate as a weight or as a pre-sigmoid value |
| 26 | GDN coefficients |
| 29 through 31 | Additional captured operands used in matched-input diagnostics and interventions |

Stage 9 uses numeric expert IDs. Stage 10 uses ranks in lexical order of decimal checkpoint names. The comparator converts those ranks back to numeric IDs. For stages 11 through 13, compare the matched intersection by identity, retain both missing sets and measure slot changes separately. Slot 8 stays shared. Stage 27 multiplied by its gate estimates the contribution corresponding to 13. Prefill weights before the BF16 boundary, so this is a contribution comparison. A residual discrepancy alone cannot isolate the multiplication or the down projection. The input at stage 2 can precede packing. Reconstruct or capture the actual operands before blaming the next projection. A recurrent-state diagnosis also requires the convolution history and preceding state.

| Trace role | Scope |
|---:|---|
| 0 | Hardware head only |
| 1 | Hardware last-row layer trace |
| 2 | Last row with attention histories, limited to 1,024 tokens |
| 3 | Specialized 511-token bisection |
| 4 | Scalar reference |
| 5 | Partial producer observables |
| 6 | Independent layer-zero projection with no next-token claim |
| 7 | State or operand intervention |

`seal IDS MANIFEST PLAN RAW` writes the imported file. The plan contains prompt, length, wire mode and trace role for every job. Supply a fifth argument only for a projection-only file. Sealing prepends SHA-256 of the first n little-endian unsigned 32-bit IDs, SHA-256 of the pinned manifest, SHA-256 of the plan and four bytes for the trace role. Pairing compares the first two hashes, prompt and length. The plans can differ across producers. The importer cannot attest that the producer used these files. Bind the actual ID list, plan, request, checkpoint, raw output and producer to a successful external run receipt before import. An importer stamp alone is insufficient.

## Peer modes

`peer IDS RESPONSE [TWIN]` reads prompt, prefix length and wire mode. Mode 40 reads vLLM routes. Modes 41 through 44 are native SGLang hidden-state variants. The vLLM hidden exporter uses `hidden IDS RESPONSE [FILE]` and mode 45. Ask for the filename first and independently verify the cache path, digest, request identity and shape. The single-return suffix must be `-0.safetensors` or `-0-` plus eight hex digits and `.safetensors`. Never follow an unvalidated response path automatically.

SGLang modes 46 through 49 require the completions response and its separately obtained native twin. Mode 46 checks routes and the last hidden vector, 47 the 39 residual rows, 48 routes and those residuals, and 49 the last vector alone. A successful join establishes agreement of the winner, sorted scores and applicable routes. The sorted scores do not associate each nonwinning text fragment with its native numeric ID. Codes 119 and 120 indicate score disagreement. Preserve these failed joins. The corresponding modes 50 through 53 require a single response and explicitly record observations without a twin. Never pool them into the strict results.

Before treating a hidden vector as normalized, validate its location against the pinned producer and test its head gaps independently. `align IDS IMPORTED RESPONSE OUTSIDE` reads job, response kind and stage 14 or 16. It tests several normalizing and rounding conventions with the original outside weights. Agreement is a consistency check on the exposed rows. An internal stage that was never returned remains unobserved.

## Reading the results

`compare LEFT RIGHT` accepts rows of left job, right job and scope. The possible scopes are 0 for corresponding full layer traces, 1 for a complete head, 2 for 40 routing sets, 3 for the final hidden vector, 4 for 39 residual rows and 5 for 40 residual rows. Each partial scope also requires the reported winner. Missing required frames are errors. Run the appropriate self-check on each imported file before comparing. A zero exit does not assert closeness.

```sh
printf '0\t0\t0\n' |"$OUT/compare" ref.qcf other.qcf >layers.tsv
printf '0\t2\t0\n' |"$OUT/rank" "$IDS" ref.qcf other.qcf >decision.tsv
printf '0\t0\t0\n' |"$OUT/rank" "$IDS" ref.qcf vllm.json >vllm.tsv
printf '0\t1\t0\n' |"$OUT/rank" "$IDS" ref.qcf sglang-native.json >sglang.tsv
printf '0\n' |"$OUT/headcheck" "$MODEL/outside.safetensors" other.qcf >same-input.tsv
```

Here job zero in each file must be the same prefix, `other.qcf` must have a full trace and `headcheck` needs the FP32 hidden state and full FP32 logits. Report the winner, runner-up, top-two gap and each prespecified pairwise gap separately. Use `witness` for two fixed token IDs and two numeric expert IDs at a chosen layer. Report the maximum absolute difference, relative L2, cosine, ULPs of the binary32 projections, counts of nonfinite values, top-ten overlap and route membership. Do not compare absolute logits with log probabilities. Compare differences within a row. `routes` checks chosen membership and order, reporting ties and weight residuals. The weight residual has no pass threshold. `headcheck` requires a protected strict interval as well as winner agreement. See [the assumptions](FIDELITY.md).

The separate `attention` diagnostic compares exponent origins with fixed operands. Its probability-rounding bound relates two models. The device check uses a separate empirical threshold and can fail even when that bound holds. A first observed disagreement in an unbounded upstream calculation requires an independent test before attributing a hardware fault.

## Factual evidence

`records HANDOVER [ANSWER TOPICS]` reads the closed handover format under `fixtures/`. With the other two files supplied it emits per-record matches on stdout, a summary on stderr and alternative matching records on descriptor 3. Provide a tab-separated field selector (0 observation, 1 disposition), minimum duration and literal topic per citation group. The annotation is external. Inspect the actual prose independently. A literal hit cannot establish causation, completeness or semantic entailment.

The diagnostic recognizes the English introducers “Record” and “Records” with canonical numeric IDs and comma or “and” lists, case-insensitively for those keywords. It rejects tested ranges and ambiguous continuations. Avoid inferring zero unsupported claims from an unrecognized citation format. The footer, word count, duplicate uses and distinct uses are separate fields. Keep original blinded verdicts and failed responses unchanged.
