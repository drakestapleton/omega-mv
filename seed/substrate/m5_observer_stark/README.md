<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `seed/substrate/m5_observer_stark/`: Anti-Lying-Eyes `OMZK01` v2 STARK, `OMTRED` Framing & `DM127` Fault Trapping

## What This Unlocks

Even when every compiler and binary is diversified and sealed, a compromised observer pipeline could silently truncate a stream (`exit 0`), replay an old proof, or flip an ALU bit inside a MAC evaluator. Milestone 5 closes the observer surface by composing three hardened pure-OM-2 defenses:

1. **Fresh-proof Goldilocks `F_{p^2}` 128-bit ZK-STARK (`apps/omega-zk/goldilocks_stark.om`, `--johnson-120`):** `extension_degree=2`, `fri_queries=67`, `blowup_factor=8`, `pow_grinding_bits=20`, `conjectured_soundness_bits=128` (field-capped `F_{p^2}`, raw query+PoW `221`), `proven_johnson_bits=120.5` (`191,416 B`).
2. **`OMTR01` / `OMTRED` Anti-Silent-Truncation Framing (`omega-trace` layout):** `0`-byte streams, truncated captures, and 1-bit MAC flips halt immediately with **`exit 4`**.
3. **`omega-aegis` 5-limb $M_{127}$ Dual Horner/Estrin + Sticky `HALT-SEAL`:** Injected ALU faults halt with **`exit 108`**, stale-nonce replays halt with **`exit 78`**, and any 1-bit tamper trips a persistent sticky `HALT-SEAL` latch refusing subsequent clean runs with **`exit 88`**.

| Artifact | Role | Key Measurement | Scope |
| :--- | :--- | :--- | :--- |
| `observer_guard.om` | Pure-OM-2 `OMTRED` framing, fresh-nonce binding, `DM127` Horner/Estrin dual evaluator, sticky `HALT-SEAL` | `2x` identical (`6c4c8998...`), `CLEAN max_regs=15` | `HOST_VERIFIED` (`a64linux`) |
| `gate_m5_observer.om` | Master supervisor (`goldilocks_stark` `--johnson-120` + `observer_guard` + 7 NCs + `OM4D02`) | `checks=6 neg_controls=7`, `wrong` caught `rc=55` | `HOST_VERIFIED` (`a64linux`) |
| `substrate_m5.tsv` | Incremental 12-column `OM4D02` shard (M1..M5) | `nodes=23 edges=20 hyperedges=3` | `HOST_VERIFIED` (`om4d`) |

## Reproduce

```sh
# 1. Static hazard scan (CLEAN, rc=0)
~/.local/bin/omega-inspector scan --strict --json seed/substrate/m5_observer_stark/observer_guard.om
~/.local/bin/omega-inspector scan --strict --json seed/substrate/m5_observer_stark/gate_m5_observer.om

# 2. Master M5 gate on DGX Spark
cat si/directives/om2.om seed/ng/sha256.om seed/substrate/m5_observer_stark/gate_m5_observer.om | seed/out/omc > /tmp/gate_m5_observer
chmod +x /tmp/gate_m5_observer
/tmp/gate_m5_observer seed/out/omc . /tmp/m5_scr ~/workspace/omega-mind4d/build/om4d
```

Public repository links:
- https://interplane.io/drakestapleton/omega-mv
- https://github.com/drakestapleton/omega-mv
