# Milestone 1 Evidence Receipt: Evidentia Deductive Kernel, OMEV01 Format, and Dual-Check Frontend

Date: 2026-12-12
Repository: `/home/drakestapleton/workspace/omega-evidentia`
Seed Baseline Commit: `16f818620def22092acab2bce07101a20315536c` (preserving `src/omega_proof_kernel_su3.om` provenance from `omega-principia` commit `a786cd49ac82f88c2bb5bfccce87eb3e90452e09`)
Toolchain Pin: `~/omega-mv/seed/out/omc` (`sha256: 6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`)
Lean Toolchain: Lean 4.36.0 (`611c117bfaf7b7ae1cfcf246ce6fba31e8f509e9`), `-DwarningAsError=true`, zero Mathlib

## 1. What This Unlocks

Omega Evidentia now has a standalone, zero-C, zero-Python, zero-recursion Pure Seeded OM-2 deductive proof kernel (`build/evidentia_kernel`) and an untrusted dual-emitter plus independent 3-way semantic AST verifier (`build/evidentia_frontend`). Every mathematical claim in `specs/core_theorems.espec` compiles from one locked specification into both `OMEV01` binary proof terms and standalone Lean 4 theorems, both independently verify cleanly, and any silent semantic drift (such as flipping `>=` into `>` on either a hypothesis or conclusion) is refused with exit code `81`.

## 2. Static Safety Audit (`omega-inspector scan --strict --json`)

| Source File | Verdict | Exit Code | Functions | Edges | `call_cycles` | `reg_over` | `param_over6` | `unbounded_while` |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| `src/evidentia_kernel.om` | `CLEAN` | `0` | `103` | `234` | `0` | `0` | `0` | `0` |
| `src/evidentia_frontend.om` | `CLEAN` | `0` | `115` | `237` | `0` | `0` | `0` | `0` |

## 3. Verified Artifact Inventory (SHA-256)

| Artifact | SHA-256 | Role |
|---|---|---|
| `src/omega_proof_kernel_su3.om` | `1a1acaafd64a4ab6d0c8c835cb685616a1de9322728a6e588a114bff8edce660` | Frozen baseline kernel (provenance `a786cd49`) |
| `src/evidentia_kernel.om` | `d9d8503917ea902320cbd17931cdff578ea3856dce975920837b41e518ad8ffc` | Tiny deductive `OMEV01` kernel (only TCB source) |
| `build/evidentia_kernel` | `1d9c0f07c401fd31213cf76995fcfea2432c4aa24c2eb794eb6c4e1f16c80131` | Compiled static AArch64 ELF kernel (matches live `/proc/self/exe` self-hash) |
| `src/evidentia_frontend.om` | `688964f4fc5ecf062a83830ef999021e14dfca0c3be9f32478371c47a506594a` | Untrusted `.espec` elaborator, dual-emitter, 3-way SAST verifier |
| `build/evidentia_frontend` | `dc80fa7a87c4ba9fb20fcedd9f04235959f599854483d174231689a037648701` | Compiled static AArch64 ELF frontend |
| `specs/EVIDENTIA_ARCHITECTURE.md` | `4d04814cdc1f65ff8d8848acf026bb11247a39cc902471a84653a2d5a23f7831` | TCB boundary, deductive rules, exit codes |
| `specs/OMEV01_BINARY_PROOF_SPEC.md` | `df73871e7aeebbeab275c6a381397c98434436e7169d152412dd0a7b26046f90` | Fixed-stride `OMEV01` binary proof format |
| `specs/CANONICAL_SPEC_FORMAT.md` | `810be93a40dd0c9038ca07bf7230443a0079629a022cb340a9bee73fcea92399` | Locked `.espec` syntax and semantic normalization |
| `specs/core_theorems.espec` | `daa5ad4f4c2daffe7cde8d886a01dbbe22c6116bc1c896d5a8b2798dbd0b1c99` | 2 shared defs + 17 core/inductive/interval/Cure-v2 theorems |
| `data/core_theorems.omev` | `d4cce3afb45fb4d01e79e6b8c442cd4be6edab88c0bfdffcad6e73016577b941` | Emitted `OMEV01` binary proof file (23,512 bytes) |
| `data/core_theorems.manifest.tsv` | `22d8008ef4347db14c77d14a654cfd1ac104cb53abdf995234b745cd1bfeea9c` | Kernel-emitted axiom and dependency manifest |
| `proofs/OmegaEvidentiaCore.lean` | `0c3c5798d4bf8035e038ebc0ab6a2ddb5f5b5d5b6455618e7cfb6d0b3292671d` | Mechanically emitted Lean 4 proof file (3,552 bytes) |

## 4. Positive Verification Results

1. **Promoted SU(3) Baseline (`./build/omega_proof_kernel_su3`)**: PASS (`rc=0`, `kernel_digest=0x3de8a52d940cf3f4`).
2. **Kernel Built-In Selftest (`./build/evidentia_kernel`)**: PASS (`rc=0`):
   - Stage 0: Promoted SU(3) 8/8 CIC baseline theorems via `OMEV01`: PASS.
   - Stage 1: General strictly-positive inductives (`Bool`, `Nat`, `And`, `Or`, `Interval`) + `Bool.rec` + linear integer Farkas certificates: PASS.
   - Stage 2: Default-zero transitive axiom audit (`mask=0`) + explicit audited `propext` opt-in propagation: PASS.
   - Stage 3: 10/10 binary `OMEV01` negative controls (`rc=71..80`): PASS.
   - Live `/proc/self/exe` self-hash: `1d9c0f07c401fd31213cf76995fcfea2432c4aa24c2eb794eb6c4e1f16c80131` (exact bit-for-bit match with `sha256sum build/evidentia_kernel`).
3. **Dual Emission (`./build/evidentia_frontend emit specs/core_theorems.espec data/core_theorems.omev proofs/OmegaEvidentiaCore.lean`)**: PASS (`rc=0`, `defs=2`, `thms=17`, `omev_bytes=23512`, `lean_bytes=3552`).
4. **Kernel Binary Verification + Manifest (`./build/evidentia_kernel data/core_theorems.omev --emit-manifest data/core_theorems.manifest.tsv`)**: PASS (`rc=0`, `thms=17`, `inds=2`, `axioms_mask=0x0000000000000000`, `used_axioms=NONE`, dependency tracking verified for `logicGatedAction` and `netHillFlux`).
5. **Lean 4.36.0 Verification (`lean -DwarningAsError=true proofs/OmegaEvidentiaCore.lean`)**: PASS (`rc=0`):
   - `sorry_count: 0`
   - `native_decide_count: 0`
   - `axioms: [propext, Quot.sound]`
   - `broken_model_controls: 14` (including `neg_ctrl_inverted_interval` verified in Lean + `OMEV01`, `--neg-flip-ge-gt` `rc=81`, and kernel `rc=71..80`)
   - 17/17 theorems audited via `#print axioms`: 8 theorems depend on `[]` (axiom-free), 9 `omega` linear-arithmetic theorems depend strictly on standard core axioms `[propext, Quot.sound]`, zero hole axioms, zero reduction-bypass axioms, zero compiler-trust axioms, zero custom axioms.
6. **Independent 3-Way Semantic AST Dual-Check**:
   - Full mode (`verify-dual specs/core_theorems.espec data/core_theorems.omev proofs/OmegaEvidentiaCore.lean`): `DUAL_VERIFIED defs=2 thms=17 kernel_rc=0 lean_checked=1` (`rc=0`).
   - No-Lean mode (`verify-dual ... --no-lean` or omitting `.lean` path): `EVIDENTIA_VERIFIED_ONLY defs=2 thms=17 kernel_rc=0 lean_checked=0` (`rc=0`; never emits `DUAL_VERIFIED` unless live Lean 4 runs and passes).
   - Cross-working-directory invocation from `/home/drakestapleton/workspace/omega-bio`: `DUAL_VERIFIED defs=2 thms=17 kernel_rc=0 lean_checked=1` (`rc=0`).
7. **Backward-Compatible `--lean4export` Stream Audit**: PASS (`rc=0`, verified stdin JSONL audit + `--emit-manifest`).

## 5. Mandatory Fail-Closed Negative Controls

All negative controls execute through the real binary parser, deductive kernel, and independent semantic AST verifier (zero hardcoded stubs):

| Control | Command | Expected `rc` | Observed `rc` | Verdict |
|---|---|---:|---:|---|
| Banned hole axiom (`CID_SORRY_AX`) | `./build/evidentia_kernel --neg-sorry` | `71` | `71` | PASS (rejected) |
| Banned boolean-reduction bypass (`CID_REDUCE_B`) | `./build/evidentia_kernel --neg-native-decide` | `72` | `72` | PASS (rejected) |
| Undeclared custom axiom (`CID_CUSTOM_AX`) | `./build/evidentia_kernel --neg-undeclared-axiom` | `73` | `73` | PASS (rejected) |
| Unopted `propext` across transitive dep chain | `./build/evidentia_kernel --neg-unopted-propext` | `73` | `73` | PASS (rejected) |
| Corrupted `OMEV01` 1-bit payload tamper | `./build/evidentia_kernel --neg-corrupt-omev` | `74` | `74` | PASS (rejected) |
| Ill-typed application (`(fun x:Nat => x) true`) | `./build/evidentia_kernel --neg-ill-typed` | `75` | `75` | PASS (rejected) |
| Non-defeq claim (`Eq.refl 4` for `2+2=5`) | `./build/evidentia_kernel --neg-non-defeq` | `76` | `76` | PASS (rejected) |
| Banned compiler-trust axiom (`CID_TRUST_COMP`) | `./build/evidentia_kernel --neg-trust-compiler` | `77` | `77` | PASS (rejected) |
| Non-strictly-positive inductive `Bad : (Bad -> Prop) -> Bad` | `./build/evidentia_kernel --neg-non-strict-pos` | `78` | `78` | PASS (rejected) |
| Invalid large-elimination `Or : Prop -> Prop -> Prop` into `Type` | `./build/evidentia_kernel --neg-large-elim` | `79` | `79` | PASS (rejected) |
| Arena capacity breach (`n_exprs=70000 > MAX_EXP=65536`) | `./build/evidentia_kernel --neg-capacity` | `80` | `80` | PASS (rejected) |
| Adversarial hypothesis `>=` flipped to `>` (both kernels pass individually) | `./build/evidentia_frontend --neg-flip-ge-gt specs/core_theorems.espec` | `81` | `81` | PASS (`DUAL_VERIFIED` refused) |
| Adversarial conclusion `>=` flipped to `>` on `cure_v2_selectivity_margin` (both kernels pass individually) | `verify-dual` against mutated Lean conclusion | `81` | `81` | PASS (`op_a=17(GE)` vs `op_b=18(GT)`, refused) |
| Inverted interval contradiction (broken-model control) | `neg_ctrl_inverted_interval` in `core_theorems.espec` | `0` | `0` | PASS (contradiction proven in both kernels) |

## 6. Reproduction Commands

```sh
cd /home/drakestapleton/workspace/omega-evidentia
sha256sum -c TOOLCHAIN_PIN.sha256 docs/BASELINE_KERNEL.sha256
~/.local/bin/omega-inspector scan --strict --json src/evidentia_kernel.om
~/.local/bin/omega-inspector scan --strict --json src/evidentia_frontend.om
timeout --kill-after=10s 120s ~/omega-mv/seed/out/omc < src/evidentia_kernel.om > build/evidentia_kernel && chmod +x build/evidentia_kernel
timeout --kill-after=10s 120s ~/omega-mv/seed/out/omc < src/evidentia_frontend.om > build/evidentia_frontend && chmod +x build/evidentia_frontend
timeout --kill-after=10s 120s ./build/evidentia_kernel
timeout --kill-after=10s 120s ./build/evidentia_frontend emit specs/core_theorems.espec data/core_theorems.omev proofs/OmegaEvidentiaCore.lean
timeout --kill-after=10s 120s ./build/evidentia_kernel data/core_theorems.omev --emit-manifest data/core_theorems.manifest.tsv
timeout --kill-after=10s 120s ./build/evidentia_frontend verify-dual specs/core_theorems.espec data/core_theorems.omev proofs/OmegaEvidentiaCore.lean
timeout --kill-after=10s 120s ./build/evidentia_frontend --neg-flip-ge-gt specs/core_theorems.espec
```
