# Substrate-Zero Milestone 6 (M6) Receipt — Open-RTL Yosys Netlist Sim, `3-of-4` `OMSQ01` Quorum & `OMWDR01` Revocation

- **Date:** 2026-12-18
- **Status:** `PASS` (`Effect: 100.0%`, 6 of 6 milestones complete)
- **Hardware Scope:** `HOST_VERIFIED` (DGX Spark Grace AArch64 Linux, `CPU_ONLY`, `hw_writes=0`); `RTL_GATE_SIM_VERIFIED` (`Yosys 0.33` + `iverilog -g2012`/`vvp` black-box simulation of unmodified `omega-immortal/rtl/rv64_om_core.v`). Physical FPGA / bare-metal non-Arm board runs remain `BLOCKED_HARDWARE` (`UNTESTED`, `z=0` in `OM4D02`).
- **Compiler Pin:** `seed/out/omc` (`409f58b7b6b4c7b4958996f0293cca60c40a22735b518b4646c8b9e1a3323e77`)
- **Zero Scaffolding:** 100% Pure Seeded Omega (`.om`) + open Verilog (`tb_synth_rv64i.v`) (zero C, zero `gcc`, zero Python/shell in gate).

## Verification Summary

| Check | Exact Result | Scope |
| :--- | :--- | :--- |
| `omega-inspector scan --strict --json` | `quorum_wdr.om` `CLEAN rc=0 max_regs=13`; `gate_m6_rtl_quorum.om` `CLEAN rc=0 max_regs=14` | `HOST_VERIFIED` |
| `Yosys 0.33` synthesis (`rv64_om_core.v`) | Input `95a8e8bb399da7993a4901dec4a548b23d4574f9338a722400a20719c5e0e15e` (`17,152 B`) -> `792` RTL cells (`$add=12, $adff=36, $div=4, $eq=288, $mod=4, $mul=5, $mux=342, $pmux=23`), `92,554 B` `rv64_synth.v` (`0c6c3ef79539f3070c7518c5dbc7d3482ada91cdb40c976857ddf6fcbac522d8`), `0.29s` | `RTL_GATE_SIM_VERIFIED` |
| Black-box `iverilog`/`vvp` on `rv64_synth.v` | `SYNTH_RTL_SELF=EXACT` (`exit=0 cycles=66396 insns=66397 trap_illegal=0`, `b5d548a701e414bb0c7460fd624c91fe4e4a332bcf690ac0d6313bdd320e0f48`); `SYNTH_RTL_ARM=EXACT` (`exit=0 cycles=93858 insns=93859 trap_illegal=0`, `aca00cf3677236809f0f223437398c6bb429e4c65f13d58762bcf96d13799474`); bad `'G'` (`exit=4 cycles=36 insns=37 trap_illegal=0`) | `RTL_GATE_SIM_VERIFIED` |
| `gate_m6_rtl_quorum` `2x` build + positive | `GATE_M6_2X_IDENTICAL=1` (`fd90a09851b4bf5084be436ca2741a5e1565bbaf77a5a35afc2f98a454ff7a95`), `GATE_M6_RTL_QUORUM PASS checks=3 quorum=3of4 omwdr01=176B neg_controls=5 om4d_verified=1` | `HOST_VERIFIED` |
| `gate_m6_rtl_quorum` negative (`wrong`) | `WRONG_RC=62` (`GATE_M6_RTL_QUORUM FAIL step=2 code=6`) | `HOST_VERIFIED` |
| Mind4D `OM4D02` cumulative M1..M6 | `VERIFY OK nodes=26 edges=23 hyperedges=4 str_bytes=9937 version=2 hdr_crc=246f4459 pay_crc=fb2a6758`, `tension_edges=9 nz_c2=0 nz_c3=0 nz_c4=0`, `IMPACT root=gate:substrate_m6_rtl_quorum active_tip=gate:substrate_m6_rtl_quorum affected=0 tension_hits=0 unlocks=0` | `HOST_VERIFIED` |

## Negative Controls Verified (5 of 5)

1. **NC1 (`2-of-4` under-threshold quorum):** rejected with `rc=91`.
2. **NC2 (Duplicate signer public key):** signer `pk1` replaced with `pk0`; rejected with `rc=92`.
3. **NC3 (1-bit Ed25519 signature flip):** rejected with `rc=93` (`edverify mode=0` strict).
4. **NC4 (`OMWDR01` 1-bit revocation cert tamper):** rejected with `rc=94`.
5. **NC5 (Admission of `WITHDRAWN` digest):** valid `176 B` `OMWDR01` cert matches target digest; refused with `rc=95`.

## Public URLs

- https://interplane.io/drakestapleton/omega-mv
- https://github.com/drakestapleton/omega-mv
