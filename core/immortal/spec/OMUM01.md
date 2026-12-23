# OMUM01: Universal Mechanism IR Specification

**What this unlocks:** A portable, weight-free binary contract for a neural circuit mechanism. It separates what a computation *means* (its mathematical input-output identity and near-neighbor counterexample witness) from *how* any specific checkpoint implements it (exact physical neuron weights bound only after synthesis). Two different checkpoints (such as Omega C5 and Omega C4/C3) can reconstruct, compose, and verify the same mechanism without ever reading or copying the original parent's weights.

## 1. Design Principles and Interoperability

1. **Behavioral Equivalence Identity (`semantic_id`):** Two distinct syntactic programs that compute the same mathematical function over all inputs receive the exact same 32-byte SHA-256 `semantic_id`. For 2-variable pointwise Boolean grammar (excluding `+`, shifts, and `*`), `OMUM01` uses the Lean-proved 4-point Boolean semantic fingerprint over `(a, b) in {(0, 0), (0, mask), (mask, 0), (mask, mask)}` (extended with `~0` full-width bits `(0, 0), (0, ~0), (~0, 0), (~0, ~0)`), so `(a XOR b) AND m` and `(a AND m) XOR (b AND m)` hash to the identical `semantic_id` (interoperable with `wsp-bind-64/cell/library/` `mask-xor/v1` `K` records). For general scalar and array mechanisms, `OMUM01` computes a deterministic 8-point canonical behavioral vector over fixed inputs and hashes `(family_tag, signature_shape, outputs[0..7])`.
2. **Explicit Near-Neighbor Discrimination (`distinguishing_witness`):** Every `OMUM01` record with `HAS_DISTINGUISHING_WITNESS` carries a concrete input tuple `(witness_a, witness_b, param_m)` together with `target_out`, `rival_out`, and `diff_mask = target_out XOR rival_out` proving `target_out != rival_out`. For `(a XOR b) AND m` vs `a XOR (b AND m)`, `cortex_ir` automatically discovers a concrete witness (for example `a = 1, b = 0, m = 623` or lowest bit outside `m`, yielding `F ^ G = a & ~m != 0`).
3. **Strict Weight-Free Contract Separation:** Section A (Header + Witness/Fingerprint + Behavioral Probes + Weight-Free Causal Attribution) MUST contain zero raw weight values (`flags & 0x08` = `WEIGHT_FREE_CONTRACT`). Step 3 reconstruction (`p0c_reconstruct`) and Step 5 transfer (`p0c_transfer`) consume ONLY Section A and NEVER open the original intact parent checkpoint (`C5 frozen/A`).
4. **Rebuilt-Neuron Weight Binding (`CXNEUR01` Interoperability):** Section B is optional (`binding_count = 0` at extraction; `binding_count >= 1` after synthesis or transfer). Each Section B record binds the `semantic_id` directly to exact physical rebuilt-neuron vectors `(layer_idx, neuron_idx, in_vec[1024], out_vec[1024])` plus the immutable SHA-256 chain `(intact_sha256, damaged_sha256, result_sha256)` and exact Hamming bit-change counts (`changed_bits_up`, `changed_bits_down`), matching `CXNEUR01` semantics (`side 0 = W_up`, `side 1 = W_down`).
5. **Fail-Closed Verification:** `om/cortex_ir.om` refuses any 1-bit tamper (via full-file SHA-256 and Section A CRC-32C), any file-size mismatch (`total_bytes`), any invalid witness (`witness_target_out == witness_rival_out`), any truncated verdict file, and any deliberately misgraded answer where the declared verdict disagrees with the compiled/executed behavioral outputs.

## 2. Binary Wire Layout (Little-Endian)

All integers are unsigned little-endian unless noted as signed (`i64`). IEEE-754 `f64` values are stored in little-endian 64-bit bit-pattern order.

### 2.1 File Header (256 bytes, offset `0..255`)

| Offset | Size | Type | Field | Description |
|---:|---:|---|---|---|
| 0 | 8 | bytes | `magic` | ASCII `"OMUM01\0\0"` (`0x000031304d554d4f` LE) |
| 8 | 4 | u32 | `version` | Format version (`1`) |
| 12 | 4 | u32 | `flags` | Bit 0: `HAS_4PT_BOOL_FP`; Bit 1: `HAS_DISTINGUISHING_WITNESS`; Bit 2: `HAS_NEURON_BINDINGS`; Bit 3: `WEIGHT_FREE_CONTRACT` (required 1) |
| 16 | 32 | bytes | `semantic_id` | SHA-256 of canonical behavioral fingerprint |
| 48 | 32 | bytes | `rival_semantic_id` | SHA-256 of near-neighbor rival fingerprint (or zero) |
| 80 | 32 | bytes | `source_model_sha256` | Provenance parent SHA-256 (audit metadata only; never read in Step 3) |
| 112 | 8 | u64 | `signature_shape` | `1..5` matching `bench.om` (`1`: `a->u64`, `2`: `a b->u64`, `3`: `a b c->u64`, `4`: `view 8 n->u64`, `5`: `edit 8 n->void`) |
| 120 | 8 | u64 | `family_id` | Mechanism family ID (`1`: `mask_outer_and`, `2`: `array_count`, `3`: `base_digits`, `4`: `mod_flag`, `5`: `scalar_cut`, `6`: `mask_outer_xor`, `7`: `chained_postop`) |
| 128 | 32 | bytes | `mech_name` | Zero-padded ASCII mechanism identifier (e.g., `"mask-xor/v1"`) |
| 160 | 8 | u64 | `target_token_id` | Primary decision token ID in `merges4096.bin` |
| 168 | 8 | u64 | `rival_token_id` | Strongest rival token ID in `merges4096.bin` |
| 176 | 8 | u64 | `probe_count` | Number of Section A1 behavioral probe records (`0..128`) |
| 184 | 8 | u64 | `causal_neuron_count` | Number of Section A2 weight-free attribution records (`0..256`) |
| 192 | 8 | u64 | `binding_count` | Number of Section B rebuilt-neuron binding records (`0..16`) |
| 200 | 8 | u64 | `total_bytes` | Exact expected byte length of file |
| 208 | 8 | u64 | `contract_crc32c` | Low 32 bits = CRC-32C (Castagnoli) of Section A (`256..section_a_end`) |
| 216 | 8 | u64 | `reserved_0` | Reserved (`0`) |
| 224 | 32 | bytes | `file_sha256` | SHA-256 over `bytes[0..224) || bytes[256..total_bytes)` |

### 2.2 Fingerprint & Distinguishing Witness Block (128 bytes, offset `256..383`, Section A)

| Offset | Size | Type | Field | Description |
|---:|---:|---|---|---|
| 256 | 8 | u64 | `fp_mode` | `1` = 4-point Boolean grammar; `2` = canonical behavioral grid |
| 264 | 8 | u64 | `param_m` | Canonical mask / threshold / radix constant `m` |
| 272 | 32 | u64[4] | `fp_values` | Target outputs at the 4 canonical evaluation corners |
| 304 | 32 | u64[4] | `rival_fp_values` | Rival outputs at the same 4 canonical corners |
| 336 | 8 | u64 | `witness_a` | Concrete distinguishing input `a` |
| 344 | 8 | u64 | `witness_b` | Concrete distinguishing input `b` |
| 352 | 8 | u64 | `witness_target_out` | Target function output at `(witness_a, witness_b, param_m)` |
| 360 | 8 | u64 | `witness_rival_out` | Rival function output at `(witness_a, witness_b, param_m)` |
| 368 | 8 | u64 | `witness_diff_mask` | `witness_target_out XOR witness_rival_out` (must be non-zero when bit 1 set) |
| 376 | 8 | u64 | `target_margin_milli` | Target unnormalized/normalized margin floor in milli-units (e.g., `10000`) |

### 2.3 Section A1: Behavioral Probe Records (`probe_count * 384` bytes, offset `384..`)

| Rel Offset | Size | Type | Field | Description |
|---:|---:|---|---|---|
| 0 | 8 | u64 | `role` | `1` = `POSITIVE_TARGET` cue; `0` = `NEGATIVE_EXCLUSION` (rival or control cue) |
| 8 | 8 | u64 | `decision_step` | Body token offset of target decision (e.g., `1` after `ret`, or `0` first body token) |
| 16 | 8 | u64 | `want_tok` | Desired token ID at `decision_step` |
| 24 | 8 | u64 | `rival_tok` | Rival token ID at `decision_step` |
| 32 | 8 | u64 | `prompt_len` | Byte length of prompt (`<= 208`; fail-closed `rc=65` if exceeded) |
| 40 | 8 | u64 | `prefix_len` | Byte length of teacher-forced body prefix (`<= 128`; fail-closed `rc=65` if exceeded) |
| 48 | 208 | bytes | `prompt_bytes` | Exact two-line open development cue (`note ...\nfn solve ...\n`) |
| 256 | 128 | bytes | `prefix_bytes` | Exact body prefix before `decision_step` (e.g., `"ret"` or full loop body ending in `"ret"`) |

### 2.4 Section A2: Weight-Free Causal Attribution Records (`causal_neuron_count * 32` bytes)

Records ONLY neuron indices and measured causal attribution scores (ZERO weight parameters):

| Rel Offset | Size | Type | Field | Description |
|---:|---:|---|---|---|
| 0 | 8 | u64 | `layer_idx` | Physical layer index (`0..11`, typically `11`) |
| 8 | 8 | u64 | `neuron_idx` | FFN neuron index (`0..4095`) |
| 16 | 8 | i64 | `target_push_micro` | Mean target-vs-rival logit push in micro-units |
| 24 | 8 | i64 | `control_push_micro` | Mean rival/control interference push in micro-units |

### 2.5 Section B: Verified Rebuilt-Neuron Bindings (`binding_count * 16544` bytes)

Directly interoperable with `CXNEUR01` (`side 0 = W_up` expansion, `side 1 = W_down` contraction):

| Rel Offset | Size | Type | Field | Description |
|---:|---:|---|---|---|
| 0 | 8 | bytes | `bind_magic` | ASCII `"CXNEUR01"` |
| 8 | 8 | u64 | `layer_idx` | Physical layer index (`11`) |
| 16 | 8 | u64 | `neuron_idx` | Rebuilt silent neuron index (`0..4095`, strictly disjoint from locked ablated rows) |
| 24 | 8 | u64 | `changed_bits_up` | Exact changed bit count across `W_up[neuron_idx, 0..1023]` |
| 32 | 8 | u64 | `changed_bits_down` | Exact changed bit count across `W_down[0..1023, neuron_idx]` |
| 40 | 8 | u64 | `locked_rows_count` | Count of permanently disabled original neurons |
| 48 | 32 | bytes | `intact_sha256` | SHA-256 of intact parent `.omc1` |
| 80 | 32 | bytes | `damaged_sha256` | SHA-256 of damaged/host `.omc1` |
| 112 | 32 | bytes | `result_sha256` | SHA-256 of rebuilt `.omc1` |
| 144 | 16 | bytes | `reserved` | Zero bytes |
| 160 | 8192 | f64[1024] | `in_vec` | Exact incoming expansion weights (`side 0`, channels `0..1023`) |
| 8352 | 8192 | f64[1024] | `out_vec` | Exact outgoing contraction weights (`side 1`, channels `0..1023`) |

## 3. Fail-Closed Verdict and Grading Integrity Gate

`cortex_ir check-verdict <tasks.om> <verdicts.txt> <expected_count>` enforces two mandatory anti-corruption gates:
1. **Truncated Verdict Rejection:** Refuses any verdict stream whose line count is less than `expected_count`, lacks a terminating newline, or omits the final `SCORE` summary line.
2. **Misgraded Answer Rejection:** Cross-checks each recorded `R <id> <family> <verdict>` against exact deterministic execution / reference expectations on the candidate answer file; if a wrong/non-compiling answer is marked `pass`, or a passing answer is marked `wrong`, `cortex_ir` exits non-zero (`65`).
