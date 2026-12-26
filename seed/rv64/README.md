<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `seed/rv64/`: Native RISC-V RV64 Bootstrap Ladder (Rungs 0 to 2) and Backend

The 372-byte loader builds a label-resolving linker. The linker builds a
table-driven assembler that can assemble itself byte for byte. This directory
also contains the [RV64 Linux backend](rv64_lib.om) and the
[reference interpreter](rv64_sim.om) used to test compiler output.

Every rung binary in this chain is a static little-endian `ET_EXEC` `EM_RISCV` (`243`) ELF64 executable using pure RV64I machine code, a single `PT_LOAD` `PF_R|PF_X=5` segment (strict W^X), and only Linux RV64 syscalls `read(63)`, `write(64)`, and `exit(93)`. Stack frames match each rung's role: Rung 0 (`seed0_rv64i.s`, 372 B) allocates a 16-byte stack frame (`addi x2 x2 -16`), while Rung 1 (`hex1_rv64`, 1,108 B) and Rung 2 (`asm2_rv64`, 2,824 B) each allocate a 63,488-byte stack-resident scratch frame. Because every rung fits inside 64 KiB of stack with only those three syscalls, the Rung 0 -> Rung 1 -> Rung 2 cold-birth and self-hosting chain executes bit-exact across three independent environments:

1. `/usr/bin/qemu-riscv64` (`EMULATOR_VERIFIED`): all cold-birth steps, Rung-1 and Rung-2 self-hosting fixpoints, AArch64 cross-builds, Rung-2 to Rung-0 triangle, RV64IM ELF execution, `omc --target rv64` bounded subset, and all 36 negative controls.
2. Pure seeded OM-2 `seed/rv64/rv64_sim.om --replay` (and `seed/out/omc --build-app rv64-sim`, `SIMULATOR_VERIFIED`): bit-exact parity with `qemu-riscv64` across all ladder rungs, self-hosting fixpoints, AArch64 cross-builds, RV64IM ELF execution, `omc --target rv64` bounded subset, and all 36 negative controls.
3. Open-Verilog `core/immortal/rtl/rv64_om_core.v` + `seed/substrate/m2_multi_isa/tb_seed_rv64i.v` (`RTL_SIM_IVERILOG`, `iverilog -g2012` + `vvp`): replayed bit-exact with `RTL_SEED_DONE exit=0 trap=0` on `r0_self` (66,395 cycles), `r0_to_r1` (82,948 cycles), `r1_self` (151,359 cycles), `r1_to_r2` (304,856 cycles), `r2_self` (1,418,946 cycles), and `r2_to_r0` (262,706 cycles), plus the entry illegal-opcode `0xffffffff` negative control asserting `trap=1` (1 cycle).

## Ladder Chain (Verified Scope: `PARTIAL_LADDER`, `RUNG0_VERIFIED`, `RUNG1_VERIFIED`, `RUNG2_VERIFIED`)

```text
seed0_rv64i.hex --load0.sh (POSIX printf)--> seed0_rv64i.bin (372 B, RV64I, PF_R|PF_X=5, 16 B stack frame)
  --> hex1_rv64.bin (1,108 B, RV64I, PF_R|PF_X=5, 63,488 B stack frame)
        self-host fixpoint:  hex1_rv64.bin < hex1_rv64.hex1 == hex1_rv64.bin
        cross-ISA builds:    seed/rung1/hex1.hex1 -> hex1.bin (776 B), seed/rung2/asm2.hex1 -> asm2.bin (2,464 B)
  --> asm2_rv64.bin (2,824 B, RV64I, PF_R|PF_X=5, 63,488 B stack frame)
        self-host fixpoint:  cat table_rv64.s2 asm2_rv64.s | asm2_rv64.bin == asm2_rv64.bin
        Rung-2 -> Rung-0:    cat table_rv64.s2 seed0_rv64i.s | asm2_rv64.bin == seed0_rv64i.bin (372 B)
```

## Honest Scope Boundary (`BOUNDED_SUBSET_OSC1IR_32K`, `NO_OM4_RV64`, `NO_OMC_RV64_SELF_HOST`)

- **Verified today (`PARTIAL_LADDER`, `RUNG0_VERIFIED`, `RUNG1_VERIFIED`, `RUNG2_VERIFIED`, `EMULATOR_VERIFIED`, `SIMULATOR_VERIFIED`, `RTL_SIM_IVERILOG`, `BOUNDED_SUBSET_OSC1IR_32K`):** Cold-birth Rungs 0, 1, and 2 (`seed0_rv64i.bin` -> `hex1_rv64.bin` -> `asm2_rv64.bin`), both Rung-1 and Rung-2 self-hosting fixpoints, AArch64 cross-builds, Rung-2 to Rung-0 symbolic convergence, RV64IM ELF assembly and execution, and `seed/out/omc --target rv64` bounded pure-`.om` compilation (scalar arithmetic, helper calls, bounded loops, traps 101/102/103/104/105/107/108, up to 32 KiB stack arena, `read 0` / `write 1`).
- **Native compiler scope (`NO_OM4_RV64`, `NO_OMC_RV64_SELF_HOST`)**. Rung 4 (`om4_rv64`) and native RV64 self-hosting of `omc` remain open. The bounded target lacks dynamic globals, `enlarge`, file and argument APIs required by the full compiler.

## Compiling RV64 Linux programs

`omc --target rv64` accepts scalar source, packed PROGRAM input and binary
OSC1IR. The public binary reader accepts up to 32 functions. Its scalar v7
subset supports `f32`, `f64` and same-width bitcasts with no external
declarations or regions. Source programs can use recursion. The
[private source linker](../../gpu/tile/OMGC.md#rv64-programs) supports
fixed arrays, including separate local storage per active call within
the 32 KiB arena.

Integer code runs on RV64IM. The floating-point path uses F/D instructions
for arithmetic, comparisons and conversions. Linux source supports fixed
`f32` and `f64` globals. Scalar `fma` rounds once at the operand precision.
The [mixed-precision fixture](fd_fma.om) checks nested evaluation order,
NaN payload storage and a case where widening to binary64 would change
the binary32 result. It exits with status 73. FMA is private to source
compilation and leaves the public OSC1IR format unchanged.

The simulator implements the
emitted instruction subset with static rounding. It does not model accrued
exception flags or floating-point control registers.

To check a compiler built from these sources on AArch64 Linux, set `OMC`
to its path. Run the commands from the project root with QEMU installed.
The [scalar fixture](fd_scalar.om) exits with status 73 on success.

```sh
"$OMC" --target rv64 --out fd.elf < seed/rv64/fd_scalar.om
"$OMC" --build-app rv64-sim --out rv64-sim
chmod +x rv64-sim fd.elf
sim=0
./rv64-sim fd.elf || sim=$?
test "$sim" = 73 || exit 1
emu=0
qemu-riscv64 fd.elf || emu=$?
test "$emu" = 73 || exit 1
sh seed/omc/gate-uni-m4.sh --self-host "$OMC"
```

## Bootstrap file inventory

The sizes and hashes below record the Omega 2.0.0 snapshot
(`0ed6a73bc`). For the compiler under test, hash its own source files.

| File | Role | Bytes | SHA-256 |
| :--- | :--- | ---: | :--- |
| `hex1_rv64.hex` | Rung-1 source in `seed0_rv64i` 8-hex-digit word format | 5,831 | `dd4c67e3ad7b6ccb4ea8e9a83e3244f7199e0c5f6c3e7ae9859d6666076f02e5` |
| `hex1_rv64.hex1` | Rung-1 self-hosting source with `:c` labels and `%c` RV64I relocations | 5,952 | `45df9e1284b90fa83ff2acbd3f6a27a1f651b09603cedbf78b905088098ade40` |
| `hex1_rv64.bin` | Cold-birthed Rung-1 RV64I hex linker (`:c`, `@c`, `%c`, `&c` AUIPC+ADDI pair check; exits 0..11) | 1,108 | `d531273c498d7aacd4015d4fd0418e088d560d0f77f4c3ab13511065617068bc` |
| `table_rv64.s2` | RV64IM instruction table (`rP`, `iP.W`, `sP.W`, `S`, `B`/`b`, `J`/`j`, `H`, `L`) | 2,984 | `91e89bd36a9525b4ed1528f16fbde342a61c35ae5bc77efa8829563ccd4270c1` |
| `asm2_rv64.hex1` | Rung-2 source in `hex1_rv64` symbolic word format (`:c`, `%c`, `&c`) | 8,115 | `983361791a20977d07ebfd3b6e0ca5126947d6b68126158f98596b1fce4742c4` |
| `asm2_rv64.s` | Rung-2 assembler written in its own symbolic assembly language | 12,114 | `2fbeb2ff7dbf9738a7b228bb88358574c316daa599625a0b4e637653a199ea01` |
| `asm2_rv64.bin` | Cold-birthed Rung-2 table-driven RV64IM assembler (`.b`/`.w`/`.q`, NUL and 32-bit base validation; exits 0..16) | 2,824 | `a647a0a3cd1f2347b336ea7d2ba30faf74eaf4e4324c4adc26614f752b53eead` |
| `seed0_rv64i.s` | Symbolic RV64I source of Rung-0 (`table_rv64.s2 + seed0_rv64i.s -> seed0_rv64i.bin`, 16 B stack frame) | 1,831 | `d98ef10c8ba296d8dc4599281306750b8c51fd46dff0cacaf4f3bc9e80287f24` |
| `gate_rv64_ladder.om` | Standalone Pure Seeded OM-2 gate (hex-born R0, Rungs 0..2, `--target rv64`, 36 negative controls) | 30,336 | `dc956e3460ab65076398b62a9534811134e46e43f9b100d9bae7f377ea476f37` |
| `rv64_lib.om` | 2.0.0 OSC1IR v1 -> RV64IM ELF64 backend library (used by `omc --target rv64`) | 36,729 | `522bd08a363e94408c01f722a7358fbcdd21e13c52650e6bfcf967a5ef5d62c4` |
| `rv64_sim.om` | 2.0.0 RV64IM ELF64 validator and reference interpreter (`--replay`) | 18,261 | `91ef8bf2059d0b38957cc14eb1cfbba480b2d28013acbecc0e1b6f22381310ce` |

## Verification

```sh
# Build and run the standalone pure-Omega RV64 ladder gate (establishes Rung 0 from seed0_rv64i.hex):
seed/out/omc --out /tmp/gate_rv64_ladder < seed/rv64/gate_rv64_ladder.om
chmod 755 /tmp/gate_rv64_ladder
/tmp/gate_rv64_ladder "$PWD" /tmp/rv64_ladder_scr "$PWD/seed/out/omc" "$(command -v qemu-riscv64)"

# Open-Verilog RTL simulation (core/immortal/rtl/rv64_om_core.v + tb_seed_rv64i.v):
iverilog -g2012 -o /tmp/rv64_sim.vvp core/immortal/rtl/rv64_om_core.v seed/substrate/m2_multi_isa/tb_seed_rv64i.v
vvp /tmp/rv64_sim.vvp +BIN=seed/substrate/m2_multi_isa/seed0_rv64i.bin +IN=seed/rv64/hex1_rv64.hex +OUT=/tmp/rtl_hex1.bin
cmp -s /tmp/rtl_hex1.bin seed/rv64/hex1_rv64.bin
```
