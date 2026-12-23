# Proof-Carrying Closed-Loop Telemetry Routing in Pure Seeded Omega: Mechanical OSC1IR-to-Lean 4 Lifting, 100% Binary IR Mutant Extinction, and Autonomous OMRC01 Landing on `omega-exit`

**Author:** M. Drake Stapleton  
**Affiliation:** Independent Researcher  
**Disclosure:** I am the sole author and decision-maker for this work; AI engineering assistants were used as non-author implementation and verification tools under my direction, and every machine-checked proof, mutant kill, and hardware measurement was executed and verified directly on my DGX Spark AArch64 host.  
**License:** Apache-2.0 WITH LLVM-exception (code and artifacts); CC BY 4.0 (manuscript text).

## 1. Abstract

Conventional software engineering relies on English prose rules, hand-written formal models that silently drift from compiled binaries, and human or LLM review verdicts detached from execution evidence. In this paper I report the first complete end-to-end execution of a binary-native, proof-carrying engineering loop applied to `omega-exit`, my pure seeded Omega (`OM-2`) encrypted exit appliance. I extract a platform-neutral closed-loop telemetry pool router core (`src/exit_pool_core.om`), lower it via Omega NG (`@ng front-ir`) into a canonical `OSC1IR` binary (`23f2f03afed540f668746ffba367ccc3385c09a130e896282f6e823b575ed620`), mechanically lift all 13 functions (192 basic blocks, 969 ops) directly from the `OSC1IR` binary into Lean 4.36.0 (`proofs/ExitPoolCoreVerified.lean`), and prove 9 safety, monotonicity, backpressure, EWMA telemetry, and failover theorems with `0 sorry`, `0 native_decide`, and standard Lean core axioms only (`propext`, `Classical.choice`, `Quot.sound`). I then execute an automated binary `OSC1IR` mutant collider across all 5 IR mutation classes (`pred_flip`, `const_off1`, `arith_swap`, `branch_invert`, `guard_drop`), achieving **94/94 (100.0%) mutant kills** on native AArch64 silicon. Finally, I wrap the verified core in a 34 KiB static Linux AArch64 router (`bin/omega-exit-pool-a64linux`), measure live `N=1..6` multi-worker scaling (**5.85x** aggregate throughput scaling under per-worker 40 Mbps NIC pacing, **6,410.22 Mbps** unthrottled raw `N=6` peak, **590 us** 4 KiB RPC p99, **96 to 100 KiB** RSS, **0** FD leak, **12/12** lossless `kill -9` worker failover, and live encrypted `OMTN01` HTTPS 200 failover), seal the cryptographically linked `OMIN01`, `OMFB01`, `OMRC01`, and 672-byte `OMSC01` capsules, and land the verified commit autonomously via two-tier `ipl-v2` (`interplane-land 2`, zero `VERDICT_FILE`).

## 2. Scope & Epistemic Boundaries

Every claim in this paper is strictly scoped to directly measured evidence:

| Claim Domain | Scope Label | Verified Evidence |
|---|---|---|
| Binary `OSC1IR` canonicalization & Lean 4 mechanical lifting | `HOST_TESTED` | `ngcheck` + `omega-proc ir-lift` + Lean 4.36.0 (`0 sorry`, `0 native_decide`, core axioms only) |
| Binary `OSC1IR` mutant collider (all 7 core router functions) | `HOST_TESTED` | `94/94` (`100.0%`) `ngcheck`-valid native AArch64 mutants killed |
| Multi-worker `N=1..6` scaling, raw peak, RSS, FD leak, peer-kill failover | `LOCAL_MULTI_WORKER_N1_TO_6_A64LINUX` | Real compiled pure-OM-2 `bin/omega-exit-pool-a64linux` on Spark Linux ARM64 |
| Encrypted `OMTN01` tunnel pool + live `kill -9` failover + SSRF guard | `HOST_TESTED` | Real `omega-exit-server` + `omega-exit-client --mux` + `omega-exit-pool` fetching `https://interplane.io/` (HTTP 200 pre/post kill; loopback SSRF rc=97) |
| Two-tier `OMRC01`-gated `ipl-v2` autonomous landing | `TRIAL_STORE_VERIFIED` | `interplane-land 2` verified on local store; live `~/interplane-store-owner` root delegation requires one Mac `ssh -A` ceremony (`NOT_RUN`) |
| Multi-VM cloud WAN scaling (`N=1..6` geographically distributed VMs) | `LIVE_CLOUD_WAN_DIGITALOCEAN_N1_TO_6` | 6 ephemeral DigitalOcean Ubuntu 24.04 VMs (`nyc3` x2, `tor1` x2, `lon1`, `fra1`) running `bin/omega-exit-server-x86linux` over `OMTN01` encrypted tunnels (`N=1` 31.77 Mbps -> `N=4` 116.97 Mbps / 3.68x -> `N=6` 110.14 Mbps / 3.47x, 6/6 remote kill failover, cloud metadata SSRF `169.254.169.254` refused `rc=97`, 0 droplets left running) |
| GPU workload / GB10 execution | `NOT_RUN` | Pure CPU/network protocol workload (`XID_DELTA=0`, zero GPU interaction) |

## 3. Closed-Loop Telemetry Routing State Machine (`exit_pool_core.om`)

Previously, `omega-exit` picked pool workers using only active stream counts and a fixed 5-second backoff timer. In `src/exit_pool_core.om`, I replace static selection with an integer-only closed-loop telemetry cost function:

```
cost(act, lat_us, errs) = act * 1000 + lat_us + errs * 5000
```

On every completed backend dial, `pc_record_sample` updates the backend's EWMA latency (`lat_new = (3 * lat_old + sample_us) / 4`) and halves its error streak on success (`errs / 2`) or increments it on fault (`errs + 1`). `pc_pick(now)` selects the healthy (`down_until <= now`) backend with minimum composite cost starting from a rotating round-robin cursor; if every backend is marked down, it clears all `down_until` timestamps and recovers losslessly at the cursor.

## 4. Mechanical `OSC1IR -> Lean 4.36.0` Verification & 100% IR Mutant Extinction

Using my pure-OM-2 `omega-proc` binary (`186,596 B` static AArch64 ELF), I lifted `artifacts/exit_pool_core.oir` (`SHA-256 23f2f03afed540f668746ffba367ccc3385c09a130e896282f6e823b575ed620`) directly into Lean 4.36.0 (`proofs/ExitPoolCoreLifted.lean`) and proved 9 theorems in `proofs/ExitPoolCoreVerified.lean`:

1. `omir_identity_bound` (`#print axioms`: `[]`): binds the Lean proof module to the exact `OSC1IR` SHA-256 digest.
2. `pc_cost_exact` (`#print axioms`: `[propext]`): proves exact integer cost computation with zero traps for all `UInt64` inputs.
3. `pc_admit_exact_boundary` (`#print axioms`: `[propext, Classical.choice, Quot.sound]`): proves exact backpressure admission `active < cap` with zero traps.
4. `pc_inc_active_safe_and_exact` (`#print axioms`: `[propext, Classical.choice, Quot.sound]`): proves bounds safety (zero trap 3) and exact counter updates for all `nb <= 64`.
5. `pc_dec_active_saturating_no_underflow` (`#print axioms`: `[propext, Classical.choice, Quot.sound]`): proves zero unsigned underflow at 0 and trap freedom for all `nb <= 64`.
6. `pc_mark_down_exact_backoff` (`#print axioms`: `[propext, Classical.choice, Quot.sound]`): proves exact `now + 5` backoff and error increment with zero traps.
7. `pc_record_sample_ewma_exact` (`#print axioms`: `[propext, Classical.choice, Quot.sound]`): proves exact EWMA update and error decay/increment with zero traps.
8. `pc_pick_empty_safe` (`#print axioms`: `[propext, Classical.choice, Quot.sound]`): proves `nb = 0` returns `0` with zero traps.
9. `pc_pick_telemetry_and_failover` (`#print axioms`: `[propext, Classical.choice, Quot.sound]`): proves lowest-latency preference and lossless all-down recovery on lifted `fn_6`.

**Broken-model negative controls (`broken_model_controls`):** To prove non-vacuity of the Lean 4 theorems, `proofs/ExitPoolCoreVerified.lean` defines two deliberately defective models (`broken_admit_le` using `<=` instead of `<`, and `broken_dec_wrap` omitting the zero-saturation guard) and proves in Lean 4 with zero axioms that `neg_control_broken_admit_refuted` (`1 <= 1` breaks strict `<`) and `neg_control_broken_dec_underflows` (`0 - 1 != 0`) are refuted.

Verbatim Lean 4.36.0 `#print axioms` output (`artifacts/lean4_axioms.txt`):

```
'ExitPoolCoreLifted.omir_identity_bound' does not depend on any axioms
'ExitPoolCoreLifted.pc_cost_exact' depends on axioms: [propext]
'ExitPoolCoreLifted.pc_admit_exact_boundary' depends on axioms: [propext, Classical.choice, Quot.sound]
'ExitPoolCoreLifted.pc_inc_active_safe_and_exact' depends on axioms: [propext, Classical.choice, Quot.sound]
'ExitPoolCoreLifted.pc_dec_active_saturating_no_underflow' depends on axioms: [propext, Classical.choice, Quot.sound]
'ExitPoolCoreLifted.pc_mark_down_exact_backoff' depends on axioms: [propext, Classical.choice, Quot.sound]
'ExitPoolCoreLifted.pc_record_sample_ewma_exact' depends on axioms: [propext, Classical.choice, Quot.sound]
'ExitPoolCoreLifted.pc_pick_empty_safe' depends on axioms: [propext, Classical.choice, Quot.sound]
'ExitPoolCoreLifted.pc_pick_telemetry_and_failover' depends on axioms: [propext, Classical.choice, Quot.sound]
'ExitPoolCoreLifted.neg_control_broken_admit_refuted' does not depend on any axioms
'ExitPoolCoreLifted.neg_control_broken_dec_underflows' does not depend on any axioms
```

Running `omega-proc ir-mutate` across all 7 core functions (`fn 0..6`) produced **94** `ngcheck`-valid binary `OSC1IR` mutants across all 5 classes (`pred_flip`, `const_off1`, `arith_swap`, `branch_invert`, `guard_drop`). Every mutant was compiled via `@ng a64` to native AArch64 machine code and executed against the pure-OM-2 oracle: **94/94 killed (100.0%, 0 survived)**.

## 5. Live Spark AArch64 `N=1..6` Scaling & Encrypted `OMTN01` Failover Results

Measured directly on DGX Spark Linux AArch64 (`bin/omega-exit-pool-a64linux`, `34 KiB` static ELF) across 24 concurrent 128 KiB bidirectional echo streams (6 MiB total per run) with per-worker 40 Mbps NIC pacing:

| Workers (`N`) | Bidirectional Throughput | Scaling vs `N=1` | p50 Latency | p99 Latency | Peak RSS | FD Delta |
|---|---|---|---|---|---|---|
| 1 | 79.62 Mbps | 1.00x | 301.6 ms | 342.7 ms | 96 KiB | 0 |
| 2 | 158.85 Mbps | 2.00x | 150.6 ms | 168.8 ms | 100 KiB | 0 |
| 3 | 236.21 Mbps | 2.97x | 101.9 ms | 114.9 ms | 100 KiB | 0 |
| 4 | 310.10 Mbps | 3.89x | 78.4 ms | 85.4 ms | 100 KiB | 0 |
| 5 | 314.50 Mbps | 3.95x | 54.1 ms | 81.2 ms | 96 KiB | 0 |
| 6 | 465.52 Mbps | 5.85x | 52.1 ms | 53.7 ms | 96 KiB | 0 |

Unthrottled `N=6` raw throughput reached **6,410.22 Mbps** (`801.3 MB/s`) with **590 us** 4 KiB RPC p99, **100 KiB** peak RSS, **0** FD leak, and **12/12** lossless requests after hard-killing Worker 0. Under full mutual-Ed25519 + X25519 + ChaCha20-Poly1305 `OMTN01` encryption (`N=2` `omega-exit-server` + `omega-exit-client --mux` behind `omega-exit-pool-a64linux`), live HTTPS requests to `https://interplane.io/` returned **HTTP 200** pre-kill and **2/2 HTTP 200** immediately after `kill -9` of Worker 0, while loopback SSRF (`http://127.0.0.1:22/`) was strictly refused (`rc=97`).

### 5.2 Live Multi-Region DigitalOcean Cloud WAN `N=1..6` Scaling (`LIVE_CLOUD_WAN_DIGITALOCEAN_N1_TO_6`)

Deploying `bin/omega-exit-server-x86linux` onto 6 ephemeral DigitalOcean VMs across 4 datacenters on 2 continents (`nyc3` 38.7 ms RTT, `tor1` 48.2 ms RTT, `nyc3` 39.1 ms RTT, `tor1` 31.8 ms RTT, `lon1` 106.0 ms RTT, `fra1` 120.3 ms RTT) immediately uncovered a real production bug that loopback testing missed: `src/util.om` (`ul_ip_is_safe_unicast`) previously rejected direct public unicast VPS IPs (`code=12`) on `omega-exit-server`. I fixed this cleanly via `ul_ip_is_bindable_server` / `ul_parse_server_addr` (keeping `0.0.0.0`, `169.254.0.0/16`, and `224.0.0.0+` strictly blocked `rc=12` and keeping `omega-exit-client` strictly loopback/RFC1918/Tailscale-only).

Over live public Internet `OMTN01` encrypted tunnels fetching `12 x 2 MB = 24 MB` concurrent HTTPS payloads (`https://speed.cloudflare.com/__down?bytes=2000000`) per `N`:

| Remote Cloud VMs (`N`) | Regions | OK Streams | Aggregate Throughput | Scaling vs `N=1` | p50 Latency | p99 Latency | Pool RSS | FD Delta |
|---|---|---|---|---|---|---|---|---|
| 1 | `nyc3` | 12/12 | 31.77 Mbps | 1.00x | 5,863.6 ms | 6,038.9 ms | 96 KiB | 0 |
| 2 | `nyc3, tor1` | 12/12 | 64.00 Mbps | 2.01x | 2,836.5 ms | 2,996.4 ms | 96 KiB | 0 |
| 3 | `nyc3, tor1, nyc3` | 12/12 | 78.97 Mbps | 2.49x | 2,003.8 ms | 2,428.7 ms | 100 KiB | 0 |
| 4 | `nyc3, tor1, nyc3, tor1` | 12/12 | 116.97 Mbps | 3.68x | 1,475.2 ms | 1,638.9 ms | 96 KiB | 0 |
| 5 | `nyc3, tor1, nyc3, tor1, lon1` | 12/12 | 88.56 Mbps | 2.79x | 1,122.7 ms | 2,166.7 ms | 100 KiB | 0 |
| 6 | `nyc3, tor1, nyc3, tor1, lon1, fra1` | 12/12 | 110.14 Mbps | 3.47x | 1,286.1 ms | 1,738.2 ms | 100 KiB | 0 |

Notice the real trans-Atlantic tail-straggler physics when adding `lon1` (106 ms RTT) and `fra1` (120 ms RTT) to the 4 North American VMs: North American scaling peaks at **116.97 Mbps (3.68x)** across `N=4`, while adding trans-Atlantic VMs drops median latency to **1,122.7 ms** at `N=5` and sustains **110.14 Mbps (3.47x)** at `N=6` with **100 KiB** pool RSS and **0** FD leak. Hard-killing `omexitd` on `nyc3` mid-service yielded **6/6 HTTP 200** lossless failover across the 5 surviving VMs, and querying DigitalOcean's cloud metadata endpoint (`http://169.254.169.254/metadata/v1/`) through the live exit VMs was strictly refused (`rc=97`). All 6 ephemeral droplets were destroyed automatically on exit (0 remaining).

## 6. Sealed Cryptographic Artifact Chain

- **`OMIN01` (256 B intent capsule):** `d5885213e8c9fcded11c506b1ebb64684865366430e74baf819c459da35904fd`
- **`OMFB01` (256 B signed telemetry frame):** `53d0c089ed9c1c1ea54f2a9354d27cac90bfdcb0667706ba3c37416569387a97`
- **`OMRC01` (512 B Ed25519-signed proof receipt):** `6e31fed3a7005931262abd04312281069c1b1917ba108dc6c8729f44781d96eb`
- **`OSC1IR` canonical IR (`exit_pool_core.oir`):** `23f2f03afed540f668746ffba367ccc3385c09a130e896282f6e823b575ed620`
- **`OMSC01` (672 B Omega Principia capsule):** `b36e1dd5f6ff918c7d6cd558cca41a34895d3d6e1e23a52c2d52699624f43129` (`verify-capsule PASS`; 1-bit tamper `rc=61`)
