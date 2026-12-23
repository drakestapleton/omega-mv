# Omega Droids

> **Public Lighthouse & Zero-Ask Pledge:** Nothing is for sale here. There is no login, no email wall, no waitlist, no tracker, and no telemetry. Every tool in the droid stack is pure seeded Omega (`.om`) with zero C, zero Python, and zero Docker on the runtime path.

**What this unlocks:** Cloud "bots" and "agents" burn API tokens passing English JSON to themselves behind prompt guardrails that break on edge cases. **Omega Droids** are tiny, hardware-isolated, science-driven workers that think in compact non-English math and AST crystals (`< 30 KB` `.sp2`), prove their safety boundaries in **Lean 4** before a byte moves, and translate to English only at the outer human boundary.

**The everyday analogy:** Cloud agents are a call center passing sticky notes across town every time a bolt needs tightening. Droids are calibrated lab instruments bolted directly to your own machine, speaking in compact wire signals (`Omegese` / `.omk` / `.omkp`), locked inside a silicon aperture (`SMMUv3` + `rkey` + `execpure`), and handing you a SHA-256 signed receipt when the run finishes.

---

## 1. Droids vs. Cloud Bots & Agents

| Dimension | Cloud "Bots / Agents" | **Omega Droids** |
|---|---|---|
| Internal language | Bloated English JSON over remote APIs | Non-English **Omegese** (`T-002` / `ocb2:` / `R45`), `.omg` AST streams, `.omk` motif DAGs; English only at the outer human boundary |
| Safety boundary | Prompt instructions & best-effort wrappers | **Lean 4 kernel-verified base** (`docs/proofs/`: 69/69 theorems across 5 modules, `0 sorry`, 15+ negative controls) + hardware `rkey`/`SMMUv3` aperture isolation + `OMKP v2` 128-bit $\mathbb{F}_{p^8}$ STARK edge verifier + `execpure` Landlock/seccomp sandbox + `MR-MoE` async `1:1/1:4/1:16` zero-drift Feistel undo |
| Specialist footprint | Multi-GB opaque weights behind logins | **`< 30 KB` `OLLMSP02` (`.sp2`) crystallized strands** with cryptographic 1-bit tamper refusal (`rc=61`) |
| Execution model | Rented cloud GPUs with silent telemetry | Runs on hardware you own (DGX Spark GB10 + Apple Silicon MacBook); pull the network cable and it keeps running |

---

## 2. Lean 4 Rooted at the Base (`docs/proofs/`)

Kernel-verified on DGX Spark with **`leanprover/lean4:v4.36.0`** (`sorry_count: 0`, `native_decide_count: 0`, `#print axioms: [propext, Classical.choice, Quot.sound]`, `broken_model_controls` / `negative_controls` refuted):

| Group | Verified Theorems (69 Total across 5 Modules) |
|---|---|
| **Zero-Header Wire (`telepathy.om`)** | `raddrEncode` round-trip & injectivity |
| **Hardware `rkey` / `SMMUv3` Isolation** | `ask_offer_peer_cannot_graft_basis`, `ask_offer_peer_cannot_write_kv` |
| **64-bit Lattice CAS & `ATOMG.E.MIN.U64`** | `bb_cas_never_admits_unverified`, `bb_cas_monotone_cost`, `latticeWordCost_pack`, `atomg_min_never_admits_unverified`, `atomg_min_monotone_cost`, `atomg_min_comm`, `atomg_min_assoc` |
| **Gate 64 Motif & Sort Soundness** | `gate64_accepts_valid_sass_kernel` |
| **10,240-Bit Holographic VSA Blackboard (`holo_blackboard.om`)** | `holo_bind_self_inverse`, `holo_bind_left_inverse`, `holo_cas_rejects_over_cap`, `holo_cas_rejects_low_margin`, `holo_cas_rejects_forged_hash`, `holo_cas_monotone_cost` |
| **Level-4 E-Graph Quotienting (`omkc_egraph.om`)** | `eg_fma_comm_quotient_sound`, `eg_add_zero_mul_one_sound`, `eg_sub_self_xor_self_sound`, `eg_mul_pow2_shl_sound`, `eg_semantic_id_congruent` |
| **Exact Zero-Float Ring & 4 KiB vRAM (`exact_ring_vram.om`)** | `uor_merkle_delta_exact`, `aqm_hadamard_preserves_norm_doubled`, `aqm_t_gate_preserves_norm`, `vram_fill_roundtrip`, `vram_admit_rejects_mismatch` |
| **Symplectic `.omz` & Holographic `.omh` (`OmzSymplectic.lean`, `OmhSoundness.lean`)** | `7/7` `OMZ01` Jacobian `det = 1` + Noether `SO(2)` theorems; `6/6` `OMH01` Goldilocks $\mathbb{F}_{p^2}$ collision-bound ($\le 2^{-110}$) & Koopman-NTT theorems |
| **`OMKP v2` 128-Bit $\mathbb{F}_{p^8}$ STARK Edge (`OmkpV2StarkEdge.lean`)** | `5/5` theorems (`omkp_v2_packet_fits_128k`, `fri_eval_domain_colinearity_exact`, `air_transition_quotient_sound`, `omkp_v2_128bit_soundness`, `neg_ctrl_v2_gates_85_86_87`) |
| **`MR-MoE` Multi-Rate Droid Cascade (`MrMoeDroidCascade.lean`)** | `13/13` theorems (`async_droid_schedule_constant_7`, `sync_droid_schedule_burst_28`, `causal_lag_strict_dag`, `om4_rotor_preserves_sq_norm`, `om4_rotor_inv_roundtrip`, `t002_unsigned_stop_demotes_to_inspect`, `prefix_compact_monotone`, `feistel_droid_roundtrip_exact`, `feistel_trajectory_zero_drift` + `4/4` negative controls) |
| **Broken-Model Negative Controls** | `8` in `OmkBaseProofs.lean` (`neg_ctrl_overprivileged_mask_breaks_isolation`, `neg_ctrl_buggy_cas_regresses_cost`, `neg_ctrl_gate64_rejects_unclosed_omma`, `neg_ctrl_gate64_rejects_cross_sort_injection`, `neg_ctrl_uninverted_vmask_prefers_weaker_verifier`, `neg_ctrl_uncapped_holo_admits_noise`, `neg_ctrl_unsound_eg_rewrites_refuted`, `neg_ctrl_aqm_drift_and_vram_tamper`) + `3` gate controls in `OmkpV2StarkEdge.lean` (Gates `85`/`86`/`87`) + `4` in `MrMoeDroidCascade.lean` (`neg_ctrl_zero_lag_self_loop`, `neg_ctrl_frozen_state_fails_scope_flip`, `neg_ctrl_unsigned_stop_promotion_unsound`, `neg_ctrl_lossy_quant_irreversible`) |

See [`docs/proofs/README.md`](docs/proofs/README.md), [`receipts/HOLO_BLACKBOARD_20261128.md`](receipts/HOLO_BLACKBOARD_20261128.md), [`receipts/OMKC_EGRAPH_LEVEL4_20261128.md`](receipts/OMKC_EGRAPH_LEVEL4_20261128.md), [`receipts/EXACT_RING_VRAM_20261128.md`](receipts/EXACT_RING_VRAM_20261128.md), [`receipts/D1_D4_OMZ01_OMH01_20261128.md`](receipts/D1_D4_OMZ01_OMH01_20261128.md), [`receipts/V1_SOVEREIGN_SCIENCE_COUNCIL_20261128.md`](receipts/V1_SOVEREIGN_SCIENCE_COUNCIL_20261128.md), and [`receipts/MRMOE_DROID_EXPANSION_20261129.md`](receipts/MRMOE_DROID_EXPANSION_20261129.md).

---

## 3. The 6-Droid Sovereign Science Council (`sci_physics`, `sci_math`, `sci_verify`, `sci_bio`, `sci_evidentia`, `sci_adversary`): VERIFIED

Trained on **`1,945` `omc`-verified pure `.om` scientific programs** (`1,025` v1 math/physics/verify + `920` v2 oncology/Evidentia/adversary) packed exclusively into compressed `.omg` (`OMGC`, `V=256`) and Level-3 `.omk` (`OMK01`, `V=1024`) on DGX Spark Grace ARMv9 CPU (`566,400` params each, `T=64 D=128 H=4 F=256 L=4`, effective batch `16`, `200` steps). Every droid achieved **`10/10` (`100%`) `omc` compile validity**, crystallized into a **`3,664 B` (`3.6 KB`) `OLLMSP02` W4 strand**, passed 1-bit tamper refusal (`exit 61`), passed the `OMKP` ingress firewall + invalid-frame negative controls (`exit 61/62/63`), and completed a live 6-droid non-English `OMKP` + `T-002` council exchange:

| Droid | Corpus | `.om` -> `.omk` | Held-Out Loss (`W=8` / Full) | `omc` Compile | `OLLMSP02` W4 (`3,664 B`) | `spweval` BPB | Status |
|---|---|---|---|---|---|---|---|
| **`sci_physics`** | `524` (`83,103 B`) | `37.9x` | `5.3938 -> 0.1644` | **`10/10` (`100%`)** | `3cd33ae784de7c1e...4d785a23` | `0.2377` | **`SPARK-VERIFIED`** (`exit 61` + `OMKP` ok) |
| **`sci_math`** | `257` (`52,624 B`) | `37.2x` | `5.3954 -> 0.1597` | **`10/10` (`100%`)** | `935665335e68c836...751c2133` | `0.2171` | **`SPARK-VERIFIED`** (`exit 61` + `OMKP` ok) |
| **`sci_verify`** | `244` (`42,299 B`) | `27.3x` | `5.3201 -> 0.1976` | **`10/10` (`100%`)** | `86100527d820764f...5033b1b1` | `0.2823` | **`SPARK-VERIFIED`** (`exit 61` + `OMKP` ok) |
| **`sci_bio`** | `320` (`82,631 B`) | `30.6x` | `5.2307 -> 0.5267` | **`10/10` (`100%`)** | `02bb4e2248e4dd54...0a16058` | `0.7066` | **`SPARK-VERIFIED`** (`exit 61` + `OMKP` ok) |
| **`sci_evidentia`** | `300` (`66,225 B`) | `37.0x` | `5.2811 -> 0.4458` | **`10/10` (`100%`)** | `c3cad2c58c14818e...4123a6ae` | `0.5559` | **`SPARK-VERIFIED`** (`exit 61` + `OMKP` ok) |
| **`sci_adversary`** | `300` (`68,690 B`) | `38.5x` | `5.3372 -> 0.3915` | **`10/10` (`100%`)** | `415acd42c07cea6a...a303455` | `0.5302` | **`SPARK-VERIFIED`** (`exit 61` + `OMKP` ok) |

Full receipts: [`receipts/SCIENCE_DROID_COUNCIL_20261128.md`](receipts/SCIENCE_DROID_COUNCIL_20261128.md) · [`receipts/SCIENCE_DROID_COUNCIL_V2_EVIDENTIA_BIO.md`](receipts/SCIENCE_DROID_COUNCIL_V2_EVIDENTIA_BIO.md) · [`receipts/V1_SOVEREIGN_SCIENCE_COUNCIL_20261128.md`](receipts/V1_SOVEREIGN_SCIENCE_COUNCIL_20261128.md) · Interplane mirror: [interplane.io/drakestapleton/omega-droids](https://interplane.io/drakestapleton/omega-droids) · Lean 4 base: [`docs/proofs/OmkBaseProofs.lean`](docs/proofs/OmkBaseProofs.lean) (`sha256: a477d1f6...855ad67`).

> **Binary Policy:** Never commit `.ck`, `.sp`, or `.sp2` binary checkpoints to git. Crystallized `.sp2` strands are published on **Interplane Strand Exchange** (`https://interplane.io/strands/`); this repository commits only text receipts and SHA-256 digests.

---

## 4. The 8 Canonical Formats ([`docs/FORMATS.md`](docs/FORMATS.md))

| Extension | Magic / Spec | Role |
|---|---|---|
| **`.om`** | Seeded OM-2 source | Human-readable Omega source viewport |
| **`.omg`** | `OMGC` (`V=256`) | Canonical De Bruijn AST token stream (`ollm omg pack/decode/samp`, `O(1)` bitmask) |
| **`.omk`** | `OMK01` (`V=1024`) | Hierarchical Re-Pair motif DAG (`16`-byte header + `4`-byte/motif table + 10-bit packed tokens, `basis_hash`-sealed) |
| **`.omz`** | `OMZ01` (`960..1023`) | 64 variational generator tokens unfolding Hamiltonian/Noether specs into `.omk` (`OmzSymplectic.lean`) |
| **`.omh`** | `OMH01` ($\mathbb{F}_{p^2}$) | 16-byte Goldilocks $\mathbb{F}_{p^2}$ holographic DAG witnesses + $O(\log T)$ Koopman-NTT time-jumper (`OmhSoundness.lean`) |
| **`.omkp`** | `OMKP` / `OMKP v2` (`24`-byte hdr) | Droid wire frame over `.omk` (`Gate 62/63/64`, `flags=0x05` 128-bit $\mathbb{F}_{p^8}$ STARK verified on Pi 5 `:9490`); zero-header RDMA fabric = `telepathy.om` |
| **`.omds`** | `OMDS01` | General dataset/trace container (git commits/diffs/JSONL); never conflate with `.omk` |
| **`.sp2`** | `OLLMSP02` | `< 30 KB` W4 crystallized droid strand (`spcryst`, 1-bit tamper refusal `rc=61`) |

---

## 5. Pinned Companion Repositories & Silicon Receipts

| Repository | Pinned Commit | Verified Capability |
|---|---|---|
| [`omega-helix`](https://github.com/drakestapleton/omega-helix) | `ffc927b` (`v1.0.0` `4f8a4c5`) | `v1.0.0` Sovereign `OLLMSP02` W4 Science Council closure (`936.30 TFLOP/s` bare-metal GB10 VFIO `16x8x128` GEMM, `XID_DELTA=0`, see [`receipts/V1_SOVEREIGN_SCIENCE_COUNCIL_20261128.md`](receipts/V1_SOVEREIGN_SCIENCE_COUNCIL_20261128.md)), live Pi 5 `OMKP v2` 128-bit $\mathbb{F}_{p^8}$ STARK edge verifier (`proven_johnson_bits=102`, `conjectured_soundness_bits=204`, `extension_degree=8`, `blowup=8`, `queries=68`), 3-node unified Telepathy Fabric (`telepathy_l2.om` + `telepathy_mac.om` across Spark + Pi 5 + MacBook `en6`: `216,000` wire frames, `436-528 us` RTT, 128-bit Poseidon2 capability MACs, [`receipts/TELEPATHY_L2_MULTIHOST_SOAK_20261129.md`](receipts/TELEPATHY_L2_MULTIHOST_SOAK_20261129.md)), `omrun` Refinery-wired disposable runner, and D1-D4 (`omz_unfold.om`, `omh_resonance.om`) |
| `omega-fleet` *(Interplane)* | `b6a0677` | `0.938 ms` `execpure` sandbox, `3.65 us` `OMEGA-MEMO` hit, `3.11 ms` 3-of-4 BFT quorum, `192,566 frames/sec` HMAC-SHA256 `ocb2:` wake |
| [`omega-resir`](https://github.com/drakestapleton/omega-resir) | `945e509` | `resir_bot` / `resir_bot_linux` Tier-0 deterministic auditor (`< 5 ms`, 0 LLM tokens), `OMCG01` refusal, `OMBTJ01` undo journal |
| [`omega-refinery`](https://github.com/drakestapleton/omega-refinery) | `1ead4a4` | 24/7 pure-OM-2 Formula & Kernel Refinery (`refinery-droid-bridge` `OMKP` v2 / `T-002` non-English router + `18,512`-byte `OLLMSP02` W4 `refinery_math.sp2` strand `rc=61` tamper check + `11/11` Lean 4 theorems in `RefinerySeal.lean`, [`receipts/REFINERY_DROID_BRIDGE_20261129.md`](receipts/REFINERY_DROID_BRIDGE_20261129.md)) |
| [`omega-telepathy`](https://github.com/drakestapleton/omega-telepathy) | `57eb598` | Standalone 3-node unified Layer-2 `0x88B5` + `en6` Mach-O Telepathy Fabric across Spark + Pi 5 + MacBook (`216,000` wire frames, `436-528 us` RTT, 128-bit Poseidon2 capability MACs, `0` drops, `72,000/72,000` negative controls rejected, [`receipts/TELEPATHY_L2_MULTIHOST_SOAK_20261129.md`](receipts/TELEPATHY_L2_MULTIHOST_SOAK_20261129.md)) |

---

## 6. Two Columns: Verify It Yourself Today vs. What Is NOT Run Yet

| Verify It Yourself Today | What Is Honest-to-God NOT Run Yet |
|---|---|
| Run `bash verify_droids.sh` (or `sh verify_droids.sh`) to check canonical `LICENSE` SHA-256, `docs/FORMATS.md`, `docs/proofs/` (`69/69` Lean 4.36.0 theorems across 5 modules), all 6 verified Science Council `.sp2` strands (`sci_physics`, `sci_math`, `sci_verify`, `sci_bio`, `sci_evidentia`, `sci_adversary` + `spweval` + 1-bit tamper `exit 61` + `OMKP` firewall `exit 61/62/63`), `receipts/SCIENCE_DROID_COUNCIL_20261128.md`, `receipts/SCIENCE_DROID_COUNCIL_V2_EVIDENTIA_BIO.md`, `receipts/HOLO_BLACKBOARD_20261128.md`, `receipts/OMKC_EGRAPH_LEVEL4_20261128.md`, `receipts/EXACT_RING_VRAM_20261128.md`, `receipts/GB10_LIVE_VFIO_20261128.md`, `receipts/D1_D4_OMZ01_OMH01_20261128.md`, `receipts/V1_SOVEREIGN_SCIENCE_COUNCIL_20261128.md` (`936.30 TFLOP/s` on 48 SMs, `XID_DELTA=0`, Pi 5 `OMKP v2` STARK `HTTP 200` + `5/5` `HTTP 403` negative controls), `receipts/TELEPATHY_L2_MULTIHOST_SOAK_20261129.md`, `receipts/REFINERY_DROID_BRIDGE_20261129.md`, and `receipts/SHA256SUMS.txt`. | **Bare-metal Aienux `SPARK.EFI` MMIO ring / hardware ConnectX-7 RoCEv2 soak** (zero Linux kernel) and **end-to-end 6-droid council dispatch** inside `vfio_council.om`: `NOT_RUN`. |

---

## License & Notice

Licensed under **`Apache-2.0 WITH LLVM-exception`** (see [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE)).
Website: [aienos.com/droids](https://www.aienos.com/droids/) · Forge: [interplane.io/forge](https://interplane.io/forge/) · GitHub: [omega-droids](https://github.com/drakestapleton/omega-droids)
