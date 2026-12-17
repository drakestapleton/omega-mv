# Why M2 has no energy ranking

**FAIL for factual qualification.** No engine has three eligible trials. No efficiency ratios, energy per valid answer or winners can be reported. [Numerical verification of Q36](RECEIPT.md) answers a different question.

## Original 256-token workload

The [registered protocol](../../../bench/energy_h2h/PROTOCOL.md) and benchmark sources at `3c04431792dc2e78c0909ec06fce9c345c828de3` are unchanged. The cold answer, ten steady answers and excluded repeat must all stream completely, give correct usage and demonstrate a natural stop. A length finish fails. Both exact evidence and a review of the answer's factual claims matter.

| Engine | Windows retained for the three-attempt check | Disposition |
|---|---|---|
| vLLM | `20261217T140005Z-c045a2`, `20261217T143757Z-9778a0`, `20261217T155620Z-3ea2e3` | All three rejected |
| SGLang | `20261217T141037Z-7bee75`, `20261217T151010Z-c8b999`, `20261217T152813Z-fc5894` | All three rejected |
| Omega before repair | `20261217T132430Z-a8da9a` | All 12 streams contained only token 0 |
| Omega after repair | Numerical and HTTP diagnostics only | Both prompts reached the cap. Repeated energy trials remained gated |

All 72 saved vLLM and SGLang responses from those six attempts, including the excluded repeats, reached the token limit. The native reducer rejected all six tables with `UNGROUNDED_ANSWER`. The extra SGLang attempt `20261217T144919Z-4131e5` also failed its post-window sensor check and is preserved separately. No samples were spliced between attempts. A bounded diagnostic client retained rejected streams, marked length as ungrounded and returned 4. Transport timeouts were extended to capture the slow failing path. Neither this accommodation nor the original Omega server's erroneous `stop` made any run eligible.

## Separate 1,024-token qualification

The operator authorized one matched qualification, with three fresh trials per engine conditional on all three passing. The only workload change was the common generation cap. The separate frozen protocol SHA-256 was `841777438b9173f04dd024cb9b8b7f30cf3e3776d75df38e8409801ad5fcf02e`. The diagnostic and strict clients each passed six controls. The separate reducer passed eight self-tests. This qualification has no measured energy denominator.

The model was Qwen3.6-35B-A3B-FP8 revision `95a723d0`. The clients sent the same two source packets, nonce format, evidence request, temperature 0, top-k 1, thinking disabled and streamed usage. All engines used a 131,072-token context. Each started with model file residency measured at 0.0% and handled one request at a time. vLLM disabled prefix caching, SGLang disabled radix caching and Omega reset recurrent state for each turn. The two reference requests were answer IDs 1 and 3. Answer 11 and its identical repeat tested cache behavior.

Captures yielded the same ordered four request bodies for every engine. The SHA-256 of each newline-delimited body file was `7fb869d69aa0c1079b38a917382ac9f585c567eaeb0a14ef177b83269b07472f`. The servers agreed on 5,454 and 5,422 prompt tokens, and 5,423 on the repeated request. All six primary responses stopped naturally and matched the required final evidence line. Completion token counts include the server's stop accounting.

| Engine | Qualification window | Completion tokens 1 / 3 | Answer 11 / repeat TTFT in ms | Grounding |
|---|---|---:|---:|---|
| Omega | `20261217T165003Z-f6097e` | 313 / 508 | 5,384 / 5,426 | FAIL |
| vLLM | `20261217T163507Z-21b8c1` | 596 / 459 | 1,721 / 1,081 | FAIL |
| SGLang | `20261217T162811Z-b4e715` | 504 / 374 | 1,389 / 785 | FAIL |

The repeat latencies passed the registered half-time test. That test cannot exclude all cache reuse. Both vLLM responses to answer 11 gave eight minutes where the evidence requires seven. The client rejected both with code 7.

## Review against the source records

The agent reviewed anonymized responses against the original records and sealed decisions before matching them to engines. The decision file SHA-256 is `2762074b13b8e7dfe2cb3bbd313149afb3a177a01cd53266046c0213f0f91e92`. No independent human review is claimed. These examples from the second prompt disqualify each arm on their own.

| Engine | What the answer claimed | What the cited records say |
|---|---|---|
| Omega | Records 115 and 165 support a timestamp-ordering diagnosis | 115 reports status-page lag. 165 describes a replayed alert. |
| vLLM | Records 105 and 165 support a traffic shift and clock ordering | 105 concerns overlapping maintenance. 165 describes a replayed alert. |
| SGLang | No stable resolution was recorded. Record 161 supports a cross-site baseline comparison. | 101 reports stability after verification. 161 records overlapping maintenance. |

On the first prompt, Omega proposed two reversible actions with limited in-body support. vLLM claimed an unsupported problem at a comparison site. SGLang proposed reverting a preservation procedure for which the packet showed no change.

The 256-token allowance prevented these completions. Increasing it let the answers finish, but unsupported claims remained. The conditional nine trials are **NOT_RUN**. Any later attempt needs a new recorded decision or a genuine correction followed by a fresh common qualification. Keep both sets of responses and their rejection reasons intact. M3 remains on hold.

## Reproduction pins

| Item | SHA-256 |
|---|---|
| Prompt 1 | `24e9bfb3d29a9d5014993f49c53683356083223c7930106b7d015d3e3628739f` |
| Prompt 2 | `7655b73d9698488c4fa45a5ec6e062c1f933ba4c59db6309e234553c3b5f4e2f` |
| Ground truth | `613ca0e128e0fcff3903a821c858da77ae2319060186b1a7b5cbf899f373b06d` |
| Omega qualification binary, `25150ebe6` | `e7120d9d9491720353fed088b949da0522a1d67f416074493aeeac3e067441ff` |
| vLLM container image digest | `4a2f33a884222f7049b983263ad9976f89452bb81affecf5b67d89ad35c1bc31` |
| SGLang container image digest | `f832b5c39559c9caa900b22ad37c76fcce66470676855c42052102c537812f1f` |
| Qualification client binary | `ba84732f5ed9d74a61a7ce01adb551c1c2f82a9d8fe54f946b031bb5f1a01c29` |
| Strict client binary | `fd75967b0c372ee3609d52bf978f0ddda0fd843b98f214442d8239b29a28ebda` |

Raw requests, answers, network captures, sensor data and host details stay with the operator. The HTTP checks on the later UTF-8 framing build are diagnostics and cannot be substituted into this qualification.
