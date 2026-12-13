# Milestone A7 Receipt: Independent 4-Way Manufacturing (`CAST`, `opcode=8`)

## What This Unlocks

Milestone A7 proves that a verified Artisan capability (`T_AB(x) = B(A(x))` over the 64-state integer grid `x0, x1 in {-2, 0, 2, 4, 6, 8, 10, 12}` with `64/64` idempotence and `(4,4) -> (-1,0)`) can be independently manufactured from its `OM4C01` and `OMAR01` (`opcode=8` `CAST`) specification alone, with the original A1 source withheld, across four completely distinct physical and mathematical substrates: a Pure Seeded OM-2 Linux AArch64 ELF binary, a branchless zero-gradient 2-layer ReLU neural circuit, an open synthesizable Verilog-2001 hardware circuit formally proved by Yosys SAT, and a live Apple Silicon ARM64 Mach-O binary running on macOS. Every software realization compiles to distinct platform binaries yet emits bit-for-bit identical 128-byte `OMAR01` (`op=8`) and 128-byte `OM4C01` capsules bound to a zero-Lean native `OMEV01` proof verified by unforked `evidentia_kernel`.

1. **Realization 1 (Pure Seeded OM-2 Linux AArch64 ELF, `seed/ng/om4/artisan_cast_om2.om`):** Clean direct specification implementation of `T_AB(x) = B(A(x))` compiled via pinned `seed/out/omc` (`20,460 B`). Evaluates all 64 states, verifies `64/64` idempotence, signed 8-bit `CAST` enclosure (`[-8, 0]` inside `[-128, 127]`), `(4,4) -> (-1,0)`, and odd-intermediate `(2,4) -> (-2,0)`, computes deterministic FNV-64 digest `0xc77a46a045dc5317`, writes `cast_64_grid.tsv` (65 lines), and emits canonical 128-byte `OMAR01` (`op=8`, `obs=183`, `wit=47`, `ret=15`) and 128-byte `OM4C01` capsules verified by `artisan_spec_check --verify-omar` and `cap_exec --verify-om4c`.
2. **Realization 2 (Zero-Gradient 2-Layer ReLU Neural Circuit, `seed/ng/om4/artisan_cast_neural.om`):** Implements `T_AB` strictly as a branchless 2-layer feed-forward integer-scaled ReLU network (`W1 = [[1,0],[0,1],[0,-1]]`, `b1 = [0,0,0]`, `W2 = [[2,0,0],[-1,2,-2]]`, `b2 = [0,0]`, `W3 = [[-2,-1],[-1,-2]]`, `Wskip = [[4,0],[0,4]]`, branchless `ReLU(x) = x & ~(x >> 63)` and `y = y_scaled >> 2`). Proves `64/64` bit-exact state parity and `64/64` idempotence, emits bit-for-bit identical 128-byte `OMAR01` and `OM4C01` capsules, and fails closed (`rc=75`, `mismatches=39`, `wit44_y0=0`) under `--neg-neural-mutate` (`W3[0,1]` perturbed by `+1`).
3. **Realization 3 (Open Verilog RTL & Yosys SAT, `rtl/artisan_weave_ab.v`, `rtl/artisan_weave_ab_miter.v`, `rtl/artisan_weave_ab_neg.v`):** Combinational signed 8-bit Verilog-2001 (`verilator --lint-only -Wall`: 0 warnings; `iverilog -g2005 -Wall`: 0 warnings; `yosys` synthesis: `240` cells). Yosys SAT (`sat -prove equiv 1 -verify`) proves `SUCCESS` for spec-vs-neural equivalence, `64/64` idempotence, signed 8-bit range bounds, and exact `(4,4)`/`(2,4)` witnesses across all 64 domain states. Mutated RTL `rtl/artisan_weave_ab_neg.v` (1-gate sign flip `+hb >>> 2` on lane 0) is caught by Yosys SAT with `rc=1` and concrete counterexample `x0=4, x1=12, equiv=0`.
4. **Realization 4 (Live Apple Silicon ARM64 Mach-O Cross-Target, `docs/evidence/artisan-a7/mac_arm64_repro.txt`):** Cross-compiled unmodified `artisan_cast_om2.om` and `artisan_cast_neural.om` with `target a64macos` over SSH on Darwin `ARM64` (`RELEASE_ARM64_T8112 arm64`), ad-hoc codesigned (`Mach-O 64-bit executable arm64`), and executed live. Produces distinct binary SHA-256 hashes from Linux ELFs while emitting 100% bit-exact identical 128-byte `OMAR01`, 128-byte `OM4C01`, and `0xc77a46a045dc5317` 64-state digest, and refuses `--neg-neural-mutate` with `rc=75`.
5. **Native Zero-Lean `OMEV01` Proof (`seed/ng/om2/artisan_cast_proof.om` -> `docs/evidence/artisan-a7/artisan_a7_cast.omev`):** Emits `artisan_a7_cast.espec` (`13` flat defs, `64` theorems, `axiom_optin 0`) compiled by unforked `evidentia_frontend` and verified zero-Lean by unforked `evidentia_kernel --verify` (`thms=64`, `used_axioms=NONE`, `lean_checked=0`), paired with `neg_broken_cast.espec` (mutated neural weight refused `rc=76`) and a 1-bit slab tamper control (`rc=74`).

## Scope, Effect, and Audit Verdicts

- **Effect:** `100% (10 of 10)` Milestone A7 gate checks passing via `sh tests/artisan/gate_a7.sh` (including full zero-regression re-runs of `gate_a0.sh`, `gate_a1.sh`, `gate_a2.sh`, and `gate_a6.sh`).
- **Execution Scope:** `CPU_ONLY` (DGX Spark Grace ARM64 CPU + live Apple Silicon Mac ARM64 CPU + Open RTL Yosys SAT). **GPU Qualification:** `verdict: NOT_RUN` (`CPU_ONLY`, `XID_DELTA=0`; Milestone A7 validates 4-way CPU ELF, branchless ReLU circuit, open RTL SAT, and live Mac ARM64 Mach-O manufacturing parity requiring no GPU kernel execution).
- **Zero-Lean Proof Oracle (`evidentia_kernel --verify`):** `EVIDENTIA_KERNEL_VERIFY: PASS thms=64 inds=2 axioms_mask=0x0000000000000000 used_axioms=NONE kernel_sha256=0e664d3d3f6fd46e84827787ae446e7ca0c2f436aebf121c8f967574a6057cc8 proof_sha256=d3d76e8c19927c80c14448ca226503e8fa7aba0a3a16df00ac056d3d158d5578` (`lean_checked=0`, zero Lean binaries invoked).
- **Static Inspection (`~/.local/bin/omega-inspector scan --strict --json`):**
  - `seed/ng/om4/artisan_cast_om2.om`: `verdict: "CLEAN"`, `rc: 0`, `functions: 39`, `edges: 53`, `max_regs: 12`, `reg_warn: 1`, `reg_over: 0`, `spill_regs: 0`, `param_over6: 0`, `decl_after_fn: 0`, `nested_new: 0`, `long_ident: 0`, `eager_bounds: 0`, `unbounded_while: 0`, `witt_xor_guard: 0`, `call_cycles: 0`, `zeon_retry_trap: 0`, `err16_syntax: 0`, `err11_ambig: 0`, `err9_params: 0`, `err25_target: 0`.
  - `seed/ng/om4/artisan_cast_neural.om`: `verdict: "CLEAN"`, `rc: 0`, `functions: 35`, `edges: 51`, `max_regs: 12`, `reg_warn: 1`, `reg_over: 0`, `spill_regs: 0`, `param_over6: 0`, `decl_after_fn: 0`, `nested_new: 0`, `long_ident: 0`, `eager_bounds: 0`, `unbounded_while: 0`, `witt_xor_guard: 0`, `call_cycles: 0`, `zeon_retry_trap: 0`, `err16_syntax: 0`, `err11_ambig: 0`, `err9_params: 0`, `err25_target: 0`.
  - `seed/ng/om2/artisan_cast_proof.om`: `verdict: "CLEAN"`, `rc: 0`, `functions: 33`, `edges: 69`, `max_regs: 10`, `reg_warn: 0`, `reg_over: 0`, `spill_regs: 0`, `param_over6: 0`, `decl_after_fn: 0`, `nested_new: 0`, `long_ident: 0`, `eager_bounds: 0`, `unbounded_while: 0`, `witt_xor_guard: 0`, `call_cycles: 0`, `zeon_retry_trap: 0`, `err16_syntax: 0`, `err11_ambig: 0`, `err9_params: 0`, `err25_target: 0`.
- **Frozen Seed and License Integrity:**
  - `seed/out/omc` SHA-256: `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` (untouched)
  - `LICENSE` (`Apache-2.0 WITH LLVM-exception`) SHA-256: `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2` (untouched, `NOTICE` preserved)

## Verified Artifact Digests (SHA-256)

| Artifact | Size (B) | SHA-256 |
| :--- | ---: | :--- |
| Compiled `artisan_cast_om2` Linux AArch64 ELF (`seed/out/omc`) | 20,460 | `23067194717c00da6e831d7514bdb9a20d4b277bd88b9f327b63f2afb141c41f` |
| Compiled `artisan_cast_om2` Mac ARM64 Mach-O (`target a64macos`) | 67,568 | `a1125a37c30744242816bc5df8c2053fc2aa2dcc079fa73d16b011400a821714` |
| Compiled `artisan_cast_neural` Linux AArch64 ELF (`seed/out/omc`) | 16,880 | `f5a6ed5c0653abe7f74615b9089971baf435ede2b2e69b0028315ee905145e71` |
| Compiled `artisan_cast_neural` Mac ARM64 Mach-O (`target a64macos`) | 67,584 | `76bd43cec402620e1b42506a4552ead7e13e9840ea3f4a6ea75b733de3b9a854` |
| Compiled `artisan_cast_proof` Linux AArch64 ELF (`seed/out/omc`) | 23,100 | `a573b5739e28d277ccbd27206a312fa26928ba03631a9da161e99edf484d30aa` |
| `seed/ng/om4/artisan_cast_om2.om` | 13,384 | `a22734963c72813eff432ed3e55336f3361e3dfc12c9abcab0968570b78e2296` |
| `seed/ng/om4/artisan_cast_neural.om` | 13,366 | `39be5b2f2e5a8b929862bdefe46870d4feffe58eb53220d7ad7f28d9719a6f5a` |
| `seed/ng/om2/artisan_cast_proof.om` | 15,959 | `177d76dfdd499ded87b8c6128478b41bcf36b8a29128178bcf4ea1770ee4b876` |
| `rtl/artisan_weave_ab.v` | 1,170 | `fc92b889c59064f0776038a0700ac74d356850481a580a1e126a69704d6b617e` |
| `rtl/artisan_weave_ab_miter.v` | 3,217 | `eafb100e5d67b057bfb3585a3c9d1eede9c1dfa30de072803b8ffd6ba0b841e1` |
| `rtl/artisan_weave_ab_neg.v` | 1,678 | `7d791ef0b6c68ddf9f6cf22576928546286b25401896732381925886d9c257de` |
| `tests/artisan/gate_a7.sh` | 18,277 | `717fe54dc6c114f8e34a44c10196f135b4d5b705a3eef5d1894e89bd216cb227` |
| `docs/evidence/artisan-a7/artisan_a7_cast.espec` | 11,943 | `68eb6145f6065b8d8b4e75dbde6199a3ff47dcce8a78a1e7ea056329c5f6ee31` |
| `docs/evidence/artisan-a7/artisan_a7_cast.omev` | 113,848 | `d3d76e8c19927c80c14448ca226503e8fa7aba0a3a16df00ac056d3d158d5578` |
| `docs/evidence/artisan-a7/neg_broken_cast.espec` | 567 | `3e135ae0a0fea887b910999c801f5fa479e1818d8746d562016ac6ab28918d7a` |
| `docs/evidence/artisan-a7/cast_64_grid.tsv` | 1,213 | `e384a8cabccd3611d336911cbfb8fa49da7316b37fd9b3ceb0342ca3aa71f102` |
| `docs/evidence/artisan-a7/cast_weave_ab.omar` | 128 | `97a963cd9f2c6aa6cec81d7b577a590313bf2d45a476fa1fb54ceb372fa9a89c` |
| `docs/evidence/artisan-a7/cast_weave_ab.om4c` | 128 | `7d404997ceb4571b9b81da9de8b0d94ed0adaad3be7b8d791dbad86576999e15` |
| `docs/evidence/artisan-a7/mac_arm64_repro.txt` | 3,823 | `d56d208ff19a350b9af7e4a546d3d65142086b7d951391eda2c766a9af8aa15d` |
| `docs/evidence/artisan-a7/rtl_yosys_sat.txt` | 2,303 | `65e1498af6d2781670c2273f43684c9aa7ee3f5be61bbc5f2d29fe6ca30b1067` |

## Positive and Negative Control Verification Matrix

| Control | Mode / Input | Expected Exit | Observed Exit | Outcome |
| :--- | :--- | ---: | ---: | :--- |
| Realization 1 (Linux ELF) | `artisan_cast_om2 --selftest` & `--emit` | `0` | `0` | `states=64 idemp=64/64 wit44=(-1,0) wit24=(-2,0) grid_fnv64=0xc77a46a045dc5317` |
| Realization 2 (Neural ReLU) | `artisan_cast_neural --selftest` & `--emit-caps` | `0` | `0` | `parity=64/64 idemp=64/64`; bit-exact `OMAR01` & `OM4C01` vs Linux ELF |
| Realization 3 (Open RTL SAT) | `yosys` synth + `sat -prove equiv 1 -verify` | `0` | `0` | `240` cells, `verilator`/`iverilog` 0 warnings, `SAT proof finished - no model found: SUCCESS!` |
| Realization 4 (Mac ARM64 Mach-O) | Live SSH cross-compile, codesign & execute | `0` | `0` | Distinct Mach-O SHA-256 vs Linux ELF; bit-exact `OMAR01` & `OM4C01` & `grid_fnv64` |
| Capsule validators | `artisan_spec_check --verify-omar` & `cap_exec --verify-om4c` | `0` | `0` | `OMAR01_VERIFY_OK bytes=128 op=8 obs=183 wit=47 ret=15` & `OM4C01_VERIFY_OK` |
| Neg 1: mutated neural weight | `artisan_cast_neural --neg-neural-mutate` (`W3[0,1] +1`) | `75` | `75` | `mismatches=39 wit44_y0=0` refused on both Spark Linux & Mac ARM64 |
| Neg 2: 1-gate mutated RTL | `rtl/artisan_weave_ab_neg.v` -> `yosys sat -verify` | `1` | `1` | Counterexample detected (`x0=4, x1=12, equiv=0`) |
| Neg 3: tampered `OMAR01` | 1-byte `dd` tamper -> `artisan_spec_check --verify-omar` | `73` | `73` | Checksum tamper refused |
| Neg 4: tampered `OM4C01` | 1-byte `dd` tamper -> `cap_exec --verify-om4c` | `61` | `61` | Checksum tamper refused |
| Native `OMEV01` positive | `evidentia_kernel --verify artisan_a7_cast.omev` | `0` | `0` | `PASS thms=64 used_axioms=NONE lean_checked=0` |
| Native `OMEV01` neg 1 | `neg_broken_cast.espec` -> `evidentia_kernel --verify` | `76` | `76` | Mutated neural weight claim `128 == 124` refused |
| Native `OMEV01` neg 2 | 1-bit tampered `artisan_a7_cast.omev` -> `evidentia_kernel` | `74` | `74` | Slab checksum tamper refused |
| Zero-regression A0/A1/A2/A6 | `gate_a0.sh`, `gate_a1.sh`, `gate_a2.sh`, `gate_a6.sh` | `0` | `0` | All four prior Artisan gates PASS |

## Reproduction Commands

```sh
timeout --kill-after=10s 120s sh tests/artisan/gate_a7.sh
shasum -a 256 -c docs/evidence/artisan-a7/SHA256SUMS.txt
node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js check docs/evidence/artisan-a7/A7_RECEIPT.md
```
