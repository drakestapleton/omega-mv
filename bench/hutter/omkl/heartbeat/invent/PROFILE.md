<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Can a short OMK-L program improve discovery?

The six-generation experiment is complete. Its referee is fixed by commit `253b1e8287430a60b3538dd278e5f87ca923d39a`, binary manifest SHA-256 `53753420364edff37e177392a18c3de5e9a77ae9457a38576d018ba662bc98b8`. This second measurement is registered before the first scored search. All fourteen draws are NOT_RUN at registration. The disclosed software test uses only shard 21. It does not supply learning data.

## What the machine can change

A policy is a short OMK-L expression. Its result names a ranking expression, the minimum improvement on a disclosed Wake batch and a maximum number of proposal replays. An instruction interpreter in `invent.om` can only ask for the next replay, nominate an already tried rule, or abstain. It cannot see the gate, direct the generator, change the simulator or alter a score.

Learn from the prior menus and paired replay rows. Mark each measured admission as 1, measured refusal as 2 and untested nomination as 0. A successful policy must recover known wins. Treat a choice without a verified win as unsupported, including an untested alternative. Unknown rows have no positive credit. This conservative, censored training target can miss good alternatives. Prefer, in order, more recovered admissions, fewer unsupported nominations, less simulated replay work and shorter expressions. Keep the first exact tie. The replay is counterfactual over previously paid rows. New trials must purchase actual replays.

| Feature | Value from the Wake menu |
|---|---|
| 0 | Original order, with higher priority for an earlier row |
| 1 | Occurrence count |
| 2 | Occurrences in failed searches |
| 3 | Cost and failure weighted pressure |
| 4 | Number of underlying actions added |
| 5 | Different underlying actions in the addition |
| 6 | Length of the retired rule |
| 7 | One if no rule is removed, zero otherwise |

Enumerate the eight leaves, all 36 sums and 36 products with repetition, and all 64 ordered ratios `floor(1024 X / (1 + Y))`. For each of 144 expressions try margins of 1, 24, 48, 96, 192 and 288 additional forward solutions out of 1,536, and replay limits of 1, 2, 3 or the whole menu. Ties within a ranking retain menu order. Nominate the first rule clearing its margin and strictly reducing paired Wake work. With no qualifying rule, abstain. There is no feature for a specific motif, seed, task variant or gate label. The interpreter, hypothesis space and objective are human choices.

## First fit and controls

Use just the first six generations, with one certified win. The 2,433-byte training projection has SHA-256 `e4688813bdd7f3a91ab29721de2bf73f779068a619b7e3755e73c34181f919bf`.

| Policy | Operation | Size |
|---|---|---:|
| M0 | Original exhaustive selector, required to match `refactor select` exactly | 47 B |
| C1 | Learn only the stopping rule on the original ordering, test 24 configurations | 48 B |
| M1 | Learn ranking and stopping from 3,456 programs | 47 B |

C1 requires 192 extra solves, with at most two trials. M1 chose the product of features 4 and 7, a margin of 48, and one trial. Its OMK-L bytes have SHA-256 `93e8c69b4cbf3180d5b7e19f6ec16c4061afdaf84c1661c1ba07014a10b7cb20`. In a cold search feature 7 is always one, so this strategy simply tries the first longest addition. On the historical records M0, C1 and M1 would all recover one win at replay costs 92,973,080, 22,235,431 and 10,104,683 respectively. This comparison is training fit only. Count the synthesis workload separately and again in the amortized comparison.

## Test in two independent blocks

Give all policies the same base language, frozen three-operation solver, Wake batch, pressure menu of five and allowance of at most five paired replays. Competing policies have to buy their own scores. Freeze every selection and all predictor checkpoints before the holdout draw. If policies nominate the same language, reuse the exact paired gate computation and charge their own program, trace, table and replay work. The evidence package keeps every test even after a refusal. The unchanged proof, retention, pricing, prediction, Cortex and timing code is taken from the [first protocol](../PROFILE.md). There are no promotions to a live service.

Draw a new Wake seed and independent frontier and depth-audit seeds for each shard. Shards 7 through 13 and 14 through 20 each use the six observation permutations `123 132 213 231 312 321`, then a uniform control without transition bias. The mapping acts after the Markov transition and before computing the goal and suppressing duplicates. The referee receives ordinary base actions. Identity must reproduce the original generator exactly. Some permutations are distributionally symmetric. These are fresh problems from one bounded family, with deliberately changed transition statistics. The sample size for reliability is seven independent searches per block. Counting individual programs as independent searches would overstate the evidence.

First compare M0, C1 and M1. Then append the seven complete menus and disclosed replay scores from M0 and the observed admissions of all three policies to the first six histories. Refit once with the **same** synthesis code, producing C2 and M2. Freeze them before the second block. Compare all five on fresh instances. The second block tests new examples of the same variants. Record equality if a fit repeats its predecessor. Keep the second block for evaluation throughout this comparison.

## What would count

A discovery improvement must preserve all of the predecessor's successful searches and find at least one verified upgrade, with fewer proposals and lower search cost in aggregate. Report both the raw replay spend and replay plus synthesis and policy evaluation proxy steps. Also report the actual storage difference and charged work of every proposed language, including rejected ones. An abstention pays for its replays and has no gate win. Shorter search with fewer accepted upgrades fails. Compare the learned ordering against the learned stopping-only control under the same criterion. A tie there leaves the ranking effect unresolved. Do not count a win from easier accounting as stronger reasoning.

For evidence of successive discovery gains, M2 must improve on M1 in the second block as well. A repeat or regression rules out that claim here. Training search takes place within a fixed, bounded interpreter. Nothing in this design can certify arbitrary self-modification or general intelligence.
