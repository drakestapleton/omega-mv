# `OMBN01` — Trustless Capsule Bounty & Deterministic Settlement Specification (Rung 2)

- **Version:** `1.0.0-draft`
- **Status:** `SPEC_FROZEN` (`bounty_market_ombn01.om` implementation = `OPEN` pending Rung 1 gate completion)
- **Owning Repos:** `omega-droid-net` (transport, mirror, ledger) + `omega-principia` / `omega-drv` (domain verifiers)
- **License:** `Apache-2.0 WITH LLVM-exception`

## 1. Purpose

`OMBN01` turns any open mathematical search, combinatorial scoreboard target, or multi-vendor silicon qualification task into a self-contained, deterministic work unit served over `omega-forge-mirror` (`:8080`) and settled offline by `omega-credit-ledger` (`credit_ledger.om`). Untrusted peers (external GPUs, CPUs, Raspberry Pi 5s, or volunteer DGX Sparks) execute heavy compute; settlement requires zero social trust because every submitted candidate is checked fail-closed offline against pinned verifier binaries, 672-byte `OMSC01` `.omp` capsules, Lean 4 proofs, and RFC 8032 Ed25519 signatures.

## 2. Fixed-Layout Binary Header (`OMBN01`, 256 Bytes, Little-Endian)

| Offset | Size (B) | Field | Contract / Invariant |
|---:|---:|---|---|
| `0` | `6` | `magic` | Exact ASCII `"OMBN01"` (mismatch -> `exit 61`) |
| `6` | `2` | `version` | `u16 = 1` (unsupported version -> `exit 62`) |
| `8` | `8` | `bounty_id` | Monotonic unique `u64` identifier |
| `16` | `4` | `target_domain` | `1 = YANG_MILLS_SU3`, `2 = SCOREBOARD_COMB`, `3 = SILICON_QUAL`, `4 = RSI_STRAND` |
| `20` | `4` | `flags` | Bit 0: `REQUIRE_LEAN4`, Bit 1: `REQUIRE_OMP672`, Bit 2: `REQUIRE_MULTI_ISA`, Bit 3: `REQUIRE_XID0` |
| `24` | `32` | `verifier_binary_sha256` | Exact SHA-256 of pinned pure-OM-2 verifier binary |
| `56` | `32` | `input_shard_sha256` | Exact SHA-256 of immutable work-unit input shard |
| `88` | `32` | `baseline_metric_hash` | SHA-256 of current incumbent record / bound |
| `120` | `8` | `baseline_score_q32` | Fixed-point `Q32.32` incumbent bound to strictly beat |
| `128` | `8` | `min_delta_q32` | **Anti-epsilon farming floor:** minimum strict improvement delta (`Q32.32`) required per payout (rejects trivial `1e-9` bumps with `rc=43`) |
| `136` | `8` | `credit_reward` | `u64` deterministic `OMDN01` ledger credits minted on valid settlement |
| `144` | `4` | `max_settlements` | **Anti-epsilon farming cap:** maximum number of payouts allowed on this `bounty_id` before auto-closing (`rc=44` once exhausted) |
| `148` | `4` | `expiry_epoch` | Logical `OMBS01` epoch ceiling (`0` = open-ended) |
| `152` | `32` | `issuer_ed25519_pub` | 32-byte RFC 8032 Ed25519 public key of bounty issuer |
| `184` | `64` | `issuer_ed25519_sig` | Ed25519 signature over bytes `[0..184)` |
| `248` | `8` | `mirror_magic_rev` | Exact ASCII `"10NBMO\0\0"` (dual-magic integrity check) |

## 3. Mirror Index TSV (`GET /bounties/ombn01_index.tsv` on `:8080`)

Served read-only by `omega-forge-mirror` (`GET`/`HEAD` only, `..` -> `403`):

```tsv
# bounty_id	domain	queue	verifier_sha256	input_shard_sha256	predicate	credit_reward	manifest_path
1001	YANG_MILLS_SU3	A	<sha256>	<sha256>	canyon_upper_lt_15_and_0sorry	10000	/bounties/1001.ombn
1002	YANG_MILLS_SU3	A	<sha256>	<sha256>	L16_bipartite_peeling_3way_closure	10000	/bounties/1002.ombn
2001	SCOREBOARD_COMB	B	<sha256>	<sha256>	LABS_N_gt_537_new_merit_record	5000	/bounties/2001.ombn
2002	SCOREBOARD_COMB	B	<sha256>	<sha256>	CAN_t_v_strictly_below_colbourn	5000	/bounties/2002.ombn
2003	SCOREBOARD_COMB	B	<sha256>	<sha256>	SDS_new_witness_or_nonexist_lean4	5000	/bounties/2003.ombn
3001	SILICON_QUAL	C	<sha256>	<sha256>	amd_cdna3_gfx942_repro5min_pass	8000	/bounties/3001.ombn
3002	SILICON_QUAL	C	<sha256>	<sha256>	intel_xe3_or_rv64_repro5min_pass	8000	/bounties/3002.ombn
```

## 4. Candidate Submission Envelope (`OMSUB01`) & Fail-Closed Settlement

An untrusted worker submits `(bounty_id, worker_ed25519_pub, candidate_witness, omp_capsule_672B, lean4_proof_optional, worker_ed25519_sig)`.

`credit_ledger.om` executes the following **strict offline fail-closed pipeline** before minting any `OMDN01` receipt:

1. **Header & Signature Check:** Verify `OMBN01` dual magic (`OMBN01` / `10NBMO`), issuer Ed25519 signature, and worker Ed25519 signature. **1-bit tamper -> `exit 61`, `forged_credit=0`.**
2. **Replay & Duplicate Refusal:** Look up `(bounty_id, sha256(candidate_witness))` in the append-only anti-replay log. **Duplicate/replay -> `rc=409`, `forged_credit=0`.**
3. **Capsule Integrity:** Verify `omp_capsule_672B` has exact length `672 B`, `OMSC01`/`10CSMO` dual magic, and matching witness SHA-256. **Mismatch -> `exit 15`.**
4. **Deterministic Verifier & Anti-Epsilon Farming Guard:** Confirm pinned `verifier_binary_sha256`, run verifier in read-only sandbox against `(input_shard, candidate_witness)`. Verify `settled_count < max_settlements` (**cap exhausted -> `rc=44`, refused**), and verify `score_q32` strictly improves upon `baseline_score_q32` by at least `min_delta_q32` (**suboptimal bound -> `rc=42`; trivial `< min_delta_q32` epsilon-farm -> `rc=43`, `forged_credit=0`**).
5. **Formal Gate (when `REQUIRE_LEAN4` set):** `lean -DwarningAsError=true` must exit `0` with `0 sorry`, `0 native_decide`, standard core axioms only (`[propext, Classical.choice, Quot.sound]`), and all broken-model negative controls verified.
6. **Settlement:** Mint signed `OMDN01` credit receipt (`credit_reward`) and advance `baseline_score_q32` atomically.

## 5. First Three Live Public Bounty Queues

- **Queue A (4D $SU(3)$ Yang-Mills Analytic & Peeling):** Outward-rounded pure-OM-2 interval-certifier shards attacking the `[1.1215, 15]` Wave 9 analytic canyon and `L=16` 2-phase bipartite checkerboard peeling ensembles.
- **Queue B (Permissionless Scoreboards):** Open parameter shards for Covering Arrays (`CAN`), LABS (`N > 537`), Signed Difference Sets (`SDS`), and Erdős #302 density crowns—auto-packaging winning witnesses for direct submission to canonical open tables.
- **Queue C (External Silicon Qualification):** Reproducible `omega-drv` + `omega-helix/scripts/repro-5min.sh` qualification bounties for `amd-cdna3` (`gfx942`), `intel-xe3`, `rv64`, and independent DGX Sparks to convert `gpu_silicon=NOT_RUN` cells into independently signed receipts.

## 6. Acceptance Gate (`gate_rung2_bounty.sh`, Target State)

- Cross-ISA bit-exact settlement across the 6 continental `omega-droid-net` exits + Raspberry Pi 5.
- Mandatory negative controls: 1-bit witness tamper (`rc=61`), 1-bit Ed25519 signature flip (`rc=61`), duplicate submission replay (`rc=409`), suboptimal bound (`rc=42`), epsilon-farming `< min_delta_q32` (`rc=43`), exhausted `max_settlements` cap (`rc=44`), corrupted `.omp` (`rc=15`), all yielding **`forged_credit=0`**.
