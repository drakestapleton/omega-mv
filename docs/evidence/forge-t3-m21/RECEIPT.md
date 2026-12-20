# Receipt: Omega Forge Track 3 Milestone M2.1 (`codex/forge-t3-gpt2`)

## What This Unlocks

Before porting Track 3 `GPT(50304, 12, 768)` onto accelerator backends, we need a trustworthy pure-Omega data reader and exact CPU math oracle that agree with the reference PyTorch run. This milestone delivers a Pure Seeded OM-2 FineWeb10B `.bin` shard reader and an exact configurable FP64 Track 3 GPT reference model stacked directly on `codex/forge-geom-opt`, verified against Track 1's exported `PyTorch 2.9.1+cu129` (`NVIDIA H200`) golden dumps (`track2_golden.tar.gz`) with zero C, GCC, or Python runtime scaffolding.

## Exact Scope and Honest Hardware Labels

| Scope Label | Status | Evidence |
|---|---|---|
| `host_cpu_macos_a64` | `HOST_VERIFIED` | Apple Silicon `arm64`: `sh train/forge/t3/gate_m21.sh` -> `GATE_M21 PASS`, `TEST_M21 PASS checks=363`, `PARITY_M21 PASS` |
| `x86linux_cross_build` | `HOST_VERIFIED` | `target x86linux` ELF built cleanly via `omc` (`865936` bytes) |
| `host_cpu_spark_a64` | `NOT_RUN` | No Spark run executed in this isolated MacBook worktree |
| `qemu_x86_64` | `NOT_RUN` | Not executed on MacBook host |
| `physical_gb10_gpu` | `NOT_RUN` | No Spark GPU claim taken (scheduled in M2.2/M2.3) |
| `physical_h100_gpu` | `NOT_RUN` | No cloud GPU provisioned by this milestone; parity used Track 1's pre-exported `track2_golden.tar.gz` |

## Files Added

- `train/forge/data/fineweb_bin.om`: Pure-OM-2 FineWeb10B `.bin` shard reader (`256 x int32` header, `magic=20240520`, `version=1`, `num_tokens=header[2]`, byte offset `1024`, streaming 64 KiB chunked LE `uint16` decode, strict magic/version/count/truncation/trailing-byte/capacity/open refusals, distributed `rank`/`world_size` slicing matching `train_gpt_v9_solo1.py` `pos + batch_size + 1 >= cur_tokens`, multi-shard wrap + `wrap_flag=0` EOF).
- `train/forge/t3/model_t3_ref.om`: Configurable Pure-OM-2 FP64 CPU reference of Track 3 `GPT(vocab, n_layer, n_embd, n_head, head_dim, T)` (zero static globals, nested/chunked loops, supports mini `GPT(256, 2, 128)` and full `GPT(50304, 12, 768)` = `162354816` params): untied `embed`/`proj`, linear biases on `q/k/v/proj/fc/mlp.proj/lm_head`, post-embed/pre-attn/pre-MLP/pre-head `RMSNorm`, parameterless QK-`RMSNorm`, half-truncate RoPE (`(1/1024)^linspace(0, 1, E/4)` + `E/4` zeros), causal SDPA with fixed `scale=0.12`, `ReLU(x)^2`, rational softcap `15*x*rsqrt(x^2+225)`, exact analytical backward (`sum` and `mean` CE loss), Track 3 init, and `t3_tp_fill_meta` integration with `train/forge/core/sym_teleport.om`.
- `train/forge/t3/test_m21.om`: `363`-check verification suite (FineWeb10B positive + negative controls, full `GPT(50304, 12, 768)` layout audit, RoPE zero-truncation, `scale=0.12` default + sensitivity, `ReLU^2`, softcap, end-to-end 2-layer `sym_teleport.om` cubic invariance `<= 1e-14`, `eigen_swa.om` EMA+RMS-65 integration, 18/18 finite-difference gradients including large-logit softcap curvature, and `sum` vs `mean` scaling).
- `train/forge/t3/test_m21_parity.om`: Pure-OM-2 parity binary reading raw `.i32`/`.f32`/`.f64` files directly from `track2_golden.tar.gz` (zero Python wrapper), calling `model_t3_ref.om` primitives over `<= 2.5 MiB` stack tiles backed by global BSS pools.
- `train/forge/t3/gate_m21.sh`: Single-command M2.1 gate (`omega-inspector scan --strict`, 672B `OMSC01` capsule + `tamper_rc=61`, native `test_m21`, `x86linux` cross-ELF, and `test_m21_parity` against `track2_golden.tar.gz`).
- `docs/evidence/forge-t3-m21/RECEIPT.md`, `train/forge/UNITS.md`, `CONTRIBUTORS.md`.

## Static Audit (`omega-inspector scan --strict`)

| File | Verdict | `rc` | `functions` | `max_regs` | `reg_over` | `param_over6` | `nested_new` |
|---|---|---|---:|---:|---:|---:|---:|
| `train/forge/data/fineweb_bin.om` | `CLEAN` | `0` | `17` | `15` | `0` | `0` | `0` |
| `train/forge/t3/model_t3_ref.om` | `CLEAN` | `0` | `79` | `15` | `0` | `0` | `0` |
| `train/forge/t3/test_m21.om` | `CLEAN` | `0` | `24` | `15` | `0` | `0` | `0` |
| `train/forge/t3/test_m21_parity.om` | `CLEAN` | `0` | `44` | `15` | `0` | `0` | `0` |

Capsule verification: `672` bytes `OMSC01`, 1-bit flip at byte 16 rejected with `tamper_rc=61`.

## PyTorch Golden Parity (`track2_golden.tar.gz`)

Source fixture: `track2_golden.tar.gz` (`SHA-256 91ec9deac204a5094f3338a339add522b08a4e8de8ea84e4b9bff4c14ecf4e75`), exported from `KellerJordan/modded-nanogpt` PR `#434` (`edb2f49e5ca7b2f1f1c296cba626b25e45344b03`, `train_gpt_v9_solo1.py` `SHA-256 c82384789a0990131afdd6b928f78e6c894949bed2ae0a7a517e744bbedfee63`, `torch==2.9.1+cu129`, `NVIDIA H200` export from Track 1).

Running the live parity test caught a real sign error in `t3_sin_poly` odd-power Taylor terms (lowering `mini` logits max error from `0.059` to `1.002e-6` and grad rel error from `0.020` to `4.06e-7`), fixed in `train/forge/t3/model_t3_ref.om`.

| Model / Op | Metric | Measured Error | Threshold | Result |
|---|---|---:|---:|---|
| `mini` `GPT(256, 2, 128, H=1, T=64)` | `loss_mean` abs err | `9.3e-8` (`mini_loss_err_x1e9=93`) | `< 1e-6` | `PASS` |
| `mini` (`16,384` logits) | `logits` max abs err | `1.002e-6` (`mini_logits_max_x1e9=1002`) | `< 1e-5` | `PASS` |
| `mini` (`462,080` grads) | `grad` rel Frob err | `4.06e-7` (`mini_grad_rel_x1e9=406`) | `< 1e-4` | `PASS` |
| `mini2h` `GPT(256, 2, 256, H=2, T=32)` | `loss_mean` abs err | `4.9e-8` (`m2h_loss_err_x1e9=49`) | `< 1e-6` | `PASS` |
| `mini2h` (`8,192` logits) | `logits` max abs err | `1.409e-6` (`m2h_logits_max_x1e9=1409`) | `< 1e-5` | `PASS` |
| `mini2h` (`1,710,336` grads) | `grad` rel Frob err | `4.75e-7` (`m2h_grad_rel_x1e9=475`) | `< 1e-4` | `PASS` |
| `Eigen-SWA` `curvature_filter` (`8x8`) | `lambda_ij` max abs err | `< 1e-15` (`eswa_lam_max_x1e15=0`) | `< 1e-12` | `PASS` |

## Mutation Self-Check (Rule 24: 4/4 Killed)

| Mutant | Fault Injected in `/tmp` Copy of `model_t3_ref.om` | Result | Killing Check |
|---|---|---|---|
| `M1_SOFTCAP_DERIV` | `cap * ir` instead of `cap^3 * ir^3` in `t3_head_bwd_row` | `KILLED rc=1` | `check=80` (large-logit softcap FD gradient) |
| `M2_ROPE_NO_ZERO_TRUNC` | populate `0..half` instead of `0..qtr` in `t3_build_rope` | `KILLED rc=1` | `check=60` (RoPE zero-truncated second half) |
| `M3_WRONG_ATTN_SCALE` | default `1/sqrt(128)` instead of `0.12` in `t3_cfg_init` | `KILLED rc=1` | `check=68` (initial run survived; strengthened `test_m21.om` with explicit `0.12` default check) |
| `M4_RELU_NOT_SQ` | `ReLU(x)` instead of `ReLU(x)^2` in `t3_relu2_fwd`/`t3_relu2_bwd` | `KILLED rc=1` | `check=64` (`ReLU^2` activation exactness) |

## Reproduction Command

```sh
sh train/forge/t3/gate_m21.sh
```

```text
[gate_m21] 1/4: omega-inspector strict scan + 672B OMSC01 capsule
  inspector=CLEAN capsule=672B tamper_rc=61
[gate_m21] 2/4: compile & run test_m21 (Darwin/arm64)
  Darwin/arm64: TEST_M21 PASS checks=363
  x86_64_cross: ELF built (865936 bytes)
[gate_m21] 3/4: PyTorch Track 1 golden parity (track2_golden.tar.gz)
  Darwin/arm64: PARITY_M21 PASS mini_loss_err_x1e9=93 mini_logits_max_x1e9=1002 mini_grad_rel_x1e9=406 m2h_loss_err_x1e9=49 m2h_logits_max_x1e9=1409 m2h_grad_rel_x1e9=475 eswa_lam_max_x1e15=0
[gate_m21] 4/4: GATE_M21 PASS
```
