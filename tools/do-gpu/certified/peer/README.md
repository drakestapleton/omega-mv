<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Public workloads on a rented GPU

This optional build of the [settlement runner](../SETTLEMENT.md) checks the
Halo M6 route and replays a Mandate Gate B reservation while the shared
broker ledger is locked. It also writes two state images and requires
exact reconstruction at completion and verification. A foreign host can
receive only an explicitly reviewed public job. The build and all checks
below run offline.

## Reproduce the two settlements

Use a new private output directory, GNU Make 4, Bash, an AArch64 Linux
host and the [packet build prerequisites](../omzg/README.md). Set
`MANDATE`, `HALO`, `EV` and `MILLION` to absolute paths if the other
repositories are outside the same workspace. The current compiler is
`seed/out/omc` from the seeded build. Set `ALT` to the executable at the
Harness pin. Both compilers must be available. Workload tests use
Bubblewrap with no network or inherited environment.

```sh
d=$(mktemp -d)
make verify OUT="$d"
```

The expected last line is `PUBLIC_WORK_CHECKED`. The archive check
compares two fresh replays against preserved results, proofs and state.
The next check uses a provider double compiled separately.
No commands in the Makefile request GPU time. To check the archive
which timed out, use the verified directory above.

```sh
(
  cd "$d/public-work.r"
  cp "$OLDPWD/observed/b.policy" workload.tsv
  ./runner verify b b1b456b4429b27158b7ad0f7cb086ede8b2b21fa5887df57b8c3b60a51a3aed3 b.payload b.job
)
```

The verification prints both `MANDATE_IMAGE_VERIFIED` and
`SETTLEMENT_VERIFIED`. The worker status remains 124. To reproduce the
policy checks, decimal parser, state transitions and Lean checks alone
on Apple Silicon, use the Mac compiler and Inspector with the same
inputs from Mandate and Halo.

```sh
d=$(mktemp -d)
gmake mac OUT="$d"
```

## Scope of the new check

The packaged executable is `public-work`. It retains `quote`, `burst`,
`replay` and `verify` from the [packet build](../omzg/README.md).
Only a quote can run without a declaration. Keep the account ledger
and the private working directory under a single trusted operator.
The caller supplies `workload.tsv` as a regular file there and retains
a trusted copy separately. Use one LF-terminated row with nine
tab-separated fields and no header, exactly 144 bytes.

| Field | Admitted value on a rented node |
| --- | --- |
| 1 | Halo job kind, 1 science, 2 blind replication, 3 Loom certificate or 4 deterministic inference |
| 2 | 1 for public data |
| 3 | 1 for explicit opt-in |
| 4 | 1 for the Halo firewall check |
| 5 | 0 for use of raw weights |
| 6 | 0 for access to private cells |
| 7 | 1 for blind-panel eligibility |
| 8 | Lowercase SHA-256 of the exact payload input bytes |
| 9 | Lowercase SHA-256 of the exact action bytes |

The last two fields use the same inputs as [the settlement](../SETTLEMENT.md).
In provider mode the action is the literal remote command. In replay
mode these are the two archived manifests. [A](observed/a.policy) and
[B](observed/b.policy) are **test declarations for offline replay**.
They classify the public evidence files, including the failed admission
record. They cannot authorize the earlier rentals or qualify model
weights for export. No record from this build was used to run those jobs.

The runner checks the input bytes on entry, inside admission, after
creation, before dispatch and before completion. It reconstructs the
images during offline verification. A changed input after creation can
stop dispatch. The provider cleanup path still runs. A failure after
dispatch cannot retract bytes already sent. Uncertain creation retains
the hold. Confirmed teardown with a failed final check preserves the
debit and withholds the completion marker.

The actual declaration is an operator assertion. The checker enforces
the stated flags and matches two digests. It cannot classify the data
inside a payload or independently prove consent. Compare the declaration
against your trusted copy on replay. The original outcome and its
proofs do not commit to these flags. A party able to replace both the
declaration and the two projections can recompute them. This build
does not join a Halo mesh or establish an encrypted Halo transport.
No enrollment, account signing or token settlement is performed.

## Amounts and state

All amounts below are US cents. The existing durable USD ledger controls
spending. Its prior committed amount is carried into a new Mandate image
for each job. Reservations from concurrent jobs stay under the ledger
policy. A projection cannot issue a second spending authorization.

| Mode 0 input | Prior | Limit | Reserve | Debit | Release | Settled | Recorded worker exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [Hopper checks](../observed/settlement/a.tsv) | 1636 | 1696 | 53 | 11 | 42 | 1647 | 0 |
| [Download timeout](../observed/settlement/b.tsv) | 1647 | 1696 | 49 | 32 | 17 | 1679 | 124 |

Each 2,592-byte image follows the pinned Gate B layout. The occurrence
uses the first 16 bytes of SHA-256 over the lowercase admission digest
and the exact declaration. The reservation is replayed once to check
idempotence. Gate B charges a full occurrence. In a private copy the
runner releases the quote, reserves the actual debit under a second
occurrence with its high bit toggled, then commits that amount. The
snapshots record sequence numbers 1 and 4. Each is created exclusively,
synced, read back and compared in full. A second close fails. No
intermediate release is published as spendable capacity.

[State hashes](observed/states.sha256) cover each ordered pair of
snapshots. Ten verifier mutations and 23 provider simulations exercise
wrong or changed inputs, malformed reviews, refusal, uncertain creation,
revocation, failure after deletion, timeout and success. The Mac model
also rejects an overstated balance, invalid decimal, short input,
mismatched sum and personal data. The USD amounts are the broker's
recorded estimates. Provider bills remain external.

## Reproducible inputs

- Mandate `54a88ec754b01076560c03cc8069abd086d17df5` supplies the
  reservation, release and debit transitions. An in-memory adapter
  replaces its storage callback for the private image.
- Halo `e704e6fe3ed7d7961ea174daa0b2b5cd85f38d02` supplies the M6 job,
  privacy and Cortex isolation predicates. The foreign-root flag is fixed.
- The [parent](../omzg/README.md) supplies the existing native proof
  checks, recurrence and packet checks. The new policy and snapshot
  checks run in Omega. They are outside the existing native arithmetic
  statements.
- Historical [Peer.lean](Peer.lean) replay models those predicates on a foreign root and
  the scalar transitions in [engine.om](engine.om). It checks the limit,
  intermediate states, release, sequence, competing holds and the two
  outcomes. It assumes natural numbers within the admitted bounds.
  It omits parsing, filesystem behavior, concurrent processes, transport,
  cryptographic claims and provider actions. Nine declarations passed.
  Four altered statements were refuted. [Dependencies](observed/axioms.txt)
  are reported for each declaration.

```text
lean_version: 4.36.0
sorry_count: 0
native_decide_count: 0
axioms: [propext, Classical.choice, Quot.sound]
broken_model_controls: 4/4 refuted (REFUTED_AS_EXPECTED)
```

[Assembly](observed/units.sha256) · [Both Linux builds](observed/linux.sha256)
· [Compiler and tool pins](Makefile) · [Assembly edits](link.sed)
