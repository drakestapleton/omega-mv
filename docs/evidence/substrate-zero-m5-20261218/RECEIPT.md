# Substrate-Zero Milestone 5 (M5) Receipt — Anti-Lying-Eyes `OMZK01` v2 STARK, `OMTRED` Framing & `DM127` Fault Trapping

- **Date:** 2026-12-18
- **Status:** `PASS` (`Effect: 83.3%`, 5 of 6 milestones complete)
- **Hardware Scope:** `HOST_VERIFIED` (DGX Spark Grace AArch64 Linux, `CPU_ONLY`, `hw_writes=0`).
- **Compiler Pin:** `seed/out/omc` (`409f58b7b6b4c7b4958996f0293cca60c40a22735b518b4646c8b9e1a3323e77`)
- **Zero Scaffolding:** 100% Pure Seeded Omega (`.om`) (zero C, zero `gcc`, zero Python/shell in gate).

## Verification Summary

| Check | Exact Result | Scope |
| :--- | :--- | :--- |
| `omega-inspector scan --strict --json` | `observer_guard.om` `CLEAN rc=0 max_regs=15`; `gate_m5_observer.om` `CLEAN rc=0 max_regs=14` | `HOST_VERIFIED` |
| `goldilocks_stark` (`OMZK01` v2 `F_{p^2}`) | `2x` identical (`aa92104aacdc9fb5f7f9f9cc7efb584ad3db4fcb8f417199af6a35bfe250c1f2`); `extension_degree=2, fri_queries=67, blowup_factor=8, pow_grinding_bits=20, conjectured_soundness_bits=128` (field-capped; raw `221`), `proven_johnson_bits=120.5`; `prove_ms=1061`, `verify_ms=14`, `191,416 B` (`649f437a7185c7a7393832e4be301259f19a29850eeab8006e10cd5d3c78e620`) | `HOST_VERIFIED` |
| `observer_guard` `2x` build + `selftest` | `2x` identical (`6c4c899854124bbeb6c00fa91688894cff85f38158eb1bf052bf7e1c3903ef84`), `ok.omtr` (`075e35609004d1c0e122a4b357f5101590726034b33b476b8461832308c5ba8f`) | `HOST_VERIFIED` |
| `gate_m5_observer` `2x` build + positive run | `GATE_M5_2X_IDENTICAL=1` (`a89cd83ff4940489732099cfa3f07bd2481549b7f5119373b00704f2af2db486`), `GATE_M5_OBSERVER PASS checks=6 stark_j120=1 omtred=1 dm127_dual=1 halt_seal=1 neg_controls=7 om4d_verified=1` | `HOST_VERIFIED` |
| `gate_m5_observer` negative control (`wrong`) | `WRONG_RC=55` (`GATE_M5_OBSERVER FAIL step=5 code=1`) | `HOST_VERIFIED` |
| Mind4D `OM4D02` cumulative M1..M5 | `VERIFY OK nodes=23 edges=20 hyperedges=3 str_bytes=8658 version=2 hdr_crc=2fc57839 pay_crc=c712522c`, `tension_edges=8 nz_c2=0 nz_c3=0 nz_c4=0` | `HOST_VERIFIED` |

## Negative Controls Verified (7 of 7)

1. **NC1 (1-bit STARK proof tamper):** flipped byte `[1000]` in `191,416 B` `OMZK01` v2 proof rejected by independent verifier.
2. **NC2 (`0`-byte `OMTRED` stream):** rejected fail-closed with `rc=4`.
3. **NC3 (Truncated `OMTRED` stream):** last 8 bytes stripped; rejected with `rc=4`.
4. **NC4 (1-bit `OMTRED` MAC tamper):** rejected with `rc=4` (and tripped persistent `latch_b`).
5. **NC5 (Stale-nonce replay):** valid trace checked against wrong nonce `2026121800` vs `2026121805`; rejected with `rc=78`.
6. **NC6 (Live `Horner != Estrin` ALU fault):** `observer_guard fault-probe` injected 1-bit fault over $M_{127} = 2^{127} - 1$; trapped with `rc=108`.
7. **NC7 (Sticky `HALT-SEAL` latch):** after `NC4` tripped `latch_b`, subsequent clean verify of valid `ok.omtr` refused with `rc=88`.

## Public URLs

- https://interplane.io/drakestapleton/omega-mv
- https://github.com/drakestapleton/omega-mv
