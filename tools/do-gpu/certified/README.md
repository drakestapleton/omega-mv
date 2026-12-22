<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Verify the chosen GPU reservation under the ledger lock

`certified` adds an arithmetic check to the [DigitalOcean
broker](../README.md). Its three commands are `quote`, `plan` and `burst`.
Only the third can contact a provider. Selection uses the existing
qualified size, rate and region table. It requires one eligible card,
the minimum VRAM, the requested family, an hourly ceiling and a per-job
ceiling. An unavailable or changed offer is refused.

The [settlement build](SETTLEMENT.md) adds an opt-in runner that seals the
result after confirmed teardown and checks the two archived pilots offline.

## Offline verification

Use a private checkout and a new empty output directory. The build
reconstructs the parent runner in the checkout's build directory.
It requires the pinned Linux AArch64 compiler, native inspector, Bazinga
and (for historical replay audit of `Permit.lean`) Lean 4.36.0 (new proofs use Evidentia OMEV02). `EV` points at `omega-evidentia`
`61ed15d6327b2b7d549f6ea6c8b55175175ea467`.

```sh
out=$(mktemp -d)
make verify OUT="$out"
catalog="$PWD/../tests/catalog.json"
(cd "$out" && ./certified plan h200 140 447 60 300 1636 1696 check < "$catalog")
```

`plan MODE MIN_GIB HOURLY_CENTS JOB_CENTS TTL_SECONDS SPENT_CENTS LIMIT_CENTS OUTPUT`
takes the same size array as `quote`. A plan has occurrence and timestamp
zero. It writes a private `OUTPUT.permit` directory. It never reads or
reserves against an account. On Apple silicon, `make mac OUT="$(mktemp -d)"`
checks the portable authoring path. `pcprint quote` takes the same arguments
through `LIMIT_CENTS` and prints the prelude-relative source.

The worked H200 example permits a 300-second request at 447 cents per
hour with a 120-second reserve for setup and teardown. It holds 53 cents.
A prior balance of 1,636 cents fits a 1,696-cent limit. A prior balance
of 1,679 cents fails that same limit. A hypothetical 1,200-second
request at the same price needs a 164-cent hold. No lease is created by
these tests.

## Where the check runs

1. The provider path accepts the original `burst` arguments through the
   catalog timestamp and exactly one pair for each of `--max-cents`,
   `--image`, `--ssh-key`, `--bundle`, `--remote-cmd` and `--out`.
   The output prefix is limited to 400 bytes. It uses the default endpoint
   and account ledger. An alternate ledger, explicit placement, mock
   transport, missing pair or duplicate flag is refused. The calling
   operator is responsible for the catalog, clock, authority to spend,
   job compatibility and a private working directory.
2. The original locked decision rejects unresolved entries and duplicate
   occurrences. While the same file description is exclusively locked,
   `check.om` matches the exact placement, rate, duration and amount,
   reads the balance again, checks freshness and authors the certificate.
   `witness.om` emits 84 bounded base-ten equations. Two products expand
   four digits against four digits. All sums and products require zero final
   carry. If `gross = rate × (ttl + 120)`, the checked equalities give
   `gross + slack = 3600 × hold` and `slack + rest = 3599`.
   Additional columns check capacity, time window, hourly and job limits,
   the new balance and its ceiling.
3. The private working directory supplies the pinned encoder, kernel
   and base proof. SHA-256 checks precede use. Children run with a fixed
   PATH and bounded wait. The v2 kernel checks the generated slab with
   declared axioms forbidden. The placement index, mode, timestamp and
   occurrence appear in the first declaration name. The source generator
   is trusted to connect all columns and these inputs. Reading the
   generated root back under `--require-root` checks internal consistency.
   Independent review requires a trusted expected statement or regeneration.
4. Freshness is checked again before the original append and sync.
   Creation follows the durable hold. A definitive rejection releases it.
   An ambiguous result keeps the ledger closed. The existing watchdog,
   teardown and reconciliation behavior remains in the parent runner.
   Keep the default ledger and inspect the account before retrying an
   unresolved request. An orphaned proof directory is possible on an
   interrupted append. A proof directory cannot authorize a new hold.

The ceiling bounds modeled admission. A provider outage, metered transfer,
local clock errors and separate charges are outside the proof. This path
uses the native ledger. Mandate and Halo stay in the parent conformance
test with their own units and test identities. No owner key, Halo transport,
remote GPU attestation or provider signature participates in this proof.

## Evidence and limits

The [sample](observed/Admission.evp) extends the base budget proof to 138
declarations with zero declared axioms. The [kernel slab](observed/Admission.omev2)
has root `675e5232e49a4eff2d118c77a619abfdd4d14c0dbe91a40f168c467b64113fd3`.
The deterministic [OMZK01 proof](observed/Admission.omzk) covers the
Goldilocks recurrence bound to the exact slab bytes. It is generated
by `make seal` for the sample. The test rejects a different slab.
Historical [Lean](Permit.lean) replay independently proves the column identities,
four-digit convolution, bound on the integer products, uniqueness of the
rounded price and conditional serialization properties. The runtime
locking, parser and provider protocol also need executable checks.

The offline fixture uses the original CLI selection, admission, JSON
construction and ledger code. It replaces only account setup, trust
loading and the provider create call. The simulated provider requires
a valid certificate and an existing hold, then returns HTTP 422.
The second entry point races two processes for one hold, exercises
renewal after settlement and refuses an unresolved create. Negative
cases cover modified proof tools, old and future quotes, wrong region
and rate, wrong amount, duplicate occurrence, reused prefix, broken
decimal equations and a mismatched proof root. No test calls a provider.

The [Linux artifacts](observed/build.sha256) use compiler
`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`. The [second
compiler](observed/harness.sha256) uses
`34d611ca0415eab1728d3234911d90e74af17ba9ab0c581d559f48274d7ca6d3` before the parent
TLS integrity pass. The Apple silicon preview uses
`31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72` with target
`a64macos` and ad-hoc signing. The full broker uses Linux AArch64
file flags, processes and ledger operations.

The following parameters come from the pinned reference verifier. The
Johnson estimate describes that protocol profile. The Lean model checks
the arithmetic and admission properties described above.

```text
lean_version: 4.36.0
sorry_count: 0
native_decide_count: 0
axioms: [propext, Classical.choice, Quot.sound]
broken_model_controls: 4/4 refuted (REFUTED_AS_EXPECTED)
extension_degree: 2
blowup_factor: 8
fri_queries: 67
pow_grinding_bits: 20
conjectured_soundness_bits: 128
proven_johnson_bits: 120.5
```
