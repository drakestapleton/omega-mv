# Forge Milestone 1 Evidence Receipt: Pure Seeded-OM-2 Core, Formats, Oracle & Evidentia Proof (`train/forge/`)

- **Date:** 2026-12-18
- **Repository:** `omega-mv` (`https://interplane.io/drakestapleton/omega-mv`)
- **Base Commit:** `ae3e95543` (`main`)
- **Scope Labels:**
  - `host_cpu_macos_a64=HOST_VERIFIED` (Apple Silicon M2 macOS)
  - `host_cpu_spark_a64=HOST_VERIFIED` (NVIDIA DGX Spark Grace ARMv9 Linux)
  - `qemu_x86_64=EXERCISED_EMULATED` (`qemu-x86_64` on Spark)
  - `physical_gb10_gpu=NOT_RUN` (pure CPU M1 foundation milestone; zero GPU device access)

## What Changed

1. **Pure OM-2 Strand, Config & Tokenizer Formats (`train/forge/core/strand_io.om`, `train/forge/formats/toml_cfg.om`, `train/forge/formats/bpe_train.om`):**
   - `strand_io.om`: OMGS01 helpers adding `FG_CODEC_FP8_E4M3=7`, `FG_CODEC_FP8_E5M2=8`, `FG_SEC_FORGE_META=5`, plus pack/unpack/verify (`rc=61` tamper kill).
   - `toml_cfg.om`: Typed TOML parser + strict cross-field validator (rejects `fp32` + `flash`/`cudnn`, invalid TP/PP/MoE combos, zero/negative shapes, out-of-range loop bounds), emitting signed `.omg` schedule strands (`OMGS_KIND_RSI_SCHEDULE`).
   - `bpe_train.om`: Sharded native BPE trainer exporting `.omg` tokenizer strands (`rc=61` tamper kill) and HF-compatible `tokenizer.json`.
2. **Pure OM-2 Dense Transformer, Optimizers, Schedules, Losses & Loss Scaler (`train/forge/core/model_dense.om`, `optim.om`, `sched.om`, `loss.om`, `loss_scale.om`):**
   - `model_dense.om`: Decoder-only Transformer forward + backward with RoPE, GQA, SwiGLU, RMSNorm, QK-Norm, Sliding-Window Attention, Looped Core (`loop_start`, `loop_end`, `loop_count`), and Multi-Token Prediction (MTP) causal heads.
   - `optim.om`: AdamW, Muon (Newton-Schulz orthogonalization), Lion, Schedule-Free AdamW.
   - `sched.om`: `none`, `constant`, `linear`, `cosine`, `wsd`, `rex` LR schedules.
   - `loss.om`: cross-entropy, chunked CE, router/logit z-loss.
   - `loss_scale.om`: Dynamic FP16/BF16 loss scaler with deterministic rank-agreed Inf/NaN backoff and growth window.
3. **Evidentia OMEV02 Proof (`train/forge/proofs/loss_scale_progress.evp`, `loss_scale_progress_bad.evp`, `loss_scale_progress.omev2`):**
   - Axiom-free OMEV02 proof (`decls=64`, `axiom_mask=0`, `slab_merkle_root=4b5798a7b9a69fdb7ff658353929195a5c3a17db4a0764282efdccef8843efa6`, `payload_sha256=7c05a9bf4e7cf7435d598d7e2a55b654f277a468f6eb4856ad5b8fe4efdfeb6e`).
   - Negative controls: `loss_scale_progress_bad.evp` rejected (`rc=86` via `evidentia_store author`), 1-bit tampered `.omev2` rejected (`rc=74` via `evidentia_kernel_v2 --verify-v2 --no-axioms`).
4. **Independent f64 Oracle, Gate & Units Ledger (`train/forge/tests/oracle_m1.om`, `train/forge/gate_m1.sh`, `train/units.tsv`):**
   - `oracle_m1.om` verifies all 72 checks across dense forward/backward finite-difference gradients (`< 1e-5`), Looped Core, MTP, all 4 optimizers, all 6 schedulers, all 3 losses, loss scaler, strict TOML refusals, BPE -> HF `tokenizer.json` round-trip, and `.omg` CRC/SHA tamper `rc=61`.

## 3-Platform Verification & Audit Results

| Check | Platform | Result |
|---|---|---|
| `sh train/forge/gate_m1.sh` (`oracle_m1`) | Apple M2 `a64macos` (`HOST_VERIFIED`) | `ORACLE_M1 PASS checks=72` |
| `sh train/forge/gate_m1.sh` (`oracle_m1`) | Spark `a64linux` (`HOST_VERIFIED`) | `ORACLE_M1 PASS checks=72` |
| `sh train/forge/gate_m1.sh` (`oracle_m1`) | `qemu-x86_64` (`EXERCISED_EMULATED`) | `ORACLE_M1 PASS checks=72` |
| `omega-inspector scan --strict` (all 9 M1 `.om` files) | Apple M2 `a64macos` | `CLEAN` (0 hazards, `reg_over=0`, `param_over6=0`) |
| `omega-inspector` 672B `OMSC01` capsule + 1-bit tamper | Apple M2 `a64macos` | `PASS` (672B), tamper killed `rc=61` |
| `evidentia_kernel_v2 --verify-v2 --no-axioms` + 2 negative controls | Apple M2 `a64macos` | `OMEV02_KERNEL_V2_PASS` (`axiom_mask=0`), bad `.evp` `rc=86`, tamper `.omev2` `rc=74` |
| `train/units-gate.om` (`forge_m1_oracle` vs `seed/out/omc.sha256`) | Spark `a64linux` | `ok unit forge_m1_oracle bytes=191392 sha256=f63181edc757dfffed042a5df3e0c74b1772b51cfff2022e99f2a822a7084b57` (2 pre-existing `omega_llm_tools_*` units failed independently) |
| 5-mutant self-check (config, optim, MTP, loss_scale, `.omg` verify) | Apple M2 `a64macos` | 5/5 mutants caught (`rc=1`), clean suite restored and re-passed |
| `tests/gates/run.sh zero-disk-secrets` | Apple M2 `a64macos` | `PASS` |
