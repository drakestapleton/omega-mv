<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# OMK-M Turing trial 1

Frozen measurement plan for a local CPU experiment. The question is whether a search instruction discovered by OMK-M pays for itself on different Wikipedia text. The 10 MB pilot already showed a smaller program and a larger indexed archive. That pilot is development evidence. This plan fixes a new comparison before fitting the six trial models or measuring their validation and test losses. No universal compression, prize, hardware energy, reasoning or intelligence claim is at stake.

## Data and ordering

All offsets are zero based. Each slice is independent. Pass its raw bytes in original order to OMK-L `record` with exactly `wiki.omkl`, with no article repair at the boundaries. Every encoder and decoder must reproduce the original bytes. One observation is one original byte. Each predictor estimates the bits of its own lossless program encoding. The transformed bit counts can differ, so divide Turing gain by the same original byte count in every arm.

| Part | enwik9 offset | Bytes | SHA-256 |
|---|---:|---:|---|
| Discovery | 0 | 10,000,000 | `5985c81c39d927ae0e169625790ca4d9e7d1531270c8b09ad73176a375bb3d97` |
| Selection | 30,000,000 | 2,000,000 | `0b7e9059bf2f09208e1c2b54902ab1cbeae736bc2e3b4c3d9933e2dfc0bc73c4` |
| Sealed | 777,000,000 | 10,000,000 | `4711f4db11de51930971cc7851f8e581dc3f399fe86d16fff533a501b996a2e4` |

Only commitments were taken from the two new slices. Test query history for this trial is NONE at registration. enwik9 is a public benchmark. Earlier unrelated full-corpus compression ran over these bytes. Blinding here is procedural, local to this trial. No claim about unfamiliarity to other people, systems or corpora follows. Open the test only after both selected models, all baselines, tools and controls are frozen. One scoring pass per distinct model on the test, even when the arms select the same model. Share identical results. Never tune on those results. A revision needs a new registration and a disjoint test.

## Shared background and closed models

G consists of the pinned seeded OM-2 compiler `7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7`, VM and file formats, the evaluator and reference coding algorithms, the six candidate menu positions, fixed budgets, selection protocol and these public conventions. Use the checked Turing scorer `3045ec6842895b6d2831b6988bbbb313d87152f3e4b31682bfc9f9a6add5fce4` and Omega Turing arithmetic. No Wikipedia text, trained probability, dictionary, fitted program, query answer or secret side input is available for free to the test decoder. Common code is excluded from both sides. Report this separately from standalone contest size.

Charge 8 times the exact byte length of each self-delimiting model. The model has a 16-byte header containing type, search limit, length and integrity information. Include the entire executable search policy when present, full OMKL01 basis with all base and learned rules, then the predictor. The policy is charged even though a decoder can skip it. The test packet has 16 bytes for lengths and integrity plus a terminated arithmetic stream. Charge the 128 packet header bits to data. Count every model once per message. The byte length prefixes make concatenation unambiguous. No unpaid fitted constants, omitted definitions or online refitting.

B is the unmodified recorded program with the full basis, no policy and a binary prefix tree for the 8 bits of each main byte. For each internal node, freeze binary Q16 Krichevsky-Trofimov add-half probabilities from discovery only. Charge 255 two-byte probabilities. Include two alternatives on the original program, uniform bits with no probability storage and one global KT binary row with two bytes. Candidates use exactly B's tree method on their rewritten discovery programs. No state carries across message boundaries. A tie predicts zero for binary FP and FN counts. These counts are diagnostics on each representation's bit decisions.

## Candidate menu and matched selection

`wiki.omkl` SHA-256 is `35fb30752b273fd96a7fe7c2ec7b6f93887956a0605d2d1f895b32d399615b0a`. Build S0 from `policy.omkl`. S0 is `30c50f9c562a34abfc69ba67a26150fcb2298f05117fc8599e3a3c11172fdea8`. Generate S1 by running `omkm propose` on discovery with S0. The pilot's expected S1 is `7fdee01d4a15f98a03ad98775d7b8a5ef843872c10068f355f1a53f788ff582f`. A change to this relationship invalidates this registration.

Use IDs 0, 1, 2 for S0 with 1, 4 and 12 attempted rewrites. IDs 3, 4, 5 use S1 with the same limits. Each starts from identical discovery bytes. The extractor chooses the largest repeated nonoverlapping byte saving, breaking ties by encounter order, requires strict program shrinkage and a positive resource-adjusted local saving, and stops at rejection. Locally charge one byte per 128 incremental VM instructions and per 65,536 checked bytes or pattern probes. This engineering price is separate from Turing gain. Charge the same costs to both selectors. Fit all six exactly once. No rule generation during validation or test.

A trusted oracle compares two candidates on selection data by total ideal description length, then smaller ID. Only a one-bit preference is visible per query. Both arms start from a uniform distribution on all 720 strict orders of six candidates. Five different unordered pair queries per arm, unit cost, no replacement. Eliminate inconsistent orders after each response. Active maximizes exact binary split entropy in integer microbits among remaining pairs. Break ties by lexicographic pair. Random samples uniformly from remaining pairs with SplitMix64 initialized to `0x4f4d4b4d00000001` and rejection sampling. Choose the ID with the most remaining orders ranking it first, ties to smaller ID. Keep both frozen choices regardless of outcome. Record all queries, selection count 6 and exact model lengths. This is one matched comparison with a fixed seed.

Count semantic work inside Omega. Per fit or transfer allow at most 16 MiB input program, 16,384 definitions, 8,192 distinct pattern keys per round, 134,217,728 probes per run, 33,554,432 VM dispatches per evaluation, 8,388,607 allocated expression nodes and 128 Mi binary branches per program. Bound selection work to 100,000 order comparisons per arm, apart from constructing 720 permutations and the final 720 top votes. Count the byte input, probes, checked bytes, VM dispatches, nodes, fitted branches, prediction branches and selection comparisons separately. Reject any exceeded bound. Time and peak resident memory are host measurements.

## Frozen test and rejection

Compute `T_ideal` in integer microbits with `turing_score bits` against B and both alternatives. Include both model lengths, data costs, gain, observation count and specific gain. Independently compare the integer calculation. Require byte-exact decoding and canonical re-encoding. Check arithmetic payload length against ideal data cost excluding the common 128-bit header. Allow at most `12 + ceil(binary_decisions / 8192)` bits absolute difference for finalization, padding and finite precision. Report measured bytes separately. No T/J claim.

Keep the incumbent for the Turing profile unless the active choice passes every correctness and budget gate and strictly beats B on both ideal and actual total length. Report active versus random even for a tie or loss. For the separate indexed archive retain the original unless the actual OMKL02 file shrinks including the policy and every required query remains recoverable. Report regressions in VM cost, memory or any other representation explicitly. This experiment cannot promote itself to a production system.

Run a fallback-to-B memorizer charged for the entire discovery slice, predict identical test data and require gain at most minus 80,000,000 bits. Use a separate null world of 1,048,576 uniform pseudorandom bytes from SplitMix64 seed `0x4f4d4b4d00000002`, emitting each word least significant byte first, inside one OMK-L literal with the base grammar. Compare both frozen choices against the uniform alternative. Require nonpositive null gain. Verify invariance under source identifier renaming and input chunking. Preserve a failing example for semantic drift, malformed packets and a rule costing more than it saves. Record failures even if the main result is positive.
