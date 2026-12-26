---
name: omega-turing-swarm
description: "Run Turing gain (MDL held-out compression) scoring and matched Active vs Random Experiment Selection protocols in discovery, hypothesis-testing, or measurement-invention /swarm runs using pure seeded OM-2 turing_score.om."
---

# `omega-turing-swarm`: Turing Gain & Active Experiment Selection Protocol

**What this unlocks:** Instead of judging a discovered rule by how clever it looks on training examples, this protocol forces every rule to **pay rent for its own complexity on sealed unseen reality**: and proves head-to-head whether Omega's **Active Experiment Selector** actually discovers higher-Turing rules than a **Random Experiment Chooser** under the exact same query budget.

Grounded directly in M. Drake Stapleton's formal paper *"Computing Machinery and Understanding: From the Imitation Game to the Turing"* (v1.14, DOI `10.5281/zenodo.23437498`), `omega-mv/src/turing/ty_core_lib.om`, and `omega-mv/docs/turing/BRW_ACT_DEV0_PROFILE.md`.

---

## 1. Canonical Equations & Units (Definitions 1-6)

For baseline explanation $B$, candidate explanation $M$, sealed held-out observation sequence $D = (x_1, \dots, x_n)$, declared versioned shared background $G$, and measurement profile $P$:

- **Idealized predictive codelength (Lemma 1):**
  $$L(D \mid M, G) = -\sum_{t=1}^{n} \log_2 p_M(x_t \mid x_{<t}, G)$$
- **Two-part total description length (Definition 1):**
  $$DL(M, D \mid G) = L(M \mid G) + L(D \mid M, G)$$
- **Turing gain (Definition 2):**
  $$\mathcal{T}(M; B, D, G, P) = DL(B, D \mid G) - DL(M, D \mid G) = \bigl[L(B \mid G) + L(D \mid B, G)\bigr] - \bigl[L(M \mid G) + L(D \mid M, G)\bigr]$$
  *(When $L(B \mid G) = 0$ relative to $G$, this reduces to $L(D \mid B, G) - L(D \mid M, G) - L(M \mid G)$.)*
- **Unit (`1 T`):** `1 Turing = 1 bit` of net held-out explanatory compression relative to declared baseline $B$ under profile $P$, after paying the rule's own description cost $L(M \mid G)$. Negative Turings ($\mathcal{T} < 0$) are expected and informative for overfit, memorizing, or miscalibrated rules.
- **Headline rate (Specific Turing Gain):** Always report **$\mathcal{T} / n$** (Turings per sealed observation, with $n = |D|$) alongside raw $\mathcal{T}$ and $n$. Raw totals are comparable only at fixed $n$.
- **Reporting kinds ($\mathcal{T}_{\mathrm{ideal}}$ vs $\mathcal{T}_{\mathrm{real}}$):**
  - Label idealized log-loss scores strictly as **`T_ideal`** (never `T_real` without an actual lossless reference-coded bitstream passing H1 round-trip + bounded-deviation checks).
  - Never report **Turing yield** ($Y_{\mathrm{eval}} = \mathcal{T}/E_{\mathrm{eval}}$, $Y_{\mathrm{discovery}} = \mathcal{T}/E_{\mathrm{total}}$ in `T/J`) unless physical energy attribution passes conservation closure (Definition 5-6, H4).
- **Canonical integer fixed-point arithmetic (`ty_core_lib.om` / `turing_score.om`):**
  - `1 bit = 1,000,000 micro-bits (ub)` (exact 64-bit signed integer accumulation; zero floating-point drift across MacBook & Spark).
  - Probabilities quantized to **Q16** ($q / 65536$, every $q \ge 1$, row sum $= 65536$) with **Krichevsky-Trofimov (add-1/2)** smoothing fit *strictly on discovery/training counts*: preventing $-\log_2(0) = +\infty$ and guaranteeing cross-platform bit-exact parity.

---

## 2. Mandatory `/swarm` Discovery & Measurement Protocol

Every `/swarm` running hypothesis discovery, rule synthesis, measurement invention, or experiment selection MUST execute Steps A-E in strict order:

### Step A: Preregister Measurement Profile `P` BEFORE Discovery
Write and commit the profile before constructing or selecting any candidate rule:
1. **Baseline `B` & `baseline_sensitivity`:** Declare primary baseline $B$ (with explicit $L(B \mid G)$) plus 2-3 alternative baselines (e.g., uniform $p = 1/2$, empirical training-rate Bernoulli, and baseline-invariant predictor).
2. **Declared shared background `G`:** List every fixed library, compiler, primitive pool, corpus, or prior artifact available to the decoder. Anything undeclared invalidates the score (Section 5.7 anti-gaming rule).
3. **Rule description-length grammar `L(M | G)`:** Fix a computable prefix-free encoding (Assumption A1) charging exact bits for chosen primitives, combinators, parameters, and thresholds.
4. **Budgets & ordering:** Fix explicit op budget (counted inside the `.om` rule code, including preprocessing), oracle/checker query budget $B_q$, probability representation (Q16 KT add-1/2), and `sequence_ordering`.
5. **Sealed data commitment & blinding:** Record `SHA-256` of sealed held-out set $D$ (or of the deterministic generator/collection protocol if $D$ is generated post-freeze) BEFORE candidate construction. No candidate may query $D$ (`test_query_history = NONE`).

### Step B: Matched Active vs. Random Experiment Selection Arms (EXP-003)
Run two completely fair discovery arms with **identical** starting evidence, rule-search grammar, $L(M \mid G)$ coding, op budget, and checker query budget $B_q$:
- **Arm A: Omega Active Experiment Selector:** At each step $t = 1 \dots B_q$, choose the next intervention/experiment $e^*$ from the candidate menu maximizing expected information gain per unit cost:
  $$e^* = \arg\max_{e} \frac{I(Y_e; H)}{\mathrm{cost}(e)}, \qquad I(Y_e; H) = H(Y_e) - \sum_{h} P(h)\, H(Y_e \mid h)$$
  For deterministic binary candidate rules with uniform posterior over consistent hypotheses $H$, this simplifies to maximizing binary split entropy $H_2(k_{\mathrm{pos}} / |H|) / \mathrm{cost}(e)$ (splitting consistent rules closest to 50/50; compute exact micro-bits with `turing_score split <k_pos> <m_total> <cost>`). Keep experiment **information value** strictly separate from **authorization** (Section 5.6).
- **Arm B: Random Experiment Chooser:** Picks its $B_q$ experiments uniformly at random using a fixed, logged PRNG seed (replayable).

### Step C: Freeze BOTH Rules BEFORE Touching Sealed `D`
Before opening or generating sealed unseen outcomes $D$, freeze and save both `frozen_active_rule_v1` and `frozen_random_rule_v1`:
- Exact rule formula and audited pure-OM-2 implementation (`omega-inspector scan --strict --json`, `rc=0 CLEAN`).
- Explicit operation counter proving compliance with the fixed op budget (and zero hidden exact-oracle search inside the rule).
- Exact description length $L(M_{\mathrm{active}} \mid G)$ and $L(M_{\mathrm{random}} \mid G)$ in bits.
- Frozen Q16 KT-smoothed predictive probabilities fit strictly on discovery/training data.
- Recorded `selection_count` (number of candidates compared before freeze).

### Step D: Score ONCE in Turings on Sealed Outcomes `D`
Run the independent verifier + `turing_score.om` **exactly once** on the sealed unseen set $D$ (including larger / out-of-size instances when testing transfer):
- Report for Baseline, Random-Chooser Rule, and Omega Active-Selector Rule:
  - False positives, false negatives, and exact operation counts (including preprocessing).
  - Exact `L_B_bits`, `L_M_bits`, `L_D_given_B_ub`, `L_D_given_M_ub`, `T_ideal_ub`, formatted `T_ideal`, headline **`T_specific` (`T_ideal / n`)**, and `baseline_sensitivity` (`T_vs_uniform` + alternative baselines).
- If a rule is revised to `v2` after seeing sealed failures, freeze `v2` cleanly and evaluate ONLY on a **brand-new** sealed set $D_2$ (never reuse $D$).

### Step E: Negative Controls & Smallest Counterexamples (Zero Cheating)
Every measurement receipt MUST pass these mandatory controls (and keep failures on the record):
1. **Lemma 2 Memorizer Control:** A pure memorizer storing discovery outcomes ($L(M_{\mathrm{mem}} \mid G) > L(B \mid G)$) and defaulting to $B$ on unseen $D$ MUST yield $\mathcal{T}_{\mathrm{ideal}} \le L(B \mid G) - L(M_{\mathrm{mem}} \mid G) \le 0$.
2. **Shuffled-Label / Null-World Control:** Scoring the frozen rule on label-shuffled or pure-noise sealed outcomes MUST yield $\mathcal{T}_{\mathrm{ideal}} \le 0$ (complexity charge + overconfidence log-loss penalty).
3. **Invariance & Budget Audit:** Verify required symmetries (e.g., interior-vertex renaming invariance) and confirm op counts never exceed the declared budget.
4. **Preserve Smallest Counterexamples:** A broken rule with a shrunk, reproducible counterexample is a valid, high-value scientific result. Never hide failures or retune on sealed data.

---

## 3. Pure Seeded OM-2 Scorer CLI (`turing_score.om`)

Located alongside this skill at [`turing_score.om`](turing_score.om). 100% Pure Seeded OM-2 (standalone fixed-point integer arithmetic); verified `omega-inspector scan --strict --json` (`rc=0 CLEAN`, `max_regs=8`, 0 hazards) and bit-exact identical across Apple Silicon macOS and DGX Spark Linux AArch64. Those checks predate the 2026-12-12 stream parser rewrite (lines of any length, Codex on PR #24). On 2026-12-12 the rewritten file compiled with the pinned omc under qemu-aarch64 on x86_64 Linux and printed `SELF_TEST PASS 8/8` (`rc=0`); the inspector scan and the Apple Silicon and Spark runs have not been repeated for it, so rerun them before citing them for the current file.

### Compile & Audit
Run from the root of an omega-harness checkout. Set `OMC` to the pinned compiler (check its sha256 against `PIN`, as in [omega-encoding section 1a](../omega-encoding/SKILL.md#1a-compile-and-run-linux-aarch64-host-only)) and `OMEGA_INSPECTOR` to your `omega-inspector` binary. Machine-specific locations for both belong in ignored local configuration, not in this skill.

```sh
SRC=skills/omega-turing-swarm/turing_score.om
OUT="${TMPDIR:-/tmp}/turing_score"

# Static hazard audit (must exit 0 CLEAN)
"$OMEGA_INSPECTOR" scan "$SRC" --strict --json

# Linux AArch64 native ELF
"$OMC" < "$SRC" > "$OUT" && chmod +x "$OUT"

# Apple Silicon Mach-O (OMC is an omc that accepts `target a64macos`)
{ printf 'target a64macos\n'; cat "$SRC"; } | "$OMC" > "$OUT" \
  && chmod +x "$OUT" && codesign -s - -f "$OUT"
```

### Modes & Commands
| Mode | Invocation | Purpose |
|---|---|---|
| **`self-test`** | `turing_score self-test` | Runs 8 built-in checks (paper Sec 5.5 example, positive generalization, zero-gain identity, Lemma 2 memorizer control, shuffled-label null control, split-IG ordering, Q16 log2 calibration, stream lines past 255 bytes with over-long-number and cut-off-line refusals). Must print `SELF_TEST PASS 8/8` (`rc=0`). |
| **`score`** | `turing_score score <lb> <lm> <tr_b1> <tr_b0> <tr_tp> <tr_fp> <tr_fn> <tr_tn> <se_tp> <se_fp> <se_fn> <se_tn>` | Binary sealed-outcome Turing scorer with frozen Q16 KT add-1/2 probabilities from discovery/training counts (`tr_b1=0 tr_b0=0` selects uniform $p=1/2$ baseline) + automatic `T_vs_uniform` sensitivity. |
| **`bits`** | `turing_score bits <lb_bits> <ld_b_ub> <lm_bits> <ld_m_ub> <n_obs>` | General multi-class / quantized-continuous Turing scorer from precomputed integer micro-bit codelengths. |
| **`split`** | `turing_score split <k_pos> <m_total> <cost>` | Exact binary-split expected information gain $H_2(k/m)$ in micro-bits and efficiency $I(Y; H)/\mathrm{cost}$ for Active Experiment Selection. |
| **`stream`** | `turing_score stream <lb_bits> <lm_bits>` | Reads `<q_b> <q_m>` (each `1..65536`) per observation line on stdin (`#` comments ignored; lines of any length, parsed byte by byte) for arbitrary sequential/multi-class Q16 probability streams. |

---

## 4. Reporting Checklist (Audit Gate)

Before declaring any Turing or active-selection `/swarm` complete:
- [ ] Profile `P` preregistered (`baseline`, `shared_background G`, `candidate_encoding L(M|G)`, `seal_commitment`, `selection_count`, `test_query_history = NONE`).
- [ ] Matched `Active` vs `Random` arms ran with identical starting evidence, grammar, op budget, and query budget $B_q$, with both rules frozen before sealed evaluation.
- [ ] `turing_score self-test` passed `8/8` and sealed scores computed in exact integer micro-bits (`T_ideal` + specific `T_ideal/obs` + `baseline_sensitivity`).
- [ ] Lemma 2 memorizer control and shuffled-label null control both verified $\le 0$ Turings.
- [ ] Smallest counterexamples preserved; `omega-inspector scan --strict --json` CLEAN on all `.om` files; `omega-receipt-lint` passed on final report.
