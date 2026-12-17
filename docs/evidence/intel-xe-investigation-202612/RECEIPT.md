# Intel Xe2/Xe3 SWSB & DPAS Verifier Qualification Receipt

**What this unlocks for you:** Every check below is reproducible from a clean tree on both Apple Silicon macOS (`a64macos`) and DGX Spark Grace Linux (`a64linux`) using pure seeded `OM-2` binaries and `evidentia_kernel_v2`, with zero unverified hardware claims.

- **Scope Label:** `HOST_OFFLINE_VERIFIED` (`physical_intel_gpu=NOT_RUN`)
- **Repository Commit (`omega-mv`):** `50232cc46fb1d0789b5ce2e3b0f0cc3a1b743782` (pre-commit working tree adds owned Phase 1/2/evidence deliverables listed in `SHA256SUMS.txt`)
- **Evidentia OMEV02 Proof Root:** `64a275917f3377e8ffe226e49e1ca7ef2eae9677eddc51fa26de35ef31d282d6` (`axiom_mask=0`, `declared_axioms=NONE`, `decls=70`)

## Artifact Hashes (Pinned Inputs & Tools)

| Artifact | SHA-256 |
| --- | --- |
| `gpu/intel/xe/proofs/xe_swsb_rules.evp` | `a5aa0a260eb3ac22fa9964c3d09c1d4005e203e87995c68e7e0c9d374d0eac75` |
| `docs/evidence/intel-xe-investigation-202612/xe_swsb_rules.omev2` | `52549cb4bf5fc7456cb48d1014bba6cac0264489eae82c736b20db21a1bd9509` |
| `evidentia_kernel_v2` (MacBook `a64macos`) | `c67e9f1498eeacaec47315fc9113022805a9ac28a2b9bdfdbd10fb4446554bdc` |
| `evidentia_store` (MacBook `a64macos`) | `7116637600b01018aa408f8173043f7c81c4499fddca6e3a5ede07f27e89ad72` |
| `evidentia_kernel_v2` (Spark `a64linux` reported `kernel_sha256`) | `a660e71cdff2f96a90afdcac826ab643e9eb45d270e970b9facb5808020f60dc` |

## Reproducible Verification Commands & Observed Results

### 1. Independent Evidentia `OMEV02` Replay
Command:
```sh
evidentia_kernel_v2 --verify-v2 docs/evidence/intel-xe-investigation-202612/xe_swsb_rules.omev2 \
  --no-axioms --require-root 64a275917f3377e8ffe226e49e1ca7ef2eae9677eddc51fa26de35ef31d282d6
```
- **MacBook (`a64macos`):** `OMEV02_KERNEL_V2_PASS profile=1 decls=70 slab_merkle_root=64a275917f3377e8ffe226e49e1ca7ef2eae9677eddc51fa26de35ef31d282d6 payload_sha256=7615f8ede9b97046ae83554aa57a869a2fcb09c578d5c318c1e06527d84e8d9b kernel_sha256=UNAVAILABLE io_mode=pread axiom_mask=0 declared_axioms=NONE` (`rc=0`)
- **DGX Spark (`a64linux`):** `OMEV02_KERNEL_V2_PASS profile=1 decls=70 slab_merkle_root=64a275917f3377e8ffe226e49e1ca7ef2eae9677eddc51fa26de35ef31d282d6 payload_sha256=7615f8ede9b97046ae83554aa57a869a2fcb09c578d5c318c1e06527d84e8d9b kernel_sha256=a660e71cdff2f96a90afdcac826ab643e9eb45d270e970b9facb5808020f60dc io_mode=mapnew axiom_mask=0 declared_axioms=NONE` (`rc=0`)

### 2. Pure-OM-2 Build & Gate Execution (MacBook `a64macos` & Spark `a64linux`)
On Spark (`a64linux`), compile with `cat si/directives/om2.om ... | seed/out/omc`; on MacBook (`a64macos`), compile `omc_mac2` from `seed/omc/omc.om` with `target a64macos` first and prefix `target a64macos\nom2\n`:
- **Phase 1 Decoder & `iga64` Parity Gate (`xe_decode_gate`):**
  - Command: `cat ... xe_model.om xe_decode.om diff_iga.om xe_corpus.om | <omc> > xe_decode_gate && ./xe_decode_gate`
  - Observed (MacBook & Spark): `XE_DECODE_GATE PASS pos=32/32 neg=11/11 tot_insts=20555 tot_cmpt=5569` (`rc=0`)
  - Extended `diff_iga` check across `18` additional `ocloc` (`triton_dot`, `dpas_gemm`, `flash_attn`) and `12` Mesa Jay `coopvec` binaries: `30/30` `rc=0` (`0` mismatches).
- **Phase 2 SWSB/DPAS/Evidentia-Binder Gate (`xe_verify`):**
  - Command: `cat ... xe_model.om xe_decode.om xe_dpas.om xe_swsb.om xe_evp_bind.om xe_verify.om | <omc> > xe_verify && ./xe_verify`
  - Observed (MacBook & Spark): `XE_VERIFY_SELFTEST PASS pos=29/29 neg=12/12` (`rc=0`)
- **Tile Compiler & Unified Gate (`tilec selftest`, `tile_gate`):**
  - Observed (MacBook & Spark):
    - `TILEC_SELFTEST PASS positive=57 controls=23/23 zero_spill=PROVED nocaps_256node=PROVED superopt_4368=PROVED om3c01=96B tamper_kill=8/8 future_chip_2030=OK spv_emit=8/8 xe_isa=8/8 swsb_kill=PASS verify_xe=PASS sm121_sass=4/4 sm90_sass=7/7 a64_neon=PASS` (`rc=0`)
    - `TILE_UNIFIED_GATE PASS locks=3/3 positive=61 spv=10/10 xe_isa=8/8 verify_xe=PASS sm121=4/4 sm90=7/7 a64_neon=PASS superopt=4368 egp3=PASS nocaps=256node om4_breaker=8/8 omgn01_pareto_v2=PASS reg_kill=4/4 ratchet_fnv64=0x15c4b1f5c84015f1` (`rc=0`)

### 3. Sealed `XEVB01` Receipts (`docs/evidence/intel-xe-investigation-202612/`)
All 5 sealed receipts verified cleanly (`XEVB01 VERIFY PASS`, `rc=0`) against `xe_swsb_rules.omev2`, `xe_swsb_rules.evp`, `--require-root`, and their EU binary inputs:
- `ocloc_xmx_dpas_bf16_bmg.xevb` (`audit_rc=0`, `verify_rc=0`)
- `ocloc_xmx_dpas_bf16_ptl.xevb` (`audit_rc=0`, `verify_rc=0`)
- `ocloc_triton_dot_bmg_128.xevb` (`audit_rc=0`, `verify_rc=0`)
- `ocloc_high_grf_256_bmg.xevb` (`audit_rc=72 err_inst=79`, `verify_rc=0`)
- `jay_coopvec_bmg_case_12.xevb` (`audit_rc=72 err_inst=341`, `verify_rc=0`)
