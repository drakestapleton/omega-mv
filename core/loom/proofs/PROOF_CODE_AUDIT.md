<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
# Omega Loom Native Evidentia OMEV02 Bridge Audit

Ports the 4 legacy Lean bridge files (`QueuePolicy.lean`, `QueuePair.lean`, `LoomPairBounds.lean`, `LoomWeightBridges.lean`) plus the single-source fail-closed certificate precedence in `core/loom/src/loom_cert_common.om` to native axiom-free Evidentia `OMEV02`.

| Field | Verified Value |
|---|---|
| Source | `core/loom/proofs/loom_bridges.evp` |
| Slab binary | `core/loom/proofs/loom_bridges.omev2` |
| Profile | `1` (`PROFILE_LEAN4_CIC_CORE`) |
| Declarations | `55` |
| Axiom mask | `0` (`declared_axioms=NONE`, verified with `--no-axioms`) |
| `slab_merkle_root` | `6cc891825b38f0107878fc950245ec47e5623fa5edaf8147c997d32f7cc27cc4` |
| `payload_sha256` | `f6f9f3dc71aee14e65ed7786b4df80e6918936904b1b0fbbc79ae83f5bee4265` |
| Negative control | `core/loom/proofs/loom_bridges_broken.evp` -> `OMEV02_KERNEL_V2_REJECT rc=76` |

## Reproduction

```sh
timeout 60 ~/.local/bin/evidentia_store author core/loom/proofs/loom_bridges.evp core/loom/proofs/loom_bridges.omev2
timeout 60 ~/.local/bin/evidentia_kernel_v2 --verify-v2 core/loom/proofs/loom_bridges.omev2 --no-axioms \
  --require-root 6cc891825b38f0107878fc950245ec47e5623fa5edaf8147c997d32f7cc27cc4
```

## Theorem-to-Code Correspondence

- `Loom.Cert.unknownPrioEqInvalid`, `Loom.Cert.invalidAbsorbsRight`, `Loom.Cert.unknownNeverSafe`, `Loom.Cert.safeRightNeutral` <-> `core/loom/src/loom_cert_common.om` (`cert_prio`, `cert_merge`)
- `Loom.QueuePolicy.noSwaps`, `Loom.QueuePolicy.negCtrlParentOnly` <-> `QueuePolicy.lean` protection invariant
- `Loom.PairBounds.doubleErrCovered`, `Loom.QueuePair.separatedDichotomy` <-> `LoomPairBounds.lean` & `QueuePair.lean` outward-rounded separation
- `Loom.WeightBridges.plusAssoc`, `Loom.WeightBridges.surplusMonotone` <-> `LoomWeightBridges.lean` nonnegative margin preservation
