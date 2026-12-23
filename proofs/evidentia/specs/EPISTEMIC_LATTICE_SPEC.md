# Omega Evidentia: 3-Axis Epistemic Diamond Lattice & OMEC01 Certificate Specification

Status: Canonical Milestone 1 Specification (`omega-evidentia` v1.0)
License: Apache-2.0 WITH LLVM-exception
Implementation: Pure Seeded OM-2 (`src/evidentia_cert.om` -> `build/evidentia_cert`)

## 1. Purpose and Two-Layer Isolation Invariant

Omega Evidentia strictly separates **deductive mathematical truth** from **empirical scientific evidence**:

- **Layer 1 (Deductive Kernel, `evidentia_kernel`):** Checks pure mathematical proof terms (`OMEV01`) against explicit logic rules and audited axioms. Zero dataset I/O, zero network I/O, zero empirical assumptions.
- **Layer 2 (Empirical Certificate Layer, `evidentia_cert`):** Binds empirical claims, live SHA-256 dataset fingerprints, dependency certificates, quantitative intervals, and open reviewer critiques into an authenticated 512-byte binary `OMEC01` certificate plus a companion `.emanifest.tsv` manifest.

**Strict Two-Layer Isolation Invariant:** Swapping or mutating a bound empirical dataset file MUST break empirical certificate verification (`evidentia_cert verify` exits `rc=74`), while invoking `evidentia_kernel` on the associated mathematical proof term STILL succeeds (`rc=0`). Conversely, empirical reproduction or replication can NEVER upgrade an empirical claim into a mathematical theorem.

## 2. Three Orthogonal Epistemic Axes

Every Evidentia Certificate (`OMEC01`) records three completely independent axes:

### Axis 1: Evidence Quality (5-Grade Diamond Lattice)

Evidence Quality forms a finite 5-element diamond lattice `(L, <=, meet, join)`:

| Grade | Constant | Meaning |
|---:|---|---|
| `0` | `UNVERIFIED` | Bottom element. Unchecked claim or failed/missing provenance. |
| `1` | `PROVENANCE_VERIFIED` | Input datasets, code, and hashes are cryptographically pinned and verified. |
| `2` | `COMPUTATIONALLY_REPRODUCED` | Independent computational rerun reproduces the reported output from pinned inputs. Parallel with `3`. |
| `3` | `INDEPENDENTLY_REPLICATED_NEW_DATA` | Independent empirical replication on new/external data. Parallel with `2`. |
| `4` | `REPRODUCED_AND_REPLICATED` | Top element (`join(2, 3)`). Both computationally reproduced AND independently replicated on new data. |

Lattice partial order:
- `0 < 1 < 2 < 4`
- `0 < 1 < 3 < 4`
- **`2` and `3` are incomparable (`2 || 3`)**: neither implies the other.

#### Complete 5x5 Greatest Lower Bound (`meet`) Table

| `meet(a, b)` | `0` | `1` | `2` | `3` | `4` |
|---:|---:|---:|---:|---:|---:|
| **`0`** | `0` | `0` | `0` | `0` | `0` |
| **`1`** | `0` | `1` | `1` | `1` | `1` |
| **`2`** | `0` | `1` | `2` | **`1`** | `2` |
| **`3`** | `0` | `1` | **`1`** | `3` | `3` |
| **`4`** | `0` | `1` | `2` | `3` | `4` |

#### Transitive Dependency GLB Propagation (Zero Automatic Promotion)

Let a claim have declared required empirical dependencies `D_1, ..., D_k` with verified effective grades `g_1, ..., g_k` (if `k = 0`, `dep_glb = 4`). Define:

```
dep_glb = meet(4, g_1, g_2, ..., g_k)
```

For a claimed evidence grade `g_claim` to be admitted, it MUST satisfy the lattice order `g_claim <= dep_glb`, which is algebraically equivalent to:

```
meet(g_claim, dep_glb) == g_claim
```

Consequences:
- If `deps = {2, 3}`, then `dep_glb = meet(2, 3) = 1`. Claiming `2`, `3`, or `4` is rejected (`rc=75`).
- If `deps = {2, 1}`, then `dep_glb = 1`. Claiming `4` (or `2` or `3`) is rejected (`rc=75`).
- If `deps = {2, 2}`, then `dep_glb = 2`. Claiming `4` (or `3`) is rejected (`rc=75`).
- Zero automatic promotion: combining dependencies can only preserve or lower the upper bound in the lattice, never promote it.
- Every dependency MUST be explicitly declared in the manifest and resolved to a verified `OMEC01` certificate whose SHA-256 matches the declared digest. Any undeclared or mismatched dependency is rejected (`rc=72`).

### Axis 2: Mathematical Proof Status

| Code | Constant | Meaning & Live Verification Requirements |
|---:|---|---|
| `0` | `UNCHECKED` | No formal mathematical proof attached (purely empirical claim). |
| `1` | `EVIDENTIA_VERIFIED` | Verified by `evidentia_kernel` (`result=PASS`, live kernel binary SHA-256 matches manifest). |
| `2` | `LEAN_VERIFIED` | Verified by Lean 4 (`0 sorry`, `0 native_decide`, `#print axioms` subset of `axioms: [propext, Classical.choice, Quot.sound]`, broken-model `negative_controls` executed, `lean_result=PASS`). |
| `3` | `DUAL_VERIFIED` | Verified by BOTH `evidentia_kernel` (`result=PASS`) AND Lean 4 (`lean_result=PASS`) PLUS independent semantic AST equivalence check (`semantic_parity=PASS`). |

#### Absolute Non-Promotion Rule (`rc=73`)

Empirical replication (even `grade = 4 = REPRODUCED_AND_REPLICATED`) NEVER upgrades an empirical claim into a mathematical theorem:
- Setting `promote_empirical_to_theorem=1` is unconditionally rejected with `rc=73`.
- Claiming `proof_status` in `{EVIDENTIA_VERIFIED, LEAN_VERIFIED, DUAL_VERIFIED}` when `kernel_manifest_path=NONE`, when the manifest fails to prove `result=PASS`, or when `DUAL_VERIFIED` lacks `lean_result=PASS` and `semantic_parity=PASS` is rejected with `rc=73`.

### Axis 3: Scientific Outcome

| Code | Constant | Meaning |
|---:|---|---|
| `0` | `INCONCLUSIVE` | Evidence does not resolve the hypothesis (including interval-crossing cases). |
| `1` | `SUPPORTED` | Verified interval lies strictly on the passing side of the decision threshold. |
| `2` | `CONTRADICTED` | Empirical evidence refutes the hypothesis. First-class scientific result. |

**First-Class Negative Findings:** Scientific Outcome is strictly orthogonal to Evidence Quality. A `CONTRADICTED` negative result can achieve the maximum grade `4 = REPRODUCED_AND_REPLICATED` when it is both computationally reproduced and independently replicated on new data (`rc=0 PASS`).

## 3. Critique Conditional Rule

Every certificate may bind a critique registry TSV file (`critique_registry_path`, e.g., `specs/CRITIQUES_V2.tsv` or `NONE`). When a critique registry is bound:
- `evidentia_cert` hashes the live registry file (`critique_reg_sha256`) and inspects every registered critique row.
- If ANY required critique row contains an open status token (`OPEN`, including prefixes such as `OPEN_M2` or `OPEN_WETLAB_PREREQUISITE` in status columns), `open_critiques > 0`.
- Whenever `open_critiques > 0`, the certificate MUST carry `conditional=CONDITIONAL` (`flag bit 0 = 1`).
- Attempting to seal or verify `conditional=UNCONDITIONAL` while `open_critiques > 0` is hard-rejected (`rc=78`).

## 4. Interval-Crossing Rule (`rc=77`)

Quantitative claims supply exact fixed-point decimal values parsed to signed 64-bit integers scaled by `1,000,000` (micro-units, deterministic across all architectures with zero floating-point drift):
- `point_est`
- `interval_lo`
- `interval_hi` (must satisfy `interval_lo <= interval_hi`)
- `threshold`

Crossing condition:
```
interval_crosses = (interval_lo <= threshold) && (threshold <= interval_hi)
```

Mandatory enforcement:
- If `interval_crosses` is true:
  - In normal/auto mode (`outcome=AUTO` or `outcome=INCONCLUSIVE`), `evidentia_cert` MUST classify the Scientific Outcome as `INCONCLUSIVE` even when `point_est > threshold` (or passes the threshold direction).
  - If the input claims `outcome=SUPPORTED` while `interval_crosses` is true (or via `--neg-interval-cross`), `evidentia_cert` hard-rejects with `rc=77`.

## 5. Binary `OMEC01` Certificate Format (512 Bytes, Little-Endian)

| Offset | Size | Type | Field |
|---:|---:|---|---|
| `0` | `6` | `uchar[6]` | Magic `"OMEC01"` (`0x4f 0x4d 0x45 0x43 0x30 0x31`) |
| `6` | `2` | `u16 LE` | Format version (`1`) |
| `8` | `4` | `u32 LE` | Flags: bit0=`CONDITIONAL`, bit1=`INTERVAL_CROSSES`, bit2=`HAS_CRITIQUE_REG`, bit3=`HAS_KERNEL_MANIFEST`, bit4=`SEMANTIC_PARITY_PASS` |
| `12` | `1` | `u8` | `evidence_grade` (`0..4`) |
| `13` | `1` | `u8` | `proof_status` (`0..3`) |
| `14` | `1` | `u8` | `outcome` (`0..2`) |
| `15` | `1` | `u8` | `conditional` (`0=UNCONDITIONAL`, `1=CONDITIONAL`) |
| `16` | `4` | `u32 LE` | `dep_count` (0..32) |
| `20` | `4` | `u32 LE` | `dep_glb_grade` (`0..4`) |
| `24` | `4` | `u32 LE` | `open_critiques` |
| `28` | `4` | `u32 LE` | `total_critiques` |
| `32` | `8` | `i64 LE` | `point_est_scaled` (x 1,000,000) |
| `40` | `8` | `i64 LE` | `interval_lo_scaled` (x 1,000,000) |
| `48` | `8` | `i64 LE` | `interval_hi_scaled` (x 1,000,000) |
| `56` | `8` | `i64 LE` | `threshold_scaled` (x 1,000,000) |
| `64` | `64` | `uchar[64]` | `claim_id` (ASCII, zero-padded) |
| `128` | `32` | `uchar[32]` | `dataset_sha256` (live FIPS 180-4 SHA-256 of bound dataset) |
| `160` | `32` | `uchar[32]` | `kernel_sha256` (live FIPS 180-4 SHA-256 of kernel binary, or 0 if `UNCHECKED`) |
| `192` | `32` | `uchar[32]` | `deps_merkle_sha256` (SHA-256 over all dependency cert hashes + grades) |
| `224` | `32` | `uchar[32]` | `critique_reg_sha256` (SHA-256 of critique registry file, or 0 if `NONE`) |
| `256` | `32` | `uchar[32]` | `kernel_manifest_sha256` (SHA-256 of bound kernel manifest, or 0 if `NONE`) |
| `288` | `32` | `uchar[32]` | `proof_term_sha256` (SHA-256 of bound proof file if declared, else 0) |
| `320` | `8` | `u64 LE` | `timestamp_ns` (wall clock nanoseconds via `realns`) |
| `328` | `4` | `u32 LE` | `local_grade` (`0..4`) |
| `332` | `4` | `u32 LE` | `used_axioms_mask` |
| `336` | `8` | `u64 LE` | `dataset_bytes` |
| `344` | `104` | `uchar[104]` | Reserved (zero-filled) |
| `448` | `32` | `uchar[32]` | `canonical_binding_sha256` (SHA-256 over canonical claim/path/dep tuple) |
| `480` | `32` | `uchar[32]` | `cert_sha256` (FIPS 180-4 SHA-256 over bytes `[0..480)`) |

## 6. Machine-Readable Manifest Format (`.spec.tsv` Input and `.emanifest.tsv` Output)

Both input spec manifests and sealed `.emanifest.tsv` manifests use simple tab-separated `key<TAB>value` rows (comments starting with `#` and blank lines ignored).

### Input Spec Manifest Keys (`seal`)
- `claim_id`: unique claim identifier (max 63 chars)
- `dataset_path`: path to bound empirical dataset file (or `NONE` if no empirical dataset)
- `expected_dataset_sha256`: expected 64-hex SHA-256 of `dataset_path` (or `AUTO` to bind live computed SHA-256 during `seal`, verified strictly against live file on `verify`)
- `kernel_manifest_path`: path to `evidentia_kernel` / `evidentia_frontend` manifest file (or `NONE`)
- `kernel_bin_path`: optional path to kernel binary for live SHA-256 cross-check (or `NONE`)
- `proof_path`: optional path to `.omev` proof term (or `NONE`)
- `proof_status`: `UNCHECKED` | `EVIDENTIA_VERIFIED` | `LEAN_VERIFIED` | `DUAL_VERIFIED`
- `promote_empirical_to_theorem`: `0` (default) or `1` (always rejected with `rc=73`)
- `claimed_evidence_grade`: integer `0..4` (or grade constant name)
- `outcome`: `AUTO` | `SUPPORTED` | `CONTRADICTED` | `INCONCLUSIVE`
- `point_est`: signed decimal (up to 6 fractional digits)
- `interval_lo`: signed decimal
- `interval_hi`: signed decimal
- `threshold`: signed decimal
- `conditional`: `AUTO` (default) | `CONDITIONAL` | `UNCONDITIONAL`
- `critique_registry_path`: path to critique TSV file (e.g., `specs/CRITIQUES_V2.tsv`) or `NONE`
- `dep_cert`: repeatable key; format `<dep_cert_path>|<dep_manifest_path>` (or `<dep_cert_path>` alone when verifying header directly). Up to 32 dependencies per certificate.
- `undeclared_dep`: optional adversarial field (non-empty triggers `rc=72`).

## 7. CLI Interface & Exit Codes (`build/evidentia_cert`)

Commands:
- `build/evidentia_cert seal <spec_manifest.tsv> <out_cert.omec> <out_manifest.tsv>`
- `build/evidentia_cert verify <cert.omec> <manifest.tsv>`
- `build/evidentia_cert self-test`
- Independent adversarial negative controls (run standalone or appended to `seal`/`verify`):
  - `--neg-corrupt-cert` -> `rc=71` (1-bit tamper in `.omec` rejected)
  - `--neg-undeclared-dep` -> `rc=72` (undeclared dependency rejected)
  - `--neg-emp-to-thm` -> `rc=73` (empirical replication trying to upgrade claim into theorem rejected)
  - `--neg-dataset-swap` -> `rc=74` (bound dataset swap rejected by empirical cert verifier while math kernel remains unaffected)
  - `--neg-grade-jump` -> `rc=75` (claiming grade 4 when deps are `{2, 1}`, `{2, 2}`, or `{2, 3}` rejected)
  - `--neg-interval-cross` -> `rc=77` (claiming `SUPPORTED` when `[lo, hi]` crosses threshold even with `point_est > threshold` rejected)

| Exit Code | Meaning |
|---:|---|
| `0` | Verification / seal / self-test PASS |
| `10` | CLI usage error |
| `11` | File open / read / write error |
| `71` | Corrupt `OMEC01` certificate (magic, size, `cert_sha256`, or manifest binding mismatch) |
| `72` | Undeclared or mismatched dependency |
| `73` | Illegal empirical-to-theorem promotion or invalid/missing proof manifest |
| `74` | Bound dataset SHA-256 mismatch (dataset swapped or tampered) |
| `75` | Diamond lattice GLB grade violation (grade jump or incomparable branch violation) |
| `77` | Interval-crossing `SUPPORTED` violation (must be `INCONCLUSIVE`) |
| `78` | Critique conditional violation (`UNCONDITIONAL` claimed with open critiques) |
| `79` | Kernel binary SHA-256 mismatch or malformed input manifest |
