# One on-demand H200 qualification

On 14 December 2026 the seeded runner selected a single H200 in Atlanta,
uploaded a 400,522-byte compressed bundle, ran 20 Hopper kernel checks and
destroyed the instance. All 20 passed. The NVIDIA driver reported no new
Xid messages across the test interval. The runner estimated 11 US cents.
The provider account and independent CLI inventory were empty afterward.
This was a bounded SM90 kernel test. There was no 122B model, throughput
comparison, AMD run, spot purchase or hosted inference service in this job.

## Replay without renting anything

On the Linux AArch64 host, run the following from this directory with
the pinned compiler, inspector and native Evidentia kernel installed.

```sh
make verify OUT="$(mktemp -d)"
make inputs OUT="$(mktemp -d)" EV=/path/to/omega-evidentia
```

The first command checks the file hashes, proof, changed manifest and the
pinned OMEV02 root. The second also rebuilds all five bundle inputs,
compares them to the hashes checked on the remote host and rejects the
one-unit slack error in the budget proof. The `EV` checkout used here was
`61ed15d6327b2b7d549f6ea6c8b55175175ea467`. Archive metadata is outside
this reproduction. The recorded runner and assembly were matched byte for
byte against the clean source commit named in the JSON file.

## What the receipts establish

[The quote](quote.tsv) was restricted to Hopper for a Hopper-only payload.
[The runner](../../tools/do-gpu/README.md) placed a 53-cent reservation
before creating the instance. On the remote host it checked all five
input hashes, verified the 54-declaration native budget proof, rejected
the changed slack, ran `hopper --dry`, checked the device, then ran
`hopper --kernel-test` between two kernel log reads. The native comparator
checked continuity and the Xid count. The [remote files](results.tar.gz) preserve
all seven outputs and their original hash list. They are
the observations. The [settlement](settlement.txt) omits the resource ID.
The model for the cost ceiling assumes deletion within the allowance.
Only the provider invoice can settle the final bill.

The OMZK01 v2 STARK binds the exact [manifest](MANIFEST.sha256) to a
32-step field recurrence through its domain-separated SHA-256 digest.
It can detect a statement mismatch. It does not independently attest
to a GPU, a cloud bill or the origin of a file. The trust anchor for
the hashes is the published project history. No owner signature or
OMZG01 record was created. The FRI parameter estimates are capped at
the challenge field width.

```yaml
extension_degree: 2
blowup_factor: 8
fri_queries: 67
pow_grinding_bits: 20
conjectured_soundness_bits: 128
proven_johnson_bits: 120.5
```
