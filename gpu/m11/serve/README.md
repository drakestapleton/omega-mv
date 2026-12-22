<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# M11 text chat on a dedicated GPU worker

Build a bounded OpenAI-compatible chat worker for the [Qwen3.5 122B A10B FP8 checkpoint](https://huggingface.co/Qwen/Qwen3.5-122B-A10B-FP8/tree/a099dee70ccfcd8d5dda56aaa0b60cb8ecadabc9). The service listens on 127.0.0.1. The worker has one execution lane and loads weights for each request. It is suitable for qualification. No public service, throughput advantage, or resident model is claimed here.

## Reproduce without a GPU

From this directory on Linux AArch64 with the seeded compiler, Inspector, a sibling omega-evidentia checkout and its installed tools, Bazinga, QEMU and Bubblewrap (plus Lean 4.36.0 only if replaying the historical `Demand.lean`/`Admission.lean` checks; new proofs use Evidentia OMEV02), run

```sh
make profile headers verify preflight
```

Use a fresh absolute `OUT` for each run. The first two targets download the tokenizer, metadata and one MiB per shard. `headers` checks those prefixes before creating sparse files of the declared lengths. They are only inputs for the plan tests. Keep them separate from real weights. Given those inputs, the verification targets work offline. No target creates a paid resource.

The chat ABI uses text-only `POST /v1/chat/completions`. Supply the exact model ID and a list of at most 64 messages. An optional initial system message may precede alternating user and assistant turns ending in a user message. Text gets ASCII whitespace trimming, NFC and the native tokenizer's BPE. The non-thinking assistant prefix is fixed. Greedy decoding accepts zero temperature, `stream: false`, and one of `max_tokens` or `max_completion_tokens` in 1-4096, default 64. The request limit is 983040 bytes. Prompt plus generation must fit 131072 token slots. The worker refuses unknown or duplicate fields, unsupported roles, embedded control tokens and requests it cannot plan. No default prompt is substituted.

The gate compares two one-word variants, multi-turn Unicode and the exact boundary with one output slot. It checks the actual OMPLAN04 header and every input token. It tests both vendor packets with host devices hidden. The NVIDIA driver-open refusal and AMD missing-device refusal are expected. The AMD node selector has a separate unset control. The arena estimate follows the existing H200 launcher's allocation order with 256-byte alignment and 4 GiB arenas, allowing 4 GiB for other uses. It does not measure fragmentation, context overhead or live memory. The 128K check ends before GPU execution.

## Measure transfer demand offline

Run `make verify-meter` in this directory with an empty absolute `OUT`. This builds the native meter, a separate Linux fetcher and the x86 binaries under `$OUT/bin`. The check runs with no provider access. The timeout and length tests use an isolated transfer fixture. Only the test child writes sparse data. The fixture with all 44 lengths satisfied fails its first content hash as intended.

```sh
"$OUT/meter-tests/meter" plan 168
"$OUT/meter-tests/meter" plan 900
```

The total is 127,185,535,671 bytes for five metadata files and 39 shards. To finish in 168 seconds the files would have to grow by an average of at least 757,056,760 bytes per second. At 900 seconds the minimum is 141,317,262 bytes per second. Both numbers omit retries and time for startup, verification, inference and deletion. No measurement of the first failed download's byte count exists.

[Demand.lean](Demand.lean) checks the two rates, arithmetic bounds and an illustrative 1,200 s lease at 447 cents per hour with 120 s of extra allowance. The offline broker test accepts a 164-cent hold for that example and refuses 163. No spending authority follows from this example. The native [proof emitter](demand.om) rebuilds the byte totals, products and rounding slack as little-endian decimal column equations. The kernel checks 599 declarations with no axioms and rejects two bad columns. The aggregate interpretation and link to the file manifest rely on the pinned inputs, the emitter and the independent Lean checks. The proof covers arithmetic only.

```yaml
lean_version: 4.36.0
sorry_count: 0
native_decide_count: 0
axioms: [propext, Classical.choice, Quot.sound]
broken_model_controls: 3/3 refuted (REFUTED_AS_EXPECTED)
```

## On an allocated, dedicated x86 Linux machine

Make a private working directory. Copy `files.sha256`, `model.curl`, the x86 `bin/serve` from the build and the original M11 x86 bundle's `bin/emit_plan_moe` and selected launcher there. AMD also needs the bundle's `hsaco` directory. The GPU kernel driver and the normal device permissions for that host are required. Supply the verified full model under `model/`. For a cold transfer, also copy `shapes.tsv`, `bin/fetch` and `bin/meter` from the same revision. Start the fetcher in a fresh private working directory with the full transfer allowance in seconds, for example `bin/fetch 900 > fetch.tsv`. It creates `model/` exclusively and passes the pinned config to the system curl client. A timeout closes its direct child, returns 124 and retains partial files and a final sample. Preserve `fetch.tsv` in the result bundle even on failure. The worker authenticates the file list and runs the host's SHA-256 checker on ten disjoint groups before binding in live mode. Keep the input tree immutable for the entire run.

The monitor accepts 1 through 3,480 seconds. It samples every five seconds and on exit. `bin/meter observe 900 30000` inspects an existing directory with a 900-second limit and 30,000 milliseconds elapsed. Rates reflect visible file lengths. The remaining-time estimate assumes steady progress. Missing rates appear as `NA`. A zero return with `LENGTHS_ONLY` means all expected sizes were present. Only the server's SHA-256 checks admit the weights.

```sh
bin/serve nv model 18679 100
```

For a qualified AMD node, replace `nv` with `amd` and append the numeric node chosen by the operator from the launcher's discovery output. The last common argument limits total connections. The worker exits after a 30-second idle accept timeout. Keep the listener behind managed ingress with authentication, cost controls and a request deadline. The check mode `bin/serve check model 18679 8` has no GPU path. It returns an empty model list and a 503 for successfully verified plans.

```sh
curl -fsS -H 'Content-Type: application/json' --data-binary @cases/c24.json http://127.0.0.1:18679/v1/chat/completions
```

`GET /healthz`, `GET /v1/models` and `GET /metrics` report worker state, model availability and counters. A 200 completion requires successful emitter and launcher exits and agreement between step records and final IDs. The service truncates at the first stop token, keeps computed batch size separate from visible content tokens, and rejects inconsistent logs. The NVIDIA launcher's final zero duration carries no decode interval. The AMD scalar path includes forced prompt steps in its timings. Completion timing excludes startup, transfer and caller network time. A one-token batch has no decode interval and reports zero rate. Sampling, streaming, tools and multimodal content are outside this interface.

The separate `chat audit` and `chat replay` tools operate on saved stdout. Only the AMD 122B fixture is used for the sample JSON replay. The NVIDIA 35B fixture tests transcript syntax and stop handling. A transcript alone cannot certify the prompt or model identity. The live service has no fixture mode.

## Evidence

The OMEV02 admission profile proves the bounded rate decomposition and budget split for the 270-second qualification plus its 120-second allowance. Lean independently checks the rounded hold, token counts and table offsets using natural numbers. The two checks do not establish provider timing or kernel correctness. The first on-demand H200 attempt with this 122B worker verified the admission and dry launcher. Its model transfer timed out after 168 seconds. Generation and public serving remained unmeasured.

Lean 4.36.0 checked nine declarations with `#print axioms`. The four numeric admission checks were axiom-free. The five symbolic bounds used the two standard axioms recorded below. The gate refuted a 48-cent hold. The independent Lean check also refuted a proposed 131070-token upper bound for the prompt.

```yaml
lean_version: 4.36.0
sorry_count: 0
native_decide_count: 0
axioms: [propext, Quot.sound]
broken_model_controls: 2/2 refuted (REFUTED_AS_EXPECTED)
```
