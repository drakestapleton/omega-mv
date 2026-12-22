<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Check a completed job against its reservation

`settled` adds result binding and settlement to the [certified broker](README.md). Its
`burst` command runs the existing placement, admission and watchdog paths. The
additional proofs run locally after the runner confirms deletion and records the
debit. A failed job can have a valid settlement. Read the source mode and exit
code before using the result.

## Reproduce the archived runs

In this directory on Linux AArch64, use a clean private output directory and
the compiler and verification tools specified in the parent README.

```sh
out=$(mktemp -d)
make verify OUT="$out"
a=$(cd ../../../evidence/DO-GPU-BURST-20261214 && pwd)
(cd "$out" && ./settled verify a 33ad0b3ac749e5c3fc5f830a1ec4a95231d990464a4f4afd0f655651a31747d4 "$a/inputs.sha256" "$a/MANIFEST.sha256")
```

The build consumes local evidence and the catalog fixture. It makes no provider
calls. It rebuilds the pinned admission checker and Fp² proof tool, checks
both receipts directly and through Bazinga, runs the offline provider tests,
and rejects changed bytes, balances, jobs, tools and receipts. Use
`make sc-mac OUT="$(mktemp -d)"` on Apple Silicon for the independent source
emitter and proof model. The emitted proof programs must be byte-identical
on both targets. The broker itself uses Linux AArch64.

| Replayed input | Earlier balance | Held | Debited | Released | New balance | Remote exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [Hopper qualification](observed/settlement/a.tsv) | 1,636 | 53 | 11 | 42 | 1,647 | 0 |
| [Model download timeout](observed/settlement/b.tsv) | 1,647 | 49 | 32 | 17 | 1,679 | 124 |

Amounts are modeled US cents. The inputs are from the 14 December 2026
[qualification](../../../evidence/DO-GPU-BURST-20261214/) and
[download](../../../evidence/DO-M11-ADMISSION-20261214/). These are
retrospective runs with the recorded estimates, an example cap of 1,696 and
the two original result archives. The public reproducer uses the input
hash lists and job manifests in place of the private upload and command.
The second run timed out before model execution. A provider invoice remains
the authority on actual charges.

## Commands and trust

* `settled quote` and `settled plan` retain the parent argument order.
* `settled replay MODE MIN_GIB HOURLY_CENTS JOB_CENTS TTL_SEC SPENT_CENTS LIMIT_CENTS DEBIT_CENTS REMOTE_RC INPUT JOB RESULT`
  takes the catalog JSON on stdin. All three paths are existing files. It
  writes a fresh `RESULT.permit` and labels the source 0. No ledger access,
  credentials or provider action occurs on this path.
* `settled burst` takes the same arguments as [certified burst](README.md).
  Only this path can spend money. Source 1 identifies the runner. Its
  input is the exact local bundle and its job identifier is the byte string
  supplied as the remote command. Keep the directory and files private and
  stable throughout the run. Both the output and its scratch path must be
  absent. The admission path creates a new private proof directory. Input
  and result files must be nonempty regular files up to 16 MiB. The system
  checks these limits on the local proof inputs. It does not cap network
  transfer or separately metered services.
* `settled verify RESULT OUTCOME_SHA256 INPUT JOB` takes a trusted digest from
  the original seal line or an independently reviewed release. It recomputes
  all six file and job identities, checks the native admission and settlement
  slabs, and verifies the recurrence over the settlement bytes. For source 0
  the job argument is a path. For source 1 or 2 supply the exact command
  string. The command is hashed locally. Avoid sensitive arguments. The
  generated proof sources are for inspection. The binary slabs and proof
  are the verification inputs.

The test-only `scfixture` hardwires a dummy provider and labels the source
2. Its cases include a completed job, a timed-out job, missing and changed
evidence, uncertain teardown, a declined create, stale output, stale scratch
data and a changed proving tool. The test runner checks the order of creation,
deletion, settlement and proof completion.

Trust the outcome digest through a separate channel. An attacker who can
choose the expected digest can replace the whole record. The private
`outcome.tsv` binds the exit code, balance and digests of both native slabs,
the input, job, result and STARK. A `COMPLETE` directory is only a completion
marker. Require a successful verification against the expected digest as
well. The runtime assumes an exclusive, stable working directory, pinned
tools, a trusted clock, the catalog and the author's interpretation of the
provider response.

## Failure behavior

* A definitive declined create releases the reservation. An uncertain
  deletion leaves the entire hold outstanding. Neither path seals a job.
* The original runner records the debit before any proof grinding. The new
  gate refuses to seal a debit outside the one-minute minimum and reserved
  amount. The ledger keeps the runner's full estimate, including an overrun.
  A missing result or failed post-deletion check leaves the job unsealed.
  Inspect the ledger and provider inventory before any further paid request.
* On successful sealing the runner preserves the remote exit. A nonzero
  exit remains a failure. Exit 78 without a valid seal signals a local
  evidence failure. The number alone cannot disambiguate a remote exit 78.
  The replay and verification commands report their own check status.
  Only source 1 with a validated completion and remote exit zero represents
  a runner-reported success. None of the proofs attests GPU execution.

## Proof scope

The settlement extends the 84 admission equations with 49 more equations.
The first four groups of seven decimal columns carry the full lowercase
SHA-256 identities of the admission slab, input, job and result in their
declaration names. The kernel checks the arithmetic and commits those names
to the root. The host supplies the named observations. The remaining groups
check remaining capacity, remote exit range and source range. Each completed
slab has 187 declarations and zero declared axioms.

| Replay | Reviewed native root | Outcome SHA-256 |
| --- | --- | --- |
| A | `2648e87bae5b93d8039abd2e193e6ad77556a89ffd02f5632ea4c7ccfb932130` | `33ad0b3ac749e5c3fc5f830a1ec4a95231d990464a4f4afd0f655651a31747d4` |
| B | `c0d6ecd3f163e34c53ef6eb7db6e15a505a4402393d08517eb06def17877d370` | `b1b456b4429b27158b7ad0f7cb086ede8b2b21fa5887df57b8c3b60a51a3aed3` |

Historical [Settlement.lean](Settlement.lean) replay checks the decoded balance relations,
conservation of released cents, the chained balance, mode separation and the
conditional deletion rule. See [the dependencies](observed/settlement/axioms.txt).
The five false cases cover release, balance, status, deletion and mode.
Digit reconstruction is checked separately in [Permit.lean](Permit.lean).
The two models assume faithful parsing and host observations. They do not
prove the provider protocol or implementation.

OMZK01 proves a 32-row field recurrence bound to the exact slab bytes.
The parameter estimates below describe the pinned reference protocol.
No owner signature is created. For the optional CPU-only hardware replay,
use a private compiler checkout, an empty output directory and the companion
omega-drv revision `dc3da5d193e7d132c3a5c1a475adca772207470a`.

```sh
make sc-rtl DRV="$DRV" OUT="$(mktemp -d)"
```

The [first](observed/settlement/a.rtl.txt) and [second](observed/settlement/b.rtl.txt)
simulations check a trusted header after host verification, the full payload
and the recurrence proof. Each rejects a changed header, payload and proof
magic. Verilator counters must match the independent interpreter. No board
is connected or programmed by this target.

```text
lean_version: 4.36.0
sorry_count: 0
native_decide_count: 0
axioms: [propext, Classical.choice, Quot.sound]
broken_model_controls: 5/5 refuted (REFUTED_AS_EXPECTED)
extension_degree: 2
blowup_factor: 8
fri_queries: 67
pow_grinding_bits: 20
conjectured_soundness_bits: 128
proven_johnson_bits: 120.5
```
