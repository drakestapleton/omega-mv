<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `seed/substrate/m6_open_rtl_quorum/`: Open-RTL Yosys Netlist Sim, `3-of-4` `OMSQ01` Quorum & `OMWDR01` Revocation

## What This Unlocks

Milestone 6 completes the **Six-Shield Zero-Trust Substrate Suite** by closing the last two structural risks: (1) verifying that the **Yosys-synthesized netlist** of unmodified open-Verilog `omega-immortal/rtl/rv64_om_core.v` (`792` RTL cells, `92,554 B`) executes `seed0_rv64i.bin` in **pure port-level black-box simulation** (zero internal peeks) to reproduce both itself and Arm `seed0.bin` bit-for-bit, and (2) requiring a **`3-of-4` cross-substrate RFC 8032 Ed25519 quorum (`OMSQ01`)** before release while supporting a signed **`176 B` `OMWDR01` emergency withdrawal / revocation certificate** (`omega-mandate` wire format) wired directly into Mind4D `OM4D02` (`supersedes` + `om4d impact`).

| Artifact | Role | Key Measurement | Scope |
| :--- | :--- | :--- | :--- |
| `tb_synth_rv64i.v` | Pure port-level black-box testbench (2-insn RV64I trampoline, zero `u_core.*` peeks) for Yosys `rv64_synth.v` | `SYNTH_RTL_SELF=EXACT` (`66,396` cyc), `SYNTH_RTL_ARM=EXACT` (`93,858` cyc), bad `'G'` `exit=4` | `RTL_GATE_SIM_VERIFIED` (`Yosys 0.33` + `iverilog`/`vvp`); physical FPGA `BLOCKED_HARDWARE` |
| `quorum_wdr.om` | Pure-OM-2 `3-of-4` Ed25519 `OMSQ01` threshold verifier & `176 B` `OMWDR01` revocation cert | `CLEAN rc=0 max_regs=13`, 5/5 NCs (`91/92/93/94/95`) | `HOST_VERIFIED` (`a64linux`) |
| `gate_m6_rtl_quorum.om` | Master supervisor (2x build, `OMSQ01`, `OMWDR01`, cumulative M1..M6 `OM4D02` `verify`/`holonomy`/`impact`) | `checks=3 quorum=3of4 neg_controls=5`, `wrong` caught `rc=62` | `HOST_VERIFIED` (`a64linux`) |
| `substrate_m6.tsv` | Final incremental `OM4D02` shard (`supersedes` + `|S|=4` `he:substrate_m6_quorum_seal`) | `nodes=26 edges=23 hyperedges=4` (cumulative M1..M6) | `HOST_VERIFIED` (`om4d`) |

## Reproduce

```sh
# 1. Static hazard scan (CLEAN, rc=0)
~/.local/bin/omega-inspector scan --strict --json seed/substrate/m6_open_rtl_quorum/quorum_wdr.om
~/.local/bin/omega-inspector scan --strict --json seed/substrate/m6_open_rtl_quorum/gate_m6_rtl_quorum.om

# 2. Yosys synthesis + black-box iverilog/vvp netlist sim of unmodified omega-immortal/rtl/rv64_om_core.v
yosys -p "read_verilog -sv /path/to/rv64_om_core.v; hierarchy -check -top rv64_om_core; proc; opt_expr; opt_clean; memory -nomap; opt_clean; stat; write_verilog -noattr /tmp/rv64_synth.v"
iverilog -g2012 -o /tmp/synth_bb.vvp /tmp/rv64_synth.v seed/substrate/m6_open_rtl_quorum/tb_synth_rv64i.v
vvp /tmp/synth_bb.vvp +BIN=seed/substrate/m2_multi_isa/seed0_rv64i.bin +IN=seed/substrate/m2_multi_isa/seed0_rv64i.hex +OUT=/tmp/synth_self.bin

# 3. Master M6 gate on DGX Spark (3-of-4 OMSQ01 + OMWDR01 + cumulative M1..M6 OM4D02)
cat si/directives/om2.om seed/ng/sha256.om seed/substrate/m6_open_rtl_quorum/gate_m6_rtl_quorum.om | seed/out/omc > /tmp/gate_m6
chmod +x /tmp/gate_m6
/tmp/gate_m6 seed/out/omc . /tmp/m6_scr ~/workspace/omega-mind4d/build/om4d
```

Public repository links:
- https://interplane.io/drakestapleton/omega-mv
- https://github.com/drakestapleton/omega-mv
