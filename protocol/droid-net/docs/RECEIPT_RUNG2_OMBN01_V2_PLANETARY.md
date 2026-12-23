# Rung 2 Planetary Verification Receipt — Zero-Trust `OMBN01` v2 Sandboxed Collider + `OMZG01` FRI STARK Fold

- **Date (UTC):** `2026-12-10`
- **Repository:** `omega-droid-net` (`100%` Pure Seeded `OM-2`, zero C/gcc, zero libc, zero Python in core engines)
- **Zero-Trust `OMBN01` v2 Engine:** `src/bounty_market_ombn01.om` (`omega-inspector scan --strict`: `rc=0 CLEAN`, `reg_over=0`, `unbounded_while=0`)
  - Removes caller-supplied integer `score_q32` trust completely (`settle` accepts 9 domain args, zero caller score arg).
  - Enforces pinned `verifier_binary_sha256` (`rc=62`) and pinned `input_shard_sha256` (`rc=62`), runs the pinned pure-OM-2 verifier inside an OS zero-write sandbox (`pipefds`, `fork`, `umask 0777`, kernel `prlimit64` `RLIMIT_FSIZE=0` & `RLIMIT_CORE=0`, `/dev/null` stdin/stderr, bounded timeout), rejects non-zero verifier exits or missing `SCORE_Q32=` stdout (`rc=63`, `forged_credit=0`), and mints RFC 8032 Ed25519 `OMDN01` credit receipts.
- **Lean 4 Proof (`proofs/Ombn01Settlement.lean`):** Verified on **Lean `4.36.0`** (`-DwarningAsError=true`), `sorry_count: 0`, `native_decide_count: 0`, `#print axioms: [propext, Quot.sound]` (`16/16` theorems audited: `14/16` axiom-free `[]`, `2/16` `[propext, Quot.sound]`; `5` general theorems including `caller_claimed_score_ignored` + `10` broken-model negative controls including `neg_ctrl_forged_claimed_score`, `neg_ctrl_verifier_nonzero_exit`, `neg_ctrl_input_shard_mismatch` + `1` positive witness).
  - `#print axioms OmegaDroidNet.OMBN01.rejected_mints_zero`: `[]` (no axioms)
  - `#print axioms OmegaDroidNet.OMBN01.caller_claimed_score_ignored`: `[]` (no axioms)
  - `#print axioms OmegaDroidNet.OMBN01.neg_ctrl_forged_claimed_score`: `[]` (no axioms)
  - `#print axioms OmegaDroidNet.OMBN01.admit_enforces_progress_and_cap`: `[propext, Quot.sound]`
  - `broken_model_controls`: `neg_ctrl_tampered_sig`, `neg_ctrl_verifier_mismatch`, `neg_ctrl_input_shard_mismatch`, `neg_ctrl_verifier_nonzero_exit`, `neg_ctrl_forged_claimed_score`, `neg_ctrl_bad_omp`, `neg_ctrl_replay`, `neg_ctrl_replay_log_full`, `neg_ctrl_epsilon_farm`, `neg_ctrl_max_settlements` (10/10 refuted, `mintedCredits = 0`).
- **Cryptographic Parameter Floors (2026-11-28 Audit Compliant):**
  - **RLWE/BFV (`OMFHE-GENE`):** `scheme=RLWE_BFV`, `ring_degree=4096`, `ring_dimension=4096`, `log2_q=108` (`<= 109` HES v1.1 128-bit ceiling), `sigma=3.2`, `secret=ternary`, `plaintext_modulus=257`, `depth=2`, `claims_crypto_security=true`.
  - **ZK-STARK (`OMZG01`, `279,360 B`):** `scheme=ZK_STARK_FRI`, Goldilocks `p=2^64-2^32+1`, `field_bits=64`, `extension_degree=2`, `challenge_bits=128`, `trace_n=256`, `lde_n=8192`, `blowup_factor=16`, `fri_rounds=9`, `fri_queries=44`, `pow_grinding_bits=16`, `conjectured_soundness_bits=128`, `proven_johnson_bits=104`, `claims_crypto_security=true`.
- **Hardware & Network Scope:** `CPU_ONLY` across **7 live GCP `x86_64` regions (5 continents)** + **Raspberry Pi 5 `hub` (`aarch64`)** + **DGX Spark Grace CPU (`aarch64`, `0%` GB10)** + **MacBook (`a64macos`)**. Queue C `3001` (`amd-cdna3` MI300X) manifest is issued and pinned, with live MI300X silicon execution honestly marked **`NOT_RUN`** (no physical MI300X host attached).

## 1. Pure-OM-2 Domain Verifiers (`omega-inspector scan --strict CLEAN`, 0 C/Python)

| Queue / Bounty | Verifier Source | `omega-inspector --strict` | `a64linux` / `x86linux` | Verified Mathematical Invariant |
|---|---|---|---:|---|
| Queue A `1001` | `src/verifiers/ver_1001_ym_canyon.om` | `rc=0 CLEAN` | `3.8K / 19K` | Contiguous outward-rounded Yang-Mills `[1.121, 15.000]` positive mass-gap lower bound |
| Queue A `1002` | `src/verifiers/ver_1002_ym_peeling.om` | `rc=0 CLEAN` | `4.1K / 22K` | `L=16` bipartite checkerboard parity & FNV-1a exact witness digest |
| Queue B `2001` | `src/verifiers/ver_2001_labs.om` | `rc=0 CLEAN` | `4.2K / 22K` | Exact aperiodic autocorrelation sidelobe energy $E(s)$ & merit factor $10^4 N^2 / (2E)$ |
| Queue B `2002` | `src/verifiers/ver_2002_ca.om` | `rc=0 CLEAN` | `3.7K / 20K` | Exhaustive `4 * k*(k-1)/2` pairwise coverage verification for `CA(R; 2, 16, 2)` |
| Queue C `3002` | `src/verifiers/ver_3002_wx_x86.om` | `rc=0 CLEAN` | `4.4K / 24K` | Live `W^X` `x86_64` `maps_rwx_count=0`, `wx_diffs=0`, `poison_exec=0`, `exec_digest=0xdb8e60de94fbb2de` |
| Worker | `src/verifiers/shard_worker_om2.om` | `rc=0 CLEAN` | `10K / 66K` | Pure-OM-2 sharded LABS/CA/YM search worker |

## 2. Live 5-Continent Sharded Discovery & Zero-Trust `OMBN01` v2 Settlement (7 GCP Regions + Pi 5 `hub`)

All `6/6` persistent exits (`headscale-exit-or`, `omega-exit-{ca,eu,jp,au,br}`) served `/bounties/ombn01_index.tsv` with **`HTTP 200`**, refused `/../etc/passwd` with **`HTTP 403`**, and remained **`active,active,active,active`** (`omega-droid,omega-exit,omega-forge-mirror,omega-wormhole`).

| Node (`Zone` / ISA) | Settled Bounties (Zero-Trust Sandboxed Verifier `SCORE_Q32`) | Partition / Byzantine Control | `OMZG01` STARK Response SHA-256 (`410,432 B`) |
|---|---|---|---|
| `privacyvpn` (`us-central1-c`, `x86_64`) | `2001` LABS `39725` (`+4725`); `3002` `W^X` `2800000` (`+800000`) | `sk_accessed=0`, `wx_diffs=0` | `bd98b0db18095cab...76c7fdd` |
| `headscale-exit-or` (`us-west1-b`, `x86_64`) | `2001` LABS `45899` (`+10899`); `1001` YM `80200` (`+5200`) | `sk_accessed=0` | `bd98b0db18095cab...76c7fdd` |
| `omega-exit-ca` (`northamerica-northeast1-a`, `x86_64`) | `2001` LABS `42752` (`+7752`); `2002` CA `88000` (`+3000`) | `sk_accessed=0` | `bd98b0db18095cab...76c7fdd` |
| `omega-exit-eu` (`europe-west4-a`, `x86_64`) | `2001` LABS `43413` (`+8413`); `3002` `W^X` `2800000` (`+800000`) | `sk_accessed=0`, `wx_diffs=0` | `bd98b0db18095cab...76c7fdd` |
| `omega-exit-jp` (`asia-northeast1-a`, `x86_64`) | `2001` LABS `39446` (`+4446`); `2002` CA `88000` (`+3000`) | **Partitioned -> `OMAE03` Healed**; Byz `62/63/61` (`forged_credit=0`) | `bd98b0db18095cab...76c7fdd` |
| `omega-exit-au` (`australia-southeast1-a`, `x86_64`) | `2001` LABS `47452` (`+12452`); `1001` YM `80600` (`+5600`) | Byz `62/63/61` (`forged_credit=0`) | `bd98b0db18095cab...76c7fdd` |
| `omega-exit-br` (`southamerica-east1-a`, `x86_64`) | `2001` LABS `45160` (`+10160`); `1002` Peeling `1537500` (`+137500`) | **Partitioned -> `OMAE03` Healed** | `bd98b0db18095cab...76c7fdd` |
| `pi5-hub` (`aarch64` LAN -> WAN `:8080`) | `2001` LABS **`61493`** (`+26493`, $F=6.1493$); `2002` CA `88000` (`+3000`) | `sk_accessed=0`, cross-ISA exact | `bd98b0db18095cab...76c7fdd` |

## 3. `OMZG01` Planetary STARK Fold & 3-Platform Offline Ed25519 Verification

- **Planetary Proof Fold:** `R12_PLANETARY_PROOF_FOLD PASS: regions=7 resp_bytes=410432 parity_7of7=exact forged_credit=0 planetary_root=0xd34282ceaed85e74 digest64=0x16d855c54118a958`.
- **Cross-ISA `x86_64 == aarch64` STARK Parity:** `7/7` GCP `x86_64` == Pi 5 `hub` `aarch64` (`resp_sha256=bd98b0db18095cab1515f4878b1ca846bd10797502c83e8940de8af1276c7fdd`, `stark_proof_sha256=0372e6945d1e2d1aad448e0aaf37905315e84403e36483c6f6130385dd54f0de`).
- **MacBook `blind-client-verify`:** `stark_verified_before_decrypt=1`, `0/4096` mismatches, `noise_budget_bits=51`, `verify_us=109741`; 1-bit tamper rejected **`rc=61`** before decryption (`forged_credit=0`).
- **3-Platform Offline RFC 8032 Ed25519 Verification (`16/16` receipts):**
  - **MacBook (`a64macos`):** `verified=16 rejected=0`; 1-bit tamper -> `verified=15 rejected=1` (`rc=1`).
  - **DGX Spark (`a64linux`):** `verified=16 rejected=0`; 1-bit tamper -> `verified=15 rejected=1` (`rc=1`).
  - **Raspberry Pi 5 `hub` (`a64linux`):** `verified=16 rejected=0`; 1-bit tamper -> `verified=15 rejected=1` (`rc=1`).
- **10/10 Live Negative Controls on Spark Linux (`forged_credit=0`):** `tamper=61`, `verifier_sha=62`, `input_shard_sha=62`, `verifier_exec_failed=63`, `suboptimal=42`, `extra_forged_score_arg=2`, `replay=49`, `max_cap=44`, `bad_omp=15`, `replay_full=50`.
- **Teardown & Persistent Mesh Hygiene:** `REMAINING_TMP=0` across all `7/7` GCP VMs + Pi 5; all `6/6` persistent exits `omega-droid,omega-exit,omega-forge-mirror,omega-wormhole = active,active,active,active`; `bin/SHA256SUMS.txt` `10/10 OK`.
