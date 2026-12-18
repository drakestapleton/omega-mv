# Milestone A9 Receipt: ΩIR v2 Structural Purity, Physical Contracts & Canonical Per-Function `SEMANTIC_ID`

- **Date (UTC):** 2026-12-18
- **Repository:** `omega-mv` (`seed/omc/omc.om`, `seed/omc/gate-contracts-v2.sh`, `seed/omc/size-history.tsv`, `seed/out/omc*`, `CONTRIBUTORS.md`)
- **Base commit:** `f64724065986282d14c744885a522657fb003da5` (Milestone A8)
- **Hardware / Execution Scope:**
  - `host_cpu_spark_a64=HOST_VERIFIED` (DGX Spark Linux AArch64: cold bootstrap from 408-byte `seed0.hex`, `diaggen`, 8 `size-record` cases, 4 probes, `gate-contracts-v2.sh` 21/21, `gate-macos-lib.sh` 9/9, `gate-range.sh` 39/39, `gate-simd.sh` 10/10, `gate-regalloc.sh`, `gate-params8.sh`, `gate-global-view.sh`)
  - `host_cpu_macos_a64=HOST_VERIFIED` (Apple M2 macOS ARM64: 3rd leg of 3x3 cross-host bit-exact fixpoint, `gate-contracts-v2.sh` 21/21, `gate-macos-lib.sh` 18/18 including all 8 live NG macOS dylib/ObjC/callback fixtures, `gate-simd.sh` 10/10)
  - `qemu_x86_64=EXERCISED_EMULATED` (x86-64 Linux via `qemu-x86_64`: cross-host fixpoint, `gate-contracts-v2.sh` 21/21, `gate-range.sh` 39/39, `gate-simd.sh` 10/10, `gate-regalloc.sh`, `gate-params8.sh`, `gate-global-view.sh`)
  - `physical_gb10_gpu=NOT_RUN` (`XID_DELTA=0` / no GPU opened)

## What Changed in `seed/omc/omc.om`

1. **Per-Function ΩIR v2 Contract Annotations (`v2_isat`, `v2_kind`, `v2_rdn`, `v2_attr`, `v2_bind`, `v2_dngl`):**
   - Ported NG `seed/ng/IR.md` Section 16 per-function contract annotations (`@pure`, `@exact`, `@tol [N|(N)]`, `@err N|(N)`, `@deadline N|(N)`, `@hard_deadline [N|(N)]`, `@power N|(N)`) directly into `omc` for OM-2 units (refused in OM-1 with `error 16` so OM-1 stays frozen).
   - Enforces every canonical consistency rule at compile time (`error 30` on duplicates, `@exact` vs `@tol` or nonzero `@err`, `@hard_deadline` without nonzero deadline, dangling annotations before non-`fn` items or EOF, unknown `@...`, or annotations inside function bodies; `error 8` on zero/negative `@deadline`/`@hard_deadline`/`@power`).
2. **Fail-Closed Structural `@pure` Enforcement (`v2_ispur`, `v2_nopur`, `v2_chkca`):**
   - Never treats `@pure` as an unchecked hint. Compile-time checks refuse (`error 30`): `edit` array parameters (`s_fn`/`v2_bind`), all host/syscall/I/O/EFI/macOS-dylib/enlarge/fence words (`hostval`, `xhost`, `read`/`write`, `aefival`/`afw`/`mlibval`/`xefival`, `s_enlarge`, `cpufence`, `cpurelax`), `exit` and `trap` terminators, mutable `global` (`kind 4`) and `pool` (`kind 10`) reads/writes (`arrname`), and calls to any non-`@pure` callee (`rdval` mode 2, checked before auto-inlining) while permitting immutable `text` tables, `view` slices, local computation, and transitively verified `@pure` callees.
3. **Canonical Per-Function `SEMANTIC_ID` Emission (`v2_fbody`, `v2_fsem`, `v2_emit`):**
   - Under `OMC_RECEIPT=1`, units carrying any v2 contract annotation fold contract counts into `rc_ccnt` (`contract_id`/`program_id`) and emit one canonical `omc-sem-id 2` line per function on stderr with a FIPS 180-4 SHA-256 digest over `omega.omc.sem.fn.v2\0 || canonical signature (name-erased) || 28-byte v2 contract record || comment/whitespace-normalized body tokens`.
   - Verified invariant across function renaming, comments, blank lines, and indentation (`semantic_id=9a784bfd253148a6c37f1096f1c476abcf5ad252574aadfc690cdd1b70d86ff5` bit-identical across Spark AArch64, Apple M2 macOS, and `qemu-x86_64`), sensitive to any contract or body change, and omitted on contract-free units for 100% `omc-receipt 1` backward compatibility.

## Verification Receipts

### 1. Cold Bootstrap & 3x3 Cross-Host Bit-Exact Fixpoint

- Cold bootstrap (`sh seed/omega-from-seed.sh` on DGX Spark): `PASS` (`SIZE_RECORD PASS cases=8`, 4 probes `PASS`, `RC=0`).
- 3x3 cross-host bit-exact fixpoint across Spark AArch64, `qemu-x86_64`, and Apple M2 macOS:
  - `seed/out/omc` (`a64linux`): `127a5ec6744063523ca45869b94a6d99f50973afc8c60e8cb758a269370bc0dd`
  - `seed/out/omc-x86_64` (`x86linux`): `4ac8239513e52eee3549395ddcd6fdb8ed90c71bbb35fddbf8aece30fb578867`
  - `seed/out/omc-macos` (`a64macos`): `dc8adbdf3c1f2cfc3ee98155194e6c6bcefc745e77481119b55097fc6c936458`

### 2. Gate Suites (Positive + Negative Controls)

| Gate | Host / Target | Result |
|---|---|---|
| `seed/omc/gate-contracts-v2.sh` (5 positive + invariance/sensitivity/compat + 16 fail-closed negative controls) | Spark AArch64 + Apple M2 macOS + `qemu-x86_64` | `GATE-CONTRACTS-V2 PASS` (21/21 x3) |
| `seed/omc/gate-macos-lib.sh` (9 compile/header/negative controls + 9 live macOS dylib/ObjC/callback executions) | Apple M2 macOS (`HOST_VERIFIED`) + Spark AArch64 | `GATE-MACOS-LIB PASS` (18/18 M2, 9/9 Spark) |
| `seed/omc/gate-range.sh` (39 cases) | Spark AArch64 + `qemu-x86_64` | `GATE-RANGE PASS` (39/39 x2) |
| `seed/omc/gate-simd.sh` (10 cases) | Spark AArch64 + Apple M2 macOS + `qemu-x86_64` | `GATE-SIMD PASS` (10/10 x3) |
| `seed/omc/gate-regalloc.sh`, `gate-params8.sh`, `gate-global-view.sh` | Spark AArch64 + `qemu-x86_64` | `PASS` |
