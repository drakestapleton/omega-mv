<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Select and qualify one DigitalOcean GPU burst

The portable quote tool takes a size catalog on standard input. It never
opens a provider account, runs a command or writes a ledger. Run this
offline test from `tools/do-gpu` on Linux AArch64.

```sh
make fixtures
../../build/do-qualification/quote quote portable 140 450 60 300 < tests/catalog.json
```

For a read-only live quote, replace the fixture with the unmodified array
from `doctl compute size list -o json`. The same command is part of the
Linux runner built by `sh build.sh`.

```sh
doctl compute size list -o json | ../../build/omega-do-gpu quote h200 140 447 60 300
```

The five arguments select the mode, minimum VRAM in GiB, maximum USD cents
per hour, maximum USD cents for the job and TTL in seconds. All amounts
are integers. The provider's decimal price must match the pinned rate
exactly. Sub-cent rates, unknown sizes, wrong device counts or capacity,
unavailable regions and unsupported families cannot win. Duplicate SKU
records or ambiguous decision keys stop the run. A missing region list
excludes that size. The cheapest qualified rate wins, with a stable region
order for ties. Catalog eligibility can still end in a provider refusal.

| Mode | Accepted hardware |
| --- | --- |
| `portable` | Any supported single GPU below, including interruptible capacity |
| `amd` | MI300X or MI325X |
| `mi300x`, `mi325x` | Just the indicated AMD part |
| `h200` | Hopper H200 |
| `spot` | B300 air-cooled spot in the pinned region |

## Admission and recovery

`burst MODE MIN_GIB HOURLY_CENTS JOB_CENTS TTL_SEC CAPTURE_EPOCH` is the
paid path. It reads the same catalog from stdin, requires an explicit
`--max-cents` cumulative ceiling on the shared account ledger, and uses the
existing `--image`, `--ssh-key`, `--bundle`, `--remote-cmd` and `--out`
arguments. Supply a single portable image and bundle compatible with
every selected device or restrict the family. The provider transport
uses the runner's existing authenticated channel. A catalog timestamp
in the future or over 90 seconds old is refused. The caller is responsible
for obtaining an authentic fresh catalog and supplying its capture time.

The new placement path chooses the region, size and TTL. It refuses
conflicting placement flags. Explicit `run` also requires `--max-cents`.
Both share the same on-disk ledger. Writers recheck the total under an
exclusive file lock, reserve and sync before creation, and charge for at
least 60 seconds. A 120-second allowance for setup and teardown keeps the
modeled burst within one hour. The ceiling bounds local admission.
A provider outage can prolong billing. Separately priced services,
transfer overages and taxes are outside the model. No volumes or snapshots
are requested by this runner.

A definitive create refusal releases the reservation. An ambiguous
response or failed deletion records `UNRESOLVED` and prevents a new
admission. Preserve the ledger and reconcile the original provision
request with provider inventory before further paid work. A successful
settlement requires confirmed absence, then a durable ledger append.
The printed cents estimate covers elapsed time including setup and
teardown. The provider invoice is authoritative. The legacy M6
zero-ID, zero-cost create refusal is read for compatibility.

## Reproduction

Use an empty absolute output directory and the pinned compiler in
`seed/out/omc`. Override `HALO`, `MANDATE`, `EV`, `ZINGA`, `INSPECTOR`,
`KERNEL`, `STORE` and `LEAN` for local paths as needed.

```sh
make check OUT="$(mktemp -d)"
sh gate.sh
```

The first command checks typed JSON, budgets, two competing writers,
lost replies, failed settlement, proof mutants, telemetry and a STARK
bound to a synthetic manifest. The second exercises the TLS test
provider, including a complete automatic placement, and finishes with
a live read-only inventory check for an empty account. Neither test
creates a paid resource.

The native cross-check links the pinned Mandate reservation functions
and Halo M6 policy directly. It uses a synthetic occurrence, fictional
budget and a fresh state file. The tests check idempotent replay, conflicts,
competing reservations, privacy, sponsorship and conservation. The
Mandate pilot stays separate from the real spend ledger. The direct
DigitalOcean transport does not establish a Halo mesh session.

[Budget.evp](Budget.evp) proves the accounting rearrangement, price
decomposition and confirmation rule with the native OMEV02 kernel (canonical
proof path). Historical [Budget.lean](Budget.lean) independently checks rounded
charges, guarded elapsed time, concurrent admission and the two example holds
(preserved for audit replay; new proofs use Evidentia OMEV02). Its model
uses naturals, with bounded inputs enforced in [rates.om](rates.om)
and [broker.om](broker.om). The timing bound is conditional on the provider.
The proof file and [cost table](tests/costs.tsv) can be regenerated with
`make proof`.

```yaml
lean_version: 4.36.0
sorry_count: 0
native_decide_count: 0
axioms: [propext, Classical.choice, Quot.sound]
broken_model_controls: 1/1 refuted (REFUTED_AS_EXPECTED)
```

`make receipt` builds a manifest binding using the existing OMZK01 v2
Goldilocks prover and verifier. Check the referenced files first. The
tool hashes the domain line `omega-mv/do-gpu/manifest/v1` with LF followed
by the exact manifest bytes. Four big-endian 64-bit limbs must already be
canonical field elements. The verifier fixes those four inputs and the
two terminal values of the standard 32-row recurrence. It rejects an
altered manifest, empty input or a malformed proof. The STARK covers this
recurrence. Provenance of the files, GPU execution, billing and owner
authority each require separate evidence. No OMZG01 signature is created.

Both pins report the following parameters for the fixed recurrence. The
uncapped query and grinding estimate is 221 bits. The receipt bounds each
estimate by the 128-bit width of the extension field.
The Johnson estimate describes the FRI parameter choice alone.

```yaml
extension_degree: 2
blowup_factor: 8
fri_queries: 67
pow_grinding_bits: 20
conjectured_soundness_bits: 128
proven_johnson_bits: 120.5
```
