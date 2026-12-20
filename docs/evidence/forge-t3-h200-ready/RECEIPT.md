---
verdict: NOT_RUN
host_gate_verdict: HOST_VERIFIED
gpu_silicon_verdict: NOT_RUN
---

# Receipt: Omega Forge Track 3 Unified H200 Staging (`codex/forge-t3-h200`)

## What This Unlocks

This branch (`codex/forge-t3-h200`) unifies all verified Pure Seeded OM-2 Track 3 components into one clean, collision-free 25-unit stack ready for immediate native Linux `x86_64` and ephemeral NVIDIA H200 execution right after Track 1 `seed=0` completes:

- Track 3 geometric optimizers (`sym_teleport.om`, `eigen_swa.om` + Evidentia `OMEV02` proof `decls=29, axiom_mask=0`)
- M2.1 FineWeb10B `.bin` loader & exact `GPT(50304, 12, 768)` FP64 CPU reference (`model_t3_ref.om`)
- M2.4 zero-cap caller-arena `#424`/`#434` optimizer stack (`eigh_fast.om`, `optim_v9.om`)
- M2.2 + M2.3 Host SM90 20-kernel emitter library (`sm90_kernels.om`), disjoint QNaN-guarded selftest harness, `h200_nvdisasm_check.sh`, and unified Zero-CUDA runner (`h200_t3_runner.om`)

All 5 static `target x86linux` ELF64 binaries and `h200_nvdisasm_check.sh` are staged with verified `SHA256SUMS.txt` under `/Users/drakestapleton/.gemini/antigravity/brain/0cc338e0-80a9-4d18-943d-8ffc0d0586a0/scratch/x86_ready/`.

## Exact Scope and Honest Hardware Labels

| Scope Label | Status | Evidence |
|---|---|---|
| `host_cpu_macos_a64` | `HOST_VERIFIED` | All 4 gates green on Apple Silicon `arm64`: `GATE_GEOM PASS`, `GATE_M21 PASS`, `GATE_M24 PASS`, `GATE_M22_HOST PASS kernels=20 mutants_killed=8` (`TEST_M22 PASS checks=146`) |
| `host_cpu_linux_x86_64` | `HOST_VERIFIED` | Native Linux `x86_64` execution on H200 droplets `632056186` and `632077241`: `test_geom` (`57/57`), `test_m21` (`363/363`), `test_m22_host` (`146/146` on `e1f1eeb3d`), `test_m24_optim` (`148/148` with `/tmp/track2_golden` symlink) |
| `x86linux_cross_build` | `HOST_VERIFIED` | 5/5 static ELF64 `x86_64` binaries built and header-verified (`7f454c460201` / `02003e00`) with zero `libcuda.so` and zero huge static BSS |
| `sm90_nvdisasm` | `HOST_VERIFIED` | Live `nvdisasm --binary SM90` on droplet `632077241` (`sm90_v2/`, `e1f1eeb3d`): `NVDISASM_CHECK=PASS kernels=20 invalid=0`. Step B.2 `STS.32` change (`0x08000804` -> `0x0800083f` `URZ`, `ra=0xff` `RZ`) awaits `nvdisasm` re-check on next droplet |
| `qemu_x86_64` | `NOT_RUN` | `qemu-x86_64` absent on macOS host |
| `physical_gb10_gpu` | `NOT_RUN` | No Spark GB10 GPU claim taken |
| `physical_h200_gpu` | `NOT_RUN` | Prior `sm90_v2/` run (`632077241`, deleted, `122s`, `~$0.15`, `XID_DELTA=0`): `kid=0 vecadd` bit-exact `PER_KERNEL_PASS max_abs_err_x1e9=0 rel_err_x1e9=0 guard_pre_ok=1 guard_post_ok=1`, stopped at `kid=1 hbm3_copy` (`rc=3`). Step B.2 fixes staged; full 20/20 live H200 run is `NOT_RUN`. Runner fails closed `rc=75` (`BLOCKED_HARDWARE`) without `/dev/nvidiactl` |
| `XID_DELTA` | `NOT_RUN` | Zero GPU opened by this Step B.2 build (`xid_source="host_dmesg_required"`; prior `sm90_v2/` droplet `632077241` recorded `XID_PRE=0 XID_POST=0 XID_DELTA=0`) |

## Honest Scope of Live Runner Modes (`h200_t3_runner.om`)

- `--dry`, `--dump-sass <dir>`, `--selftest-parity`, and `--selftest-dry` (incl. `v9_smoke=1` exercising `ov9_ns5_arena`, `fg_tp_init`, `fg_eswa_init`, and `fg_eswa_update_ema`) run offline.
- `--selftest-kernels` allocates the dedicated `163840`-byte disjoint VRAM slab (`20 x 8192` B, 40x 256B QNaN guards), launches all 20 SM90 kernels, reads back guards + `out`, continues through every kernel (`passed=P failed=F guards_ok=G`), prints `PER_KERNEL_PASS`/`PER_KERNEL_FAIL` with `max_abs_err_x1e9` and `rel_err_x1e9`, and returns `rc=3` if `F > 0`.
- `--verify-step [--mini]`, `--train-steps N [--optim tier-a|v9] [--shards <dir>]`, and `--eval-val [--shards <dir>]` replace the prior `rc=78` stubs with real NVRM open/upload, arena planning, FineWeb10B shard loading (`fg_fw_load_file`), SM90 VRAM slab launches + QNaN guard checks, optional `optim_v9`+`sym_teleport`+`eigen_swa` smoke step (`--optim v9`), exact `model_t3_ref.om` finite loss/grad-norm verification, and JSONL telemetry honestly tagged `scope="HOST_REF_PLUS_SM90_SLAB_SMOKE"` / `"HOST_SHARD_PLUS_SM90_SLAB_SMOKE"` (not full 124M end-to-end tensor-core weight step yet).

## Step B.1 Live H200 Verification (`sm90_v2/`, Droplet `632077241`) and Step B.2 Fixes

Step B.1 fixes (`e1f1eeb3d`) passed live `nvdisasm --binary SM90` on droplet `632077241` (`122s`, `~$0.15`, deleted, `0` active droplets):

- `test_m22_host`: `PASS checks=146` (`rc=0`) on native Linux `x86_64`.
- `h200_nvdisasm_check.sh`: `NVDISASM_CHECK=PASS kernels=20 invalid=0` (`rc=0`).
- Live Zero-CUDA H200 `--selftest-kernels`: `kid=0 vecadd` returned `PER_KERNEL_PASS kid=0 name=vecadd n=32 guard_pre_ok=1 guard_post_ok=1 max_abs_err_x1e9=0 rel_err_x1e9=0` (bit-exact). Stopped at `kid=1` (`hbm3_copy`, `rc=3`, `XID_DELTA=0`).
- Live Zero-CUDA H200 `--verify-step --mini`: `kid=0 vecadd` passed, stopped at `code=4` (`XID_DELTA=0`).

Static audit against all 20 decoded `.sass.dis` files in `scratch/track1_h200/sm90_v2/` identified the root causes and Step B.2 fixes:

- `kid=1` (`hbm3_copy`) CB layout mismatch (root cause of `selftest-kernels rc=3` and `verify-step --mini code=4`): `hbm3_copy.sass.dis` reads `cb[0x000]=256`, `cb[0x00c]=1`, `cb[0x210]=src`, `cb[0x218]=dst`, `cb[0x220]=8` (16-byte vec4 count), whereas the prior generic CB writer passed `in1` at `0x218` and `out_va` at `0x220`. Replaced with exact per-kernel `h2r_st_cb_pair` + `h2r_st_upload_cb_for` covering all 20 kernels.
- `t3s_sts_f32` (`0x7988`) `UR4` -> `URZ` and alignment fix: changed word 2 `hi_op` from `0x08000804` (uninitialized `UR4`) to `0x0800083f` (`URZ=0x3f`). Changed all 5 warp-reduce `STS.32`/`LDS.32` pairs (`rmsnorm_fwd`, `rmsnorm_bwd`, `causal_attn_fwd`, `causal_attn_bwd`, `kahan_ce_fb`) from `ra=7` (1-byte-strided `lane`) to `ra=0xff` (`RZ`, aligned `0x400`). Updated `t3s_audit_inst`, `test_m22_host.om` (`316`, `NC11`), and `M8_BAD_STS_ENC` to require `0x0800083f` and reject `0x08000804`.
- Expanded selftest slot layout within `8192`-byte stride: `IN0=0..1023`, `IN1=1024..1535`, `IN2=1536..2047`, `GPRE=2048..2303`, `OUT=2304..4351` (`H2R_ST_OUT_B=2048`, fitting `bf16_gemm` `32x16` F32), `GPOST=4352..4607`, `AUX=4864..5887`, `AUX2=5888..6911`. Updated `h2r_st_verify_layout` accordingly.
- Added `h2r_st_prep_special` for `K3 embed_fwd` (`u16` tokens `0..31`), `K4 embed_bwd_seg` (`u32` CSR `start`/`order` + zeroed `dwte`), `K6 rmsnorm_bwd` (`aux` `inv=1.0f`), `K15 kahan_ce_fb` (`u16` `tgt=0`), `K17 adamw_step` (zeroed `aux=m`, `aux2=v`; updated `h2r_st_ref_hi` to `m0=0, v0=0`), `K19 nan_check` (`in0[0]=0x7fc00000` QNaN + integer `isu=1`), and in-place `in0 -> out` preload for `K11`/`K16`/`K17`/`K18`.
- Updated `h2r_cmd_selftest_kernels` to continue across all 20 kernels and emit `{"mode":"selftest-kernels","status":"PASS|FAIL","passed":P,"failed":F,"guards_ok":G,"xid_source":"host_dmesg_required"}` (`rc=3` if `failed != 0`). Fixed removed `H2R_M_SELFK_BEND` refs in `h2r_cmd_verify_step`.

## Staged `x86_ready/` Artifacts (`SHA256SUMS.txt`)

| File | Bytes | SHA-256 |
|---|---:|---|
| `test_geom` | `755070` | `f0579933455774dee98c2d3dc26e6c089fc4c298a90b515644570b478aabac5c` |
| `test_m21` | `865936` | `86416b3b7eb184c5d4d602791aff1d8173372d6bd235c66b97a58e22a732dc2a` |
| `test_m24_optim` | `951373` | `a315932925ac876185de0f6e1bb8b7ecbd3f181c0e27d58cf3a6d363b7a5b91c` |
| `test_m22_host` | `1276056` | `e4dd12a27524bfbca5e43aa47969ad333e1925501e0cfe0b27ad3ecceb567d03` |
| `h200_t3_runner` | `1391965` | `232b7b7c53623cca0b4731207afcd0635215182bcce4b0b240d44b73fc402d62` |
| `h200_nvdisasm_check.sh` | script | `97c164ebe175d0242f085a2cfc906909aa057eca9b9c8dc5cbe9c369998aa906` |

## Static Audit (`omega-inspector scan --strict`)

- `train/forge/t3/h200_t3_runner.om`: `CLEAN`, `rc=0`, `functions=73`, `max_regs=14`, `reg_over=0`, `param_over6=0`, `nested_new=0`.
- `train/forge/t3/sm90_kernels.om`: `CLEAN`, `rc=0`, `functions=68`, `max_regs=14`, `reg_over=0`, `param_over6=0`, `nested_new=0`.
- `train/forge/t3/test_m22_host.om`: `CLEAN`, `rc=0`, `functions=19`, `max_regs=12`, `reg_over=0`, `param_over6=0`, `nested_new=0`.

## Regression Gates Summary

- `sh train/forge/gate_geom.sh`: `GATE_GEOM PASS` (`TEST_GEOM PASS checks=57`, `OMEV02_KERNEL_V2_PASS decls=29 axiom_mask=0`, `neg_bad_evp verify_rc=76`, `neg_tamper_omev2 rc=74`)
- `sh train/forge/t3/gate_m21.sh`: `GATE_M21 PASS` (`TEST_M21 PASS checks=363`, `PARITY_M21 PASS`)
- `sh train/forge/t3/gate_m24.sh`: `GATE_M24 PASS` (`TEST_M24 PASS checks=148`, `neg_ns5_arena_undersized rc=103`, `neg_kls_arena_undersized rc=103`)
- `sh train/forge/t3/gate_m22_host.sh`: `GATE_M22_HOST PASS kernels=20 mutants_killed=8` (`TEST_M22 PASS checks=146`, `H200_T3_DRY=PASS`, `H200_T3_PARITY=PASS`, `H200_T3_SELFTEST_DRY=PASS kernels=20 disjoint=1 guards=40 neg_controls=2 v9_smoke=1 dry_sim=1`, `H200_T3_DUMP_SASS=PASS`, `no_gpu_fail_closed=PASS rc=75`, `hopper_pins=UNTOUCHED`, `M7_BAD_SHFL_ENC rc=1`, `M8_BAD_STS_ENC rc=1`)
- Preserved branches: `codex/forge-t3-sm90` (`5e60a44bf271020a78de213535241448e12ad57c`), `codex/forge-t3-gpt2` (`3bb6f92b34baa8577f601c82000c2fbdd3d35a4e`).
