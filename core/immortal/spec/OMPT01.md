# OMPT01: Pure Seeded Omega Native Pattern Memory & Guardrail Capsule Specification

**What this unlocks:** Scientific findings trapped in human prose documents get forgotten by compilers and repeated by later milestones. `OMPT01` compiles every verified cross-experiment discovery, negative control, pre-registered prediction, 9-Class Computational Necessity classification, 9-Level Measurement Ladder rank, and machine-actionable compiler guardrail into two synchronized Pure Seeded Omega representations: a compact `< 6 KiB` little-endian binary capsule (`.ompt01`) protected by FIPS 180-4 SHA-256, and a self-verifying, zero-dependency Pure-OM-2 native data module (`om/patterns_data.om`) with O(1) word-indexed queries. Downstream compilers, verifiers, and `astra-cortex-mcp` query active guardrails (`gr5..gr27`), necessity classes (`1..9`), and measurement levels (`1..9`) directly in native machine code with zero text parsing and zero heap allocation.

---

## 1. Design Principles

1. **Zero Heap, Zero Pointers, 64-Bit Aligned:** Every header, pattern record, causal edge, and trailing digest is an exact multiple of 8 bytes (`u64` words) stored in little-endian byte order for direct O(1) indexing in Pure Seeded Omega (`OM-2`).
2. **Mechanical Provenance Binding:** Every `OMPT01` capsule binds cryptographically to the source `OMIA01` interference atlas digest (`atlas_sha256_lo`, `atlas_sha256_hi`), per-pattern evidence SHA-256 prefixes, and a trailing 32-byte FIPS 180-4 SHA-256 seal over `[0 .. payload_bytes)`. Any 1-bit flip or truncation fails closed (`rc=65`).
3. **Executable Compiler Guardrails:** Each pattern record carries an explicit `(guardrail_code, guardrail_param)` pair so downstream pipelines read hard architectural constraints directly from `ompt_guardrail_param(pat_id)` rather than scraping Markdown notes.
4. **Falsifiable Prediction Lifecycle:** Every pattern starts with `obs_metric_milli = -9223372036854775808` (`I64_MIN` sentinel) and `pred_verdict = 0` (`PRE_REGISTERED`). After a subsequent milestone (such as Milestone 0C Step 6, Phase 1, or Phase 2) produces observed results, `pattern_miner grade-ompt` updates `obs_metric_milli`, sets `pred_verdict` (`CONFIRMED`, `PARTIAL`, or `REFUTED`), updates `milestone_ver`, and re-seals the SHA-256 digest.
5. **Self-Verifying Native `.om` Export:** `pattern_miner export-om` translates any verified `.ompt01` file into a standalone Pure-OM-2 unit (`om/patterns_data.om`) embedding the exact packed `u64` words, O(1) lookup functions, and an embedded Pure-OM-2 FIPS 180-4 SHA-256 self-check (`ompt_self_verify`) that passes `omega-inspector scan --strict` (`CLEAN`, `0` hazards).

---

## 2. Binary Wire Layout (Little-Endian, 64-Bit Aligned)

Total file byte length:

```text
payload_bytes = 64 + 128 * n_patterns + 32 * n_edges
total_bytes   = payload_bytes + 32
```

### 2.1 Header (64 bytes = 8 x `u64`, offset `0..63`)

| Word | Byte Off | Size | Type | Field | Description |
|---:|---:|---:|---|---|---|
| 0 | 0 | 8 | bytes / `u64` | `magic` | ASCII `"OMPT01\0\0"` (`0x0000313054504d4f` LE) |
| 1 | 8 | 4 | `u32` | `version` | Format version (`1`) |
| 1 | 12 | 4 | `u32` | `flags` | Bit 0: `HAS_CAUSAL_EDGES`; Bit 1: `HAS_NEG_CONTROLS`; Bit 2: `HAS_PRE_REG_PREDS`; Bit 3: `BOUND_TO_OMIA01` |
| 2 | 16 | 4 | `u32` | `n_patterns` | Number of 128-byte pattern records (`1..64`) |
| 2 | 20 | 4 | `u32` | `n_edges` | Number of 32-byte causal pattern edges (`0..256`) |
| 3 | 24 | 8 | `u64` | `milestone_mask` | Covered milestones bitmask: `0x01=0A`, `0x02=0B`, `0x04=0C_DEV`, `0x08=0C_STEP6`, `0x10=P1`, `0x20=P2`, `0x40=P3`, `0x80=P4`, `0x100=P5`, `0x200=DORMANT` |
| 4 | 32 | 8 | `u64` | `atlas_sha256_lo` | Bytes `0..7` of bound `OMIA01` atlas SHA-256 (LE) |
| 5 | 40 | 8 | `u64` | `atlas_sha256_hi` | Bytes `8..15` of bound `OMIA01` atlas SHA-256 (LE) |
| 6 | 48 | 8 | `u64` | `payload_bytes` | Exact byte count covered by trailing SHA-256 (`64 + 128*n_patterns + 32*n_edges`) |
| 7 | 56 | 8 | `u64` | `reserved_hdr` | Reserved (`0`; non-zero rejected fail-closed) |

### 2.2 Packed Pattern Record (128 bytes = 16 x `u64`, offset `64 + i * 128`)

| Rel Word | Rel Off | Size | Type | Field | Description |
|---:|---:|---:|---|---|---|
| 0 | 0 | 4 | `u32` | `pat_id` | Strictly monotonic 1-based Pattern ID (`1` = `PAT-001`, ...) |
| 0 | 4 | 2 | `u16` | `family_code` | Pattern family (`1..9`, Section 3.1) |
| 0 | 6 | 2 | `u16` | `status_flags` | Bits `0..3`: status (`0=NOT_DETECTED, 1=OPERATOR_FIRST, 2=MEANING_FIRST, 3=DETECTED, 4=PARTIAL_DETECTED`); bit `4`: `HAS_GUARDRAIL`; bit `5`: `NEG_CTRL_OK`; bit `6`: `NOVEL_DISCOVERY`; bit `7`: `HAS_NECESSITY_CLASS`; bits `8..11`: `necessity_class` (`0=UNSPECIFIED`, `1..9` Section 3.3); bits `12..15`: `meas_level` (`0=UNSPECIFIED`, `1..9` Section 3.4) |
| 1 | 8 | 2 | `u16` | `milestone_disc` | Milestone bitmask where pattern was first discovered |
| 1 | 10 | 2 | `u16` | `milestone_ver` | Milestone bitmask where pattern was verified or graded |
| 1 | 12 | 2 | `u16` | `neg_ctrl_pass` | Count of passing negative controls for this pattern |
| 1 | 14 | 2 | `u16` | `neg_ctrl_tot` | Total negative controls defined for this pattern |
| 2 | 16 | 8 | `i64` | `effect_milli` | Primary measured effect size (milli-units or scaled count) |
| 3 | 24 | 8 | `i64` | `ctrl_milli` | Matched baseline or negative-control measurement |
| 4 | 32 | 8 | `i64` | `aux_a_milli` | Auxiliary metric A (pattern-specific) |
| 5 | 40 | 8 | `i64` | `aux_b_milli` | Auxiliary metric B (pattern-specific) |
| 6 | 48 | 8 | `i64` | `aux_c_milli` | Auxiliary metric C (pattern-specific) |
| 7 | 56 | 4 | `u32` | `guardrail_code` | Machine-actionable compiler constraint ID (Section 3.2) |
| 7 | 60 | 4 | `u32` | `guardrail_param` | Numeric compiler constraint parameter (e.g., `1024` bytes prefix floor) |
| 8 | 64 | 8 | `i64` | `pred_metric_milli` | Pre-registered falsifiable threshold value |
| 9 | 72 | 8 | `i64` | `obs_metric_milli` | Observed post-milestone value (`I64_MIN` = `-9223372036854775808` when `PRE_REGISTERED`) |
| 10 | 80 | 2 | `u16` | `pred_verdict` | `0=PRE_REGISTERED`, `1=CONFIRMED`, `2=PARTIAL`, `3=REFUTED` |
| 10 | 82 | 2 | `u16` | `pred_op` | Comparator: `1=GE`, `2=LE`, `3=EQ`, `4=GT`, `5=LT` |
| 10 | 84 | 4 | `u32` | `confidence_milli` | Pattern evidence confidence (`0..1000`) |
| 11 | 88 | 8 | `u64` | `evidence_sha256_lo` | Bytes `0..7` of primary evidence file SHA-256 (LE) |
| 12 | 96 | 8 | `u64` | `evidence_sha256_hi` | Bytes `8..15` of primary evidence file SHA-256 (LE) |
| 13 | 104 | 8 | `u64` | `semantic_id_64` | Low 64 bits of canonical `OMUM01` / pattern semantic SHA-256 |
| 14 | 112 | 8 | `u64` | `tag_lo` | Bytes `0..7` of 16-byte zero-padded ASCII tag (LE) |
| 15 | 120 | 8 | `u64` | `tag_hi` | Bytes `8..15` of 16-byte zero-padded ASCII tag (LE) |

### 2.3 Causal Pattern Edge (32 bytes = 4 x `u64`, offset `64 + 128 * n_patterns + j * 32`)

| Rel Word | Rel Off | Size | Type | Field | Description |
|---:|---:|---:|---|---|---|
| 0 | 0 | 4 | `u32` | `src_pat_id` | Source `pat_id` (must exist in `1..n_patterns`) |
| 0 | 4 | 4 | `u32` | `dst_pat_id` | Destination `pat_id` (must exist in `1..n_patterns`) |
| 1 | 8 | 4 | `u32` | `edge_kind` | `1=CAUSES`, `2=MITIGATED_BY`, `3=PREDICTS`, `4=CONSTRAINS_PHASE` |
| 1 | 12 | 4 | `i32` | `weight_milli` | Signed causal strength or constraint weight |
| 2 | 16 | 8 | `u64` | `evidence_hash64` | Low 64 bits of edge evidence digest |
| 3 | 24 | 8 | `u64` | `reserved` | Reserved (`0`) |

### 2.4 Trailing Cryptographic Seal (32 bytes, offset `payload_bytes .. payload_bytes + 31`)

Exact FIPS 180-4 SHA-256 digest computed over all bytes `[0 .. payload_bytes)`. Any single-bit mutation anywhere in the header, pattern records, causal edges, or digest itself fails `verify-ompt`, `export-om`, `grade-ompt`, and `ompt_self_verify` fail-closed (`rc=65`).

---

## 3. Code Registries

### 3.1 Pattern Family Codes (`family_code`)

| Code | Name | Scope |
|---:|---|---|
| 1 | `SEMANTIC_OP` | Meaning vs outermost-operator vs variable-swap probes (`PAT-001`) |
| 2 | `REDUNDANCY_COMPRESS` | Distributed ablation redundancy vs 1-neuron compression (`PAT-002`) |
| 3 | `SHARED_SPINE` | Bidirectional shared-spine collateral and zero-probe reinforcement (`PAT-003`) |
| 4 | `COMPOSITION_ATLAS` | Non-additive composition explosion vs `OMIA01` zero-leakage orthogonalization (`PAT-004`) |
| 5 | `TRANSFER_HORIZON` | Upstream bottleneck saturation and prefix-horizon truncation ceilings (`PAT-005`) |
| 6 | `CONTRAST_MASKING_AST` | Aggregate total-score masking of operator collapse (`PAT-006`) and syntactic AST-distance dominance (`PAT-007`) |
| 7 | `ABLATION_TRAJECTORY` | Superadditive dual-ablation cliff (`PAT-008`), checkpoint trajectories (`PAT-009`), and norm amplification (`PAT-014`) |
| 8 | `GEOM_CIRCUIT_SYNTH` | Two-layer Euclidean tensor geometry / combinatorial schedule bounds (`PAT-020`) and zero-pretraining canonical circuits (`PAT-021`) |
| 9 | `DORMANT_NECESSITY` | TIES baseline-mismatch silent pruning (`PAT-022`) and `CLASS_2_DORMANT` internal feature rank-1 recovery (`PAT-023`) |

### 3.2 Machine-Actionable Compiler Guardrail Registry (`guardrail_code`, `guardrail_param`)

| Code | Guardrail Name | Default `guardrail_param` | Actionable Compiler / Harness Constraint |
|---:|---|---:|---|
| 0 | `NONE` | `0` | Informational pattern only |
| 1 | `GR_REQUIRE_3ARM_AND_SWAP_EXCLUSION` | `3` | Mandate 3-arm factorial + swapped `(b,a)` Arm 3c exclusion cues before claiming semantic invariance |
| 2 | `GR_MIN_CONTRAST_ABLATE_NEURONS` | `68` | Minimum contrast-selected neurons to clear `>98%` redundancy wall; rebuild budget `1` silent neuron per single mechanism |
| 3 | `GR_SCAN_SHARED_SPINE_PROBES` | `2` | Audit sibling families sharing output tokens for both collateral drops and zero-probe positive reinforcement |
| 4 | `GR_MANDATE_OMIA01_ZERO_LEAK_ORTHOG` | `1` | Block `mode=0` naive composition; require `OMIA01` disjoint silent neurons + mutual ReLU cross-exclusion |
| 5 | `GR_MIN_PREFIX_HORIZON_BYTES` | `1024` | Phase 1+ multi-line synthesis requires `>= 1024 B` probe prefix buffer (`OMUM01` v2, fail-closed on truncation) |
| 6 | `GR_REQUIRE_PER_ARM_CONTRAST_GATE` | `1` | Reject any aggregate total score lacking per-arm near-neighbor contrast retention gates (`Arm3_xor` parity required) |
| 7 | `REQUIRE_SEALED_RETENTION_GATE` | `1` | Reject any `OMGN01` zero-regression promotion based only on open-dev retention; require independent sealed Panel A retention (`PAT-013`) |
| 8 | `GR_BUDGET_DUAL_ABLATION_CLIFF` | `171` | Gate cumulative multi-mechanism ablations against superadditive margin-cliff collateral |
| 9 | `GR_NO_SCALE_ONLY_MEANING_ASSUMPTION` | `553` | Reject claims that lower phrasing variance from scaling implies operator-independent meaning |
| 10 | `GR_REQUIRE_DISTRIBUTIVITY_EQUIV_GATE` | `2` | Equalize AST complexity or include distributed forms in probes before certifying semantic identity (`PAT-007`) |
| 11 | `GR_STAGE_LINEAR_NEURON_BUDGET` | `14` | Budget `~1` silent orthogonalized neuron per missing syntactic/semantic decision stage (`PAT-010`) |
| 12 | `GR_GUARD_SEPARATOR_AND_ASSIGN_SPINES` | `82` | Include explicit `\n` separator and shared assignment (`s =`) exclusion cues in multi-stage composition (`PAT-011`) |
| 13 | `GR_ISOLATE_INDEPENDENT_THREE_WALLS` | `3` | Separate Branch `1B` independent diagnostics across distinct-index, permutation witness, and attractor walls (`PAT-012`) |
| 14 | `GR_CAP_ORTHOG_WIN_NORM` | `15000` | Flag/split orthogonalized stage neurons exceeding `15.0` L2 input norm (`15000` milli) to prevent off-manifold sealed retention drift (`PAT-014`) |
| 15 | `GR_REQUIRE_GUIDED_CRYSTAL_GATE` | `15` | Audit both unguided (`raw_omega`) and guided (`guided_omega`) prompt regimes across all layers before interpreting cross-architecture residual geometry (`PAT-015`) |
| 16 | `GR_MOE_PROTECT_SHARED_EXPERT` | `256` | Never cancel MoE Shared Expert (`E256`) inhibitory counterweight during routed-expert ablation; target upstream residual projection `(I - u u^T)_+` instead (`PAT-016`) |
| 17 | `GR_REQUIRE_ROSETTA_CTRL_RATIO_X` | `21` | Mandate `>= 10` G2 random + `>= 10` G3 shuffled + corrupt controls per direction, `>= 10x` causal lift ratio (`21.9x..79.1x` observed sealed), `0.000` collateral, and `||w_in||_2 <= gr14` (`PAT-017`) |
| 18 | `GR_REQUIRE_MULTIPHRASE_RANK_GE` | `2` | Require multi-phrasing subspace calibration (rank `>= 2` read-in) before claiming reverse small-model top-1 Rosetta transfer across unseen phrasings (`PAT-018`) |
| 19 | `GR_REQUIRE_SWAP_VAR_MARGIN_GUARD` | `495` | Enforce explicit swapped `(b,a)` variable-order exclusion/margin checks (`swap_shift_milli` exceeds `phrase_shift_milli` across dense and MoE models, `PAT-019`) |
| 20 | `GR_ENFORCE_GEOM_HULL_AND_LMIN_BOUNDS` | `43` | Use Layer A Euclidean convex-hull perimeter (`4.3%` mean match to Phase 1 silicon) and Layer B elementary schedule bounds (`W_shared`, `L_min`) as pre-synthesis cost gates (`PAT-020`) |
| 21 | `GR_REQUIRE_CANONICAL_SEMANTIC_GATE` | `1000` | Require algebraic canonicalization (`Arm1 == Arm2 == swap`, `1000m` cos, `0m` swap drop) + frozen `om_kernel` `SOUNDNESS_CERT` on zero-pretraining circuits (`PAT-021`) |
| 22 | `GR_TIES_MATCH_INIT_BASIN_AND_DCE` | `22` | Match TIES merge baseline `W_0` to training init basin (`growpro`, preventing `tau=0.022090` 8.5x silent output pruning) and apply `residual-dce` to identity layers (`L_min 49->46`, `PAT-022`) |
| 23 | `GR_AUDIT_DORMANT_BEFORE_PRUNE` | `700` | Audit internal pre-projection rank and linear separability before discarding `F_B == 0` layers; distinguish `CLASS_1_IDENTITY` from salvageable `CLASS_2_DORMANT` substrates (`PAT-023`) |
| 24 | `GR_PAIR_NORM_CAP_WITH_CLASS_EXCL` | `14719` | Pair `||w_in||_2 <= 15.0` norm-capping (`PAT-014`) with open-dev scalar/class signature exclusions AND forbid raw unablated multi-mechanism stacking without sealed Panel A verification (`PAT-024`) |
| 25 | `GR_RANK2_PLUS_INDENT_EXCLUSION` | `2` | Pair rank `>= 2` cooperative multi-phrasing Rosetta read-in (`gr18=2`) with unindented-prefix `Arm3` exclusion cues to prevent formatting-variant bleed (`PAT-025`) |
| 26 | `GR_REQUIRE_BWRAP_ZERO_CKPT_AND_AMEND6` | `1` | Enforce Amendment #6 non-destructive zero-checkpoint `bwrap --unshare-all --unshare-net` isolation (`ENOENT` on archival checkpoints, `delete_checkpoints=0`) on `Omega 6` synthesis (`PAT-026`) |
| 27 | `GR_REQUIRE_CROSS_ISA_RTL_PARITY` | `27` | Require bit-exact native vs open RISC-V `RV64IM` Verilog RTL output-digest parity across all positive and negative-control `.omb` proofs (`0` illegal traps, broken-RTL NC caught, `PAT-027`) |

### 3.3 9-Class Computational Necessity Lattice (`necessity_class`, `status_flags` bits `8..11`)

Matches `om/p_dormant_probe.om` (`TAXONOMY_VERDICT class_id=1..9`) bit-for-bit, queryable in O(1) via `ompt_necessity_class(pat_id)`:

| Class ID | Class Name | Output Effect (`F_B`) | Mechanistic Role |
|---:|---|---|---|
| 0 | `UNSPECIFIED` | N/A | Legacy Wave 1/2 untagged capsule compatibility |
| 1 | `CLASS_1_IDENTITY` | `F_B == 0` | Internal features dead or uninformative (`eff_rank < 4` or zero separability); pure `residual-dce` candidate |
| 2 | `CLASS_2_DORMANT` | `F_B == 0` | Internal features alive, high-rank, and linearly discriminative, disconnected by `W_O=0, W_D=0` (`merged_rh_ns_orth.sp`, `PAT-022`, `PAT-023`) |
| 3 | `CLASS_3_SHADOW_REDUNDANT` | `F_B != 0` | Active output replaceable by backup paths with zero held-out loss (`PAT-002`, `PAT-008`) |
| 4 | `CLASS_4_NECESSARY_SPECIALIST` | `F_B != 0` | Active output strictly required for target capability (`PAT-001`, `PAT-005`, `PAT-007`, `PAT-009`, `PAT-010`, `PAT-012`, `PAT-015`, `PAT-017`, `PAT-018`, `PAT-019`) |
| 5 | `CLASS_5_SHARED_BACKBONE` | `F_B != 0` | Active shared spine causing bidirectional collateral on ablation (`PAT-003`, `PAT-011`) |
| 6 | `CLASS_6_INHIBITORY_REGULATOR` | `F_B != 0` | Active dampening counterweight preventing overshoot (`PAT-016` MoE Shared Expert `E256`) |
| 7 | `CLASS_7_CONTEXT_GATED` | `F_B ~ 0` on retention | Sparse context-selective activation on trigger domains (`PAT-013`, `PAT-014`, wired rank-1 `W_D = v e_481^T`) |
| 8 | `CLASS_8_INTERFERING` | `F_B != 0` | Active output degrading held-out accuracy or retention (`PAT-004`, `PAT-006`) |
| 9 | `CLASS_9_SYNTHETIC_MINIMAL` | `F_B != 0` (exact) | Constructive zero-pretraining minimal circuit or reversible rank-1 `OMRD01` delta (`PAT-020`, `PAT-021`, `PAT-026`, `PAT-027`) |

### 3.4 9-Level Measurement Ladder (`meas_level`, `status_flags` bits `12..15`)

Ordered monotonically from weakest aggregate observation (`L1`) to strongest cross-ISA formal silicon proof (`L9`), queryable in O(1) via `ompt_meas_level(pat_id)`:

| Level | Code | Verification Strength | Representative Patterns |
|---:|---|---|---|
| 1 | `L1_SCALAR_HEADLINE` | Aggregate pass count only (vulnerable to `PAT-006` masking) | Baseline warning floor |
| 2 | `L2_PER_ARM_OPEN_DEV` | Per-arm contrast on open dev (misses `PAT-013`/`PAT-018` blindspots) | Pre-gate screening |
| 3 | `L3_INTERNAL_ACTIVATION_GEOM` | Layerwise cosine geometry, spectral rank, and swap/phrase shifts | `PAT-001`, `PAT-007`, `PAT-009`, `PAT-015`, `PAT-019` |
| 4 | `L4_CAUSAL_ABLATION_AND_REBUILD` | Surgical ablation + weight-free rebuild + matched negative controls | `PAT-002`, `PAT-003`, `PAT-005`, `PAT-008`, `PAT-016` |
| 5 | `L5_WALK_FORWARD_ATLAS` | Strictly chronological walk-forward `OMIA01` calibration (zero leakage) | `PAT-004`, `PAT-011` |
| 6 | `L6_BLIND_SEALED_CUSTODY` | Independent `@verifier` blind sealed panel with matched controls | `PAT-006`, `PAT-010`, `PAT-012`, `PAT-013`, `PAT-014`, `PAT-017`, `PAT-018`, `PAT-024`, `PAT-025` |
| 7 | `L7_REVERSIBLE_EXHAUSTIVE_ROLLBACK` | Exhaustive vocab/token bit-exact identity + `0` nonfinite + bit-exact rollback | `PAT-022`, `PAT-023` |
| 8 | `L8_FORMAL_LEAN_AND_KERNEL_CERT` | Lean 4.36.0 (`0 sorry`, `0 native_decide`, `axioms: [propext, Classical.choice, Quot.sound]`, `29` broken-model negative controls) + frozen `om_kernel` `SOUNDNESS_CERT` | `PAT-020`, `PAT-021` |
| 9 | `L9_CROSS_ISA_SANDBOX_AND_RTL_REPLAY` | Zero-checkpoint `bwrap` reconstruction + bit-exact open RISC-V `RV64IM` RTL parity | `PAT-026`, `PAT-027` |

---

## 4. Self-Verifying Native `.om` Module Contract (`om/patterns_data.om`)

`build/pattern_miner export-om <in.ompt01> <out.om>` emits a zero-dependency Pure Seeded OM-2 unit compiling cleanly under pinned `omc` (`6ac2b1e7...`) and passing `omega-inspector scan --strict` (`CLEAN`, `rc=0`) with the following public interface:

| Symbol | Signature | Behavior |
|---|---|---|
| `ompt_init` | `fn ompt_init to void` | Populates static `global ompt_words ulong N` with the exact little-endian `u64` words of the `.ompt01` capsule |
| `ompt_count` | `fn ompt_count to ulong` | O(1) count of packed pattern records (`n_patterns`) |
| `ompt_edge_count` | `fn ompt_edge_count to ulong` | O(1) count of packed causal edges (`n_edges`) |
| `ompt_word` | `fn ompt_word idx ulong to ulong` | O(1) word lookup across the full `OMPT01` image (`0` if out of range) |
| `ompt_guardrail_code` | `fn ompt_guardrail_code pat_id ulong to ulong` | O(1) bounded lookup of `guardrail_code` for `pat_id` |
| `ompt_guardrail_param` | `fn ompt_guardrail_param pat_id ulong to ulong` | O(1) bounded lookup of `guardrail_param` for `pat_id` (e.g., `ompt_guardrail_param 5 == 1024`) |
| `ompt_param_for_guardrail` | `fn ompt_param_for_guardrail gr_code ulong to ulong` | O(1) bounded lookup of `guardrail_param` by `guardrail_code` (e.g., `gr5 == 1024`, `gr6 == 1`, `gr7 == 1`, `gr22 == 22`) |
| `ompt_necessity_class` | `fn ompt_necessity_class pat_id ulong to ulong` | O(1) bounded lookup of 9-Class Computational Necessity Lattice ID (`1..9`, `0` if unspecified; e.g. `ompt_necessity_class 22 == 2` `CLASS_2_DORMANT`) |
| `ompt_meas_level` | `fn ompt_meas_level pat_id ulong to ulong` | O(1) bounded lookup of 9-Level Measurement Ladder rank (`1..9`, `0` if unspecified; e.g. `ompt_meas_level 27 == 9` `L9_CROSS_ISA_SANDBOX_AND_RTL_REPLAY`) |
| `ompt_self_verify` | `fn ompt_self_verify to int` | Recomputes FIPS 180-4 SHA-256 over all embedded payload bytes and verifies magic, version, bounds, and trailing 32-byte digest (`0` = PASS, non-zero = fail-closed) |

---

## 5. CLI Operations (`build/pattern_miner`)

| Subcommand | Arguments | Exit Codes |
|---|---|---|
| `mine-0c` | `<meaning_dir> <atlas_tsv> <out_tsv> [step6_tsv]` | `0` OK; `65` malformed/truncated TSV; `70` I/O failure |
| `mine-p1` | `<meaning_dir> <p1_atlas> <p1_stages> <p1_prims> <step6_tsv> <p1_sealed_tsv> <out_tsv>` | `0` OK (mines combined Wave 1 + Phase 1 `PAT-001..PAT-014`); `65` malformed input; `70` I/O failure |
| `mine-p2` | `<meaning_dir> <p1_atlas> <p1_stages> <p1_prims> <step6_tsv> <p1_sealed_tsv> <qwen_mvo> <p2_rosetta> <qwen_experts> <p2_atlas> <p2_sealed_tsv> <out_tsv>` | `0` OK (mines combined Wave 1 + Phase 1 + Phase 2 `PAT-001..PAT-019`); `65` malformed input; `70` I/O failure |
| `mine-p3d` | `<mvo_dir> <p1_dir> <p2_dir> <p3_dir> <dm_dir> <ev_dir> <out_tsv>` | `0` OK (mines Wave 1..Phase 3 + Dormant `PAT-001..PAT-023` with 9-Class Lattice); `65` malformed input; `70` I/O failure |
| `mine-v4` | `<mvo_dir> <p1_dir> <p2_dir> <p3_dir> <dm_dir> <p4_dir> <p5_dir> <ev_dir> <out_tsv>` | `0` OK (mines full Wave 1..3 + Dormant `PAT-001..PAT-027` with 9-Class Lattice + 9-Level Ladder); `65` malformed input; `70` I/O failure |
| `check-pred` | `<patterns_tsv> <observed_tsv>` | `0` all graded confirmed/partial; `1` at least one refuted; `65` malformed/truncated TSV |
| `verify-controls` | (none) | `0` all 15 built-in negative controls pass; `1` control failure |
| `pack-ompt` | `<meaning_dir> <atlas_tsv> <out.ompt01> [step6_tsv]` | `0` OK (Wave 1 capsule, prints byte size + SHA-256); `65` malformed input; `70` I/O failure |
| `pack-ompt-p1` | `<meaning_dir> <p1_atlas> <p1_stages> <p1_prims> <step6_tsv> <p1_sealed_tsv> <out.ompt01>` | `0` OK (Wave 1 + Phase 1 `< 3 KiB` capsule, prints byte size + SHA-256); `65` malformed input; `70` I/O failure |
| `pack-ompt-p2` | `<meaning_dir> <p1_atlas> <p1_stages> <p1_prims> <step6_tsv> <p1_sealed_tsv> <qwen_mvo> <p2_rosetta> <qwen_experts> <p2_atlas> <p2_sealed_tsv> <out.ompt01>` | `0` OK (Wave 1 + Phase 1 + Phase 2 `3,232 B < 4 KiB` capsule, prints byte size + SHA-256); `65` malformed input; `70` I/O failure |
| `pack-ompt-p3d` | `<mvo_dir> <p1_dir> <p2_dir> <p3_dir> <dm_dir> <ev_dir> <out.ompt01>` | `0` OK (Wave 1..Phase 3 + Dormant `3,936 B < 4 KiB` capsule); `65` malformed input; `70` I/O failure |
| `pack-ompt-v4` | `<mvo_dir> <p1_dir> <p2_dir> <p3_dir> <dm_dir> <p4_dir> <p5_dir> <ev_dir> <out.ompt01>` | `0` OK (Full Immortal Omega v4 `4,640 B < 6 KiB` capsule: 27 patterns, 34 edges, 9-Class Lattice, 9-Level Ladder); `65` malformed input; `70` I/O failure |
| `verify-ompt` | `<file.ompt01>` | `0` OK (prints O(1) decoded table + guardrails); `65` tamper/truncation/invalid header |
| `export-om` | `<file.ompt01> <out.om>` | `0` OK (only after `verify-ompt` succeeds); `65` invalid input; `70` I/O failure |
| `export-tsv` | `<file.ompt01> <out.tsv>` | `0` OK (emits synchronized 13-col `patterns.tsv` from verified `.ompt01`); `65` invalid input |
| `grade-ompt` | `<in.ompt01> <observed.tsv> <out.ompt01>` | `0` OK (re-sealed with updated verdicts + SHA-256); `65` invalid input |
