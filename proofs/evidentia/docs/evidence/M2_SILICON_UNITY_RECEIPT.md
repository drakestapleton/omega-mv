# Milestone 2 Verification Receipt: Executable Proof-to-Silicon Unity (Q28 Outward-Rounded Interval Core, OSC1IR Mutant Collider, and Live 48-SM Blackwell GB10 Parity)

- **Repository:** `omega-evidentia`
- **Date:** 2026-12-12
- **Author:** M. Drake Stapleton (`ORCID 0009-0002-6890-7111`)
- **What This Unlocks:** The exact same outward-rounded Q28 dyadic interval arithmetic and Hill-flux contraction gate now runs from a single Pure Seeded OM-2 source down to canonical `OSC1IR` bytecode (tested by live AArch64 binary IR mutation) and directly onto all 48 SM121 SMs of the physical Blackwell GB10 GPU with zero bit mismatches across 393,216 verified outputs, eliminating any silent gap between formal interval bounds and live GPU execution.
- **Compiler Pin:** `~/omega-mv/seed/out/omc` (`sha256: 6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`)
- **Hardware Executed:** NVIDIA DGX Spark Grace-Blackwell GB10 (`48` SM121 SMs, `384` warps, PCI `000f:01:00.0` bound to `vfio-pci`, resident VFIO holder PID `198589`)
- **GPU Scope & Telemetry:** `MICROKERNEL_SASS_PASS`, `workload_kind=sm121_q28_interval_and_hill_flux_contraction`, `payload_bytes=4194304`, `NVIDIA_MODS=0`, `XID_DELTA=0`, `SMMU_FAULT_DELTA=0`, `fault=0x00000000`
- **Verdict:** `PASS`

---

## 1. Pure-OM-2 Artifacts & Static Hazard Audits (`omega-inspector scan --strict --json`)

| Source | Source SHA-256 | Static ELF Binary | Binary Size | Binary SHA-256 | `omega-inspector` Verdict | Dynamic Deps (`readelf -d`) |
|---|---|---|---:|---|---|---|
| `src/evidentia_interval_core.om` | `06a0389e83d2165af6118de54e81f9b93e5ce02eaba2e6ea761a5227eadd0560` | `build/evidentia_interval_core` | `17,072` bytes | `f838bde4603803bed50cc333f16e96b1b9b2d1b7f7e24d9c81dd3b9fdb965c51` | `rc=0 CLEAN` (`functions=20, max_regs=10, reg_over=0, call_cycles=0`) | None (static ELF) |
| `src/evidentia_gb10_interval.om` | `bcd3e95edb36e17e0fae218455de25ee8eede7afe772353c7012bf9fea098f1f` | `build/evidentia_gb10_interval` | `39,480` bytes | `a2988adb0909c6a3aaaae8b761dd52b33703ae58712ae876f838c9313a35d93e` | `rc=0 CLEAN` (`functions=52, max_regs=42, reg_over=0, call_cycles=0`) | None (static ELF) |

---

## 2. Outward-Rounded Q28 Interval Core & Negative Controls (`build/evidentia_interval_core`)

Implemented in Pure Seeded OM-2 (`Q = 2^28 = 268435456`, `IV_MAX_SAFE = 4294967295`, zero floating point, zero traps):
- `iv_add_lo`, `iv_add_hi`, `iv_sub_lo`, `iv_sub_hi`
- `iv_mul_lo` (`floor((a*b)/2^28)`), `iv_mul_hi` (`ceil((a*b)/2^28)`)
- `iv_div_lo` (`floor((a*2^28)/b)`), `iv_div_hi` (`ceil((a*2^28)/b)`) with trap-free zero-divisor guard (`b == 0 -> [0, IV_MAX_SAFE]`, never traps `102`)
- `iv_hill_flux_lo`, `iv_hill_flux_hi` (monotone outward-rounded Hill residual flux + bypass leak enclosure)
- `iv_net_contraction_gate` (`lo > hi -> INVALID(0)`, `hi < 0 -> CONTRACTING(1)`, `lo <= 0 <= hi -> INCONCLUSIVE(2)`, `lo > 0 -> ESCAPING(3)`) and `iv_flux_to_gate`

| Mode | Command | Exit Code | Observed Output | Status |
|---|---|---:|---|---|
| Self-test oracle (38 boundary + exact 28-step binary division parity checks) | `./build/evidentia_interval_core` | `0` | `EVIDENTIA_INTERVAL_CORE_PASS q=268435456 checks=38 divzero_guard=OK interval_cross_guard=OK` | `PASS` |
| Negative control: zero divisor (trap-free safe outward bound) | `./build/evidentia_interval_core --neg-divzero` | `64` | `EVIDENTIA_NEG_DIVZERO_REJECTED trap_free=1 div_lo=0 div_hi=4294967295 hill_lo=0 hill_hi=4294967295 rc=64` | `PASS` (refused cleanly, zero trap `102`) |
| Negative control: interval crossing zero despite midpoint `< 0` | `./build/evidentia_interval_core --neg-interval-cross` | `65` | `EVIDENTIA_NEG_INTERVAL_CROSS_REJECTED net_lo=-80530636 net_hi=13421772 midpoint=-33554432 gate=INCONCLUSIVE rc=65` | `PASS` (forced `INCONCLUSIVE`) |

---

## 3. Canonical `OSC1IR` & Live AArch64 Binary IR Mutant Collider (`@ng front-ir` + `omega-proc ir-canon` + `omega-proc ir-mutate`)

1. **Full Unit `OSC1IR` Canonicalization (`src/evidentia_interval_core.om`):**
   - Command: `{ printf '@ng front-ir\n'; cat src/evidentia_interval_core.om; } | ~/workspace/p2126/bin/ng > /tmp/full.oir && ~/workspace/p2126/bin/ngcheck < /tmp/full.oir && ~/.local/bin/omega-proc ir-canon /tmp/full.oir`
   - Result: `OMIR_CANON sha256=1c78e56e1c0c1f2aeb049220fa7882ec3a6532837c92ae04dc0a43700322177e version=9 types=13 globals=6 fns=20 blocks=353 ops=1537` (`ngcheck ACCEPT`, exact SHA-256 match).
2. **Pure AArch64 Binary IR Mutant Collider (verbatim `fn 0..11` core + pure `run_all_oracles` entry, compiled via `@ng a64` and executed natively on Grace ARMv9):**
   - Pure Collider `OSC1IR`: `OMIR_CANON sha256=50ff2277dac4da9b53dc62d9ed4dd44b2ab4f73b1079c6909aee1158d186fd88 version=9 types=6 globals=6 fns=19 blocks=316 ops=1389` (`BASELINE_A64_ORACLE_RC=0`, `a64_fail=0` across all 173 mutants).
   - **Per-Function Executed AArch64 Mutant Kill Table:**

| Fn Index | Function | Valid Mutants | Killed on Live AArch64 | Survived (Equivalent) | Kill Rate |
|---:|---|---:|---:|---:|---:|
| `0` | `iv_add_lo` | `14` | `13` | `1` (`s > MAX` vs `s >= MAX` clamp equivalence) | `92.9%` |
| `1` | `iv_add_hi` | `14` | `9` | `5` (saturation-subsumed upper guard equivalence) | `64.3%` |
| `2` | `iv_sub_lo` | `13` | `10` | `3` (`le`/`lt` at `a==b -> 0`; `b > MAX` subsumed) | `76.9%` |
| `3` | `iv_sub_hi` | `13` | `10` | `3` (`le`/`lt` at `a==b -> 0`; guard subsumed) | `76.9%` |
| `4` | `iv_mul_lo` | `9` | `9` | `0` | **`100.0%`** |
| `5` | `iv_mul_hi` | `11` | `11` | `0` | **`100.0%`** |
| `6` | `iv_div_lo` | `11` | `11` | `0` | **`100.0%`** |
| `7` | `iv_div_hi` | `14` | `14` | `0` | **`100.0%`** |
| `8` | `iv_hill_flux_lo` | `19` | `14` | `5` (outer `MAX` check subsumed by `den > MAX`) | `73.7%` |
| `9` | `iv_hill_flux_hi` | `19` | `13` | `6` (outer `MAX` check subsumed by `den > MAX`) | `68.4%` |
| `10` | `iv_net_contraction_gate` | `15` | `15` | `0` | **`100.0%`** |
| `11` | `iv_flux_to_gate` | `21` | `21` | `0` | **`100.0%`** |
| **Total** | **12 core interval functions** | **`173`** | **`150`** | **`23` (equivalent guard/clamp)** | **`86.7%` raw (`81/81 = 100.0%` on mul/div/contraction gates)** |

---

## 4. Live Physical 48-SM Blackwell GB10 (SM 12.1) Parity Verification (`build/evidentia_gb10_interval`)

Executed under exclusive `BOARD.md` `CLAIM`/`RELEASE` and `flock /tmp/omega_vfio_ipc.lock` via `/tmp/omega_vfio_kern.shm` on strictly disjoint hardware-coherent uncached slice `EVID_SLICE_OFF = 0x08400000` (`payload_bytes=4194304`, `< 256 MiB` GMMU boundary, disjoint from `0x08000000`, `0x0A`, `0x0C`, `0x0D`):

- **Hardware State Pre/Post:** `PID_PRE=198589`, `PID_POST=198589`, `PCI_DRV=vfio-pci`, `NVIDIA_MODS=0`, `XID_DELTA=0`, `SMMU_FAULT_DELTA=0`, `vfio_persist_va=0x0000001006840000`, `cap_mib=32768`.
- **Stage 1 (`65,536` Full-Domain Q28 Outward-Rounded Multiplications on 48 SMs / 384 Warps):**
  - Uses direct SM121 `IMAD.WIDE.U32` + single-instruction hardware `IADD.64` (`0x7835`) + `SHF.R.U64` + `SHR` (`12,288` grid-stride threads across 48 CTAs x 256 threads).
  - Verified **`65,536 / 65,536` intervals (`131,072` `u64` outputs)** against CPU `evidentia_interval_core`: **`bit_mismatches=0`**, **`max_ulp=1`** (`<= 1 ULP` outward enclosure on every boundary including `0xFFFFFFFF * 0xFFFFFFFF`), `elapsed_us=306` (`237 us` warm), `fault=0x00000000`.
- **Stage 2 (`65,536` Continuous Hill-Flux + Outward Multiply + Net Contraction Gate Intervals on 48 SMs / 384 Warps):**
  - Sweeps 65,536 continuous drug-inhibition, 3-compartment PK attenuation, IC50 uncertainty, unmodeled bypass leak, growth, and kill intervals covering Accelerated Cure v2 (including live GPU zero-divisor guard on `idx=0` and zero-crossing `INCONCLUSIVE` box on `idx=2`).
  - Executes branchless 28-step exact integer binary long division directly in SM121 SASS (`C_ISETP=1039360`, 0 floating point, 0 divergence).
  - Verified **`65,536 / 65,536` intervals (`262,144` `u32` outputs)** against CPU `evidentia_interval_core`: **`bit_mismatches=0`**, verdict distribution `contracting=36254`, `inconclusive=15440`, `escaping=13842`, `elapsed_us=294` (`~222.9M` intervals/sec), `fault=0x00000000`.
- **Combined Verified Silicon Parity:** **`393,216 / 393,216` outputs verified with `0` bit mismatches**, scope=`MICROKERNEL_SASS_PASS`, `workload_kind=sm121_q28_interval_and_hill_flux_contraction`, `payload_bytes=4194304`, `NVIDIA_MODS=0`, `XID_DELTA=0`.
- **Mandatory Adversarial Negative Control (`--neg-bitflip`):**
  - Command: `timeout --kill-after=10s 120s flock /tmp/omega_vfio_ipc.lock ./build/evidentia_gb10_interval --neg-bitflip`
  - Flips 1 bit (`xor 1`) on downloaded GPU output interval `idx=32768`: caught immediately with `EVIDENTIA_GB10_BITFLIP_CAUGHT stage=2 idx=32768 bit_mismatches=1 rc=72` (`exit 72`, `XID_DELTA=0`).

### Honest Scope Boundary
- This GPU verification is explicitly scoped as **`MICROKERNEL_SASS_PASS`** (`payload_bytes=4194304`, 65,536 outward-rounded Q28 interval multiplications + 65,536 Hill-flux contraction intervals on 48 SM121 SMs via Zero-CUDA VFIO, `NVIDIA_MODS=0`, `XID_DELTA=0`). Full multi-layer LLM inference/training on GB10 is qualified separately in `omega-helix`.
