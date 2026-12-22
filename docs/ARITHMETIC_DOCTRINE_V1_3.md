<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Four-Generation Program: Arithmetic Doctrine v1.3

Status: `FOUNDATIONAL_DESIGN_V1_3` (M0 Mathematical Falsification & Qualification)
Date: 2026-12-13
License: `Apache-2.0 WITH LLVM-exception` (see `LICENSE` and `NOTICE`)
Canonical Repository: `omega-mv` (frozen `seed/out/omc` C1/C2/C3 compatibility preserved byte-identically)

## What This Unlocks

A number records a result. A Witness records how a declared computation produced that result. A proof establishes which properties survive transformation. A capability preserves the meaning that future implementations must reproduce.

Doctrine v1.3 stress-tests every v1.2 mathematical claim against explicit counterexamples before any OM-3 compiler or OM-4 capability code is written. Every refutation became a cleaner, tighter invariant backed by Lean 4 proofs, Pure Seeded OM-2 executable checks, and independent Wolfram cross-checks, so downstream milestones M1 through M9 build on verified ground instead of hidden edge-case bugs.

**Foundational Law of Omega v1.3 (`DEFINITION`):**
> Every transformation must declare what it preserves, what it discards, what remains unresolved, and the evidence establishing those facts.

### Claim Classification Taxonomy (`DEFINITION`)

Every substantive claim in this document carries an explicit status tag:

| Tag | Meaning |
| :--- | :--- |
| `DEFINITION` | Normative specification, naming rule, or interface contract. |
| `PROVED_IDEAL_ALGEBRA` | Machine-checked theorem over exact mathematical objects (`Nat`, `Int`, ideal intervals, cochains). |
| `PROVED_BOUNDED_IMPLEMENTATION` | Machine-checked or exhaustively verified bound on a finite-width, rounded, or fixed-modulus implementation. |
| `MEASURED` | Empirically observed output from executed compiled code or oracle runs. |
| `CONJECTURE` | Open mathematical hypothesis not yet proved or refuted. |
| `PROPOSED_DOCTRINE` | Design rule proposed for upcoming milestones M1 through M9, not yet implemented in silicon or compiler code. |
| `REFUTED` | Prior v1.2 claim disproved by an explicit counterexample and superseded in v1.3. |
| `NOT_RUN` | Verification target intentionally deferred or not executed in M0 (for example, live GPU silicon runs). |

---

## 1. Four-Generation Omega Architecture (`DEFINITION`)

| Profile | Internal ID | Purpose | Fundamental Question | Classification & Status |
| :--- | :--- | :--- | :--- | :--- |
| **OM-1** | `omega.profile.1` | Computation | Can this be executed deterministically on silicon? | `DEFINITION` / `MEASURED` (`omega-mv` frozen C1/C2/C3) |
| **OM-2** | `omega.profile.2` | Proof | Can this be formally checked, authored, and independently replayed? | `DEFINITION` / `MEASURED` (`omega-mv` + `omega-evidentia`) |
| **OM-3** | `omega.profile.3` | Mathematics | What is the least-cost verified realization preserving required observations and Aegis safety? | `PROPOSED_DOCTRINE` (M1..M4 target) |
| **OM-4** | `omega.profile.4` | Intelligence | Can this capability be understood, composed, transferred, and reconstructed independently? | `PROPOSED_DOCTRINE` (M5..M9 target) |

**Naming Preservation (`DEFINITION`):** Lowercase `om4` (fourth bootstrap rung building `omc` in `seed/README.md`) and `OM4` (exact 4-bit signed integer sub-lattice research) remain untouched. Frozen OM-1 and OM-2 compatibility (`C1`, `C2`, `C3`) and pinned `seed/out/omc` (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`) are preserved byte-identically.

---

## 2. Four-Channel Witness Arithmetic (`PROVED_IDEAL_ALGEBRA`)

Doctrine v1.2 proposed extending three-channel Witness numbers $W = (P, N, R)$ (`DEFINITION`, historical baseline from Cortex `6ebfaf8` and Omega Loom `14843a9`) to four nonnegative integer channels (`DEFINITION`):
$$W = (P, N, R_{\text{alg}}, R_{\text{trunc}}) \in \mathbb{N}^4$$
separating **algebraic rejection** ($R_{\text{alg}}$, contributions excluded by the declared basis rule) from **analytic uncertainty** ($R_{\text{trunc}}$, unresolved truncation or rounding error mass).

### Projections (`DEFINITION`)
- $\mathrm{Net}(W) = P - N \in \mathbb{Z}$
- $\mathrm{Live}(W) = P + N \in \mathbb{N}$
- $\mathrm{ExactMass}(W) = E = P + N + R_{\text{alg}} \in \mathbb{N}$
- $\mathrm{Total}(W) = T = P + N + R_{\text{alg}} + R_{\text{trunc}} \in \mathbb{N}$
- $\mathrm{Tension}(W) = \min(P, N) \in \mathbb{N}$

### Operations & Conservation Laws (`PROVED_IDEAL_ALGEBRA`)
- **Addition:** Componentwise $W_1 \oplus W_2 = (P_1+P_2, N_1+N_2, R_{\text{alg},1}+R_{\text{alg},2}, R_{\text{trunc},1}+R_{\text{trunc},2})$, satisfying exact contribution accounting $T(W_1 \oplus W_2) = T(W_1) + T(W_2)$ (`PROVED_IDEAL_ALGEBRA`).
- **Orientation Multiplication ($\sigma \in \{+1, -1, 0\}$):**
  - $P' = P_1 P_2 + N_1 N_2$ ($\sigma=+1$), $P_1 N_2 + N_1 P_2$ ($\sigma=-1$), $0$ ($\sigma=0$)
  - $N' = P_1 N_2 + N_1 P_2$ ($\sigma=+1$), $P_1 P_2 + N_1 N_2$ ($\sigma=-1$), $0$ ($\sigma=0$)
  - $R'_{\text{alg}} = E_1 E_2 - |\sigma|(P_1+N_1)(P_2+N_2)$ (well-defined in $\mathbb{N}$ because $(P_i+N_i) \le E_i$)
  - $R'_{\text{trunc}} = E_1 R_{\text{trunc},2} + E_2 R_{\text{trunc},1} + R_{\text{trunc},1} R_{\text{trunc},2}$
  - Exact contribution accounting: $T(W_1 \star_\sigma W_2) = T(W_1) T(W_2)$ for all $\sigma \in \{+1, -1, 0\}$ (`PROVED_IDEAL_ALGEBRA`).
- **3-Channel Backward Compatibility (`PROVED_IDEAL_ALGEBRA`):** When $R_{\text{trunc},1} = R_{\text{trunc},2} = 0$, every formula satisfies $R'_{\text{trunc}} = 0$ and reduces identically to Cortex (`6ebfaf8`) and Loom (`14843a9`) three-channel Witness arithmetic.

### Certified Uncertainty Enclosure (`PROVED_IDEAL_ALGEBRA`)
For real or scaled integer quantities $s_1 x_1, s_2 x_2$ at declared rational scales $s_1, s_2 > 0$ with $D_i = P_i - N_i$ and $|s_i x_i - D_i| \le R_{\text{trunc},i}$, since $|D_i| \le P_i + N_i \le E_i$:
$$|s_1 s_2 x_1 x_2 - D_1 D_2| \le |D_1| R_{\text{trunc},2} + |D_2| R_{\text{trunc},1} + R_{\text{trunc},1} R_{\text{trunc},2} \le R'_{\text{trunc}}$$
This holds identically in magnitude for $\sigma = -1$ against $-D_1 D_2$ (`PROVED_IDEAL_ALGEBRA`). Term counts, interval widths, and physical units remain distinct types unless bridged by an explicit certified conversion (`PROPOSED_DOCTRINE`).

---

## 3. Causal vs Coordinate Separation (`PROPOSED_DOCTRINE`)

$$\mathrm{Cell} = (W_{\text{causal}}, \Gamma_{\text{gauge}}, H_{\text{morphism}})$$

Separates five distinct records (`PROPOSED_DOCTRINE`): (1) source contribution under the declared decomposition, (2) coordinate transformation $\Gamma_{\text{gauge}}$, (3) expanded path accounting, (4) causal evidence (executed interventions or structural proof), and (5) provenance $H_{\text{morphism}}$.

**Conservation Wording Revision (v1.2 -> v1.3, `REFUTED` v1.2 phrasing / `PROVED_IDEAL_ALGEBRA` v1.3 law):**
- **v1.2 claim (`REFUTED` as universal invariance):** Described Witness operations as "strictly conserved total action mass" across all liftings. Lifted Mobius/Zeta expansion multiplies represented path mass (for example, `(1, 0, 0) -> (365, 364, 0)`), so path-expanded mass is not invariant under representation lifting.
- **v1.3 correction (`PROVED_IDEAL_ALGEBRA`):** State **conservation of contribution accounting** ($T(X \oplus Y) = T(X)+T(Y)$ and $T(X \star_\sigma Y) = T(X)T(Y)$ under declared algebraic operations), while tracking representation liftings explicitly in $\Gamma_{\text{gauge}}$ and $H_{\text{morphism}}$.

---

## 4. M0 Mathematical Falsification Ledger (v1.2 Claims vs v1.3 Corrections)

Every v1.2 claim was attacked with explicit counterexamples and verified across four independent layers:
- **Lean 4.36.0 formal proofs (`PROVED_IDEAL_ALGEBRA` / `PROVED_BOUNDED_IMPLEMENTATION`):** `proofs/om3_om4/DoctrineV13M0.lean` (`25/25` theorems: `17` core/falsification + `8` broken-model negative controls; `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Quot.sound]`, `13/25` zero-axiom; `broken_model_controls` `neg_ctrl_a_broken_mul_loses_total`, `neg_ctrl_b_underreported_rtrunc_fails`, `neg_ctrl_c_v12_6bit_mask_conflates_sign`, `neg_ctrl_d_broken_assoc_claim_refuted`, `neg_ctrl_e_live_equals_perm_fails_signed`, `neg_ctrl_f_rns17_unbounded_62bit_wraps`, `neg_ctrl_g_broken_orientation_breaks_d2`, `neg_ctrl_h_aggregate_monotone_fails_individual_retention` all refuted; full captured `#print axioms` output in `docs/evidence/om3-m0/lean4_axioms.txt`).
- **Pure Seeded OM-2 executable suite (`MEASURED`):** `seed/ng/om3/m0_falsify.om` compiled with pinned `seed/out/omc` (`M0_FALSIFY_PASS checks=8/8 A=OK B=OK C=OK D=OK E=OK F=OK G=OK H=OK`, `omega-inspector scan --strict --json` verdict `CLEAN`, `max_regs=12`, `reg_over=0`, `call_cycles=0`, `decl_after_fn=0`, `unbounded_while=0`, `nested_new=0`; mutated negative control rejected with `M0_FALSIFY_FAIL code=41`).
- **Wolfram exact mathematical oracle (`MEASURED`):** Independent `WolframLanguageEvaluator` cross-check (`Wolfram 2026.12.07`, `8/8` checks A through H PASS, 0 warnings/errors) in `docs/evidence/om3-m0/wolfram_oracle.txt`.
- **Evidentia read-only replay (`MEASURED` fragment / `NOT_RUN` full M2 slab):** `11`-theorem M0 pure-Prop/Bool/Nat/linear-Int fragment replays natively (`DUAL_VERIFIED defs=1 thms=11 kernel_rc=0 lean_checked=1 used_axioms=NONE`); full 25-theorem `OMEV02` slab replay via `lean4export` is `NOT_RUN` and deferred to M2 (`docs/evidence/om3-m0/evidentia_replay.txt`).
- **GPU silicon execution (`NOT_RUN`):** M0 is a CPU-only mathematical falsification and proof gate (`verdict: NOT_RUN`, `CPU_ONLY`, `XID_DELTA=0`).

| ID | v1.2 Claim (Historical) | Falsification Counterexample & v1.3 Correction | Classification |
| :--- | :--- | :--- | :--- |
| **A** | 4-channel Witness arithmetic & accounting conservation | Verified exact nonnegative integrality, all 3 orientations ($\sigma \in \{+1, -1, 0\}$), $T(X \oplus Y) = T(X)+T(Y)$, $T(X \star_\sigma Y) = T(X)T(Y)$, and 3-channel compatibility at $R_{\text{trunc}}=0$. Broken-model negative control `neg_ctrl_a_broken_mul_loses_total` refuted. | `PROVED_IDEAL_ALGEBRA` |
| **B** | Certified uncertainty propagation under multiplication | Verified $|s_1 s_2 x_1 x_2 - D_1 D_2| \le R'_{\text{trunc}}$ for $\sigma=+1$ (and negated for $\sigma=-1$). Broken-model negative control `neg_ctrl_b_underreported_rtrunc_fails` refuted (`|35 - 15| = 20 > 0`). | `PROVED_IDEAL_ALGEBRA` |
| **C** | 6-bit `ObserverMask` completeness | **v1.2 `REFUTED`:** $A=(1,0,2,0)$ and $B=(1,0,0,2)$ have identical `NET=1, LIVE=1, TOTAL=3, TENSION=0`, yet at unit scale $A \in [1,1]$ (certified positive) while $B \in [-1,3]$ (sign uncertain). **v1.3 fix:** 8-bit `ObserverMask` (`0:NET, 1:LIVE, 2:TOTAL, 3:TENSION, 4:REJECTION, 5:UNCERTAINTY, 6:HISTORY, 7:BOUNDS`), non-bypassable arithmetic safety, backward observer propagation. Broken-model negative control `neg_ctrl_c_v12_6bit_mask_conflates_sign` refuted. | `REFUTED` (v1.2 6-bit) / `PROVED_IDEAL_ALGEBRA` (v1.3 8-bit) |
| **D** | Outward-rounded `WITNESS_INTERVAL` declares `ASSOC=1` | **v1.2 `REFUTED`:** Outward rounding to tenths on $a=b=0.5, c=2$: $(a \star b) \star c = [0.4, 0.6] \ne [0.5, 0.5] = a \star (b \star c)$, even though both enclose $0.5$. **v1.3 fix:** Separate mathematical associativity from representational endpoint associativity (`ASSOC=0` for outward-rounded endpoints). Broken-model negative control `neg_ctrl_d_broken_assoc_claim_refuted` refuted. | `REFUTED` (v1.2 `ASSOC=1`) / `PROVED_BOUNDED_IMPLEMENTATION` (v1.3) |
| **E** | Determinant/permanent identity `Live(W) = perm(A)` | **v1.2 `REFUTED` (for signed matrices):** For $A = \begin{pmatrix}1 & 1 \\ 1 & -1\end{pmatrix}$, $\det(A) = -2$, $\mathrm{perm}(A) = 0$, $\mathrm{perm}(|A|) = 2 = \mathrm{Live}(W)$. **v1.3 fix:** $\mathrm{Live}(W) = \mathrm{perm}(|A|)$ in general (`perm(A)` holds only for nonnegative matrices). Broken-model negative control `neg_ctrl_e_live_equals_perm_fails_signed` refuted. | `REFUTED` (v1.2 signed) / `PROVED_IDEAL_ALGEBRA` (v1.3) |
| **F** | Fixed 17-prime RNS bank universal exactness | **v1.2 `REFUTED` (unbounded 64-bit product):** `M_17 = 7,733,871,238,033,694,865,888,826,928,552,006,131` satisfies $2^{122} < M_{17} < 2^{123}$ ($\log_2 M_{17} \approx 122.54$), whereas $2^{62} \times 2^{62} = 2^{124} > M_{17}$ wraps modulo $M_{17}$ (`5,799,905,456,491,264,234,683,259,107,381,500,954`). **v1.3 fix:** Pre-operation magnitude certification + multi-limb exact fallback + deterministic refusal on resource exhaustion. Broken-model negative control `neg_ctrl_f_rns17_unbounded_62bit_wraps` refuted. | `REFUTED` (v1.2 unbounded) / `PROVED_BOUNDED_IMPLEMENTATION` (v1.3) |
| **G** | Discrete exterior calculus boundary law | **Tightened v1.3 (`REFUTED` v1.2 conflation of $d^2=0$ with zero boundary flux):** $d^2 = 0$ holds identically on simplicial complexes even with boundary; nonzero boundary flux arises via discrete Stokes $\langle d\omega, C\rangle = \langle \omega, \partial C\rangle$ (witnessed by $\omega=(5,-2,11)$ giving flux $14 \ne 0$). Ordinary $d$ is distinct from gauge-covariant $D$ and continuum convergence. Broken-model negative control `neg_ctrl_g_broken_orientation_breaks_d2` refuted. | `PROVED_IDEAL_ALGEBRA` |
| **H** | Family-level aggregate score guarantees capability retention | **v1.2 `REFUTED`:** Parent `(PASS, FAIL)` vs Candidate `(FAIL, PASS)` both score `1/2`, hiding regression on task A. **v1.3 fix:** Separate aggregate advancement, strict individual retention ($\forall x \in D_{\text{protected}}, \mathrm{Pass}_{\text{parent}}(x) \implies \mathrm{Pass}_{\text{candidate}}(x)$), behavioral preservation, and independent reconstruction. Broken-model negative control `neg_ctrl_h_aggregate_monotone_fails_individual_retention` refuted. | `REFUTED` (v1.2 aggregate-only) / `PROVED_IDEAL_ALGEBRA` (v1.3) |

---

## 5. Interface & Refusal Code Compatibility (`DEFINITION`)

| Interface | Existing Code | Meaning | v1.3 Unified Adapter |
| :--- | :--- | :--- | :--- |
| Cortex (`6ebfaf8`) | Exit `75` | Packed Witness width overflow | `ADAPTER_CORTEX_V1` maps `ERR_WITNESS_OVERFLOW -> 75` |
| Cortex (`6ebfaf8`) | Exit `76` | Observer mismatch / forbidden projection | `ADAPTER_CORTEX_V1` maps `ERR_OBSERVER_MISMATCH -> 76` |
| Omega Loom (`14843a9`) | Exit `66` | Packed Witness width overflow | `ADAPTER_LOOM_V1` maps `ERR_WITNESS_OVERFLOW -> 66` |
| OM-3 Native | Exit `75` / `76` / `77` | Overflow (`75`), Observer mismatch (`76`), RNS/resource bound (`77`) | Canonical native codes with versioned shims (`PROPOSED_DOCTRINE`) |

---

## 6. Preamble Scope Narrowing & Open Conjectures (`PROPOSED_DOCTRINE` / `CONJECTURE`)

- **Preamble Scope Narrowing (`REFUTED` v1.2 overclaim / `PROPOSED_DOCTRINE` v1.3 scope):** Universal v1.2 claims that every failure in science and AI stems from the five erasures are narrowed to: *the five erasures are concrete, experimentally demonstrated failure modes in numerical computing, algebraic rewriting, and neural interpretability that OM-3 and OM-4 address directly.*
- **Downstream Replay & Compilation Conjectures (`CONJECTURE` / `NOT_RUN` in M0):** Native `omega-evidentia` replay of full OM-3/OM-4 proof obligations (M2 target), full OM-3 IR lowering and multi-limb exact RNS fallback on silicon (M1..M4 target), and OM-4 independent capability reconstruction under strict individual retention (M5..M9 target) remain unexecuted in M0 and are gated by their respective milestone contracts.
