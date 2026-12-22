<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `seed/substrate/m4_mtd_lockstep/`: Keyed Moving-Target Diversification & Multi-ISA `OLS1` Lockstep

## What This Unlocks

Even when every individual binary is sealed, an attacker targeting one fixed instruction schedule or layout on Arm AArch64 can try to match exact binary patterns or inject silent tick drift. Milestone 4 breaks single-layout determinism at runtime by compiling **three structurally distinct native pure-OM-2 variants** (`V0` canonical, `V1` masked-swap, `V2` split-Barrett Horner) from one semantic spec, running all three inside **live Linux `execpure`**, cross-checking them against an **`x86-64`** build (`qemu-x86_64`), and requiring **byte-identical 88-byte `OLS1` lockstep commitments** (`omega-lockstep` wire format) across every variant and ISA.

| Artifact | Role | Key Measurement | Scope |
| :--- | :--- | :--- | :--- |
| `mtd_lockstep.om` | Pure-OM-2 `OLS1` `88 B` prover, 3-way quorum verifier, and variant generator (ML-KEM `3329` Barrett + carry-conserving 60-tick loop) | `2x` identical (`13ff7c68...`), `x86linux` (`6b3e1ee7...`), `CLEAN max_regs=11` | `HOST_VERIFIED` (`a64linux` + live `execpure`), `EMULATED` (`qemu-x86_64`) |
| `gate_m4_mtd.om` | Master supervisor (builds `V0!=V1!=V2`, `execpure`, `x86-64`, 5 NCs, `OM4D02`) | `checks=6 variants=3 neg_controls=5`, `wrong` caught `rc=44` | `HOST_VERIFIED` (`a64linux`), `EMULATED` (`qemu-x86_64`) |
| `substrate_m4.tsv` | Incremental 12-column `OM4D02` shard (`he:substrate_m4_mtd_quorum`) | `nodes=20 edges=17 hyperedges=3` (cumulative M1..M4) | `HOST_VERIFIED` (`om4d`) |

## Reproduce

```sh
# 1. Static hazard scan (CLEAN, rc=0)
~/.local/bin/omega-inspector scan --strict --json seed/substrate/m4_mtd_lockstep/mtd_lockstep.om
~/.local/bin/omega-inspector scan --strict --json seed/substrate/m4_mtd_lockstep/gate_m4_mtd.om

# 2. Master M4 gate on DGX Spark (live execpure + qemu-x86_64 + OM4D02)
cat si/directives/om2.om seed/ng/sha256.om seed/substrate/m4_mtd_lockstep/gate_m4_mtd.om | seed/out/omc > /tmp/gate_m4_mtd
chmod +x /tmp/gate_m4_mtd
/tmp/gate_m4_mtd seed/out/omc . /tmp/m4_scr ~/workspace/omega-mind4d/build/om4d /usr/bin/qemu-x86_64
```

Public repository links:
- https://interplane.io/drakestapleton/omega-mv
- https://github.com/drakestapleton/omega-mv
