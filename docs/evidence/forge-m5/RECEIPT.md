# Forge Milestone 5 Evidence Receipt: Pure Seeded-OM-2 Safetensors FP8, Partial-Shape Grow, Cloud Sync, Elastic Rendezvous, Prometheus NVML & Evidentia Proof (`train/forge/`)

- **Date:** 2026-12-18
- **Repository:** `omega-mv` (`https://interplane.io/drakestapleton/omega-mv`)
- **Base Commit:** `fd9799d54` (Milestone 4 landed on Interplane `main`)
- **Scope Labels:**
  - `host_cpu_macos_a64=HOST_VERIFIED` (Apple Silicon M2 macOS)
  - `host_cpu_spark_a64=HOST_VERIFIED` (NVIDIA DGX Spark Grace ARMv9 Linux)
  - `qemu_x86_64=EXERCISED_EMULATED` (`qemu-x86_64` on Spark)
  - `physical_gb10_gpu=NOT_RUN` (pure CPU M5 checkpoint/cloud/elastic/telemetry milestone; zero GPU device access)

## What Changed

1. **`train/forge/formats/safetensors.om`:**
   - Native safetensors header+tensor reader/writer with explicit FP8 E4M3/E5M2 scale metadata (`FG_ST_ERR_FP8_SCALE` guard fixing KF #841) and `.omg` tensor strand round-trip.
2. **`train/forge/cluster/ckpt_mgr.om` & `cloud_sync.om`:**
   - `ckpt_mgr.om`: OLLMCK01/02/03 + async sharded save/load, 4->8 layer partial-shape `fg_ck_grow` (byte-exact embeddings, original layers, and final norm + zero-init new residual projections), `fg_ck_merge_alpha`, bounded `fg_ck_weight_edit`, and step-range retention (`fg_ck_ret_*`).
   - `cloud_sync.om`: Pure-OM TLS 1.3 (`om/tls`) + SHA-256 HMAC SigV4 + streaming multipart upload/download with interrupt-resume manifest (`fg_cs_mf_save`/`fg_cs_mf_load`; `tls_loopback_stub.om` used in `gate_m5.sh` where Linux `waitio` is absent).
3. **`train/forge/cluster/elastic_rdzv.om` & `prom_nvml.om`:**
   - `elastic_rdzv.om`: Lease-based dynamic elastic rendezvous (node kill/join at step boundaries, monotonic epoch barrier, stale-epoch refusal, balanced shard remapping), SLURM SIGTERM/SIGUSR1 preemption supervisor (KF #838/#839), and NaN detector + rank-agreed auto-rollback with LR decay.
   - `prom_nvml.om`: `bridge/nvml`-aligned NVML/Xid/ECC/thermal/MFU scraper, threshold alerts, and Prometheus `/metrics` HTTP responder (`200 OK`).
4. **Evidentia OMEV02 Proof (`train/forge/proofs/elastic_epoch_mono.evp`, `_bad.evp`, `.omev2`):**
   - Axiom-free proof (`decls=71`, `axiom_mask=0`, root `a6edf2b87222bfa772848a3e6dfaf795d5e9a5b905426c6e127f8416ec643dbe`), with `elastic_epoch_mono_bad.evp` rejected (`rc=86`) and 1-bit tampered `.omev2` rejected (`rc=74`).
5. **M5 Gate, Tests & Units (`train/forge/tests/{test_m5.om,tls_loopback_stub.om}`, `train/forge/gate_m5.sh`, `train/units.tsv`):**
   - Registered `forge_m5_test` in `train/units.tsv` and verified 199 checks across safetensors FP8, 4->8 layer grow/merge/retention, SigV4 + multipart manifest resume, 4-rank elastic kill+join+stale-epoch refusal, NaN auto-rollback with LR decay, and Prometheus `/metrics`.

## 3-Platform Verification & Audit Results

| Check | Platform | Result |
|---|---|---|
| `sh train/forge/gate_m5.sh` (`test_m5`) | Apple M2 `a64macos` (`HOST_VERIFIED`) | `TEST_M5 PASS checks=199`, `x86_64` ELF `1034723 B` |
| `sh train/forge/gate_m5.sh` (`test_m5`) | Spark `a64linux` (`HOST_VERIFIED`) | `TEST_M5 PASS checks=199` |
| `sh train/forge/gate_m5.sh` (`test_m5`) | `qemu-x86_64` (`EXERCISED_EMULATED`) | `TEST_M5 PASS checks=199` |
| `omega-inspector scan --strict` (all 7 M5 `.om` files) | Apple M2 `a64macos` | `CLEAN` (`reg_over=0`, `param_over6=0`) |
| `omega-inspector` 672B `OMSC01` capsule + 1-bit tamper | Apple M2 `a64macos` | `PASS` (672B), tamper killed `rc=61` |
| `evidentia_kernel_v2 --verify-v2 --no-axioms` + 2 negative controls | Apple M2 `a64macos` | `OMEV02_KERNEL_V2_PASS` (`axiom_mask=0`), bad `.evp` `rc=86`, tamper `.omev2` `rc=74` |
| `train/units-gate.om` (`forge_m5_test` vs `seed/out/omc.sha256`) | Spark `a64linux` | `ok unit forge_m5_test bytes=419900 sha256=59fb78dac7ddaf1b4132faaa8303c0d5ac8f924637d1d9b27d420d48434418df` |
| 5-mutant self-check (FP8 scale guard, 4->8 grow, multipart resume, stale epoch barrier, NaN LR decay) | Apple M2 `a64macos` | 5/5 mutants caught (`rc=1`), clean suite restored and re-passed |
