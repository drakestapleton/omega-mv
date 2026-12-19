# Forge Milestone 4 Evidence Receipt: Pure Seeded-OM-2 5D DeviceMesh/omnet, FSDP2/TP/PP/EP, Striped Causal Ring Attention, ZeRO-Offload, Gradient Compression & Evidentia Proofs (`train/forge/dist/`)

- **Date:** 2026-12-18
- **Repository:** `omega-mv` (`https://interplane.io/drakestapleton/omega-mv`)
- **Base Commit:** `a479c4f80` (Milestone 3 landed on Interplane `main`)
- **Scope Labels:**
  - `host_cpu_macos_a64=HOST_VERIFIED` (Apple Silicon M2 macOS)
  - `host_cpu_spark_a64=HOST_VERIFIED` (NVIDIA DGX Spark Grace ARMv9 Linux)
  - `qemu_x86_64=EXERCISED_EMULATED` (`qemu-x86_64` on Spark)
  - `physical_gb10_gpu=NOT_RUN` (pure CPU 5D distributed/offload/compression milestone; zero GPU device access)

## What Changed

1. **`train/forge/dist/mesh_omnet.om`, `fsdp_tp_pp_ep.om`, `cp_ring.om`:**
   - `mesh_omnet.om`: 5D DeviceMesh (`dp`, `tp`, `pp`, `ep`, `cp`) over Pure-Omega `omnet` (`AllReduce`, `AllGather`, `ReduceScatter`, `AllToAll`, async `isend`/`irecv`/`probe`, liveness probe, OMN1 framing; zero NCCL).
   - `fsdp_tp_pp_ep.om`: FSDP2 sharded parameter/grad ownership + AdamW shard step, TP col/row linear + mandatory `qk_norm` AllReduce sync (structural fix for KF #835 + `fg_tp_qk_norm_nosync_negctl` negative control), GPipe & 1F1B schedules (dense + M3 padded-slot MoE stages), and double-buffered async EP dispatch/combine.
   - `cp_ring.om`: Striped Causal Ring Attention with online-softmax `(m, l)` log-sum-exp rescaling overlapped against double-buffered KV ring exchange.
2. **`train/forge/dist/zero_offload.om`, `grad_compress.om`:**
   - `zero_offload.om`: Multi-worker pinned-memory CPU ZeRO-Offload optimizer worker (AdamW, Muon, Lion, Schedule-Free) with bit-exact parity vs in-place `optim.om`.
   - `grad_compress.om`: Deterministic error-feedback Top-K and 4-bit PowerSGD gradient compressor with residual conservation and rank-invariant decompression.
3. **Evidentia OMEV02 Proofs (`train/forge/proofs/`):**
   - `cp_ring_online_softmax.evp` / `.omev2`: axiom-free (`decls=44`, `axiom_mask=0`, root `0fb9d2019126aa82f224122785cd84d8a04ab3f588fd562689ad0f11e6709e6f`).
   - `grad_ef_residual_bound.evp` / `.omev2`: axiom-free (`decls=23`, `axiom_mask=0`, root `908cfc51a1123f9f3a33ab71715fd52cf0ac57400a195919aa46616df9b74351`).
   - Negative controls: both `*_bad.evp` rejected (`rc=86`) and both 1-bit tampered `.omev2` copies rejected (`rc=74`).
4. **M4 Gate, Tests & Units (`train/forge/tests/test_m4.om`, `train/forge/gate_m4.sh`, `train/units.tsv`):**
   - Registered `forge_m4_test` in `train/units.tsv` and verified 90 checks across 5D mesh, 4-rank FSDP2 parity (`<1e-12`), 2-rank TP `qk_norm` parity (`<1e-12`) + dropped-sync divergence (`>0.05`), 1F1B PP + async EP, 4-rank & 8-rank Striped Causal Ring Attention parity (`<1e-12`), CPU ZeRO-Offload parity (`<1e-12`), and Top-K/4-bit PowerSGD residual conservation (`<1e-12`).

## 3-Platform Verification & Audit Results

| Check | Platform | Result |
|---|---|---|
| `sh train/forge/gate_m4.sh` (`test_m4`) | Apple M2 `a64macos` (`HOST_VERIFIED`) | `TEST_M4 PASS checks=90`, `x86_64` ELF `858234 B` |
| `sh train/forge/gate_m4.sh` (`test_m4`) | Spark `a64linux` (`HOST_VERIFIED`) | `TEST_M4 PASS checks=90` |
| `sh train/forge/gate_m4.sh` (`test_m4`) | `qemu-x86_64` (`EXERCISED_EMULATED`) | `TEST_M4 PASS checks=90` |
| `omega-inspector scan --strict` (all 6 M4 `.om` files) | Apple M2 `a64macos` | `CLEAN` (`reg_over=0`, `param_over6=0`) |
| `omega-inspector` 672B `OMSC01` capsule + 1-bit tamper | Apple M2 `a64macos` | `PASS` (672B), tamper killed `rc=61` |
| `evidentia_kernel_v2 --verify-v2 --no-axioms` (2 proofs + 4 negative controls) | Apple M2 `a64macos` | Both `OMEV02_KERNEL_V2_PASS` (`axiom_mask=0`), both `*_bad.evp` `rc=86`, both tampered `.omev2` `rc=74` |
| `train/units-gate.om` (`forge_m4_test` vs `seed/out/omc.sha256`) | Spark `a64linux` | `ok unit forge_m4_test bytes=327112 sha256=29b9aeefe238e463c803b05d0bf5386949cd1679adae0c4f80cef017e5bfd8e5` |
| 5-mutant self-check (dropped `qk_norm` sync, FSDP2 AVG->SUM, CP Ring KV rank mismatch, ZeRO-Offload grad stage, Top-K EF residual) | Apple M2 `a64macos` | 5/5 mutants caught (`rc=1`), clean suite restored and re-passed |
