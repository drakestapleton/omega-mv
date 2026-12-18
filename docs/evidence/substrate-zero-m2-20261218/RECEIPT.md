# Milestone 2 Receipt: Non-Arm Cold-Birth Roots (`seed/substrate/m2_multi_isa/`)

- **Date:** `2026-12-18`
- **Repository:** `omega-mv` (base commit `c7a422fefff306fb4f9084b66d1e319f5229d606`)
- **Milestone Scope:** `Effect: 33.3% (2 of 6)` across the Six-Shield Substrate-Zero roadmap (`M1` and `M2` complete; `M3` through `M6` pending).
- **Execution Verdict:**
  - `HOST_VERIFIED` on DGX Spark Grace Linux AArch64 (`seed/out/omc` `409f58b7b6b4c7b4958996f0293cca60c40a22735b518b4646c8b9e1a3323e77`) and Apple M2 macOS ARM64 (`seed/out/omc-macos`)
  - `EMULATED` for `x86-64` Linux ELF (`/usr/bin/qemu-x86_64`), `RV64I` Linux ELF (`/usr/bin/qemu-riscv64`), and bare-metal `target x86efi` `BOOTX64.EFI` (`/usr/bin/qemu-system-x86_64` + `/usr/share/OVMF/OVMF_CODE_4M.fd`)
  - `RTL_SIM_IVERILOG` for `seed0_rv64i.bin` executing on unmodified `omega-immortal/rtl/rv64_om_core.v` (`iverilog -g2012` + `vvp`)
  - Physical non-Arm hardware (`x86-64` Intel iMac, physical `RV64I` silicon, FPGA): `BLOCKED_HARDWARE` (`UNTESTED` `z=0` in `OM4D02`)
  - GPU hardware touches: `NOT_RUN` (`hw_writes=0`)

## 1. Static Hazard Audits (`omega-inspector scan --strict --json`)

- `seed/substrate/m2_multi_isa/seed_m2_verify.om`: `rc=0`, `verdict=CLEAN`, `functions=45`, `max_regs=12`, `reg_over=0`, `param_over6=0`, `eager_bounds=0`, `unbounded_while=0`, `call_cycles=0`, `zeon_retry_trap=0`.
- `seed/substrate/m2_multi_isa/m2_efi_seed_check.om`: `rc=0`, `verdict=CLEAN`, `functions=13`, `max_regs=11`, `reg_over=0`, `param_over6=0`, `eager_bounds=0`, `unbounded_while=0`, `call_cycles=0`, `zeon_retry_trap=0`.
- `seed/substrate/m2_multi_isa/gate_m2_multi_isa.om`: `rc=0`, `verdict=CLEAN`, `functions=27`, `max_regs=12`, `reg_over=0`, `param_over6=0`, `eager_bounds=0`, `unbounded_while=0`, `call_cycles=0`, `zeon_retry_trap=0`.

## 2. Cold-Birth Seed Digests & Cross-ISA Convergence

- Arm AArch64 `seed/rung0/seed0.bin` (`408 B`): `aca00cf3677236809f0f223437398c6bb429e4c65f13d58762bcf96d13799474`
- x86-64 `seed/substrate/m2_multi_isa/seed0_x86_64.bin` (`328 B`, `EM_X86_64=62`, `PF_R|PF_X=5`): `8b288c766cdcf5383af109364d7712c5d173fd79925eb7eaa350a9ce4d667d15` (`x86_64-linux-gnu-objdump -D` audited: syscalls strictly `{0, 1, 60}`, 18/18 edge cases pass)
- RISC-V `seed/substrate/m2_multi_isa/seed0_rv64i.bin` (`372 B`, `EM_RISCV=243`, `PF_R|PF_X=5`, `63` insns): `b5d548a701e414bb0c7460fd624c91fe4e4a332bcf690ac0d6313bdd320e0f48`
- **9-edge cross-ISA cycle (`AArch64 <-> x86-64 <-> RV64I`) + `hex1.bin` (`920e1756...`)**: `GATE_M2_MULTI_ISA PASS checks=4 cycle_edges=9 neg_controls=4 efi_pe32=1 om4d_verified=1`
- **4,106-transition RV64I software bisimulation + 4/4 negative controls** (`NC1_G`, `NC2_comm`, `NC3_rwx`, `NC4_ecall`): `SEED_M2_VERIFY PASS checks=5 transitions=4106 neg_controls=4` (`wrong` controls caught: `rc=15` on `seed_m2_verify`, `rc=23` on `gate_m2_multi_isa`)

## 3. Open-Verilog `omega-immortal/rtl/rv64_om_core.v` Execution (`iverilog -g2012` + `vvp`)

| Case | Exit | `trap_illegal` | Cycles | Output Check |
| :--- | ---: | ---: | ---: | :--- |
| `seed0_rv64i.bin < seed0_rv64i.hex` | `0` | `0` | `66,395` | `RTL_SELF=EXACT` (`372 B`) |
| `seed0_rv64i.bin < seed/rung0/seed0.hex` | `0` | `0` | `93,857` | `RTL_ARM=EXACT` (`408 B`) |
| `seed0_rv64i.bin < "1234567"` | `1` | `0` | `136` | Partial word refused |
| `seed0_rv64i.bin < "G"` | `4` | `0` | `35` | Bad hex character refused |

## 4. Zero-OS `target x86efi` `BOOTX64.EFI` (`qemu-system-x86_64` + `OVMF_CODE_4M.fd`)

- Binary: `BOOTX64.EFI` (`35,840 B`, `sha256=4e776240eeca57a79d4d9768d3e985f7d53a58d378cd583c1e11f9806d5c32be`)
- Boot output & persisted FAT16 USB `\M2_X64_RECEIPT.TXT`:
  - `CPU     : AuthenticAMD | QEMU Virtual CPU version 2.5+`
  - `[1/3] Rung-0 hex parser KAT (comments/case/LE pack): PASS`
  - `[2/3] SHA-256 KAT (abc -> ba7816bf...): PASS sha256=ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad`
  - `[3/3] Negative controls (bad char=4, partial=1): PASS`
  - `M2_X64_EFI_PASS (ready for physical Intel iMac USB qualification)`
  - `RECEIPT_SAVED: \M2_X64_RECEIPT.TXT on USB drive`

## 5. Mind4D `OM4D02` Shard Audit (`substrate_m1_m6.tsv` + `substrate_m2.tsv`)

- M1's immutable `seed/substrate/shards/substrate_m1_m6.tsv` left untouched (`SHA256SUMS.txt` `10/10 OK`).
- Combined M1+M2 slab (`om4d ingest2` + `verify` + `holonomy`):
  `STATS nodes=13 edges=10 hyperedges=2 version=2 str_bytes=4912 lightcone_c=8192 causal_edges=8 tension_edges=2 nz_c2=0 nz_c3=0 nz_c4=0 hdr_crc=d06fdbf3 pay_crc=3ab14589 parity_fnv=4517b2c40a3930ac`
  `EPISTEMIC FORMALLY_PROVED=1 MEASURED=5 INFERRED=4 HYPOTHESIZED=0 CONTRADICTED=2 UNTESTED=1`
