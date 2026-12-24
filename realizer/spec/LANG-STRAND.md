<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `LANG-STRAND`: Open Language-Strand Fusion on `seed/ng/` `ΩIR` and `om/compiler/osc_*`

- **Status:** Active specification (`omega-mv/realizer/`, Rung 4)
- **License:** `Apache-2.0 WITH LLVM-exception`
- **Scope:** Defines how two or more typed domain-specific language (DSL) strands lower into one zero-FFI pure seeded OM-2 executable with shared physical-unit verification, bounded control-flow inspection, `ΩIR` v9/v10 contract emission, and Goldilocks `F_p` `OMSC01` artifact sealing.

## What This Unlocks

Instead of binding separate DSL interpreters over JSON-RPC, C FFI shims, or subprocess pipes, any two typed language strands can compile together into one static native binary. Dimensional bugs (`Joule + USD`, `KelvinAbs + KelvinAbs`), unbounded state-machine loops, unreachable states, and 1-bit tampered artifacts fail closed before execution.

## 1. Authoritative Compiler and IR Seams (Verified)

This specification targets the live compiler and IR architecture in `omega-mv` (it does **not** target retired or non-existent `omx_core.om` paths):

| Component | Repository Path | Role in Language-Strand Fusion |
| --- | --- | --- |
| `ΩIR` v9 (`omega.ng.ir.v1`) | `seed/ng/IR.md` (s1-s15) | Typed SSA intermediate form with explicit `chk.*` traps, ordering token (`tok`, id 20), and covered memory accesses. Magic `OSC1IR\0`, version `9`. |
| `ΩIR` v10 (`omega.ng.ir.v2`) | `seed/ng/IR.md` (s16) | Additive wire revision (version `10`, tag `omega.ng.ir.v2\0\0`) adding a fixed 28-byte per-function contract record (`purity_flag`, `precision_tier`, `hard_deadline`, `reserved`, `err_bound`, `deadline_us`, `power_mw`), structural purity verification in `seed/ng/ngcheck.om`, canonical per-function `SEMANTIC_ID` (`@ng sem-id`), and `OMPK` v2 (160-byte header). |
| Infix Front End | `seed/ng/infix/infix_front.om` | Standalone pure-`.om` lexer, parser, and lowerer (`ix_lower`, `IX_ERR_*`). Supports expressions, statements, `fn`, `struct`, `layout`, `abstract`, `holds`, and v2 contract annotations (`@pure`, `@exact`, `@tol`, `@err`, `@deadline`, `@hard_deadline`, `@power`). |
| Proof Tactic Family | `seed/ng/om2/` | Pure seeded OM-2 proof-tactic and `.espec` emitters (`tactic_core.om`, `author_proof.om`, `artisan_tactic.om`, `artisan_braid_proof.om`, `artisan_breaker_proof.om`, `artisan_cast_proof.om`, `artisan_synth_proof.om`). |
| Multi-Target Backend | `seed/ng/target/` | Unified 24-field `TargetDesc` registry (`target_desc.om`), chip capability table (`chips.tsv`), declarative pattern selector (`isel.om`), live-range register allocator (`regalloc.om`), `sm121_pe.om`, `spark_20core.om`, and `oir_x64.om`. |
| Reusable Compiler Modules | `om/compiler/osc_*.om` | 13 reusable compiler units: `osc_scalar.om`, `osc_flow.om`, `osc_statement.om`, `osc_ownership.om`, `osc_literal.om`, `osc_a64_fields.om`, `osc_lifetimes.om`, `osc_scope.om`, `osc_type.om`, `osc_trace.om`, `osc_artifact.om`, `osc_pool.om`, and `osc_expr.om`. |
| Physical Unit Engine | `core/physis/{types,units,intervals,witness,barrier}.om` | 7-base SI dimensional algebra (`L, M, T, I, Theta, N_mol, Info_bits`) with affine temperature (`PHU_AFFINE_OFFSET`) and external valuation barriers (`PHU_AFFINE_VALUATION`, `PHU_VAL_USD`/`PHU_VAL_CO2`), outward-rounded intervals, CBF safety barriers, and `(W4_passive, W4_active)` witnesses. |
| Safety Inspector | `omega-inspector/src/core/{defs,codec,capsule,eng_pnp_zeon}.om` | Static `.om` hazard scanner (`pz_scan_om`, strict mode) checking unbounded `while` loops (`pz_scan_st[12]`), eager bounds in non-short-circuit `and`/`or` (`pz_scan_st[11]`), register pressure (`pz_scan_st[10,23]`), call cycles (`pz_scan_st[14]`), and retry cycles (`pz_scan_st[15]`), plus 672-byte Goldilocks `F_p` `OMSC01` capsule builder/verifier (`cap_build_for_audit`, `cap_verify`). |
| Native Codegen | `seed/out/omc` (`a64linux`), `seed/out/omc-macos` (`a64macos`) | Pinned seeded compiler emitting static native binaries in standalone Pure Omega and zero internal FFI. |

## 2. Language-Strand Contract

A language strand is a self-contained pure-`.om` front end that conforms to four invariants:

1. **Pure lowering:** Parses domain syntax into typed operations and emits either canonical `ΩIR` v9/v10 (`omega.ng.ir.v1` / `omega.ng.ir.v2`) or pure seeded OM-2 source accepted by `seed/out/omc`. No Python, C, `gcc`, or runtime interpreter is required at execution time.
2. **Typed contract metadata:** Every lowered function intended for pure fusion declares its physical contract compatible with `ΩIR` v10 (`@pure`, `@exact`, or `@tol N`, optional `@deadline N` / `@power N`). In `ΩIR` v10 wire format, `purity_flag == 1` is structurally verified by `ngcheck.om` (no mutable `REF`/`SLICE` parameters, no `TK == 1` effect ops except calls to verified pure callees, no mutable class-0 globals, no `trap`/`exit`).
3. **Namespace isolation for zero-FFI fusion:** Each language strand prefixes its emitted symbols (`du_` for physical-units formulas, `df_` for bounded state machines) so multiple strands link into one flat compilation unit with zero symbol collisions and zero FFI crossings.
4. **Gate parity before sealing:** Every fused artifact MUST pass all applicable admission checks before an `OMSC01` capsule is sealed and accepted.

## 3. Rung 4 Reference Fusion Pipeline (`realizer/dsl/`)

```text
DSL 1 (units.dsl)  --> dsl_units.om --[core/physis]--> typed formula IR + OM-2 fns (du_formula_*)
DSL 2 (fsm.dsl)    --> dsl_fsm.om   --[reach/bound]--> bounded dispatch IR + OM-2 fn (df_run_fsm)
                                           |
                                           v
                                  dsl_fuse.om (link)
                                           |
                    +----------------------+----------------------+
                    |                      |                      |
                    v                      v                      v
           fused.om (OM-2)      fused.oir (v2 text)     pz_scan_om (strict=1)
                    |                                             |
                    v                                             | pass
           seed/out/omc[-macos]                      OMSC01 (672 B) + SHA-256
                    |                                  (fused.omrz bundle)
                    v
         fused_dsl_app (1 zero-FFI binary)
```

### 3.1 DSL 1: Physical-Units Formula DSL

Line-oriented syntax:

```text
formula <id> = <int>:<unit> (<op> <int>:<unit>)*
```

Supported unit tokens mapped to `core/physis/units.om`:

| Token | `core/physis` ID | Kind |
| --- | --- | --- |
| `1` | `PHU_DIMENSIONLESS` | `LINEAR` |
| `m` | `PHU_METER` | `LINEAR` |
| `s` | `PHU_SECOND` | `LINEAR` |
| `J` | `PHU_JOULE` | `LINEAR` |
| `W` | `PHU_WATT` | `LINEAR` |
| `K_abs` | `PHU_KELVIN_ABS` | `AFFINE_OFFSET` |
| `K_diff` | `PHU_KELVIN_DELTA` | `AFFINE_LINEAR` |
| `USD` | `PHU_MICRO_USD` | `AFFINE_VALUATION` (`PHU_VAL_USD`) |

Dimensional rules are delegated directly to `phu_add_check`, `phu_sub_check`, `phu_mul_check`, and `phu_div_check`. Violations (for example `J + USD`, `K_abs + K_abs`, `m + s`, or `K_abs * 2:s`) return `PHT_ERR_DIM` (`71`). Evaluation also computes outward-rounded interval bounds via `core/physis/intervals.om`, registers a safety ceiling via `core/physis/barrier.om`, and records a `(W4_passive, W4_active)` witness check via `core/physis/witness.om`.

### 3.2 DSL 2: Bounded State-Machine DSL

Line-oriented syntax:

```text
state <id> <name>
init <id>
bound <N>
edge <from_id> <event_id> <to_id> <formula_idx>
```

Static checks enforced before sealing:

- Explicit loop bound (`bound N` with `N > 0`): missing or zero `bound` emits an unbounded `while` stub into the inspector buffer so `omega-inspector` `pz_scan_om` rejects it via `pz_scan_st[12] > 0` (`ADMIT` Gate 2, `rc=63`).
- Declared endpoint validity (`from_id`, `to_id`, `init` must name declared states).
- Duplicate `(from_id, event_id)` transition rejection.
- Formula index bounds checking against the compiled DSL 1 table.
- Reachability traversal from `init` using an explicitly bounded BFS relaxation: unreachable states fail closed (`rc=63`).

### 3.3 Fused Artifact Bundle Format (`fused.omrz`)

The `dsl_fuse` tool seals the emitted fused source inside a tamper-evident bundle:

| Offset | Size | Field | Verification |
| --- | --- | --- | --- |
| `0` | `672` | `omsc01` | Canonical Goldilocks `F_p` `OMSC01` capsule (`cap_verify` must return `0`). Stage witness words bind the source FIPS 180-4 SHA-256 digest (`w_lo`, `w_hi`, `dig`). |
| `672` | `32` | `src_sha256` | FIPS 180-4 SHA-256 digest of `fused_om_bytes`. |
| `704` | `8` | `src_len` | Little-endian `u64` byte length of `fused_om_bytes`. |
| `712` | `src_len` | `fused_om_bytes` | Exact pure-OM-2 fused source passed to `pz_scan_om` and `seed/out/omc`. |

Note: This bundle wraps the canonical 672-byte `OMSC01` capsule directly; it does not claim to be a full 5-organ `OMRZ01` envelope (which additionally carries `mind4d` `OM4D02` fixtures and `evidentia_kernel_v2` `.omev2` proof slabs as defined in `realizer/spec/OMRZ01.md`).

## 4. Refusal Code Contract

| Exit Code | Meaning | Trigger |
| --- | --- | --- |
| `0` | `PASS` | Valid fusion, `pz_scan_om` clean, `OMSC01` verified, SHA-256 and witness binding intact |
| `61` | `ERR_TAMPER` | 1-bit flip in `OMSC01` header/frame, `src_sha256`, or `fused_om_bytes` |
| `63` | `ERR_GATE2_HAZARD` | Missing/zero `bound`, `pz_scan_om` unbounded `while` (`pz_scan_st[12] > 0`) or strict scan failure, unreachable state, or malformed FSM |
| `71` | `PHT_ERR_DIM` | Dimensional, affine (`K_abs + K_abs`), or valuation (`J + USD`) mismatch from `core/physis/units.om` |
| `72` | `ERR_DOMAIN` | Truncated/malformed bundle length, syntax error, or unsupported target/unit token |

## 5. Honest Scope and Gaps

1. **Emission target:** `realizer/dsl/` compiles both DSLs directly into one pure seeded OM-2 source file (`fused.om`) compiled by `seed/out/omc[-macos]`, and emits an accompanying `ΩIR` v2 contract text file (`fused.oir`). It does not yet invoke `seed/ng/ngas` or `seed/ng/src/opt.om` to produce binary `OSC1IR\0` v10 bytes inside `dsl_fuse`.
2. **Scalar integer arithmetic:** DSL 1 uses 64-bit signed integer arithmetic with outward-rounded integer intervals (`core/physis/intervals.om`). Rational unit scaling (e.g., `milli`/`micro` automatic unit conversions) and IEEE `f64` transcendental expressions are out of scope for Rung 4.
3. **Full `OMRZ01` integration:** `fused.omrz` enforces Gates 1 (`omc`), 2 (`pz_scan_om` + `OMSC01`), and 3 (`core/physis`). Gates 4 (`OM4D02` causal replay) and 5 (`evidentia_kernel_v2` `.omev2` proof replay) remain in `realizer/src/rz_admit_organs.om` and are not yet linked into `realizer/dsl/dsl_fuse`.
4. **Target reuse:** `om/compiler/osc_*.om` and `seed/ng/target/` are documented as the shared compiler and target seams for full `ΩIR` lowering, not duplicated inside `realizer/dsl/`.
