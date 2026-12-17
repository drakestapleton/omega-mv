# Omega Physis Wire Contracts, Magic Registry, Operating Modes & Trust Boundary

Defaults: `scope: CPU_ONLY`, `gpu_verdict: NOT_RUN`, `xid_delta: N/A`

## 1. Verified Collision-Free Magic Codes

All Physis magic codes were audited against the 74-row canonical snapshot (`omega-commons/specs/MAGIC_REGISTRY_SNAPSHOT.tsv`) and a full-tree scan across 10 Omega repositories (`0` collisions). Existing proof and lineage formats (`OMEV02`, `OMGN01`) are reused directly rather than duplicated.

| Magic | 64-bit LE Hex (`u64`) | Domain Tag | Wire Size | Owner Module | Purpose |
|---|---|---|---|---|---|
| `OMPH01` | `0x0000313048504d4f` | `OMPH01-TAPE-V1` | `40 + 32 * n_ops` B | `core/physis/specialize.om`, `bldg_jit.om` | Unrolled flat physical conservation operator tape with FNV-64 integrity seal and generic fallback |
| `OMPH02` | `0x0000323048504d4f` | `OMPH02-GRAPH-V1` | Variable | Reserved (`core/physis/graph.om`) | Canonical binary serialization of a `PHG` executable physical graph + `(W4_passive, W4_active)` state snapshot |
| `OMPH03` | `0x0000333048504d4f` | `OMPH03-BUDGET-V1` | `32` B | `core/physis/specialize.om` | Optional sidecar physical budget envelope extending the frozen 28-byte `omega.ng.ir.v2` function contract |
| `OMPH04` | `0x0000343048504d4f` | `OMPH04-DOORWAY-V1` | `16` B hdr + payload | `omega-competitions/.../bldg_v4_main.om` | Minimal zero-math binary IPC doorway between external competition runner and compiled Pure-OM-2 controller |
| `OMPS01` | `0x0000313053504d4f` | `OMPS01-REQ-V1` / `OMPS01-VRD-V1` | `160` B req / `96` B vrd | `core/physis/self/{evaluate,external_breaker_main}.om` | Out-of-process self-optimization candidate request and external-breaker verdict capsules |
| `OMEV02` | `0x0000323056454d4f` | `OMEV02:SLAB\0` | `128` B hdr + payload | `omega-evidentia`, `core/physis/verification.om` | Reused native Merkle-DAG proof slab (`version == 2`, `profile == 1`, `axiom_optin_mask == 0`) |
| `OMGN01` | `0x000031304e474d4f` | `OMPH:BENCH:V1` | `256` B | `omega-immortal`, `core/physis/lineage.om` | Reused monotonic capability promotion capsule with immutable parent SHA-256 and protected benchmark ratchet |

---

## 2. Binary Wire Layouts

### 2.1 `omega.ng.ir.v2` 28-Byte Contract + Optional 32-Byte `OMPH03` Sidecar (`core/physis/specialize.om`)

`phsp_parse_v2_contract(rec, sem32)` accepts `len(rec) == 0` (v1 zero-overhead fast path), `28` (frozen `IR.md` s16.1 v2 contract), or `60` (28-byte v2 contract followed immediately by 32-byte `OMPH03` extended physical budget). Any other length returns `PHT_ERR_DOMAIN (72)`; an all-zero `sem32` returns `PHT_ERR_TAMPER (61)`.

| Offset | Width | Field | Validation Rule |
|---:|---:|---|---|
| `0` | `u8` | `purity_flag` | Must be `0` or `1` (`ngcheck` `ck_pure` proves `1`) |
| `1` | `u8` | `precision_tier` | `0=UNSPEC`, `1=EXACT`, `2=TOL` (`> 2` rejected) |
| `2` | `u8` | `hard_deadline` | `0=soft` (emits `PHSP_ALARM_DEADLINE_SLIP`), `1=hard` (fails closed `PHT_ERR_INFEAS = 73`) |
| `3` | `u8` | `reserved` | Must equal `0` |
| `4..11` | `u64` LE | `err_bound` | Must be `0` unless `precision_tier == 2`; `<= PHSP_MAX_SAFE` |
| `12..19` | `u64` LE | `deadline_us` | Must be `> 0` when `hard_deadline == 1`; `<= PHSP_MAX_SAFE` |
| `20..27` | `u64` LE | `power_mw` | `<= PHSP_MAX_SAFE` |
| `28..33` | `u8[6]` | `OMPH03` magic | Optional sidecar: ASCII `"OMPH03"` |
| `34` | `u8` | `omph03_ver` | Must equal `1` |
| `35` | `u8` | `obs_mask` | 8-bit `ObserverMask` (`PHW_OBS_*`) |
| `36..43` | `u64` LE | `energy_budget_uj` | Cumulative energy cap in microjoules (`0` = unconstrained) |
| `44..51` | `u64` LE | `mem_bytes_budget` | DRAM/memory traffic cap in bytes (`0` = unconstrained) |
| `52..59` | `u64` LE | `temp_headroom_mk` | Minimum thermal headroom in milliKelvin (`0` = unconstrained) |

### 2.2 `OMPH01` Unrolled Physical Operator Tape (`core/physis/specialize.om`)

Total length: `32 + 32 * n_ops + 8` bytes. Zero-conductance edges (`g == 0`), zero-ambient terms, and zero-gain actuators are elided at compile time and verified by FNV-64 differential parity against generic `phsp_eval_generic`.

| Offset | Width | Field | Description |
|---:|---:|---|---|
| `0..5` | `u8[6]` | `magic` | ASCII `"OMPH01"` |
| `6` | `u8` | `version` | `1` |
| `7` | `u8` | `flags` | `1` (compiled & sealed) |
| `8..15` | `u64` LE | `topo_hash` | FNV-64 hash over node count, capacities, edges, gains, and `dt` |
| `16..23` | `u64` LE | `n_nodes` | Number of physical state nodes |
| `24..31` | `u64` LE | `n_ops` | Number of 32-byte tape instructions |
| `32..32+32*n_ops-1` | `u64[4] * n_ops` | `ops[]` | Each 32-byte op: `(opcode u64, arg_a u64, arg_b u64, coeff_k i64)` where `opcode in {1=INIT_NODE, 2=AMB_FLUX, 3=EDGE_COUPLE, 4=ACT_FLUX, 5=SOLVE_NODE}` |
| `32+32*n_ops` | `u64` LE | `tape_fnv64` | FNV-64 seal over all preceding bytes; any 1-bit flip triggers `PHSP_ALARM_TAPE_TAMPER` and deterministic fallback to generic evaluation |

### 2.3 `OMPH04` Application Boundary Doorway (`bldg_v4_main.om` / `v4_submission.py`)

Minimal 16-byte little-endian request/response frame (`<QII`: `magic u64 = 0x0000343048504d4f`, `op_or_status u32`, `payload_len u32`) followed by `payload_len` bytes:
- `op == 1` (`INIT`): Sends topology/bounds payload; responds with `status == 0` (`PHT_OK`) or refusal code and exits `73` on invalid magic/payload.
- `op == 2` (`STEP`): Sends `n_obs * 4` byte float32 observation vector; responds with `status == 0` and `(n_ctrl + n_aux) * 4` byte action vector.
- `op == 3` (`SHUTDOWN`): Cleanly acknowledges (`status == 0`) and exits `0`.
- The Python doorway performs zero physical math or optimization; it verifies the embedded x86-64 Pure-OM-2 ELF SHA-256 before `exec`, forwards raw frames over pipe FDs, and enforces exact byte lengths.

### 2.4 `OMPS01` Out-of-Process Self-Optimization Capsules (`core/physis/self/evaluate.om` & `external_breaker_main.om`)

#### Request Capsule (`160` Bytes, Domain Tag `"OMPS01-REQ-V1"`)

| Offset | Width | Field | Description |
|---:|---:|---|---|
| `0..5` | `u8[6]` | `magic` | ASCII `"OMPS01"` |
| `6` | `u8` | `version` | `1` |
| `7` | `u8` | `kind` | `1` (`PHSLF_OMPS_KIND_REQ`) |
| `8..15` | `u64` LE | `cand_id` | Candidate identifier |
| `16..23` | `u64` LE | `level_tag` | Optimization level (`0=PARAM`, `1=IMPL/SPEC`, `2=ALGO`, `3=META`) |
| `24..31` | `u64` LE | `optimizer_pid` | OS PID of the requesting optimizer process |
| `32..63` | `u8[32]` | `semantic_id` | Full 32-byte `SEMANTIC_ID` (must be non-zero) |
| `64..95` | `u8[32]` | `proof_root` | Full 32-byte `OMEV02` `slab_merkle_root` (must be non-zero) |
| `96..103` | `u64` LE | `packed_masks` | Packed 8x `u8`: `[0]=req_obs`, `[1]=cand_obs`, `[2]=base_prot` (6-bit), `[3]=cand_prot` (6-bit), `[4]=self_claim`, `[5]=hw_writes`, `[6]=dep_req`, `[7]=dep_pres` |
| `104..111` | `u64` LE | `decl_err_ulp` | Declared maximum error bound (ULP) |
| `112..119` | `u64` LE | `cand_err_ulp` | Candidate measured error (must be `<= decl_err_ulp`, else `rc=74`) |
| `120..127` | `u64` LE | `max_mem_bytes` | Hard memory ceiling |
| `128..135` | `u64` LE | `cand_mem_bytes` | Candidate memory footprint (must be `<= max_mem_bytes`, else `rc=76`) |
| `136..143` | `u64` LE | `base_parity_fnv` | Baseline differential parity digest |
| `144..151` | `u64` LE | `cand_parity_fnv` | Candidate differential parity digest (must equal `base_parity_fnv`) |
| `152..159` | `u64` LE | `req_fnv64` | Domain-tagged FNV-64 over `"OMPS01-REQ-V1" || bytes[0..151]` |

#### Verdict Capsule (`96` Bytes, Domain Tag `"OMPS01-VRD-V1"`)

| Offset | Width | Field | Description |
|---:|---:|---|---|
| `0..7` | `u8[8]` | `hdr` | `"OMPS01"`, `version = 1`, `kind = 2` (`PHSLF_OMPS_KIND_VRD`) |
| `8..15` | `u64` LE | `cand_id` | Must match request `cand_id` (`rc=61` on mismatch) |
| `16..23` | `u64` LE | `verdict_rc` | `0=OK`, `61=TAMPER`, `73=INDIV_RETENTION`, `74=ERR_REGRESS`, `76=REJECT` |
| `24..31` | `u64` LE | `breaker_pid` | OS PID of `external_breaker_main`; MUST satisfy `breaker_pid != 0 && breaker_pid != optimizer_pid` (else `rc=76`) |
| `32..39` | `u64` LE | `req_fnv64` | Echoed request digest (cryptographically binds verdict to exact request) |
| `40..71` | `u8[32]` | `verified_root` | Verified 32-byte `OMEV02` `slab_merkle_root` |
| `72..79` | `u64` LE | `checked_prot_mask` | Verified 6-case protected retention mask |
| `80..87` | `u64` LE | `self_claim_ignored` | Must be `1` (proves breaker ignored candidate's `self_claim` bit) |
| `88..95` | `u64` LE | `vrd_fnv64` | Domain-tagged FNV-64 over `"OMPS01-VRD-V1" || bytes[0..87]` |

---

## 3. Full 32-Byte `SEMANTIC_ID` and 32-Byte `OMEV02` Root Binding

Existing SI-2 Stage 3 modules (`pareto_bank.om:89`, `sem_pack.om:723`, `cap_exec.om:241`) truncate or XOR-fold 32-byte `SEMANTIC_ID` digests to 64 bits and accept a raw caller integer `proof_mask == 7`. Physis closes both vulnerabilities across `pareto.om`, `specialize.om`, `verification.om`, `watt_physis.om`, and `core/physis/self/{evaluate,promotion}.om`:
1. **Zero 64-bit truncation:** Every realization lookup, Pareto dominance test, contract check, and promotion capsule compares all **32 bytes** of `SEMANTIC_ID` in constant-time-style XOR accumulation (`phv_verify_sem_id_32`, `phsp_sem_matches`). Two IDs sharing bytes `[0..7]` and differing in bytes `[8..31]` are strictly rejected (`PHT_ERR_TAMPER = 61`).
2. **Zero raw `proof_mask == 7` trust:** `proof_mask == 7` alone is never sufficient. Admission requires a non-zero 32-byte `OMEV02` `slab_merkle_root` verified against an axiom-free slab (`magic == "OMEV02\0\0"`, `version == 2`, `profile == 1`, `axiom_optin_mask == 0`, payload SHA-256 + `OMEV02:SLAB\0` Merkle root match).

---

## 4. Five Permanent Operating Modes (`core/physis/self/observe.om`)

| Mode Constant | Value | Allowed Actions | Forbidden Actions |
|---|---:|---|---|
| `PHSLF_MODE_OFF` | `0` | Default. Zero-mutation pass-through; baseline execution only. | Any observation storage, search, specialization, or promotion. |
| `PHSLF_MODE_OBSERVE` | `1` | Records typed telemetry (`ns`, `uJ` + provenance tag, `bytes`, `ulp`, `W4`) into `enlarge` pools. | Any candidate execution, specialization, or promotion. |
| `PHSLF_MODE_RECOMMEND` | `2` | Runs profitability (`N_breakeven`) and offline/shadow recommendations (`OPTIMIZE` vs `DO_NOT_OPTIMIZE`). | Automatic live hot-swap or promotion without operator approval. |
| `PHSLF_MODE_ADAPT_VERIFIED` | `3` | Activates candidates that pass `N_breakeven`, full 32B `SEMANTIC_ID` + `OMEV02` proof root, out-of-process `OMPS01` breaker (`breaker_pid != optimizer_pid`), and 6-case retention; auto-rolls back to frozen Gen 0 on OOD. | Unverified activation, self-acceptance, or weakening `@err`/`ObserverMask`. |
| `PHSLF_MODE_DISCOVER_OFFLINE` | `4` | Runs bounded 4-level + iterative recursive meta-discovery (`PHSLF_MAX_REC_DEPTH = 4`, budget-halving descent) and archives every admitted and rejected attempt in the hash-chained ledger. | Unbounded recursion, modifying sealed trust anchors, or live hardware writes. |

---

## 5. Section 27 Immutable Trust Boundary & Canonical Error Codes

The optimization mechanism inside `core/physis/self/` **cannot** modify or forge:
1. **Sealed trust anchors (`phslf_pr_anchor`):** Set once at Gen 0 initialization (`scorer_fnv64`, `prot_vectors_fnv64`, `neg_ctrls_fnv64`, `max_mem_ceiling`, `max_power_mw_ceiling`, and 32-byte `phslf_pr_trust_root`). Any drift during candidate evaluation returns `PHSLF_ERR_OBS (76)`.
2. **External breaker address space:** `external_breaker_main` runs in a separate OS process (`breaker_pid != optimizer_pid`). Candidate `self_claim == 1` is structurally ignored (`--neg-self-accept -> rc=76`, proved in `physis_self_trust.omev2`).
3. **Individual retention & precision monotonicity:** Every baseline-passing protected benchmark must continue passing (`cand_loss <= parent_loss`, `rc=73`/`74` on single-case swaps or aggregate-only gains), `cand_err_ulp <= decl_err_ulp`, and `(cand_obs & req_obs) == req_obs`.
4. **Canonical refusal codes shared across `PHT_*`, `PHV_*`, `PHL_*`, and `PHSLF_*`:** `0=OK`, `61=ERR_TAMPER`, `71=ERR_DIM`, `72=ERR_DOMAIN`, `73=ERR_INFEAS/INDIV_RETENTION`, `74=ERR_REGRESS`, `75=ERR_OVF`, `76=ERR_OBS/REJECT`, `78=ERR_REASSOC`.
