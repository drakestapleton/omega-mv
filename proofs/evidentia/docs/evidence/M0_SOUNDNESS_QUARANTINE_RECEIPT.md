# Milestone 0: v1.0.0 Soundness Quarantine, Kernel Hotfix & Exploit Regression Receipt

- **Repository:** `omega-evidentia` (`main`, post-`v1.0.0` `f85e148`)
- **Date:** 2026-12-12
- **Author:** M. Drake Stapleton (`ORCID 0009-0002-6890-7111`)
- **Incident ID:** `EVID-SOUNDNESS-002`
- **Execution Scope:** `CPU_ONLY` (zero GPU code modified; GPU gates from M2/M3 unchanged and re-verified on CPU kernel replay)
- **Lean 4 Audit Metadata:** `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Quot.sound]`, `broken-model negative controls: 19 kernel controls refuted` (`rc=71..80`, `rc=73`, `rc=75`, `rc=76`, `rc=83`, plus 3 archived binary exploit fixtures in `data/regressions/`)

## What This Unlocks

Before expanding `omega-evidentia` into `OMEV02` (sharded Merkle-DAG proofs across `yang`, Mathlib 4, and external proof corpora), an adversarial audit reproduced three false acceptances in the pinned v1.0.0 kernel (`1d9c0f07...`). Rather than building v2 on top of an unsound v1 baseline, **M0** quarantines all v1.0.0 verdicts as `LEGACY_UNTRUSTED` in the append-only hash-chained ledger, closes all three soundness holes in Pure Seeded `OM-2` with zero recursion (`call_cycles=0`), archives all three binary exploits as permanent regression tests, and re-validates every shipped theorem bundle from scratch under the patched kernel (`0e664d3d...`).

## 1. Quarantined v1.0.0 Defects & Patched M0 Kernel

| Parameter | Quarantined v1.0.0 (`LEGACY_UNTRUSTED`) | Patched M0 Kernel (`TRUSTED_M0`) |
|---|---|---|
| Git Baseline | `f85e148` (`v1.0.0`) | M0 commit on `main` |
| `build/evidentia_kernel` SHA-256 | `1d9c0f07c401fd31213cf76995fcfea2432c4aa24c2eb794eb6c4e1f16c80131` | `0e664d3d3f6fd46e84827787ae446e7ca0c2f436aebf121c8f967574a6057cc8` |
| `omc` Pin SHA-256 | `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` | `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` |
| `omega-inspector --strict` | `CLEAN`, `call_cycles=0` | `CLEAN`, `call_cycles=0`, `reg_over=0`, `param_over6=0` (`110` functions, `271` edges) |

### Root Causes Fixed in `src/evidentia_kernel.om`

1. **Ill-typed `DECL_DEF` bypass & unchecked `type_expr`:** v1.0.0 only invoked `check_single_thm` on `DECL_THEOREM` and did not verify `type_expr : Sort _`. M0 verifies `infer_type(tyE)` reduces to `EX_SORT` for every declaration (`DECL_AXIOM`, `DECL_DEF`, `DECL_THEOREM`) and enforces `check_single_thm(tyE, valE)` on both `DECL_DEF` and `DECL_THEOREM`.
2. **Axiom name spoofing:** v1.0.0 checked `ax_kind` and `axiom_optin_mask` without validating the canonical type schema. M0 enforces exact definitional equality against `mk_canonical_propext_ty` (`forall (a b : Prop), (a -> b) -> (b -> a) -> Eq Prop a b`) for `propext` (`ak=1` and `CID_PROPEXT`), and fails closed (`rc=73`) on `Classical.choice` (`ak=2`) and `Quot.sound` (`ak=3`) inside `OMEV01` until `OMEV02` adds native `Nonempty` and `Quot` primitives.
3. **Wrapping `Nat` / `Int` / Farkas arithmetic:** v1.0.0 evaluated closed `Nat` `add`/`mul`/`pow` modulo `2^64` and did not guard `Int`/`Farkas` overflow. M0 adds `K_ERR_ARITH_OVF` (`rc=83`) and checked overflow guards across `u64_pow`, `eval_nat_bin`, `eval_int_bin`, and `EX_FARKAS`, failing closed with `rc=83` on any overflow.

## 2. Before vs. After Exploit Reproduction (Permanent Regression Fixtures)

All three binary exploit fixtures were emitted natively in Pure `OM-2` (`./build/evidentia_kernel --emit-exploit <1|2|3> <path>`) and tested against both the preserved v1.0.0 binary (`1d9c0f07...`) and the patched M0 binary (`0e664d3d...`):

| Regression Fixture | SHA-256 | Size | v1.0.0 (`1d9c0f07...`) | Patched M0 (`0e664d3d...`) |
|---|---|---:|---|---|
| `data/regressions/exploit_01_ill_typed_def.omev` | `d946f21f441c6cdcb971be53e1fd2227e566464723c4e19bf53a0d88c3064ba4` | `472 B` | `rc=0` (`PASS`, `used_axioms=NONE`) | **`rc=76` (`FAIL`, `K_ERR_DEFEQ`)** |
| `data/regressions/exploit_02_spoof_propext.omev` | `8ff7b13388dc0fa936e020c1d173b675822099b47d3a32d20c1b56336ef6f1b2` | `440 B` | `rc=0` (`PASS`, `used_axioms=propext`) | **`rc=73` (`FAIL`, `K_ERR_UNDECL_AX`)** |
| `data/regressions/exploit_03_nat_u64_overflow.omev` | `77ce49cb04f6db9e364ebdf2994cc82f2ff5112902ef0b7dd4c9bc8520da592e` | `696 B` | `rc=0` (`PASS`, `used_axioms=NONE`) | **`rc=83` (`FAIL`, `K_ERR_ARITH_OVF`)** |

Additional CLI negative controls verified on M0:
- `--neg-ill-typed-def`: `rc=76`
- `--neg-spoof-propext`: `rc=73`
- `--neg-nat-overflow`: `rc=83`
- `--neg-int-overflow`: `rc=83`
- `--neg-non-sort-type`: `rc=75`
- All 11 prior CLI controls (`--neg-sorry` `rc=71` through `--neg-capacity` `rc=80`): `11/11 PASS`.

## 3. Quarantine Ledger & Live Re-Validation Results

Executed live via `./build/evidentia_reval quarantine-and-reval data/evidentia_ledger.tsv 1d9c0f07c401fd31213cf76995fcfea2432c4aa24c2eb794eb6c4e1f16c80131 EVID-SOUNDNESS-002 ./build/evidentia_kernel`:

- **Quarantined claims (`EVID-SOUNDNESS-002`):** `21` (`THM_SOUND_CORE`, `CORE_THEOREMS_BUNDLE`, `GB10_CAND_00..15`, and `EXPLOIT_01..03`)
- **Revoked invalid (`REVOKED_INVALID`):** `3` (`EXPLOIT_01_ILL_TYPED_DEF`, `EXPLOIT_02_SPOOF_PROPEXT`, `EXPLOIT_03_NAT_U64_OVERFLOW`)
- **Re-validated pass (`REVALIDATED_PASS`):** `18` (`THM_SOUND_CORE`, `CORE_THEOREMS_BUNDLE` = `17` theorems, and `16/16` `GB10_CAND_00..15` = `48` theorems, all `used_axioms=NONE`)
- **Read-only downstream check (`omega-bio/data/sealed/v2_core.omev`):** `PASS` (`rc=0`, `thms=15`, `inds=2`, `used_axioms=NONE`)
- **Ledger integrity (`audit-ledger data/evidentia_ledger.tsv`):** `EVIDENTIA_REVAL_AUDIT_PASS`, `ledger_rows=75`, `tail_record_hash=60bc87fee9760fd0814b63a747f99bf0982fbdc9439f59af8925970438d164f3`, `--neg-history-tamper` `rc=76`.

## 4. Reproducible Verification Commands

```sh
# 1. Zero-Lean standalone reproduction (command -v lean absent from PATH)
env PATH=/usr/bin:/bin bash scripts/gate_all.sh --no-lean --skip-gpu

# 2. Full CPU + Lean dual-check + receipt linter + SHA256SUMS gate
bash scripts/gate_all.sh --skip-gpu
```
