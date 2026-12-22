<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Numerical tests and limits

Protocol Q36-C1. The pinned inputs, historical winners and short controls were visible during development. The 511-token and full-prompt direct reference outputs were still unobserved when this analysis plan was written. The hardware captures, including the interventions, are diagnostic data. This is a local protocol with a single operator.

## Which quantities can be compared

* Compare the same ordered token IDs at the same position. Require exact equality of prompt IDs, the physical checkpoint manifest, the text-only input shape and the declared causal prefix. Reject nonfinite values and incomplete traces. Record hidden details of engine masks, positional offsets, cache contents and parameter transformations as unobserved unless captured. A public interface agreement cannot establish those details.
* Measure FP64 error on the last input row of every exposed layer. Use all positions to compute the reference state, including the entire causal prefix at each full-attention layer. Treat direct FP64 evaluation of stored E4M3FN weights and inverse scales as a reference for the corresponding real-valued equations. Profiles with rounding are separate experiments. The checkpoint does not specify one universal reduction tree or attention tile size.
* Report a maximum absolute difference, relative Euclidean error with the first stream as denominator, cosine, maximum ordered float32 ULP distance after conversion, nonfinite counts and the first changed coordinate. Compare sets and order separately for routing, the ten highest output scores, the winning token and the gap. When top-k log probabilities are all a server exposes, compare gaps and identities. An unknown additive normalizer prevents an absolute logit comparison.
* Repeated captures must match on each reported observable to support repeatability in the tested configuration. For instrumentation compare with the original server configuration on the same fixed IDs. If a tap changes the output, report the instrumented run separately. No claim about identical arithmetic follows from equal winners.
* A large downstream deviation is a discrepancy to isolate. Test one operation on matched operands before assigning the error to it. For empirical rankings show the per-prefix values for all eligible systems. Do not award a universal win or an energy rank.

## Same-input language head

Evaluate every BF16 row of the original language head on the recorded FP32 hidden vector with a serial FP64 sum. Compare with the GPU full BF16 path, preserving the observed screened winner separately. For a 2,048-input dot in the checked Omega path the longest accumulation chain has 64 fused multiply-adds and five binary additions. Use a conservative 70 roundings. With u32 = 2^-24 and u64 = 2^-53, let gamma(k,u) = ku/(1-ku). Under round-to-nearest with no overflow, missing contributions or resource faults, use this absolute diagnostic bound per row.

    (gamma(70,u32) + gamma(4096,u64)) * sum(abs(weight * input)) * (1 + 1e-12) + 1e-30

The multiplier covers the small FP64 error in accumulating the absolute mass. The floor is conservative for ordinary underflow on these data. This test assumes the finite FP32 input and the correctly decoded BF16 weights. A mismatch outside the bound prompts investigation. An in-bound value alone does not establish implementation correctness. Separately check that the lower endpoint for the scalar winner exceeds the upper endpoint of **every** challenger. If intervals overlap the certificate is inconclusive. Report the actual winner in either case.

The Evidentia result is for exact scores shifted onto a common nonnegative integer grid. It proves that a strictly positive residual margin survives subtracting the leader loss and adding the challenger gain. The numeric program performs the interval test using FP64, with a separate conservative allowance. Floating-point arithmetic, GPU scheduling, rounding modes, supplied file identities and the mapping into the theorem remain empirical obligations.

## Experimental interventions

Start with a common prefix and reset state. Compare the last row in a single large prefill, a split final packet, and a single-row packet with regular attention. Model the two exponent origins independently while retaining the same rounded input operands. Compare with a deliberately shifted KV group. Isolate single-coordinate changes by maintaining endpoints with unequal decisions. A change on an interpolated input is a witness of local sensitivity. It cannot prove that a coordinate alone accounts for the difference between the two unmodified executions.

Preserve the original grounding decisions and the earlier short-budget failures. No timing or energy comparisons from correctness windows.
