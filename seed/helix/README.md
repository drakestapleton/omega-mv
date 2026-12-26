<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `seed/helix/`: The Proof-Carrying Evolutionary Helix (Phases 1-4)

> **Policy & Pin Note:** Historical receipts below reference older `seed/out/omc` pins (`708fdc0f...`, `85b84c6d...`) and historical Lean 4.36.0 replay proofs under `seed/helix/proofs/`. Current Omega 2.0.0 (`v2.0.0`) Rung-6 `seed/out/omc` is `b6ae8265fecd11d68bdd55e318cb2cb8e11ed3c5ecb971c8f0698a6a4e93b163` (`7,285,292 B`) at Commit 1 `0ed6a73bcb7e` (see [`si/release/CURRENT.tsv`](../../si/release/CURRENT.tsv) and [`seed/README.md`](../README.md)). In Omega 2.0.0, upgraded `omB2.b1` and `omC2.c1` drive `ng` directly (with no `omc` in the Twist loop, `A_fast` `866,716 B`) and all 4 BFT strands converge on Unified Rung-6 `seed/out/omc` via `helix-from-seeds.sh`, `braid4-verify.sh` (including Strand 3 `mask=8` fault injection and regrowth), `braid7-verify.sh`, and standalone `seed/challenge/test-seed-{b0,c0,d0}.sh` gates. New formal proofs use **Evidentia `OMEV02`** (`.evp` / `.omev2`); existing Lean 4 files are preserved for historical replay only.

`seed/helix/` implements the **Proof-Carrying Evolutionary Helix**, a four-organ self-verifying compiler, GPU kernel optimizer, associative nervous system, and adversarial immune architecture grown from **804 bytes of independent hand-written machine-code seeds** (`408 B` Strand A `seed0.hex` + `396 B` Strand B `seedB0.b0`), with **standalone Pure Omega** on the cold-regrowth path.

## Four Organs

| Organ | Components | Role |
|---|---|---|
| **Skeleton (The Monk)** | Strand A (`seed0.hex`, 408 B), `monk_check.om`, `dual_checker.om`, `sign_ddc.om`, `proofs/HelixSoundness.lean` | Brutally simple reference compiler + millisecond SM121 proof-rung verifier + standalone Strand A e-graph & launch-gate dual-checker trust anchor + pure-Omega RFC 8032 Ed25519 receipt signer/verifier |
| **Muscles (The Predator)** | Strand B (`seedB0.b0`, 396 B W^X → `hexB1` → `omB2` pure stack-machine compiler → `ng` → `A_fast`), `egraph_opt.om`, `arboris_predator.om`, `extract_q36_kernels.om`, `proofs/HelixKernelIR.lean` | Independent second tiny seed ladder + optimizing SSA compiler + verified equality-saturation GB10 e-graph optimizer + SM121 schedule mutator wired live to local 35B native `q36-serve` over native Omega TCP sockets |
| **Nervous System (Arboris)** | `arboris_nervous_bench.om`, spreading-activation engine in `arboris_predator.om`, live `om/gpu/q36/arboris/prefetch.om` | Three-track system nervous system: Track 3A compiler/proof-search intuition (**96% fewer probes**, **6.65× faster**), Track 3B pure-Omega associative agent memory (**100% vs 40% Recall@1** in **~1 µs**), Track 3C anticipatory Aienux scheduling (**p95 & p99 `400 µs → 12 µs`**, **99% hit rate**, **234 ns overhead**) |
| **Immune System (11 Antibodies)** | `immune.om`, `dual_checker.om`, `proofs/HelixAntibodies.lean` | Automated adversarial red-teamer launching all 11 attack classes (7 SM121 proof-rung attacks + 4 `uor-gpu` launch-gate attacks: smuggled P0 signatures, trailing bytes, misaligned QMDs, zero-generation caps); every attack class is formally proved unpassable in Lean 4 (`0 sorry`, standard axioms only) |

## Phase 1: Dual-Seed Diverse Double Compilation (7-Way Convergence + Ed25519 Receipt)

All **7 independent build routes** across **3 OS/ISA combinations** converge bit-for-bit on `seed/out/omc` (`952,784 B`, SHA-256 `708fdc0f81866594ed6df2f492b7a8a6bc7456f2d733a838b7f840549ebba6c3`):

1. **Linux AArch64 - Strand A (408 B `seed0.hex` → `om4`)**: `708fdc0f...`
2. **Linux AArch64 - Strand B Direct (396 B W^X `seedB0.b0` → `hexB1` 948 B → `omB2` 15,464 B pure value-stack compiler)**: `omc_stage1_B` (`1,111,848 B`, `eb78fc81a100...`) → `omc_stage2_B` = `708fdc0f...`
3. **Linux AArch64 - Double Helix Twist (`seedB0` → `omB2(ng.src)` → `ng_B` `435a19cf...` → `A_fast` `517,784 B` `9be28b25...`, 45.7% smaller)**: `A_fast(omc.om)` = `708fdc0f...`
4. **Linux AArch64 - Historical GCC 13.3.0 C Reference (`tools/omega_ref/omega_ref.c`, since retired and replaced by `tools/omega_ref/omega_ref.om`)**: `708fdc0f...`
5. **Linux x86-64 Cross-ISA (`x86_64-linux-gnu-gcc` + `qemu-x86_64`)**: `708fdc0f...`
6. **macOS Darwin ARM64 (XNU kernel, Apple Clang 17, Mach-O)**: `708fdc0f...`
7. **macOS Darwin x86-64 (XNU + Rosetta 2, Apple Clang 17 `-arch x86_64`, Mach-O)**: `708fdc0f...`

Negative control (poisoned NOP in `matconst` via `omB2`): `14e9fac0... != 708fdc0f...` (**CAUGHT**). Canonical DDC manifest signed and verified with pure-Omega RFC 8032 Ed25519 (`seed/helix/sign_ddc.om`, compiled identically by Strand A & Strand B, 1-bit tamper rejected).

## Phase 2: Verified EGP2 Structural E-Graph, Dual-Checker & Production `q36` SM121 Kernels

- **Historical Lean 4.36.0 Replay** (`HelixSoundness.lean`, `HelixAntibodies.lean`, `HelixKernelIR.lean`): 23 machine-checked declarations, 0 warnings, 0 `sorry`, standard axioms only. (Preserved for historical replay; new proofs use Evidentia `OMEV02`.)
- **EGP2 Structural Proof Kernel + Strand A Dual-Checker**: `egraph_opt.om` reduces GB10 cost on `q36_bf16_gemv_mac` (`7→2`), `q36_w4_unpack_mac` (`9→2`), and `q36_swiglu_gate` (`10→2`) across 23 proof steps and serializes full e-graph node tables (`EGP2`); standalone `dual_checker.om` replays union-find structurally verifying every rule's exact operands/e-classes/constants, proves `find(root_before) == find(root_after)`, independently recomputes GB10 cost, checks concrete semantic equivalence (`eval_checks=12`), kills BOTH unsound rule `99 (add→mul)` and structural spoof `rule 3 on add(x,1)→x` (`neg_controls=2/2`), and kills all 4 `uor-gpu` launch-gate attacks (`12/12` total antibodies).
- **3 Production `q36` SM121 Kernels** extracted from `om/gpu/q36/emit_fast.om` and verified through `arboris_predator` (parsing live 35B LLM `compact=`/`swap=` proposals) → `monk_check` (full CFG fixed-point scoreboard dataflow + fixed-latency ALU RAW stall preservation + full barrier/reconvergence/predicate-writer anchoring) → `immune` (8 SM121 attacks + 4 `uor-gpu` = `12/12` antibodies):
  - `bf16_gemv_fast` (227 insns): 94 moved, stalls `1044 → 923` (**-121**), `hazards=0`, `12/12` antibodies PASS
  - `fp8_b128_gemv_fast` (207 insns): 102 moved, stalls `895 → 781` (**-114**), `hazards=0`, `12/12` antibodies PASS
  - `w4_b32_gemv_fast` (437 insns): 152 moved, stalls `2118 → 1841` (**-277**), `hazards=0`, `12/12` antibodies PASS

## Phase 4: Single-Command Clean-Room Cold Regrowth

From the repository root on AArch64 Linux (zero network):

```sh
sh seed/helix/cold-regrowth.sh --lean
```

Regrows both strands from 804 B of seeds, verifies DDC + Ed25519 signature, runs `egraph_opt` + `dual_checker`, extracts and verifies all 3 production `q36` kernels through Predator → Monk → Immune, runs all 3 Arboris nervous-system receipts, compiles `aienux/units-gate.om`, `protocol/units-gate.om`, and `uor-gpu-gate` identically across both strands (and runs `uor-gpu-gate` -> `UOR_GPU_GATE_PASS`), performs 2-generation helical self-recompilation of the native 35B AI server (`Gen0 == Gen1 == Gen2` for `q36-serve` & `q36-native`), and checks all 3 Lean 4 proof files.

Immutable evidence receipts:
- Dual-seed DDC + Live GB10 silicon run (`71.51 tok/s` backbone, `65.89 tok/s` full-token, `11/11` parity, `nvrm_errors_delta: 0`): [`evidence/HELIX-DDC-20261121/`](../../evidence/HELIX-DDC-20261121/)
- Complete Phases 1-4 verification receipt: [`evidence/HELIX-PHASES-1-4-20261121/`](../../evidence/HELIX-PHASES-1-4-20261121/)
- Fine-tooth comb audit & hardening receipt (zero-prebuilt Strand A, full CFG dataflow + fixed-latency RAW stall floor, `EGP2` structural proof kernel, live LLM response parsing, 12/12 antibodies): [`evidence/HELIX-AUDIT-HARDENING-20261121/`](../../evidence/HELIX-AUDIT-HARDENING-20261121/)
- 4-Strand BFT Stem-Cell Braid (`1,612 B` seeds), Four-Wall Loop-1 Helical RSI Gate (`rsi-loop1.sh --lean`, 29 historical Lean 4.36.0 theorems, RSI V2 P-256 ratchet), and Live GB10 Proof-Carrying SM121 Evolutionary JIT (Antibodies `#13-#15`, `6/6` native genomes + `5/5` real 35B Full-W4 bit-exact parity): [`evidence/HELIX-BRAID4-RSI-JIT-20261121/`](../../evidence/HELIX-BRAID4-RSI-JIT-20261121/)
- Omega LLM 5-Stage Closed-Loop Verified RLVR Factory, SM121 Training JIT (`ollm-helix-gb10`, `5/5` genomes `GCMP2`/`GACMP`/`geval`/`gprof` PASS), 15.8M `OLLMSP01` Merkle-chained specialists, and 3-round long-term GB10 training campaign (`loop` `0 → 6/159` vs `base` `0 → 3/159` on frozen `tools/bench/`, zero leakage `seen 0` across `5,999` RLVR functions): [`evidence/OLLM-HELIX-CLOSED-LOOP-20261121/`](../../evidence/OLLM-HELIX-CLOSED-LOOP-20261121/)
- 4-Strand Architect-Builder RLVR Pipeline (`seed/helix/ollm_factory/architect_client.om`, `strand4_attr.om`, `architect-builder-cycle.sh`, `architect-builder-gate.sh`): [`seed/helix/ollm_factory/ARCHITECT-BUILDER-4STRAND.md`](ollm_factory/ARCHITECT-BUILDER-4STRAND.md)

## Phase 5: 4-Strand BFT Braid, Compiler Mitosis, Four-Wall Loop-1 RSI & Live SM121 Evolutionary JIT

- **4 Independent Stem-Cell Seeds (`1,612 B`, `283` insns, `0` bad encodings)**: Strand 0 Monk (`408 B`), Strand 1 Predator (`396 B` W^X), Strand 2 Trickster (`404 B` W^X, `seedC0.c0`), Strand 3 Ascetic (`404 B` W^X, `seedD0.d0`) all converge bit-for-bit on `seed/out/omc` (`708fdc0f...`). `bft_healer.om` + `braid4-verify.sh` verify `N = 3f+1 = 4` quorum uniqueness, live Byzantine fault quarantine + automatic cold regrowth (`2/2`), `f = 2` fail-closed halt (`exit 20`), Compiler Mitosis, Arboris Predator↔Ascetic hot-swap (`semantic_drift=0`), and `proofs/HelixBFT.lean` (6 Lean 4.36.0 theorems, `29` total across `seed/helix/proofs/`, `0` warnings, `0` `sorry`).
- **Four-Wall Loop-1 Helical RSI (`sh seed/helix/rsi-loop1.sh --lean`)**: Chains Wall 1 (Predator + Arboris sandbox) → Wall 2 (Monk + `EGP2` dual-checker + `12` host + `3` silicon-crystallized Antibodies `#13-#15` + 29 historical Lean 4 theorems) → Wall 3 (`core/rsi/om/eval/` pure-OM-2 Sealed Judge + dual-strand `q36-helix-native` & `q36-helix-decode`) → Wall 4 (`core/rsi/om/governance/v2_main.om` ECDSA P-256 promotion ratchet + `v2_test` negative controls + RFC 8032 Ed25519 + 4-strand BFT cold regrowth).
- **Live Proof-Carrying SM121 Evolutionary JIT (`helix_jit.om`, `helix-build-jit.sh`)**: Intercepts production `q36` SM121 kernels before VRAM upload without modifying `om/gpu/q36/`. Live GB10 silicon caught three SM121 microarchitectural laws crystallized into Antibodies `#13` (basic-block leader pinning), `#14` (`rawFloor >= 6`), and `#15` (never shave `I2F` fixed-latency stalls), yielding `6/6` native genomes (`G1` `+3.32%` FP8+W4Head `48.25 → 49.85 tok/s`; `G2` Mitosis Hybrid `+1.11%` FullW4 Backbone `72.25 → 73.05 tok/s` / `+1.21%` FullW4+W4Head `66.38 → 67.18 tok/s`) and `5/5` real 35B Full-W4 bit-exact parity (`G1` `67.39 → 67.71 tok/s`, `ZERO_SHARED_LIBS_LOADED=1`, `XID_DELTA=0`).

## Phase 6: Strand 5 Aegis (`OM-3`) & Multi-Strand Hive Shield (Strands 5-9 + Historical Lean 4.36.0 Replay)

Born from RCCA [`evidence/RCCA-SPARK-DMA-UAF-20261126/`](../../evidence/RCCA-SPARK-DMA-UAF-20261126/) (unified-memory GB10 DMA UAF in legacy C `aien_gpu.ko`), five additional pure seeded OM-2 defense strands protect the entire Hive while keeping frozen `om2` `seed/out/omc` bit-for-bit identical (`85b84c6de85083e4d9d2368015c1ddcab3d863aada922be0e63d774dddf23134`):

- **Strand 5 - The Aegis (`seed/helix/strand5_aegis/om3_aegis.om`, `spec/omegese-om3.md` §2)**: Static zero-pointer CFG-sound linear silicon capability verifier & zero-runtime-overhead lowerer for `om3`. Enforces `NO_RAW_PTR` (27 banned escapes + `target`, `101`), exclusive physical & global GPU VA disjointness (`102`, `110`), mandatory 4-step linear hardware fence (`@unmap -> @tlbinval -> @fence_drain -> @vma_revoke -> @reclaim`, `104..109`), static physical + mapped-`vlen` bounds erasure (`103`), structured CFG branch/loop/early-return linear typestate soundness (`112`), strict ΩIR v2 contract pass-through (`@pure/@exact/@tol/@err/@deadline/@hard_deadline/@power` -> `@ng front-ir -> ngcheck -> @ng opt -> @ng a64`), `OMEGA-MEMO` (`OMEM` v1) content-addressed proof certificates (`120` tamper kill), and `@ng A_fast` DDC lock (`130`, strict 64-hex check).
- **Strand 6 - The Sentinel (`seed/helix/hive_shield/strand6_sentinel.om`)**: Pure-OM-2 directory scanner (fail-closed I/O, `DT_UNKNOWN` `lstat` fallback, case-insensitive `.ko`/`.ko.{xz,gz,zst,bz2}` & C/C++ detection, `lstat` regular-file `0000` quarantine verification) & fail-closed source auditor enforcing the monotonic C-purge ratchet (`142`), rogue kmod / `finit_module` refusal (`141`), UEFI/SPI/NVRAM hardware lock (`143`), raw pointer escape refusal (`144`), and scan/size bounds (`145`).
- **Strand 7 - The Warden (`seed/helix/hive_shield/strand7_warden.om`)**: Overflow-safe multi-node Hive CBF barrier guard (`SPARK_GB10`, `PI5`, `MACBOOK_AIR`) + live read-only Spark `/proc/modules`, `/proc/meminfo`, and dynamic `/sys/class/thermal/thermal_zone*` (`7` live zones) audit (`hw_writes=0`; refusals `151..157`).
- **Strand 8 - The Notary (`seed/helix/hive_shield/strand8_notary.om`)**: Pure-OM-2 FIPS 180-4 `SHA256SUMS.txt` verifier (`161..163`, fail-closed >64 KiB manifest / >16 MiB object / NUL-byte / traversal checks) + overflow-safe Dual-Law Hive Consensus (`1-of-K` Safety Veto `164` overrides unanimous compilers; `N >= 3f+1` Compiler BFT Quorum `165` with `f <= (2^64-2)/3`) + full-tuple `OMEGA-MEMO` attestation chain (`166`).
- **Strand 9 - The Arbiter (`seed/helix/hive_shield/strand9_arbiter.om`)**: Zero-trust owned-Hive endpoint guard (strict canonical non-octal IPv4 parser; refuses `0.0.0.0`/`::` `171` and unowned/octal-spoofed/injected addresses `172`) + token/segment-aware remote command (`pkill -f`/`-9 -f`/`--full`, `rm -rf`/`-fr` `/`, UEFI/SPI, `insmod`/`modprobe`/`finit_module`, >64 KiB truncation `173`), SSH-storm (`>4` `174`), and unsigned RPC (`175`) guard.
- **Historical Lean 4.36.0 Replay Proofs**: `seed/helix/proofs/Om3MemorySafety.lean` (global multi-step inductive `step_preserves_wellFormed` + `runTrace_preserves_wellFormed` + `trace_guarantees_kernel_slab_isolation`) & `seed/helix/proofs/HiveShield.lean` (including `hive_bft_overflow_guard_sound` and concrete `ipv4Owned` proofs; `0` warnings, `0` `sorry`, standard axioms only). Preserved for historical replay; new proofs use Evidentia `OMEV02`.
- **Single-command gate**: `PATH="$HOME/.elan/bin:$PATH" sh seed/helix/hive_shield/hive_shield_gate.sh` (immutable receipts: [`evidence/RCCA-SPARK-DMA-UAF-20261126/`](../../evidence/RCCA-SPARK-DMA-UAF-20261126/) and [`evidence/RCCA-SPARK-HIVE-SHIELD-V2-20261127/`](../../evidence/RCCA-SPARK-HIVE-SHIELD-V2-20261127/)).
