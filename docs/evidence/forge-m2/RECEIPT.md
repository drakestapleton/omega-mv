# Forge Milestone 2 Evidence Receipt: Pure Seeded-OM-2 Data Pipeline, `.npy`/`.npz`, Neuro Hooks, Frozen-Core Cache & Turing MDL (`train/forge/`)

- **Date:** 2026-12-18
- **Repository:** `omega-mv` (`https://interplane.io/drakestapleton/omega-mv`)
- **Base Commit:** `fad4051fb` (Milestone 1 landed on Interplane `main`)
- **Scope Labels:**
  - `host_cpu_macos_a64=HOST_VERIFIED` (Apple Silicon M2 macOS)
  - `host_cpu_spark_a64=HOST_VERIFIED` (NVIDIA DGX Spark Grace ARMv9 Linux)
  - `qemu_x86_64=EXERCISED_EMULATED` (`qemu-x86_64` on Spark)
  - `physical_gb10_gpu=NOT_RUN` (pure CPU M2 data/neuro milestone; zero GPU device access)

## What Changed

1. **`train/forge/formats/npy_npz.om`:**
   - Pure seeded OM-2 `.npy` (v1.0/v2.0) parser/writer (`u8..u64`, `i32..i64`, `f16/bf16/f32/f64`) and uncompressed `.npz` (ZIP STORE + IEEE CRC32) archive reader/writer with bidirectional `.npy`/`.npz` <-> OMGS01 `.omg` tensor strand conversion (`FG_NPZ_ERR_CRC=9` on 1-bit `.npz` tamper, `rc=61` on `.omg` tamper).
2. **`train/forge/data/stream_mix.om`:**
   - Zero-copy ring-buffer streaming reservoir shuffler, weighted `MixtureDataset`, curriculum annealing phases, and document-aware packing (never bleeds across document boundaries), with 64-byte serializable checkpoint state (`prng_state`, `per_source_offset`, `reservoir_hash`) + `.omg` reservoir blob for bit-exact mid-epoch resume parity across 100 batches.
3. **`train/forge/core/hooks_neuro.om`:**
   - Layer activation capture hooks with CPU offload and TP-gather-aware refusal (`FG_NEURO_ERR_TP_UNGATHERED=63` for ungathered `q_norm`/`k_norm` when `tp_size > 1`), per-head causal/windowed `softmax(QK^T/sqrt(d))` attention weight capture, `ActivationStore` export/import to `.omg` (`rc=61` tamper kill) and `.npz`, frozen-core `OLLMFH01` specialist hidden-state cache (`fcache` / `trainfc`, frozen `dw=0`), and held-out KT order-0/order-1 MDL Turing compression-gain scorer.
4. **`train/forge/tests/test_m2.om`, `train/forge/gate_m2.sh` & `train/units.tsv`:**
   - Registered `forge_m2_test` in `train/units.tsv` and verified 247 checks across `.npy`/`.npz`, document boundary isolation, 100-batch bit-exact mid-epoch resume parity, TP `qk_norm` refusal, attention weights, `fcache`/`trainfc`, and Turing MDL scorer.

## 3-Platform Verification & Audit Results

| Check | Platform | Result |
|---|---|---|
| `sh train/forge/gate_m2.sh` (`test_m2`) | Apple M2 `a64macos` (`HOST_VERIFIED`) | `TEST_M2 PASS checks=247` |
| `sh train/forge/gate_m2.sh` (`test_m2`) | Spark `a64linux` (`HOST_VERIFIED`) | `TEST_M2 PASS checks=247` |
| `sh train/forge/gate_m2.sh` (`test_m2`) | `qemu-x86_64` (`EXERCISED_EMULATED`) | `TEST_M2 PASS checks=247` |
| `omega-inspector scan --strict` (all 4 M2 `.om` files) | Apple M2 `a64macos` | `CLEAN` (0 hazards, `reg_over=0`, `param_over6=0`) |
| `omega-inspector` 672B `OMSC01` capsule + 1-bit tamper | Apple M2 `a64macos` | `PASS` (672B), tamper killed `rc=61` |
| `train/units-gate.om` (`forge_m2_test` vs `seed/out/omc.sha256`) | Spark `a64linux` | `ok unit forge_m2_test bytes=250052 sha256=e67ee3889e60c277d25e6a14f9bb4f08164d7f4512864c9ea14e3c2800fdb0b2` |
| 5-mutant self-check (reservoir hash, doc boundary bleed, TP `qk_norm` refusal, `.npz` CRC, MDL scorer) | Apple M2 `a64macos` | 5/5 mutants caught (`rc=1`; strengthened `test_m2.om` after mutant 2 exposed non-zero boundary check gap), clean suite restored and re-passed |
