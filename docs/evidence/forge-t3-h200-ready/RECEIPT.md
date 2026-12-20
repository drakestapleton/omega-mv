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
| `host_cpu_macos_a64` | `HOST_VERIFIED` | All 4 gates green on Apple Silicon `arm64`: `GATE_GEOM PASS`, `GATE_M21 PASS`, `GATE_M24 PASS`, `GATE_M22_HOST PASS kernels=20 mutants_killed=13` (`TEST_M22 PASS checks=150`) |
| `host_cpu_linux_x86_64` | `HOST_VERIFIED` | Native Linux `x86_64` execution on H200 droplets `632056186`, `632077241`, `632078695`, and `632081320`: `test_geom` (`57/57`), `test_m21` (`363/363`), `test_m22_host` (`149/149` on `eff33af92`), `test_m24_optim` (`148/148` with `/tmp/track2_golden` symlink) |
| `x86linux_cross_build` | `HOST_VERIFIED` | 5/5 static ELF64 `x86_64` binaries built and header-verified (`7f454c460201` / `02003e00`) with zero `libcuda.so` and zero huge static BSS |
| `sm90_nvdisasm` | `NOT_RUN` | Prior `sm90_v4/` sweep (`632081320`, `eff33af92`): `3/20 PASS`, `17/20 FAIL` solely on `wb=0` in `STG.E`/`STS.32`. Fixed to `wb=7` (`t3s_audit_inst` now rejects `wb!=7` on stores); awaiting `nvdisasm --binary SM90` re-check |
| `qemu_x86_64` | `NOT_RUN` | `qemu-x86_64` absent on macOS host |
| `physical_gb10_gpu` | `NOT_RUN` | No Spark GB10 GPU claim taken |
| `physical_h200_gpu` | `NOT_RUN` | Prior `sm90_v3/` run (`632078695`, deleted, `104s`, `~$0.13`, `XID_DELTA=5`): `kid=0 vecadd` and `kid=1 hbm3_copy` bit-exact `PER_KERNEL_PASS`, `kid=2 bf16_gemm` `FAIL` (`max_abs_err_x1e9=11000000000`, `guard_pre_ok=1 guard_post_ok=1`), `Xid 13`/`Xid 31` null read `@ 0x0_00000000` poisoning channel for `kid=3..19`. Step B.3 fixes staged; full 20/20 live H200 run is `NOT_RUN`. Runner fails closed `rc=75` (`BLOCKED_HARDWARE`) without `/dev/nvidiactl` |
| `XID_DELTA` | `NOT_RUN` | Zero GPU opened by this Step B.3 build (`xid_source="host_dmesg_required"`; prior `sm90_v3/` droplet `632078695` recorded `XID_PRE=0 XID_POST=5 XID_DELTA=5` from uninitialized `desc[UR0]` read) |

## Honest Scope of Live Runner Modes (`h200_t3_runner.om`)

- `--dry`, `--dump-sass <dir>`, `--selftest-parity`, and `--selftest-dry` (incl. `v9_smoke=1` exercising `ov9_ns5_arena`, `fg_tp_init`, `fg_eswa_init`, and `fg_eswa_update_ema`) run offline.
- `--selftest-kernels` allocates the dedicated `163840`-byte disjoint VRAM slab (`20 x 8192` B, 40x 256B QNaN guards), launches all 20 SM90 kernels, reads back guards + `out`, continues through every kernel (`passed=P failed=F guards_ok=G`), prints `PER_KERNEL_PASS`/`PER_KERNEL_FAIL` with `max_abs_err_x1e9` and `rel_err_x1e9`, and returns `rc=3` if `F > 0`.
- `--verify-step [--mini]`, `--train-steps N [--optim tier-a|v9] [--shards <dir>]`, and `--eval-val [--shards <dir>]` replace the prior `rc=78` stubs with real NVRM open/upload, arena planning, FineWeb10B shard loading (`fg_fw_load_file`), SM90 VRAM slab launches + QNaN guard checks, optional `optim_v9`+`sym_teleport`+`eigen_swa` smoke step (`--optim v9`), exact `model_t3_ref.om` finite loss/grad-norm verification, and JSONL telemetry honestly tagged `scope="HOST_REF_PLUS_SM90_SLAB_SMOKE"` / `"HOST_SHARD_PLUS_SM90_SLAB_SMOKE"` (not full 124M end-to-end tensor-core weight step yet).

## Step B.2 Live H200 Results (`sm90_v3/`, Droplet `632078695`) and Step B.3 Fixes

Step B.2 (`52037d77f`) ran on droplet `632078695` (`104s`, `~$0.13`, deleted, `0` active droplets):

- `test_m22_host`: `PASS checks=146` (`rc=0`) on native Linux `x86_64`.
- `h200_nvdisasm_check.sh`: `NVDISASM_CHECK=PASS kernels=20 invalid=0` (`rc=0`).
- Live Zero-CUDA H200 `--selftest-kernels` (`rc=3`): `kid=0 vecadd` PASS (bit-exact), `kid=1 hbm3_copy` PASS (bit-exact), `kid=2 bf16_gemm` FAIL (`max_abs_err_x1e9=11000000000`, `guard_pre_ok=1 guard_post_ok=1`). `dmesg` reported `Xid 13` (SM Out Of Range Address) + `Xid 31` (MMU read fault `@ 0x0_00000000`), poisoning the channel for `kid=3..19`.

Step B.3 fixes (`sm90_kernels.om`, `h200_t3_runner.om`, `test_m22_host.om`, `gate_m22_host.sh`):

- `desc[UR4]` encoding and prologue: emitted `ULDC.64 UR4, c[0x0][0x208]` (`wb=0`) in `t3s_prologue_1d`, set `UR4` in `lo` bits `32..37` for `t3s_ldg_f32`/`t3s_ldg_u16` (`0x0000000400007981`, matching `sm90_enc.om:89`), and set `UR4` in `hi` bits `0..5` for `t3s_stg_f32` (`0x0c101904`, matching `sm90_enc.om:94`).
- `blockDim.x` CB offset: fixed `t3s_prologue_1d` from `c[0x0][0x28]` to `c[0x0][0x000]` (matching `vecadd.sass.dis:7`).
- SM90 scoreboard barriers/waits: added `t3s_ldc32`/`t3s_ldc64` with `wb=0, wt=0x3f`; tracked variable-latency ops (`LDG`, `STG`, `LDS`, `STS`, `MUFU`, `SHFL`) with `wb=0, rb=1, wt=0x3f`; set `st=15, wt=0x3f` on fixed-latency ALU consumers; added barrier-drain `NOP` (`wt=0x3f`) in `t3s_epilogue` before `sm90_exit`.
- Fixed write-write race in `rope_fwd`/`rope_bwd` by switching input/output element stride from `4` to `8` bytes (pair indexing).
- Updated `h2r_st_upload_cb_for` to pre-fill `cb[0x000..0x014]` (`bx`, `by`, `bz`, `gx`, `gy`, `gz`), added exact BF16 `A[32,16]`/`B[16,16]` prep + `C=A@B^T` reference for `kid=2 bf16_gemm`, added exact warp/SASS-matching references for `K4/K5/K6/K7/K8/K9/K10/K11/K15/K18`, and tracked exact `guards_ok` count in `h2r_st[5]`.
- Added `tm22_test_sm90_invariants` (`318`), `NC12` (`LDG desc[UR0]`), `NC13` (`STG desc[UR0]`), `NC14` (`STG wb!=7`), and Rule 24 mutants `M9..M13` (`13/13` killed).

Step B.4 fix from live `sm90_v4/` (`eff33af92`, droplet `632081320`, `93s`, `~$0.12`, deleted, `0` active droplets, `XID_DELTA=0`): `nvdisasm --binary SM90` passed `3/20` and flagged only `STG.E` (`0x986`) and `STS.32` (`0x988`) because SM90 stores require `wb=7` (no write barrier). Changed both `t3s_stg_f32` and `t3s_sts_f32` to `t3s_cw 4 7 1 0x3f`, enforced `wb==7` on `0x986`/`0x988` in `t3s_audit_inst`, added `NC14` (`415`) in `test_m22_host.om`, and added `M13_STG_WB_SET` in `gate_m22_host.sh`.

## Staged `x86_ready/` Artifacts (`SHA256SUMS.txt`)

| File | Bytes | SHA-256 |
|---|---:|---|
| `test_geom` | `755070` | `f0579933455774dee98c2d3dc26e6c089fc4c298a90b515644570b478aabac5c` |
| `test_m21` | `865936` | `86416b3b7eb184c5d4d602791aff1d8173372d6bd235c66b97a58e22a732dc2a` |
| `test_m24_optim` | `951373` | `a315932925ac876185de0f6e1bb8b7ecbd3f181c0e27d58cf3a6d363b7a5b91c` |
| `test_m22_host` | `1284253` | `dfd27acf054324774b5932d5b6f2264b7384cfe839271835fed130b2258b9404` |
| `h200_t3_runner` | `1416417` | `3a250d0dba528143bff376accef813226526b00f07066c1b3da42fc8f558e80b` |
| `h200_nvdisasm_check.sh` | script | `97c164ebe175d0242f085a2cfc906909aa057eca9b9c8dc5cbe9c369998aa906` |

## Static Audit (`omega-inspector scan --strict`)

- `train/forge/t3/h200_t3_runner.om`: `CLEAN`, `rc=0`, `functions=87`, `max_regs=14`, `reg_over=0`, `param_over6=0`, `nested_new=0`.
- `train/forge/t3/sm90_kernels.om`: `CLEAN`, `rc=0`, `functions=70`, `max_regs=14`, `reg_over=0`, `param_over6=0`, `nested_new=0`.
- `train/forge/t3/test_m22_host.om`: `CLEAN`, `rc=0`, `functions=23`, `max_regs=12`, `reg_over=0`, `param_over6=0`, `nested_new=0`.

## Regression Gates Summary

- `sh train/forge/gate_geom.sh`: `GATE_GEOM PASS` (`TEST_GEOM PASS checks=57`, `OMEV02_KERNEL_V2_PASS decls=29 axiom_mask=0`, `neg_bad_evp verify_rc=76`, `neg_tamper_omev2 rc=74`)
- `sh train/forge/t3/gate_m21.sh`: `GATE_M21 PASS` (`TEST_M21 PASS checks=363`, `PARITY_M21 PASS`)
- `sh train/forge/t3/gate_m24.sh`: `GATE_M24 PASS` (`TEST_M24 PASS checks=148`, `neg_ns5_arena_undersized rc=103`, `neg_kls_arena_undersized rc=103`)
- `sh train/forge/t3/gate_m22_host.sh`: `GATE_M22_HOST PASS kernels=20 mutants_killed=13` (`TEST_M22 PASS checks=150`, `H200_T3_DRY=PASS code_bytes=14976`, `H200_T3_PARITY=PASS`, `H200_T3_SELFTEST_DRY=PASS kernels=20 disjoint=1 guards=40 neg_controls=2 v9_smoke=1 dry_sim=1`, `H200_T3_DUMP_SASS=PASS code_bytes=14976`, `no_gpu_fail_closed=PASS rc=75`, `hopper_pins=UNTOUCHED`, `M9..M13` killed)
- Preserved branches: `codex/forge-t3-sm90` (`5e60a44bf271020a78de213535241448e12ad57c`), `codex/forge-t3-gpt2` (`3bb6f92b34baa8577f601c82000c2fbdd3d35a4e`).
