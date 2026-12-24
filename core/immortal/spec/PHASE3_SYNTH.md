# Phase 3 Specification: Reverse Design (`OMUM01 -> Minimal Zero-Pretraining Neural Circuit + om-kernel .omb Proof`)

**Status:** Contract `SPEC_DEFINED`; Phase 3 execution `NOT_RUN` (gated on Milestone 0B + Milestone 0C + Phase 2 closure).
**Owner Gate:** Frozen `om-kernel` (`om/om_kernel.om`, `< 1,500 LOC`) + `OMCR01` `SOUNDNESS_CERT` + `@verifier` sealed differential checks.

## What This Unlocks

Phase 3 reverses the traditional machine learning workflow. Instead of training billions of parameters on massive text corpora and hoping a useful circuit emerges, Phase 3 takes a verified `OMUM01` mechanism specification and **calculates a minimal, zero-pretraining Pure-OM-2 neural circuit directly from first principles**, bundled with a machine-checked `.omb` soundness proof verified by the frozen `om-kernel`.

If Phase 0C proves we can extract and reconstruct a mechanism, and Phase 2 proves mechanisms transfer across architectures, Phase 3 proves we can **compile** formal mechanisms straight into minimal neural silicon with zero pretraining tokens, zero gradient steps, and zero copied checkpoint weights.

---

## 1. Zero-Pretraining & Zero-Copy Invariants

Every Phase 3 reverse-designed circuit MUST satisfy these hard provenance invariants:

| Invariant | Mandatory Value | Verification Method |
|---|---|---|
| `pretraining_tokens` | `0` | Deterministic Pure-OM-2 compiler transcript (no corpus input opened) |
| `gradient_steps` | `0` | Static audit (`omega-inspector --strict`) confirms zero optimizer/backprop code |
| `copied_weight_bytes` | `0` | Provenance check confirms zero bytes read from `C5`, `C3`, `C4`, `C6`, or `Qwen3.6` weight files |
| Implementation Language | Pure Seeded OM-2 (`.om`) | Compiled solely by pinned `omc` (`6ac2b1e7...`); standalone Pure Omega hot-path |
| Runtime Memory Model | Static arenas only | Zero heap, zero GC, bounded loops (`omega-inspector --strict CLEAN`) |

---

## 2. Reverse-Design Compilation Pipeline

```text
OMUM01 Mechanism Spec + Domain Bounds + RNS Precision Spec
        |
        v  (Deterministic Pure-OM-2 Reverse Synthesizer; 0 gradients, 0 pretraining)
Minimal Neural Circuit (.om / .omc1 static-arena weights + activation graph)
        |
        +---> Exact Static-Arena Execution Trace (17-prime RNS M > 2^122)
        |
        v  (Proof Certificate Emitter)
Binary .omb Soundness Certificate + OMCR01 SOUNDNESS_CERT Reference
        |
        v  (Frozen om-kernel < 1,500 LOC)
VERIFIED / REFUSED  +  @verifier Sealed Differential Audit
```

### 2.1 Required Inputs

1. **Verified `OMUM01` Contract:** Canonical binary `OMUM01` mechanism specification defining exact input/output types, algebraic/logical transfer relation, domain bounds, and causal dependencies.
2. **Complexity / Minimality Budget:** Explicit upper bounds on layer count `L`, hidden width `D`, non-zero weight count `nnz`, and fixed-point / RNS bit-width so trivial lookup-table memorization is excluded.
3. **Numeric & Rounding Specification (Amendment #4):** Explicit integer accumulation bound `B_acc` proving `M = prod_{i=1}^{17} p_i > 2^122` strictly dominates worst-case intermediate dot products (`|acc| < M / 2`), plus exact error enclosure against IEEE-754 binary64/bf16 execution.

### 2.2 Required Outputs

1. **Synthesized Minimal Circuit:** Pure-OM-2 static-arena neural circuit (and/or `.omc1` sparse weight pack) implementing the `OMUM01` mechanism with explicit parameter table (`L`, `D`, `nnz`, total bytes).
2. **Machine-Checkable `.omb` Proof Certificate:** Consumed by frozen `om-kernel` (`om/om_kernel.om`), proving that the circuit's static-arena forward pass satisfies the `OMUM01` input/output specification across the declared domain.
3. **Reflector Soundness Linkage (Amendment #4):** Whenever the `.omb` proof invokes `REFLECT_STATIC_VM` (for example, invoking `om/rns17_reflect.om` to verify exact near-tie margins or exhaustive bounded intervals), `om-kernel` MUST check BOTH:
   - The reflector bytecode SHA-256 hash matches the requested reflector identity, AND
   - The `OMCR01` crumb ledger contains a separately verified `SOUNDNESS_CERT` record binding that exact reflector SHA-256 to its formal predicate semantics.
   - Hash identity alone MUST be refused fail-closed (`REFUSED_MISSING_SOUNDNESS_CERT`).

---

## 3. Formal Proof & Negative-Control Gates

Any formal verification claims for Phase 3 circuits or reflectors MUST satisfy the repository formal proof floor:
- Independent formal proofs (`Lean 4`): `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Classical.choice, Quot.sound]`, and executed `broken_model_controls` refuted on deliberately unsound models (current Phase 3 circuit proofs: `NOT_RUN`; `om-kernel` and `rns17_reflect` formal proofs live in Milestone 0B).

Every Phase 3 release candidate MUST pass ALL FIVE verification checks:

1. **Static Inspection:** `omega-inspector scan --strict` returns `CLEAN` (`rc=0`, `reg_over=0`, `decl_after_fn=0`) on both the synthesizer and emitted Pure-OM-2 circuit.
2. **Kernel Proof Acceptance:** Frozen `om-kernel` accepts the `.omb` certificate in bounded constant RAM with exit `0`.
3. **Sealed Differential Equivalence (`@verifier`):** Synthesized neural circuit matches the reference mathematical specification bit-for-bit across `@verifier`'s sealed inputs.
4. **Mandatory Negative Controls (All Must Fail Closed):**
   - **1-bit weight tamper:** Flipping a single bit in the synthesized circuit weights causes `om-kernel` `.omb` verification to reject.
   - **Missing `SOUNDNESS_CERT` (Amendment #4):** Supplying a valid reflector SHA-256 hash without its verified `OMCR01` `SOUNDNESS_CERT` causes `REFLECT_STATIC_VM` to refuse.
   - **RNS overflow control:** Driving an input above the certified accumulation envelope causes the RNS range guard to reject rather than silently wrap.
   - **Minimality / non-triviality control:** A memorization table exceeding the declared `nnz` budget is refused.
5. **Cumulative Atlas Logging (Amendment #5):** Every successful, partial, or failed reverse-design synthesis run is logged into `OMIA01` across all 7 interference dimensions (and failed attempts recorded as signed `REFUSAL_TUPLE` entries in `OMCR01`).

---

## 4. Relation to Cumulative Generation Promotion (`OMGN01`)

A verified Phase 3 reverse-designed circuit suite feeds `Omega 4` promotion under `spec/OMGN01.md`, demonstrating that new verified capabilities can be added to the Omega lineage with zero gradient steps and zero regression on `Omega 1..3`.
