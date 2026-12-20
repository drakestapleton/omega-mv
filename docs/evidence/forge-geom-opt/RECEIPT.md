# Receipt: Omega Forge Track 3 Geometric Optimizers (`codex/forge-geom-opt`)

## What This Unlocks

Training deep neural networks with adaptive optimizers leaves hidden scale drift inside MLP layers and anisotropic noise along high-curvature directions at evaluation time. This delivery adds Pure Seeded OM-2 **Symmetry Teleportation** (`ReLU^2` and `SwiGLU`/`ReLU`), **Eigen-SWA** (diagonal, one-sided right eigenbasis, and two-sided Kronecker eigenbasis with a deterministic cyclic Jacobi eigensolver), and **RMS-65** row-norm restoration directly inside `train/forge/`, backed by a zero-axiom Evidentia `OMEV02` proof and an 8-mutant self-check.

## Exact Scope and Honest Hardware Labels

| Scope Label | Status | Evidence |
|---|---|---|
| `host_cpu_macos_a64` | `HOST_VERIFIED` | Apple Silicon `arm64`: `sh train/forge/gate_all.sh` -> `GATE_ALL PASS milestones=7 (M1..M6+geom)`, `TEST_GEOM PASS checks=57` |
| `x86linux_cross_build` | `HOST_VERIFIED` | `target x86linux` ELF built cleanly via `omc` (`755070` bytes) |
| `host_cpu_spark_a64` | `NOT_RUN` | No Spark run executed in this isolated MacBook worktree |
| `qemu_x86_64` | `NOT_RUN` | Not executed on MacBook host |
| `physical_gb10_gpu` | `NOT_RUN` | No GPU claim taken; GPU training integration belongs to Track 2 |
| `physical_h100_gpu` | `NOT_RUN` | No cloud GPU provisioned |

## Files Added and Modified

- `train/forge/core/sym_teleport.om`: Self-contained Pure-OM-2 symmetry teleportation (`fg_tp_*` / `FG_TP_*`, local Cody-Waite `fg_tp_exp`/`fg_tp_log`, `FG_TP_DEG_LINEAR=1`, `FG_TP_DEG_QUAD=2`, `FG_TP_LAYOUT_ROW_COL=0`, `FG_TP_LAYOUT_COL_ROW=1`, covariant transport for AdamW/Lion/Muon/SF-AdamW/weight-buf/Gram, `model_dense.om` wrappers skipping `wo[8]` gate).
- `train/forge/core/eigen_swa.om`: Self-contained Pure-OM-2 Eigen-SWA + RMS-65 (`fg_eswa_*` / `FG_ESWA_*`, 64K-chunked loops, population-std curvature filter, `fg_eswa_apply_diag`, `fg_eswa_apply_right`, `fg_eswa_apply_kron`, deterministic cyclic Jacobi `fg_eswa_sym_eigh`).
- `train/forge/formats/toml_cfg.om`: Optional `[geom]` keys (`teleport_every`, `teleport_start`, `teleport_end`, `teleport_alpha_nanos`, `eswa_start`, `eswa_tau`, `rms_start`, `rms_tau`), default `0` (256-byte `FGSC01` wire blob unchanged), enforces `teleport_end < rms_start` (`FG_TOML_ERR_GEOM_ORDER=7`).
- `train/forge/proofs/geom_opt_invariance.evp` and `geom_opt_invariance.omev2`: Zero-axiom `OMEV02` proof (`decls=29`, `axiom_mask=0`, `slab_merkle_root=1b9c8346f2debade13fb1c44707f5a94b0ef7007ba5dc2c54ab81d0c90375392`, `payload_sha256=aeeb033031b833928b4f5d4e6e557bd35de75b7599ae44442eabed9d40e25c60`).
- `train/forge/proofs/geom_opt_invariance_bad.evp`: Negative control using broken `c^-1` exponent for degree-2 `ReLU^2` (authored unchecked `rc=0`, rejected by `evidentia_kernel_v2 --verify-v2 --no-axioms` with `rc=76`).
- `train/forge/tests/test_geom.om` and `train/forge/gate_geom.sh`: Verification suite (`57` checks including 200-step synthetic LM A/B: `AB_BASE_LOSS_X1E4=17`, `AB_GEOM_LOSS_X1E4=27`), `omega-inspector scan --strict`, 672B `OMSC01` capsule (`tamper_rc=61`), and `OMEV02` positive + negative controls.
- `train/units.tsv`, `train/forge/gate_all.sh`, `train/forge/UNITS.md`, `train/forge/README.md`, `CONTRIBUTORS.md`.

## Static Audit (`omega-inspector scan --strict`)

| File | Verdict | `rc` | `max_regs` | `reg_over` | `param_over6` | `nested_new` |
|---|---|---|---|---|---|---|
| `train/forge/core/sym_teleport.om` | `CLEAN` | `0` | `15` | `0` | `0` | `0` |
| `train/forge/core/eigen_swa.om` | `CLEAN` | `0` | `15` | `0` | `0` | `0` |
| `train/forge/formats/toml_cfg.om` | `CLEAN` | `0` | `11` | `0` | `0` | `0` |
| `train/forge/tests/test_geom.om` | `CLEAN` | `0` | `15` | `0` | `0` | `0` |

## Evidentia `OMEV02` Proof Verification

```text
OMEV02_KERNEL_V2_PASS profile=1 decls=29 slab_merkle_root=1b9c8346f2debade13fb1c44707f5a94b0ef7007ba5dc2c54ab81d0c90375392 payload_sha256=aeeb033031b833928b4f5d4e6e557bd35de75b7599ae44442eabed9d40e25c60 kernel_sha256=UNAVAILABLE io_mode=pread axiom_mask=0 declared_axioms=NONE
neg_bad_evp: auth_rc=0 verify_rc=76
neg_tamper_omev2: rejected rc=74
```

Theorems proved (zero axioms, zero Lean): `GeomOpt.swigluTeleportInvariance`, `GeomOpt.swigluListInvariance`, `GeomOpt.relu2TeleportInvariance`, `GeomOpt.relu2ListInvariance`, `GeomOpt.covariantMomentCancel`, `GeomOpt.eigenSwaEndpoints`, `GeomOpt.eigenSwaLamOne`, `GeomOpt.rmsRowNormExact`.

## Mutation Self-Check (Rule 24: 8/8 Killed)

| Mutant | Fault Injected | Result | Killing Check |
|---|---|---|---|
| `M1_RELU2_EXP` | `cd = c` instead of `cd = mul c c` in `fg_tp_pow_out` | `KILLED rc=1` | `check=20` (`ReLU^2` `rel \|dy\| <= 1e-14`) |
| `M2_SCALE_WGATE` | `put meta 0 get wo 8` instead of `get wo 10` in `fg_tp_dense_fill_meta` | `KILLED rc=1` | `check=32` (`W_gate` bit-exact untouched) |
| `M3_WRONG_V_EXP` | `ret cd` instead of `ret mul cd cd` for `COV2` in `fg_tp_pow_out` | `KILLED rc=1` | `check=50` (covariant AdamW ratio cancellation) |
| `M4_NO_GEOM_CENTER` | drop `sub uk u_sum` centering in `fg_tp_compute_scales` | `KILLED rc=1` | `check=21` (`\|mean(log c)\| <= 1e-14`) |
| `M5_FLIP_SIGMOID_SIGN` | `sigmoid(-z)` in `fg_eswa_sig_map` | `KILLED rc=1` | `check=62` (curvature filter reference parity) |
| `M6_UNBIASED_STD` | `sub n 1` instead of `n` in `fg_eswa_pop_std` | `KILLED rc=1` | `check=62` (population std `unbiased=False`) |
| `M7_DROP_RMS65` | skip `fg_eswa_restore_rms_slice` in `fg_eswa_apply_diag` | `KILLED rc=1` | `check=69` (row-norm restoration `<= 1e-12`) |
| `M8_TRANSPOSE_AXIS` | invert `ROW_COL` vs `COL_ROW` in `fg_tp_scale_out` | `KILLED rc=1` | `check=20` (`ROW_COL` forward invariance) |

## Reproduction Commands

```sh
sh train/forge/gate_geom.sh
sh train/forge/gate_all.sh
```

```text
[gate_all] GATE_ALL PASS milestones=7 (M1..M6+geom)
```

Note: `gate_m1.sh` through `gate_m6.sh` invoke `evidentia_store author ... --out ...` which exits `rc=86` on argument mismatch; `gate_geom.sh` uses the documented positional form `evidentia_store author SRC NEW` and verifies that `geom_opt_invariance_bad.evp` encodes unchecked (`auth_rc=0`) and is rejected by `evidentia_kernel_v2 --verify-v2 --no-axioms` (`verify_rc=76`).
