# Necessity observation receipt, 2026-12-13 UTC

[Role meanings, decision and procedure](../../NECESSITY.md)

Scope covers G10 and G11. All neural calls ran on the Spark CPU.
No gradients, no changes to the base model and no live Cortex writes.
Later G12 and G13 token sequences use other circuits and other panels.
Do not pool their counts here.

## Inputs and derivation

* `sites.tsv` contains 160 contiguous D records followed by 200 S
  records. Each has 10 tab-separated unsigned fields. Columns 1 to 5
  are panel (0 or 1), zero-based position, class (0 direct, 3 repeat,
  4 prose), parent correct and A correct. Correct means actual argmax
  of the whole vocabulary. D columns 6 to 10 are common alone correct,
  contrast alone correct, neuron 1120 positive, logit vector changed and
  unused (2). S columns 6 to 10 are sparse A correct, B151 correct,
  unused (2), dense A changed and exact dense/sparse equality. The
  extractor compares each binary64 word before setting the last bit.
* `samples.txt` preserves four sweep counters. First come two sets
  of 260 eight-token contexts, then two sets of 2,048 single tokens.
  Columns 9 to 14 give positions, residual width summed across positions,
  attention width, FFN width, positive FFN count and live attention count.
  `pair-hashes.tsv` contains their batch IDs and paired SHA-256 digests.
  The equality test checks the recorded commitments. The streams were
  compared during the original run. The released digests alone cannot
  regenerate those streams.
* `schedules.txt` holds the two 16-field telemetry records for the
  alternating traversal, then the scanner row for specialist 14. The
  tenth and eleventh fields give loads and payload bytes. The scanner
  row lists ordinal, physical layer and nonzero weight counts in attention
  inputs, attention output, FFN input and FFN output in that order.
  `numeric-words.txt` and `gain.tsv` preserve the edge-case encodings
  and gain-control comparison. The first line of the former shows the
  adjacent gains. The other four show the response to infinity, NaN,
  negative zero and the smallest positive subnormal. Fields 2 to 4
  of the latter give sites, changed residuals and changed logits.
* `facts.tsv` uses one canonical line per role with ID, five observations
  and a source-manifest SHA-256. See `roles.tsv` for labels. The test
  independently derives the first six fields and checks the full
  SHA-256 of each line against `keys.tsv`. The numerical roles include
  fixed layout and experimental constants. For example, width 384,
  one row and 4,096 logits per site follow from the specified experiment.
  `SOURCES.sha256` records the 11 required G11 input files relative to
  the original experiment. The larger experiment manifests include
  machine-local references. Only their commitments are in the capsule.

A holder of the G11 `connect` directory can rebuild the observations
with the two executables compiled in the linked procedure. Run this
with `d` and `p` set to absolute paths.

```sh
sha256sum --quiet -c "$d/SOURCES.sha256"
"$p/measure" sample D/labels D/arm-2/hid D/arm-0/logits A/D-full/logits \
    A/replay/D-both.logits A/replay/D-gap.logits S/labels S/arm-0/logits \
    A/S-full/logits A/sparse/S-full.logits B/run-S-151-0/S-151.logits >"$p/sites"
cmp "$d/sites.tsv" "$p/sites"
```

Label records are 8 little-endian words. Each hidden record contains
384 residual values followed by 1,536 rectified features. Each logit
row contains 4,096 binary64 words. Truncation, trailers, non-finite
logits, inconsistent pairs and swapped sparse inputs are rejected.
Without those artifacts the portable results cover extraction from
observations, compilation, framing and proof checking. End-to-end
regeneration of the neural measurements from this repository alone
is unavailable.

## Checks

| Check | Observation |
|---|---|
| Source audit | Eight distinct G10 and G11 manifests referenced by nine facts rechecked on Spark |
| Seeded builds | Repository pin and Harness pin produced identical sites, counts and 1,408-byte packed records |
| Tamper suite | 37 rejections, including a changed edge with a freshly computed seal |
| Independent readers | Halo AArch64 and x86-64 under emulation verified framing and seal with Cortex disconnected. The Immortal pattern reader also accepted the capsule. |
| Mac | Local arm64 binaries reproduced the packed bytes, roles, edges, keys and counts. The short record failed with 61 and swapped evidence failed with 65. |
| Proof model | Lean 4.36.0 on Spark, 11 observation and 7 conditional identity declarations |
| Deployment | No registry entry, no capability promotion. GPU NOT_RUN. |

The Halo reader verifies the seal. Its input omits the underlying
measurements. `attest` adds a pin for this observation set. External
behavioral replication and verification of the full native evaluator
remain separate work. A caller must reject any failed process and discard
its output.

- sorry_count: 0
- native_decide_count: 0
- axioms: [propext, Classical.choice, Quot.sound]
- broken_model_controls: 6/6 refuted

Both Lean suites use Std. The allowed axioms above describe the union.
Individual declarations and dependencies are in `axioms.txt` and
`silent-axioms.txt`. The same obligations were checked with the Lean
Harness. The negative proof fixtures intentionally fail and are kept
outside the proof directory.

## Pinned identifiers

```text
parent         f9d54a025c6c8bbf80d95060726c781c0d273d049bb533269bd1b3a8f1dada3a
suffix         7c2834bb5e83d47bc20ca416b6120fc70e329094cceaad8bd54dbfd4bd6d5341
facts          024e3122067bbe146039d99cd15c1247276d0663ac99051a7fcdc509963780a3
ompt01         ce7fa3eb94e4fd3be5383fbe10907cc9effbd8be17d3e7de939b1b655d8d1aa6
payload        6580f801959077965dbda99f0daa433a0a44581ffd6797db825edcb9ec62f316
repo-omc       6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173
harness-omc    34d611ca0415eab1728d3234911d90e74af17ba9ab0c581d559f48274d7ca6d3
mac-omc        31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72
halo-revision  c71a573502cef4091d976e8e22b715d8a3a62dba
```
