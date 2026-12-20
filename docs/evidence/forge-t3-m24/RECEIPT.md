# Omega Forge Phase 3 Milestone M2.4 Receipt

Pure Seeded OM-2 Track 3 `#424`/`#434` optimizer stack (`eigh_fast.om`, `optim_v9.om`) verified against all 5/5 PyTorch reference optimizer sub-op dumps in `track2_golden.tar.gz`, analytical unit checks, Track 3 `sym_teleport.om`/`eigen_swa.om` interoperability, `omega-inspector` strict scan + 672B `OMSC01` capsule (`tamper_rc=61`), `target x86linux` cross-ELF build, and 6/6 Rule 24 mutants killed.

- **Branch:** `codex/forge-t3-gpt2` (stacked on M2.1 `367a089305065a914e870841686129c530aaa7e7`)
- **Host:** macOS arm64 (`target a64macos`, `/Users/drakestapleton/.local/bin/omc`)
- **Zero-C/Python:** 100% Pure Seeded OM-2 in first-party `omega-mv` code (zero C, GCC, Python, or Lean scaffolding)
- **Reference fixture provenance:** `track2_golden.tar.gz` (`SHA-256 91ec9deac204a5094f3338a339add522b08a4e8de8ea84e4b9bff4c14ecf4e75`, produced by Track 1 under `torch==2.9.1+cu129` on NVIDIA H200); reference PR #434 script `train_gpt_v9_solo1.py` (`SHA-256 c82384789a0990131afdd6b928f78e6c894949bed2ae0a7a517e744bbedfee63`)

## Honest Scope Labels

- `host_cpu_macos_a64=HOST_VERIFIED`
- `x86linux_cross_build=HOST_VERIFIED`
- `host_cpu_spark_a64=NOT_RUN`
- `qemu_x86_64=NOT_RUN`
- `physical_gb10_gpu=NOT_RUN` (No Spark GPU claim taken)
- `physical_h100_gpu=NOT_RUN` (No H100/H200 GPU claim taken for M2.4 Pure-OM-2 binaries)

## Delivered Files & SHA-256

| File | SHA-256 | Role |
|---|---|---|
| `train/forge/t3/eigh_fast.om` | `ed2aecc9e83248d003a8b2f211fe1059cf722158aad7ec566bae3e15d92a0a82` | EISPACK `tred2` Householder tridiagonalization + `tql2` implicit-shift Wilkinson QL symmetric eigensolver + descending sort (`bound 65536`, zero static BSS globals, scales to `768x768` and `3072x3072`) |
| `train/forge/t3/optim_v9.om` | `22b215d15dd3df9c68b545ea39d9d8900079def5ada566696d7dc7f084edb8e1` | Pure-OM-2 `#424`/`#434` optimizer stack incl. zero-cap caller-arena `ov9_ns5_arena` and `ov9_kls_invsqrt_eigh_arena` (`trap 3` on undersized buffers, 64K-chunked helpers for `768x768`/`3072x3072`), `ov9_ns5`, `ov9_soap_eigh`, `ov9_soap_apply`, `ov9_kls_invsqrt_{eigh,cans}`, `ov9_normuon`, `ov9_neu_rotate_ip`, `ov9_right_polar_blend`, `ov9_gain_step_{softplus,head_md}`, `ov9_muon_radial_step`, `ov9_eman_{before_fwd,after_step}`, `ov9_anchor_update`, `ov9_xkfac_{row_weights,blend_cov}`, `ov9_bimaxwell_step`, `ov9_rownorm_embed_eig_cov` |
| `train/forge/t3/test_m24_optim.om` | `1c29993178875845e54e34b694be4da7f8ad1e030aa43a76cd3530bc133f5290` | Pure-OM-2 verification suite (`TEST_M24 PASS checks=148`) covering 5/5 PyTorch golden dumps, `eigh_fast` 16x16 & 64x64 (`<= 1e-12`), arena parity + `n=192` KLS `eigh` (`<= 1e-10`), analytical unit checks for all section 5/6 ops, and `sym_teleport.om`/`eigen_swa.om` interop |
| `train/forge/t3/gate_m24.sh` | `539d2e1581100e1a196fb0352153bfa3827116cec8a363a0ba8150762d6cf6d2` | End-to-end verification gate (`GATE_M24 PASS`) incl. undersized-buffer `trap 3` (`rc=103`) negative controls |

## `omega-inspector scan --strict`

- `train/forge/t3/eigh_fast.om`: `{"tool":"omega-inspector","command":"scan","engine":"pnp","rc":0,"verdict":"CLEAN","functions":17,"edges":18,"max_regs":15,"reg_warn":7,"reg_over":0,"spill_regs":0,"param_over6":0,"decl_after_fn":0,"nested_new":0,"long_ident":0,"eager_bounds":0,"unbounded_while":0,"witt_xor_guard":0,"call_cycles":0,"zeon_retry_trap":0,"err16_syntax":0,"err11_ambig":0,"err9_params":0,"err25_target":0}`
- `train/forge/t3/optim_v9.om`: `{"tool":"omega-inspector","command":"scan","engine":"pnp","rc":0,"verdict":"CLEAN","functions":74,"edges":93,"max_regs":15,"reg_warn":37,"reg_over":0,"spill_regs":0,"param_over6":0,"decl_after_fn":0,"nested_new":0,"long_ident":0,"eager_bounds":0,"unbounded_while":0,"witt_xor_guard":0,"call_cycles":0,"zeon_retry_trap":0,"err16_syntax":0,"err11_ambig":0,"err9_params":0,"err25_target":0}`
- `train/forge/t3/test_m24_optim.om`: `{"tool":"omega-inspector","command":"scan","engine":"pnp","rc":0,"verdict":"CLEAN","functions":26,"edges":65,"max_regs":15,"reg_warn":6,"reg_over":0,"spill_regs":0,"param_over6":0,"decl_after_fn":0,"nested_new":0,"long_ident":0,"eager_bounds":1,"unbounded_while":0,"witt_xor_guard":0,"call_cycles":0,"zeon_retry_trap":0,"err16_syntax":0,"err11_ambig":0,"err9_params":0,"err25_target":0}`
- **Capsule:** `672B` `OMSC01` verified clean; 1-bit flip at byte 16 rejected with `tamper_rc=61`.

## Gate Output (`sh train/forge/t3/gate_m24.sh`)

```text
[gate_m24] 1/4: omega-inspector strict scan + 672B OMSC01 capsule
  inspector=CLEAN capsule=672B tamper_rc=61
[gate_m24] 2/4: PyTorch Track 1 golden optimizer parity + unit suite (Darwin/arm64)
  Darwin/arm64: ns5_rel_e6=6561 ns5_cos_e6=999978 soap_dot_e6=1000000 kls_eigh_e9=3111 kls_cans_e6=18 normuon_e9=220 neurot_e9=280 rpolar_e9=1754 muon_cos_e6=812249 muon_nr_e6=1017381 TEST_M24 PASS checks=148
[gate_m24] 3/4: arena undersized-buffer trap 3 refusals + x86_64 cross-compile
  neg_ns5_arena_undersized: refused rc=103
  neg_kls_arena_undersized: refused rc=103
  x86_64_cross: ELF built (951373 bytes)
[gate_m24] 4/4: GATE_M24 PASS
```

### 5/5 PyTorch Golden Optimizer Dump Comparison

| Golden Dump | Metric | Observed | Bound | Result |
|---|---|---|---|---|
| `v9_ns5` (`32x16`, BF16 RNE, 12 steps, `a=2,b=-1.5,c=0.5`) | `rel_frob` / `cosine` | `0.006561` (`ns5_rel_e6=6561`) / `0.999978` (`ns5_cos_e6=999978`) | `<= 1.0e-2` / `>= 0.9999` | PASS |
| `soap_eigh` (`16x16`, descending, `1e-6*mean*I`) | min `\|<q_got, q_ref>\|` | `1.000000` (`soap_dot_e6=1000000`) | `>= 0.999` | PASS |
| `kls_invsqrt` (`16x16`, `damping=1e-3`) | `eigh` `max_abs` / `cans` `rel_frob` vs `ke` | `3.111e-6` (`kls_eigh_e9=3111`) / `0.000018` (`kls_cans_e6=18`) | `<= 1.0e-5` / `<= 0.05` | PASS |
| `normuon` (`32x16`, `axis=1`, `eps=1e-10`) | `max_abs` | `2.20e-7` (`normuon_e9=220`) | `<= 1.0e-6` | PASS |
| `neu_rotate` (`32x16`, `axis=0`, `alpha=0.5`, `eps=1e-8`) | `max_abs` | `2.80e-7` (`neurot_e9=280`) | `<= 1.0e-6` | PASS |
| `_right_polar_blend` (`32x16`, `blend=0.75`) | `max_abs` | `1.754e-6` (`rpolar_e9=1754`) | `<= 1.0e-5` | PASS |
| `simple_step0_muon_update` (`128x128`, rank-64) | `cosine` / norm ratio | `0.812249` (`muon_cos_e6=812249`) / `1.017381` (`muon_nr_e6=1017381`) | `>= 0.80` / `[0.95, 1.05]` | PASS |

## Rule 24 Mutant Self-Check (6/6 Killed, `/tmp` copies only)

```text
KILLED M1_WRONG_NS5_COEFF rc=1 out=TEST_M24 FAIL check=20
KILLED M2_DROP_TANGENT_PROJ rc=1 out=TEST_M24 FAIL check=51
KILLED M3_WRONG_KLS_EXPONENT rc=1 out=TEST_M24 FAIL check=41
KILLED M4_BREAK_EIGH_ORTHO rc=1 out=TEST_M24 FAIL check=11
KILLED M5_FLIP_RPOLAR_BLEND rc=1 out=TEST_M24 FAIL check=53
KILLED M6_SWAP_BIMAXWELL_MIX rc=1 out=TEST_M24 FAIL check=86
MUTANTS_M24 PASS killed=6/6
```

## Regression Gates

- `sh train/forge/t3/gate_m21.sh`: `GATE_M21 PASS` (`TEST_M21 PASS checks=363`, `x86_64_cross: 865936 bytes`, `PARITY_M21 PASS mini_loss_err_x1e9=93 mini_logits_max_x1e9=1002 mini_grad_rel_x1e9=406 m2h_loss_err_x1e9=49 m2h_logits_max_x1e9=1409 m2h_grad_rel_x1e9=475 eswa_lam_max_x1e15=0`)
- `sh train/forge/gate_geom.sh`: `GATE_GEOM PASS` (`TEST_GEOM PASS checks=57`, `x86_64_cross: 755070 bytes`, `OMEV02_KERNEL_V2_PASS decls=29 axiom_mask=0`, `neg_bad_evp: verify_rc=76`, `neg_tamper_omev2: rejected rc=74`)

## Open Notes

- No live `768x768` or `3072x3072` benchmark was timed on CPU (kept CPU tests small and fast per task rules; `eigh_fast.om`, `ov9_ns5_arena`, `ov9_kls_invsqrt_eigh_arena`, and `ov9_soap_eigh` use 64K-chunked loops with zero fixed local caps for scaling and are verified at `16x16`, `64x64`, and `192x192` — strictly exceeding the legacy `n <= 128` wrapper cap).
- `target x86linux` cross-ELF compilation passed (`951373 bytes`), but runtime execution under `qemu-x86_64` and native Spark aarch64 host execution are `NOT_RUN`.
