# Unified Omega Intel Xe2/Xe3 Qualification Suite Receipt (R5)

**What this unlocks for you:** One self-contained, pure seeded Omega (`OM-2`) command (`gpu/intel/qual_suite/run_suite.om`) now tests `omega-tile`, Intel `ocloc`/`IGC`, and Mesa `Jay` side by side from canonical Tile IR semantic IDs (`gpu/tile/ir.om`), proves every instruction against `Evidentia OMEV02` (`0` axioms) and `iga64` disassembly, and catches hardware synchronization bugs and register-aliasing errors offline before a kernel ever touches Intel silicon.

**Honest Scope:** `HOST_OFFLINE_VERIFIED` on Apple Silicon MacBook (`a64macos`) and DGX Spark Grace ARMv9 (`a64linux`). `intel_eu_exec_status=BLOCKED_HARDWARE` and `intel_eu_runtime_diff_ulp=NOT_RUN` across all EU binaries because no physical Intel Battlemage, Panther Lake, or Xe3P GPU is attached in this environment. No EU runtime execution results are fabricated or inferred from static/host verification.

## Executive Summary

| Check / Dimension | Verified Result | Exact Scope & Notes |
| --- | --- | --- |
| Unified Corpus Evaluation (`run_suite --selftest`) | `PASS` (`94 / 94` rows) | Bit-exact `QUAL_MATRIX.tsv` parity between MacBook (`a64macos`) and Spark (`a64linux`) |
| `iga64` Differential Parity (`xvDiffIga`) | `62 / 62` (`0` mismatches) | Every non-empty `.iga` file across `omega-tile`, `intel-igc`, and `mesa-jay` matches byte-for-byte |
| `omega-tile` (`omega-mv@50232cc4`) | `12 / 12` Xe EU `PASS` (`rc=0`), `12` `NOT_RUN` | `xmx_dpas_bf16`, `tsnc_mlp_decode` (op `16`), `sdpa_tile` clean on all 4 profiles; ops `17, 18, 19` (`coop_vec_matvec`, `quant_int4_gemm`, `flash_attn_coop`) emit WGSL only (`20` is `tsnc_mlp_train_step`) |
| `intel-igc` (`ocloc 26.44.40734.8`, `IGC 2.43.9`) | `12 / 12` Tile-SPV `PASS`, `20 / 20` `.cl` `HAZARD` (`rc=72`) | Tile SPIR-V kernels clean on all 4 profiles; `.cl` kernels expose `2` genuine IGC SWSB defects |
| `mesa-jay` (`mesa-7c5787cf`, post-Phase-4 fix) | `18 / 20` `PASS` (`rc=0`), `2 / 20` `HAZARD`, `10` `NOT_RUN` | `10/10` Phase 4 coopvec bins clean; `8/10` R5 `.vk.spv` clean; `quant_int4_gemm` break-path SBID `rc=72` |
| Broken Schedule Negative Controls | `7 / 7` killed (`rc=72`), plus `256-GRF` `r130` `PASS` | `strip_sync_nop`, `missing_regdist_raw`, `dpas_dst_src1_alias`, `oob_grf_128`, `missing_eot`, `undrained_sbid_eot`, `cfg_join_missing_sync` |
| `Evidentia OMEV02` & Tamper Controls | `PASS` (`0` axioms, `70` decls), `2 / 2` killed (`rc=61`) | Independent `evidentia_kernel_v2` replay on MacBook & Spark; 1-bit `XEVB01`/`.omev2` tamper rejected (`rc=61`) |
| `TSNC` & Host Reference Differential | `tsnc_diff_ulp=0`, `ref_max_ulp=0` (`<= 1e-6`) | `tsnc_mlp.om` agrees bit-for-bit (`9/9` outputs) with `tsnc_decode.wasm` and FMA/no-FMA WGSL references |

## Compiler Findings Isolated by the Suite

1. **Mesa `Jay` repair confirmed (`mesa-8f90dc83 -> mesa-7c5787cf`) + `1` remaining break-path finding:**
   - Phase 4's RA + CFG/SWSB repair (`7c5787cf`) eliminated the `jay_tsnc_mlp_decode_xe3_ptl` `PIPE_INT` distance hazard (`syncs` rose from `3` to `23`), fixed the `jay_flash_attn_coop_{xe2,xe3_ptl}` `mov a0.0` (`{I@2}`) hazard (`err_inst=22` resolved), and cleared all `10/10` audited Phase 4 `VK_NV_cooperative_vector` bins (`case_02`, `case_06`, `case_12`, `case_16`, `case_18` x BMG/PTL, preserving `spills=130` on `case_06`).
   - Remaining findings isolated by R5:
     - `jay_quant_int4_gemm_{xe2,xe3_ptl}` (`rc=72`, `err_inst=42` at `EOT`): instruction `12` (`send.ugm r12 r10 ... {$7}`) acquires `$7` before `L184`; when `k == 0` takes `(f0.1) break L472`, execution reaches `send.gtwy {EOT}` without draining `$7`.
     - `jay_flash_attn_coop_{xe2,xe3_ptl}`: passes `xe_verify` (`rc=0`), while `iga64 -d` emits an error on compacted `math.exp` (`0x38`) unless compaction is disabled, so `iga64_diff` is honestly recorded as `NA`.
2. **Intel `ocloc 26.44.40734.8` (`IGC 2.43.9`) `.cl` findings (`20 / 20` `rc=72` vs `12 / 12` Tile-SPV `rc=0`):**
   - `ocloc_tsnc_mlp_decode_*` (`err_inst=620..660`) and `ocloc_flash_attn_coop_*` (`err_inst=31..47`): `shr a0.0 ...` writes the indirect address ARF register without emitting `@1` (`{A@1}`) before the dependent integer instruction.
   - `ocloc_matmul_dpas_bf16_*` (`err_inst=44`), `ocloc_coop_vec_matvec_*` (`err_inst=32..33`), and `ocloc_quant_int4_gemm_*` (`err_inst=46..50`): loop body reads operand GRFs in `PIPE_FLOAT` (`mad :f`) right before backedge `jmpi`; the loop header executes only `PIPE_INT` instructions and rewrites those GRFs on the next iteration without `{F@1}` or `{A@}` synchronization.

## Tool & Artifact Provenance

- **Pure-OM-2 Runner:** `gpu/intel/qual_suite/run_suite.om`
- **MacBook Compiler (`~/.local/bin/omc`, `a64macos`):** SHA-256 `31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72`
- **Spark Compiler (`seed/out/omc`, `a64linux`):** SHA-256 `df7fc6588cb997b19993179271e9563af0fbc75ca4e87d600138fd0c57a0e26b`
- **Spark `run_suite` (`a64linux` ELF):** SHA-256 `0df2a514b7222342ed302fcd8d131c7eb1e038f0c8461b10cdf683da46dd5a63`
- **Evidentia `OMEV02` Proof:** `docs/evidence/intel-xe-investigation-202612/xe_swsb_rules.omev2` (`slab_merkle_root=64a275917f3377e8ffe226e49e1ca7ef2eae9677eddc51fa26de35ef31d282d6`, `payload_sha256=7615f8ede9b97046ae83554aa57a869a2fcb09c578d5c318c1e06527d84e8d9b`, `decls=70`, `axiom_mask=0`)
- **Spark `evidentia_kernel_v2`:** SHA-256 `a660e71cdff2f96a90afdcac826ab643e9eb45d270e970b9facb5808020f60dc`
- **MacBook `evidentia_kernel_v2`:** SHA-256 `c67e9f1498eeacaec47315fc9113022805a9ac28a2b9bdfdbd10fb4446554bdc`
- **Intel `ocloc`/`iga64` Container:** `omega-intel-xe:26.44.40734.8-igc2.43.9`

## Reproducible Verification Commands

1. **Build & run unified suite on MacBook (`a64macos`):**
```sh
{ printf 'target a64macos\nom2\n'; cat gpu/tile/sha256_dyn.om seed/ng/target/target_desc.om seed/ng/target/chips_tsv.om seed/ng/target/regalloc.om gpu/tile/ir.om gpu/tile/budget.om gpu/tile/chip_cache.om gpu/tile/physics.om gpu/tile/synth.om gpu/tile/emit_spv.om gpu/tile/emit_wgsl.om gpu/intel/xe/verify/xe_model.om gpu/intel/xe/verify/xe_decode.om gpu/intel/xe/verify/xe_dpas.om gpu/intel/xe/verify/xe_swsb.om gpu/intel/xe/verify/xe_evp_bind.om gpu/intel/xe/verify/diff_iga.om gpu/tile/emit_xe.om gpu/tile/emit_a64.om gpu/tsnc/tsnc_codec.om gpu/tsnc/tsnc_bc1.om gpu/tsnc/tsnc_mlp.om gpu/tsnc/tsnc_wasm_emit.om gpu/intel/qual_suite/run_suite.om; } | ~/.local/bin/omc > /tmp/run_suite && chmod +x /tmp/run_suite && codesign -s - -f /tmp/run_suite
/tmp/run_suite --selftest
# Expected: R5_QUAL_SUITE PASS corpus=94/94 broken_kills=7/7 tamper_kills=2/2 tsnc_diff_ulp=0 ref_max_ulp=0 omev2_rc=0
/tmp/run_suite --emit-matrix docs/evidence/intel-unified-qual-202612/QUAL_MATRIX.tsv
# Expected: R5_EMIT_MATRIX PASS rows=94
```

2. **Build & run unified suite on DGX Spark (`a64linux`):**
```sh
cat si/directives/om2.om gpu/tile/sha256_dyn.om seed/ng/target/target_desc.om seed/ng/target/chips_tsv.om seed/ng/target/regalloc.om gpu/tile/ir.om gpu/tile/budget.om gpu/tile/chip_cache.om gpu/tile/physics.om gpu/tile/synth.om gpu/tile/emit_spv.om gpu/tile/emit_wgsl.om gpu/intel/xe/verify/xe_model.om gpu/intel/xe/verify/xe_decode.om gpu/intel/xe/verify/xe_dpas.om gpu/intel/xe/verify/xe_swsb.om gpu/intel/xe/verify/xe_evp_bind.om gpu/intel/xe/verify/diff_iga.om gpu/tile/emit_xe.om gpu/tile/emit_a64.om gpu/tsnc/tsnc_codec.om gpu/tsnc/tsnc_bc1.om gpu/tsnc/tsnc_mlp.om gpu/tsnc/tsnc_wasm_emit.om gpu/intel/qual_suite/run_suite.om | seed/out/omc > /tmp/run_suite && chmod +x /tmp/run_suite
/tmp/run_suite --selftest
/tmp/run_suite --emit-matrix /tmp/spark_matrix.tsv
diff -u docs/evidence/intel-unified-qual-202612/QUAL_MATRIX.tsv /tmp/spark_matrix.tsv
```

3. **Independent Evidentia `OMEV02` replay:**
```sh
evidentia_kernel_v2 --verify-v2 docs/evidence/intel-xe-investigation-202612/xe_swsb_rules.omev2 --no-axioms --require-root 64a275917f3377e8ffe226e49e1ca7ef2eae9677eddc51fa26de35ef31d282d6
```

4. **TSNC WASM vs Pure-Omega host differential:**
```sh
/tmp/run_suite --tsnc-diff gpu/intel/qual_suite/workloads/sources/tsnc_mlp_decode.tsnc
# Expected: TSNC_DIFF px0=3d846000 3dd70000 3e34b000 3e871000 3ea7c000 3ec11800 3ed5c000 3efa5800 3f138800
```

5. **Checksum manifest verification (from repository root):**
```sh
shasum -a 256 -c docs/evidence/intel-unified-qual-202612/SHA256SUMS.txt
```
