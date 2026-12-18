# Milestone A8 Receipt: Native macOS System Library Calls & Callbacks (`libfn`, `libptr`, `libcall`, `libback`)

- **Date (UTC):** 2026-12-18
- **Repository:** `omega-mv` (`seed/omc/omc.om`, `seed/omc/gate-macos-lib.sh`, `seed/omc/size-history.tsv`, `seed/out/omc*`)
- **Base commit:** `2e69c97ffc33b0952ade49085094346b52ee38ed` (Milestone A7)
- **Hardware / Execution Scope:**
  - `host_cpu_spark_a64=HOST_VERIFIED` (DGX Spark Linux AArch64: cold bootstrap from 408-byte `seed0.hex`, `diaggen`, 8 `size-record` cases, 4 probes, `gate-macos-lib.sh` compile/header/negative controls, `gate-range.sh` 39/39, `gate-simd.sh` 10/10, `gate-regalloc.sh`, `gate-params8.sh`, `gate-global-view.sh`)
  - `host_cpu_macos_a64=HOST_VERIFIED` (Apple M2 macOS ARM64: 3rd leg of 3x3 cross-host bit-exact fixpoint, `gate-simd.sh` 10/10, and full `gate-macos-lib.sh` executing all 8 NG `seed/ng/a64/tests/macho/lib/*.om` live dylib, Objective-C, and callback fixtures + `target a64macos` `libwrite` with embedded ad-hoc `LC_CODE_SIGNATURE` and zero external `codesign`)
  - `qemu_x86_64=EXERCISED_EMULATED` (x86-64 Linux via `qemu-x86_64`: cross-host fixpoint, `gate-range.sh` 39/39, `gate-simd.sh` 10/10, `gate-regalloc.sh`, `gate-params8.sh`, `gate-global-view.sh`)
  - `physical_gb10_gpu=NOT_RUN` (`XID_DELTA=0` / no GPU opened)

## What Changed in `seed/omc/omc.om`

1. **Target-Scoped macOS Library Words (`kwm`, `kwx`, `mlibval`, `mlibc`) and `target macos` Alias (`xlead`):**
   - Ported NG `seed/ng/a64/DESIGN.md` Sections 13 and 14 (`libfn`, `libptr`, `libcall`, `libback`) directly into `omc`'s `a64macos` Mach-O backend, accepting both `target a64macos` and `target macos` headers.
   - Outside `target a64macos` / `target macos`, `libfn`, `libptr`, `libcall`, and `libback` remain ordinary user identifiers (`pos_a8_libname`).
   - Non-library macOS binaries (`mlib == 0`) emit zero `LC_DYLD_INFO_ONLY` bind records (`bind_size = 0`, verified by `pos_a8_nolib`), preserving the zero-dynamic-bind default for `omc-macos` and normal standalone macOS executables.
2. **On-Demand 16 KiB Link Page & Embedded Ad-Hoc Signing (`mhdr`, `mentry`, `meof2`):**
   - When a macOS program uses `libfn`, `libptr`, `libcall`, or `fn libback`, `meof2` prepends a 16 KiB zero-filled link page at `__DATA + 0` (`X28 - 16384`: `+0` `_dlopen`, `+8` `_dlsym`, `+16` dyld entry C stack `SP`, `+24` enclosing Omega `SP`, `+32` callback table pointer `mlb_ent`), emits the 24-byte `LC_DYLD_INFO_ONLY` bind table (`bind_off = fl`, `bind_size = 24`) into `__LINKEDIT`, aligns `LC_CODE_SIGNATURE` to `fl + 48`, and hashes/ad-hoc signs the entire binary including the bind opcodes in `msig`.
3. **Reentrant C/Objective-C Callbacks (`mback`) and Register Headroom (`sp_word`, `sp_need`):**
   - Validates `fn libback k ulong a ulong b ulong c ulong d ulong e ulong to ulong` (refusing wrong arity, return type, or parameter type with compile `error 9`), emits 16 C-ABI callback trampolines (`libfn 2..17`), saves `X19..X28`, `X29`, `X30` and link words 16/24 in a 112-byte C frame, reloads pinned globals via `pinlo`, switches to the enclosing Omega stack, invokes `libback`, and restores the exact C frame on return.
   - Updated `sp_word` to account for target-scoped keywords (`kwx`) and adjusted `sp_need` AArch64 headroom (`a_rmax - 4`) so register-pressured functions mixing floats and `libcall` (`libloop.om`) spill cleanly instead of exhausting registers.

## Verification Receipts

### 1. Cold Bootstrap & 3x3 Cross-Host Bit-Exact Fixpoint

- Cold bootstrap (`sh seed/omega-from-seed.sh` on DGX Spark): `PASS` (`SIZE_RECORD PASS cases=8`, 4 probes `PASS`, `RC=0`).
- 3x3 cross-host bit-exact fixpoint across Spark AArch64, `qemu-x86_64`, and Apple M2 macOS:
  - `seed/out/omc` (`a64linux`): `53421fce5b1b2ba9f86c87f3bd20ec56bc7cec4f887315ab5a616f283dd40d0c`
  - `seed/out/omc-x86_64` (`x86linux`): `114abeecbd20c6b9879ec8a795d71dae06214ca442ecbe08881b19012251a935`
  - `seed/out/omc-macos` (`a64macos`): `ae8f1b5691e1201733aa215bfad7e3972a5081bfb64319aa263d0f5bb79839ff`

### 2. Gate Suites (Positive + Negative Controls)

| Gate | Host / Target | Result |
|---|---|---|
| `seed/omc/gate-macos-lib.sh` (9 compile/header/negative controls + 9 live macOS dylib/ObjC/callback executions: `libwrite`, `libmath`, `libobjc`, `libloop`, `libshort`, `libnull`, `libback`, `libbackobjc`, `a64macos_write`) | Apple M2 macOS (`HOST_VERIFIED`) | `GATE-MACOS-LIB PASS` (18/18) |
| `seed/omc/gate-macos-lib.sh` (compile/header/negative controls: `pos_a8_libname`, `bind_size=0/24`, `error 20/7/9/16`) | Spark AArch64 (`HOST_VERIFIED`) | `GATE-MACOS-LIB PASS` (9/9) |
| `seed/omc/gate-range.sh` (39 cases) | Spark AArch64 + `qemu-x86_64` | `GATE-RANGE PASS` (39/39) |
| `seed/omc/gate-simd.sh` (10 cases) | Spark AArch64 + Apple M2 macOS + `qemu-x86_64` | `GATE-SIMD PASS` (10/10) |
| `seed/omc/gate-regalloc.sh`, `gate-params8.sh`, `gate-global-view.sh` | Spark AArch64 + `qemu-x86_64` | `PASS` |
