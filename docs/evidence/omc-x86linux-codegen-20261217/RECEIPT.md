# Receipt: `seed/omc/omc.om` x86-64 (`target x86linux`) Register Allocator & Codegen Upgrade

- Date: `2026-12-17`
- Base commit: `967c7d0e355337c6e5aeb3af50bda190115a0ab0`
- Scope: `seed/omc/omc.om` (`target x86linux` program-mode code generation; AArch64 and `x86efi` unchanged)
- Hardware scope:
  - `host_cpu_spark_a64`: `HOST_VERIFIED` (NVIDIA DGX Spark, Linux aarch64)
  - `host_cpu_macos_a64`: `HOST_VERIFIED` (Apple Silicon macOS arm64)
  - `qemu_x86_64`: `EXERCISED_EMULATED` (`qemu-x86_64 8.2.2` on DGX Spark, pinned core 9)
  - `native_x86_64_hardware`: `NOT_RUN`
  - `physical_gb10_gpu`: `NOT_RUN`

## Summary of Compiler Changes (`seed/omc/omc.om`)

1. **10-Register Hardware Allocation (`xphys`)**: Maps virtual slots `0, 1, 2, 3, 4, 5, 6, 8, 9, 10` to x86-64 GPRs `RBX, RSI, RDI, R8, R9, R10, R12, R14, R15, R13` in `target x86linux` program mode (`progmode != 0`), leaving bare units (`progmode == 0`) and `x86efi` (`xtarget == 2`) untouched. Frees `R15` via immediate stack floor compare in `xcheck` and frees `R13` by saving initial `RSP` at `[0x107ffff0]` in `xeof` and reloading in `xhargs`.
2. **Compact Encodings & Direct ALU/CMP/MUL**: Compact `ximm` (`xor r32,r32`, 32-bit zero-extended `mov`, sign-extended `mov imm32`), `disp0`/`disp8`/`disp32` `xmem`, `imm8`/`imm32` `xaluim`, direct register/immediate/memory `xcmp` (including `test r, r` for zero), `xarith`, `xmul` (`imul r, r, imm8/imm32` and 2-operand `imul`), and skip-copy `force`/`xpro`.
3. **1-Instruction SIB Indexed Access & Exact-Offset `RAX` Cache**: Direct `[pb + pi*scale]` and `[pb + disp]` loads/stores (`xsib`/`xmemval`, including `mod=01 disp8=0` for `R13` base), plus exact-offset `RAX` value tracking (`xrax_oc`/`xrax_sl`) invalidated at `xpro`, `xpatch`, and loop headers (`s_while`, `xfornum`, `xforval`), eliminating redundant reload-after-store stalls in bounds-checked array loops.
4. **Constant Division & Remainder (`xdivc`/`xmag`/`xdivp2`)**: Replaces slow `IDIV` for constant divisors with shift/add/mask for signed and unsigned powers of 2 and Warren 64-bit signed magic multiply + high-half `IMUL` for arbitrary signed constants (e.g., `% 1000003`, `/ 10`, `/ 3`).
5. **Loop & Allocation Fast Paths**: Dedicated frame countdown loop counters (`xlpcan`, slots `18 + nb` via `sub qword [rbp-off], 1; jb trap4`), `rep stosq` zero-fill for `new T N 0` in `xarray`, dead `while true` branch elision in `cond`/`xpatch`, live-only `save`/`xrestore`, and tuned x86 `sp_need` (`10`), `sp_tlhs` (`14`), and `recl` (`15`) thresholds.

## Verified Fixpoint & Gate Receipts

### 1. Cold Bootstrap from 408-byte `seed0.hex` (`sh seed/omega-from-seed.sh` on Spark)
- `PASS seed0 408 bytes, rebuilds itself`
- `PASS hex1 776 bytes, born from seed0`
- `PASS asm2 2464 bytes, born from hex1`
- `PASS om4 om4.bin 16200 bytes`
- `PASS diagnostic source identity and generated strings`
- `PASS omc fixpoint 0ea23ced45691f99231912d268224fbd48fb9cda4979a0240f1823ae43780293`
- `SIZE_RECORD PASS cases=8`, `RC=0`

### 2. 3x3 Cross-Host Self-Hosting Bit-Exact Fixpoint
| Target Binary | SHA-256 | Built By |
|---|---|---|
| `linux-aarch64` (`seed/out/omc`) | `0ea23ced45691f99231912d268224fbd48fb9cda4979a0240f1823ae43780293` | Spark `a64linux`, Spark `qemu-x86_64` self-host, MacBook `a64macos` |
| `linux-x86_64` (1,914,777 B) | `590128853e0a3ffb9fa9b5e155476432f570c22e64ad3a249224cf299c6b0c54` | Spark `a64linux`, Spark `qemu-x86_64` self-host, MacBook `a64macos` |
| `macos-arm64` (embedded ad-hoc) | `01b36822eadaaf96c4e634414baee8fea3987ac493cf7fcdb23fc3a90369ae84` | MacBook `a64macos` stage2 == stage3 |

### 3. Qualification Gates & Negative Trap Controls
- `sh seed/omc/gate-regalloc.sh seed/out/omc`: `GATE-REGALLOC PASS` (native AArch64 + `qemu-x86_64`)
- `sh seed/omc/gate-params8.sh seed/out/omc`: `GATE-PARAMS8 PASS` (native AArch64 + `qemu-x86_64`)
- `sh seed/omc/gate-global-view.sh seed/out/omc`: `GATE-GLOBAL-VIEW PASS` (native AArch64 + `qemu-x86_64`)
- `sh seed/omc/gate-pools.sh seed/out/omc`: Steps 1..10 `PASS` (step 11 scan reports unrelated repo files missing from `enlarge-users.txt`)
- `target x86efi` compile check: `PASS` (`2,048 B` PE32+ image)
- Negative trap & edge controls under `qemu-x86_64` (`13/13 PASS`):
  - Trap `101`: signed `add`, `sub`, `mul`, `INT64_MIN / -1` overflow
  - Trap `102`: `div` and `rem` by zero
  - Trap `103`: array out-of-bounds high (`idx == len`) and negative (`idx == -1`)
  - Trap `104`: `while` and `for` loop-bound exhaustion
  - Trap `106`: stack overflow recursion
  - `const_div_edges` (`rc=0`): `INT64_MIN`, `INT64_MAX`, negative dividends, and `UINT64_MAX` across `/2`, `/3`, `/10`, `/1000003`
  - `r13_args_check` (`rc=0`): `argcnt` and `argread` reading initial Linux `RSP` from `[0x107ffff0]`

### 4. Matched CLI Benchmark (`ParkerrDev/metal-lang` Edition 5 `Suite.om`, commit `ae0a064e`)
- Static x86-64 ELF size: `187,760 B` -> `58,053 B` (`3.23x` smaller, SHA-256 `823c5b24d1e89cf5a076be018f9d0b3cf49961f966f54efadb11a9b52eaa7856`)
- Correctness: `96/96` tasks (`15,360` total inputs) `100%` exact byte-identical stdout vs `x86_64-linux-gnu-gcc -O3 -static`
- Pure-compute speedup (`EXERCISED_EMULATED`, `qemu-x86_64`, pinned core 9, 20x workload = `3,200` inputs minus 1-arg startup baseline `OldOM=3.64 ms`, `NewOM=3.23 ms`, `GCC-O3=8.87 ms`):

| Task | Family | Old `omc` (ms) | New `omc` (ms) | Speedup |
|---|---|---:|---:|---:|
| `partition` | Combinatorics | 54.42 | 22.88 | 2.38x |
| `balanced` | State machines | 15.68 | 7.11 | 2.21x |
| `lis` | Dynamic programming | 16.71 | 8.99 | 1.86x |
| `common` | Strings | 36.66 | 19.77 | 1.85x |
| `edit` | Dynamic programming | 50.27 | 28.28 | 1.78x |
| `bigrams` | Strings | 6.24 | 3.69 | 1.69x |
| `pairs` | Search | 14.83 | 8.89 | 1.67x |
| `inversions` | Ordering | 6.71 | 4.07 | 1.65x |
| `insertion` | Ordering | 6.80 | 4.29 | 1.58x |
| `josephus` | Recurrences | 22.51 | 17.79 | 1.27x |
