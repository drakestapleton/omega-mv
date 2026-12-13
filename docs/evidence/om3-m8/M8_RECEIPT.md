# Milestone 8 Receipt: Three-Way Reproduction (Native OM-2 Proof + Physical Targets + Canonical Wire Bytes)

## What This Unlocks

Think of an orchestra playing the exact same sheet music on completely different instruments: a Linux server chip, an Apple Silicon laptop, and a custom digital hardware circuit. Milestone 8 proves that the Omega Four-Generation stack produces **bit-for-bit identical canonical wire bytes** (`OMWN01`, `OM3C01`, `OM4C01`) across physically distinct CPU architectures and binary formats (DGX Spark Linux AArch64 ELF vs Apple Silicon macOS ARM64 Mach-O), backs every safety invariant with **native OM-2 proof verification plus Lean 4 formal proofs**, synthesizes the 1-cycle Witness ALU in **3,145 generic gates** (855 cells below the 4,000-cell target under open simulation and synthesis), and enforces a verified Pure-OM-2 cost selector (`cost_select.om`) that strictly refuses faster unsafe candidates (`rc=76`) and 1-bit canonical wire mismatches (`rc=61`).

On the physical GB10 GPU, live inspection confirmed that `PCI 000f:01:00.0` is bound to `vfio-pci` and held by root process `PID 198589` (`omega-vfio-compute-32g-v6 36 --reflex`). Per DGX Spark 1-VFIO-GSP-lifecycle-per-boot safety doctrine, `PID 198589` was left untouched (`XID_DELTA=0`) and physical GB10 SM121 execution is honestly recorded as `NOT_RUN` (`BLOCKED_HARDWARE` / `BLOCKED_EXTERNAL_VFIO_RING`).

## Scope, Effect, and Audit Verdicts

- **Effect:** `89% (8 of 9)` engineering sub-targets verified live (`Way 1 Native OM-2 Proof`, `Way 1 Lean 4`, `Way 2A Spark AArch64 9/9 sub-64-KiB ELFs`, `Way 2B Live SSH MacBook ARM64 Mach-O 3/3 bit-exact wire parity`, `Way 2D Open RTL 14/14 sim + Verilator 0 warnings + Yosys 3,145 <= 4,000 cells + 4/4 SAT`, `Way 3 Canonical Wire Matrix`, `cost_select.om 7/7 + neg rc=76/61`, `gate_m8.sh 8/8`); `1 of 9` (`Way 2C Physical GB10 SM121 GPU`) honestly `NOT_RUN` due to live external VFIO holder `PID 198589`.
- **Lean 4 Oracle (`proofs/om3_om4/ThreeWayReproM8.lean`):** `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Quot.sound]` (`14/14` theorems, `3/14` zero-axiom, `0` `Classical.choice`), `broken_model_controls: 5/5 refuted (neg_ctrl_faster_unsafe_candidate_rejected, neg_ctrl_wire_bitflip_breaks_parity, neg_ctrl_rtl_sim_not_silicon_qualified, neg_ctrl_rtl_overflow_512_must_trap75, neg_ctrl_empty_admissible_set_abstains)`.
- **GPU Qualification (`docs/evidence/om3-m8/gb10_sm121_check.txt`):** `verdict: NOT_RUN` (`BLOCKED_HARDWARE`, `BLOCKED_EXTERNAL_VFIO_RING`, `XID_DELTA=0`, `PCI 000f:01:00.0 -> vfio-pci`, holder `PID 198589` untouched, `omega-router :18090` healthy).
- **RTL Tier Label (`docs/evidence/om3-m8/rtl_witness_core.txt`):** `RTL_SIM_AND_OPEN_SYNTH` (`NOT FABRICATED_SILICON`; `NOT FPGA_BITSTREAM`).
- **Frozen Seed Integrity:** `seed/out/omc` SHA-256 `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` untouched; `LICENSE` SHA-256 `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2` untouched.

## Way 1: Mathematical Reproduction (Native OM-2 + Lean 4)

| Verifier | Artifact | Command | Result |
| :--- | :--- | :--- | :--- |
| Unforked `omega-evidentia` (`0e664d3d...`) | `docs/evidence/om3-m2/native_witness_theorems.omev` (32,600 B) | `/home/drakestapleton/workspace/omega-evidentia/build/evidentia_kernel --verify docs/evidence/om3-m2/native_witness_theorems.omev` | `EVIDENTIA_KERNEL_VERIFY: PASS thms=18 inds=2 axioms_mask=0x0000000000000000 used_axioms=NONE` (zero Lean in path) |
| Lean 4.36.0 | `proofs/om3_om4/ThreeWayReproM8.lean` | `timeout --kill-after=10s 120s lean -DwarningAsError=true proofs/om3_om4/ThreeWayReproM8.lean` | `rc=0`, `14/14` theorems (`9` core + `5` `neg_ctrl_*`), `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Quot.sound]` |

## Way 2A: Physical DGX Spark AArch64 ELF Size Audit (Sub-64-KiB Target)

All 9/9 Pure Seeded OM-2 binaries compiled via pinned `seed/out/omc` on `Linux spark-b87b 7.0.0-1019-nvidia aarch64` are strictly below the `65,536`-byte (64 KiB) target (range `9,468` B to `26,588` B, max `40.6%` of budget):

| Program | Source | Spark ELF Bytes | Vs 64 KiB Target | Spark ELF SHA-256 |
| :--- | :--- | ---: | :--- | :--- |
| `m0_falsify` | `seed/ng/om3/m0_falsify.om` | 10,620 | `PASS_SUB_64K` | `139521b270bb7d4b2410e53958ecf6326ccfecbafea92e259371ac2a119c0e26` |
| `witness` | `seed/ng/om3/witness.om` | 25,340 | `PASS_SUB_64K` | `5cfa8182b12d371db1b46daa4d138fd606d5b3c5bbdeb809cee381eea3d7d228` |
| `rns_bigint` | `seed/ng/om3/rns_bigint.om` | 9,816 | `PASS_SUB_64K` | `997c6f3e298572dd3a93b5cf0916942b211b5a7d3fd33d524cc0016e4a487df8` |
| `om3c` | `seed/ng/om3/om3c.om` | 26,588 | `PASS_SUB_64K` | `d76323d4b9e8dd1971a168fa2f27a4f509697377b9209215c936483c17500d0e` |
| `dec_witness` | `seed/ng/om3/dec_witness.om` | 17,628 | `PASS_SUB_64K` | `bac7d1bc7bd7c4577c42774562705037ae3dd9fe7dde5740baf61a5a770d4a08` |
| `cap_check` | `seed/ng/om4/cap_check.om` | 14,376 | `PASS_SUB_64K` | `fc5d2f4d25cb9ab81a427f60f2cb0cd2ec38d6229dc0b31c168f65b1821a18d0` |
| `cap_exec` | `seed/ng/om4/cap_exec.om` | 19,904 | `PASS_SUB_64K` | `055afa2673dd0ee25507052c3f9d2fc5e4555e5c9bd472151d354ea1b421a2d9` |
| `cap_bool_dist` | `seed/ng/om4/cap_bool_dist.om` | 15,264 | `PASS_SUB_64K` | `bafa619a8bff582514ebb7f1f37ec28918de8d7e6e1a5ae4cc43d1b409fb26a7` |
| `cost_select` | `seed/ng/om3/cost_select.om` | 9,468 | `PASS_SUB_64K` | `67fcd5037ce4decc532d4ceb5deaa8da3b8ff4c0f4290b0d927c97364f99c09b` |

Static scan on `seed/ng/om3/cost_select.om` (`omega-inspector scan --strict --json`): `verdict=CLEAN`, `functions=24`, `max_regs=8`, `reg_over=0`, `spill_regs=0`, `param_over6=0`, `decl_after_fn=0`, `nested_new=0`, `unbounded_while=0`, `call_cycles=0`.
Execution checks: `--selftest` (`rc=0`, `M8_COST_SELECT_PASS checks=7/7`), `--neg-unsafe-faster` (`rc=76`), `--neg-wire-mismatch` (`rc=61`).

## Way 2B & Way 3: Live SSH MacBook ARM64 Mach-O Cross-Target & Canonical Wire Parity

Compiled and executed live on `Darwin Mac.home.local 25.6.0 ... RELEASE_ARM64_T8112 arm64` using native Mach-O `omc-macos` (`31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72`) with `codesign --force --sign -`. Full transcript in `docs/evidence/om3-m8/mac_arm64_repro.txt`.

| Wire Format | Bytes | Spark ELF SHA-256 (Distinct) | Mac Mach-O SHA-256 (Distinct) | Canonical Wire SHA-256 (Spark == Mac) | Parity |
| :--- | ---: | :--- | :--- | :--- | :--- |
| `OMWN01` | 144 | `5cfa8182b12d...` (25,340 B) | `6c5563ffb18e...` (67,568 B) | `5b937cd5421fe2824d0c00526f64a6028646ddb05bb0da647514ec37c0cb9be1` | `BIT_EXACT_MATCH` |
| `OM3C01` | 96 | `d76323d4b9e8...` (26,588 B) | `cf24021218f8...` (67,568 B) | `46f673bc52d876f71628d368d746284c0be60a31af483f73a3fadff11b805dcd` | `BIT_EXACT_MATCH` |
| `OM4C01` | 128 | `bafa619a8bff...` (15,264 B) | `82515d048bb1...` (51,152 B) | `e19ec098bdfc59fdba7c366120a5e3f65b0f188f3823a661a3225302f6be5de6` | `BIT_EXACT_MATCH` |

Honest Mach-O binary-size note: on Apple Silicon macOS, 16 KiB Mach-O segment alignment and `__LINKEDIT` codesign padding place `cap_bool_dist_mac` and `cost_select_mac` at `51,152` B (`PASS_SUB_64K`), while `witness_mac`, `om3c_mac`, and `cap_exec_mac` measure `67,568` B (`2,032` B above `65,536` B).

## Way 2D: Open RTL Witness Core (`RTL_SIM_AND_OPEN_SYNTH`)

Full transcript in `docs/evidence/om3-m8/rtl_witness_core.txt`:
- **Icarus Verilog 12.0 (`iverilog -g2005 -Wall` + `vvp`):** `rc=0`, `0` warnings, `RTL_WITNESS_CORE_PASS add=OK mul3=OK pack32=OK trap75_1cyc=OK trap76_1cyc=OK` (`14/14` checks, `1`-cycle synchronous trap latency).
- **Verilator 5.020 (`--lint-only -Wall`):** `rc=0`, `0` warnings, `0` `lint_off` pragmas.
- **Yosys 0.33 (`synth -top witness_core; stat`):** `3,145` total cells (`3,060` combinational gates + `85` flip-flops), strictly within the `<= 4,000`-cell target (`855` cells headroom; `78.6%` of budget).
- **Yosys 1-Cycle Sequential SAT (`-seq 2 -prove-skip 1`):** `4/4` `SUCCESS` (`P=512` trap 75, `P=730,N=728` trap 75, `B=(1,0,0,2)` trap 76, `A=(1,0,2,0) mask=0xFF` `cert_pos=1,trap=0`).
- **Silicon Separation:** Explicitly labeled `RTL_SIM` / `OPEN_SYNTH` in `docs/evidence/om3-m8/M8_THREE_WAY_MATRIX.tsv`, never conflated with fabricated silicon or FPGA bitstream.

## Way 2C: Physical DGX Spark GB10 SM121 GPU Check

Full live hardware telemetry in `docs/evidence/om3-m8/gb10_sm121_check.txt`:
- `PCI 000f:01:00.0` (`10de:2e12`) bound to `vfio-pci`; `/dev/vfio/20` (`root:root 0600`) held by `PID 198589` (`/home/drakestapleton/work/q36-vfio-1pflop/omega-vfio-compute-32g-v6 36 --reflex`).
- `XID_DELTA=0` (`sudo -n dmesg | grep -c 'NVRM: Xid'` = `0`).
- `PID 198589` untouched per DGX Spark 1-VFIO-GSP-lifecycle-per-boot safety rule; `omega-router :18090` remains healthy (`status=ok`, `gpu_phase=idle`).
- Canonical GPU verdict: `verdict: NOT_RUN` (`BLOCKED_HARDWARE` / `BLOCKED_EXTERNAL_VFIO_RING`, `XID_DELTA=0`).

## Reproduction Gate

```sh
timeout --kill-after=10s 120s sh tests/om3/gate_m8.sh
```
