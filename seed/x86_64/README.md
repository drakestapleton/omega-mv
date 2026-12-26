<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `seed/x86_64/`: Native x86-64 Seed-Chain Bootstrap Ladder

Rebuilds Omega natively on x86-64 Linux from [`seed0_x86_64.hex`](../substrate/m2_multi_isa/seed0_x86_64.hex) through Rungs 0-5 and Rung-6 `seed/out/omc-x86_64`. Only `seed/rung0/load0.sh` (POSIX `printf`) sits outside the chain:

```text
seed0_x86_64.hex --load0.sh (POSIX printf)--> seed0_x86_64 (328 B, PF_R|PF_X)
  --> hex1_x86_64 (888 B, W^X)
  --> asm2_x86_64 (2,134 B, W^X)
  --> om4_x86_64 (15,950 B, W^X)
  --> omc stage1 (1,636,242 B, built by om4_x86_64 from seed/omc/omc.om)
  --> omc stage2 (1,798,618 B, target x86linux + seed/omc/omc.om)
  --> omc stage3 (1,798,618 B, byte-exact self-host fixpoint: stage2 == stage3)
  --> omc_uni (8,507,035 B, Rung-6 unified seed/out/omc-x86_64, SHA-256 7d543cafbcf8...)
```

Every rung is a static little-endian `ET_EXEC` `EM_X86_64` (`62`) ELF64 binary with strict `W^X` segments (`PT_LOAD` `PF_R|PF_X=5` for code/read-only data and `PF_R|PF_W=6` zero-fill BSS for tables/buffers; `seed0_x86_64` uses a single `PF_R|PF_X=5` segment and stack scratch only).

## Files

| File | Role | Bytes |
| :--- | :--- | ---: |
| `hex1_x86_64.hex` | Rung-1 source in `seed0_x86_64` 8-hex-digit word format | - |
| `hex1_x86_64.hex1` | Rung-1 byte-pair source for `hex1_x86_64` self-reproduction | - |
| `hex1_x86_64.bin` | Built Rung-1 hex-pair & single-char label loader (`:c`, `%c` rel32, `&c` abs32) | 888 |
| `asm2_x86_64.hex1` | Rung-2 source in `hex1_x86_64` byte-pair format | - |
| `asm2_x86_64.bin` | Built Rung-2 symbolic assembler (`:NAME`, `= NAME XX...`, `.b`/`.w`/`.q`/`.z`/`.s`, `%NAME`, `&NAME`) | 2,134 |
| `table_x86_64.s2` | Intel SDM Vol. 2 opcode byte definitions read before `om4_x86_64.s` | - |
| `om4_x86_64.s` | Rung-4 Omegese compiler source in `asm2_x86_64` syntax (`p_filesz` / `p_memsz` self-sized) | - |
| `om4_x86_64.bin` | Built Rung-4 native x86-64 compiler (`global *`, `enlarge`, `envcnt`/`envread`, `new`, `bound`, `long`/`int`, `read`/`write`/`exit`, traps `101`-`107`) | 15,950 |

## Challenge verification

On native x86-64 Linux (or WSL 2), run `run.sh` directly or run the full standalone gate with negative controls:

```sh
sh seed/challenge/run.sh --expect seed/challenge/expected-x86_64-v2.0.0.txt
# or full standalone gate + negative controls:
sh seed/challenge/test-seed-x86.sh
```

On AArch64 Linux (with `qemu-x86_64` installed; `EMULATOR_VERIFIED`, `NATIVE_X86_64=NOT_RUN`), run the emulation-aware standalone gate (direct `seed/challenge/run.sh --expect seed/challenge/expected-x86_64-v2.0.0.txt` intentionally refuses on AArch64 with `CHALLENGE NOT_RUN`, `rc=3`):

```sh
sh seed/challenge/test-seed-x86.sh
```

See [`seed/challenge/CHALLENGE.md`](../challenge/CHALLENGE.md) for all 7 published Omega 2.0.0 tables, digests, and honest verification scopes.
