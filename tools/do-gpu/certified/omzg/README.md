<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Verify a GPU settlement using OMZG01

The `checked` build adds a Goldilocks STARK packet to the [existing settlement](../SETTLEMENT.md). It preserves the admission and settlement proofs and records the worker's actual exit status. The two archived runs cost an estimated 11 and 32 US cents. The second one timed out while downloading weights. Both packets verify.

## Reproduce the results offline

Run from this directory with a fresh private output directory. Linux AArch64 needs the parent [build tools](../README.md), including Evidentia at `61ed15d6327b2b7d549f6ea6c8b55175175ea467`. Both targets use Lean 4.36.0 and the source file `om/wormhole_zk_fhe_r12.om` from omega-million at `65f9cebb26ac0c0c08c73687896a4f2b2550f097`. Set `MILLION` or `EV` when those checkouts are outside the workspace. The hash checks run before assembly.

```sh
d=$(mktemp -d)
make verify OUT="$d"
{ printf V; cat observed/b.omzg ../observed/settlement/b.tsv; } | "$d/gene"
```

On Apple Silicon run the two packet replays, source comparison, proof model and negative controls with the pinned Mac compiler.

```sh
d=$(mktemp -d)
make mac OUT="$d"
{ printf V; cat observed/b.omzg ../observed/settlement/b.tsv; } | "$d/gene.mac"
```

The last line prints `OMZG01_SETTLEMENT_VERIFIED`. To reproduce a packet, pass a single `P` byte followed by the canonical TSV to the same binary. Standard output is binary in this mode. The Linux child accepts `settlement-packet P FILE` or `settlement-packet V FILE` with the TSV on stdin. It always creates a new file for production. It refuses an existing destination. The standalone packet reader assumes the caller has the exact trusted TSV.

| Input | Mode | Worker exit | Held | Debited | Released | Packet |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| [Kernel checks](../observed/settlement/a.tsv) | 0 | 0 | 53 | 11 | 42 | [A](observed/a.omzg) |
| [Model download](../observed/settlement/b.tsv) | 0 | 124 | 49 | 32 | 17 | [B](observed/b.omzg) |

Amounts are US cents. Mode 0 is an archive replay, 1 is a provider run and 2 is an offline simulation. The build never requests compute. To check the files and the proof pair as well, run this in the same Linux session after `make verify`.

```sh
job=$(cd ../../../../evidence/DO-M11-ADMISSION-20261214 && pwd)
(cd "$d" && ./checked verify b b1b456b4429b27158b7ad0f7cb086ede8b2b21fa5887df57b8c3b60a51a3aed3 "$job/inputs.sha256" "$job/MANIFEST.sha256")
```

The expected digest must come from a trusted copy of the outcome. The [existing settlement rules](../SETTLEMENT.md) still govern the inputs and billing model. The original tools and receipts stay available. `checked` uses the same arguments as `settled`. Only its explicit `burst` path can contact the provider. Use stable private paths and retain the ledger and watchdog controls. The producer checks the packet tool before admission. Once teardown and debit are recorded and the original pair passes, it creates `Settlement.omzg`, reopens it in another process and then records `COMPLETE`. A packet failure retains the debit and leaves the incomplete directory for review. An uncertain teardown retains the reservation. A checked consumer must run `checked verify` to require all three proofs.

## Packet definition

This is a public settlement profile of the R12 wire family. The first eight bytes are `01 00 4f 4d 5a 47 30 31`, followed by profile number 2. The reader refuses R12 profile 1, which includes ciphertext metadata. Bazinga's six-byte signed-root format has a different layout. No private input, signing, encryption or key material is involved.

| Byte range | Contents |
| --- | --- |
| 0-15 | R12 magic and profile, two little-endian 64-bit words |
| 16-31 | Source mode and worker status, two words |
| 32-63 | SHA-256 of the ASCII string `omega-mv/do-gpu/settlement/OMZG01/profile-2` followed by LF |
| 64-95 | SHA-256 of the canonical outcome with the ledger values and six artifact hashes |
| 96-159 | SHA-256 of Settlement.omev2 followed by SHA-256 of Settlement.omzk |
| 160-191 | Zero, packed parameters, packed estimates, body size 279,168 |
| 192-279,359 | R12 STARK with 48 prefix words and 44 openings of 792 words each |

The reader reconstructs and compares all 192 header bytes, rejects out-of-field words and an out-of-range nonce, verifies the proof and compares all four public endpoints. R12 hashes bytes 16 through 159. It takes the first two little-endian words of that digest and reduces them into the Goldilocks field. The initial state thus uses at most 128 bits of the digest. The full digest is checked separately in the header. The trace has 256 rows with 255 transitions from `(a,b)` to `(b,a³+b+7)`. This proves a recurrence tied to the outcome. It cannot attest the remote computation, the deletion or a provider invoice.

The pinned transcript uses Fp², a 256-row trace and 8,192 low-degree extension points. R12 names its expansion parameter `BLOWUP` and uses it in the following estimates. The header records the R12 arithmetic estimates of 128 and 104. The proof source checks the arithmetic used to encode those numbers. It provides no cryptographic security bound or zero-knowledge guarantee for this profile.

## Independent checks

Historical [Packet.lean](Packet.lean) replay checks the byte counts, conservation of the reservation, the two example balances, agreement of the two mathematical recurrence formulations and the completion condition. (New proofs use Evidentia OMEV02.) It models the algorithms over natural numbers and booleans. It does not prove a compiler or the STARK implementation. The Linux gate checks the emitted [119 equations](observed/Packet.evp) with the native OMEV02 kernel and Bazinga. The [slab](observed/Packet.omev2) has 157 declarations, zero declared axioms and root `44c8da89bcee4cf300331165dd2cfb88e9e121cbcd98b40585f4f2566cbf5e0f`.

Negative controls include an otherwise valid proof from B under the correct A header, altered parameters, extra and truncated bytes, a noncanonical field element, invalid totals, swapped receipts, two false native proof programs and eight refuted Lean examples. The provider fixture also checks missing or changed files, an occupied packet destination, a changed tool, uncertainty, refusal, success and timeout.

[Axiom reports by theorem](observed/axioms.txt) accompany the machine-readable parameters.

```text
lean_version: 4.36.0
sorry_count: 0
native_decide_count: 0
axioms: [propext, Classical.choice, Quot.sound]
base_field_bits: 64
extension_degree: 2
blowup_factor: 16
fri_queries: 44
pow_grinding_bits: 16
conjectured_soundness_bits: 128
proven_johnson_bits: 104
```

| Compiler | SHA-256 |
| --- | --- |
| Linux AArch64 seed | `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` |
| Harness MCP | `34d611ca0415eab1728d3234911d90e74af17ba9ab0c581d559f48274d7ca6d3` |
| Apple Silicon | `31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72` |

[Assembled sources](observed/units.sha256) · [Linux binaries](observed/linux.sha256) · [Harness outputs](observed/harness.sha256) · [Mac binaries](observed/macos.sha256) · [Receipt hashes](observed/packets.sha256)
