<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `seed/substrate/m2_multi_isa/`: Non-Arm Cold-Birth Roots (`x86-64`, `RV64I`, Open-RTL & Bare-Metal `x86efi`)

## What This Unlocks

Milestone 1 removed single-author blind spots on Arm AArch64, yet all bootstrap seeds still ran on one instruction set (Arm). Milestone 2 breaks single-ISA correlation by shipping independent, pure `W^X` (`PF_R|PF_X=5`) cold-birth seeds in **x86-64** (`328 B`) and **RISC-V RV64I** (`372 B`), proving a full **9-edge cross-ISA convergence cycle** (`AArch64 <-> x86-64 <-> RV64I`), executing the `RV64I` seed directly on unmodified open-Verilog RTL (`omega-immortal/rtl/rv64_om_core.v`), and emitting a zero-OS bare-metal `target x86efi` `BOOTX64.EFI` USB verifier ready for physical Intel iMac qualification.

| Artifact | Role | Size | Scope |
| :--- | :--- | ---: | :--- |
| `seed0_x86_64.hex` / `.bin` | Native `EM_X86_64` (`62`) `W^X` cold seed (`read=0, write=1, exit=60`) | `328 B` | `EMULATED` (`qemu-x86_64`, `objdump` audited, 18 edge cases) |
| `seed0_rv64i.hex` / `.bin` | Native `EM_RISCV` (`243`) `W^X` cold seed (`ecall` `63/64/93`, `63` insns) | `372 B` | `EMULATED` (`qemu-riscv64`) + `RTL_SIM_IVERILOG` (`rv64_om_core.v`) |
| `tb_seed_rv64i.v` | Minimal stdin/stdout/exit ECALL wrapper around unmodified `rv64_om_core.v` | — | `RTL_SIM_IVERILOG` (`iverilog -g2012` + `vvp`, `trap_illegal=0`) |
| `seed_m2_verify.om` | Portable pure-OM-2 `RV64I` opcode allowlist + `4,106`-step bisimulator + 4 NCs | — | `HOST_VERIFIED` (`a64macos`, `a64linux`), `EMULATED` (`x86linux`) |
| `m2_efi_seed_check.om` | Zero-OS `target x86efi` `BOOTX64.EFI` hex-parser & SHA-256 verifier | `35,840 B` EFI | `EMULATED` (`qemu-system-x86_64` + `OVMF_CODE_4M.fd`); physical Intel iMac `BLOCKED_HARDWARE` |
| `gate_m2_multi_isa.om` | Master supervisor (2x build, 9-edge cycle, `hex1`, `x86efi`, `OM4D02`) | — | `HOST_VERIFIED` (`a64linux` orchestrator) |

## Reproduce

```sh
# 1. Static hazard audit (all CLEAN)
~/.local/bin/omega-inspector scan seed/substrate/m2_multi_isa/seed_m2_verify.om --strict --json
~/.local/bin/omega-inspector scan seed/substrate/m2_multi_isa/m2_efi_seed_check.om --strict --json
~/.local/bin/omega-inspector scan seed/substrate/m2_multi_isa/gate_m2_multi_isa.om --strict --json

# 2. Master M2 gate on DGX Spark (AArch64 + qemu-x86_64 + qemu-riscv64 + OM4D02)
cat si/directives/om2.om seed/ng/sha256.om seed/substrate/m2_multi_isa/gate_m2_multi_isa.om | seed/out/omc > /tmp/gate_m2
chmod +x /tmp/gate_m2
/tmp/gate_m2 seed/out/omc . /tmp/m2_scr ~/workspace/omega-mind4d/build/om4d /usr/bin/qemu-x86_64 /usr/bin/qemu-riscv64

# 3. Open-Verilog rv64_om_core.v execution (with omega-immortal/rtl/rv64_om_core.v)
iverilog -g2012 -o /tmp/sim.vvp /path/to/rv64_om_core.v seed/substrate/m2_multi_isa/tb_seed_rv64i.v
vvp /tmp/sim.vvp +BIN=seed/substrate/m2_multi_isa/seed0_rv64i.bin +IN=seed/substrate/m2_multi_isa/seed0_rv64i.hex +OUT=/tmp/self.bin
```

Public repository links:
- https://interplane.io/drakestapleton/omega-mv
- https://github.com/drakestapleton/omega-mv
