# Host Verification Receipt: `seed/sm121/irsm121.om` (`OSC1IR v1 -> sm_121` SASS)

- **Date:** 2026-11-29
- **Scope:** `HOST_VERIFIED` (Linux AArch64 DGX Spark CPU + macOS Apple Silicon `target a64macos`); **Physical GB10 GPU execution: `NOT_RUN`** (zero GPU device writes, zero `/dev/vfio/*` or `/dev/nvidia*` touch).
- **Implementation Purity:** 100% pure seeded Omega (`.om`) — zero C, zero `gcc`, zero Python, zero CUDA.
- **Compiler Pin:** `seed/out/omc` SHA-256 `85b84c6de85083e4d9d2368015c1ddcab3d863aada922be0e63d774dddf23134` (plus cross-checked with `aienos.com/om/hive-page/omc` `734f0a39319fbfa930bcc62cb30dbf06d47d78e126372b74f5baf478e6126b61` -> `HIVE_OMC_RC=0 BYTES=67756 ERR=0` and MacBook `target a64macos`).

## Persisted Wolfram `math-check` Queries

1. `WolframLanguageEvaluator`:
   - `Integrate[x^2, {x, 0, 1}]` -> `1/3`
   - `Sum[3*i + (2*i + 1), {i, 0, 1000 - 1}]` -> `2498500`
   - `Sum[3*i - (2*i + 1), {i, 0, 1000 - 1}]` -> `498500`
   - `Sum[3*i + (2*i + 1), {i, 0, 1048576 - 1}]` -> `2748777496576`
   - `Sum[3*i - (2*i + 1), {i, 0, 1048576 - 1}]` -> `549754241024`
   - `LOP3.LUT` truth tables (`Ra=0xf0, Rb=0xcc, Rc=0xaa`): `copyA -> 240`, `notA -> 15`, `andAB -> 192`, `orAB -> 252`, `xorAB -> 60`, `muxABC -> 202`
   - SM121 control words `qcw[st, wb, rb, wt, yld]`: `ctl_alu6 -> 1035264`, `ctl_s2r_w0 -> 927744`, `ctl_ldc_w0_r1 -> 141312`, `ctl_ldg_w0_r1 -> 141312`, `ctl_stg_r1 -> 256000`, `ctl_wait01 -> 4180992`
2. `WolframAlpha`: `2^20` -> `1048576`

## Gate Output (`sh seed/sm121/gate-irsm121.sh` on DGX Spark Linux AArch64)

```text
COMPILER seed/out/omc sha256=85b84c6de85083e4d9d2368015c1ddcab3d863aada922be0e63d774dddf23134
PLATFORM Linux 7.0.0-1019-nvidia aarch64
PHYSICAL_GB10 NOT_RUN (host CPU verification only)
PASS tools compiled (pure seeded Omega: irsm121 sim_sm121 sm121dis bwhz_cli hxp1_id monk_check)
PASS modules=17 deterministic=17 disasm_and_hazard_clean=17
PASS differential parity cases=129 (traps=29) demo=3 regression=8
PASS axpy.om single=2498500 grid_1048576=2748777496576 mutant_sub=549754241024
PASS MONK PASS rung=4e063b4c95a2b89d89af58c2eba0e540216a98f579b5eab72770ef27fcc89890 insns=488 swapped=0 stall_ref=2868 stall_cand=2868 hazards=0
PASS negative controls: monk_tamper=12 bwhz_wait_shave=1 monk_wait_shave=17
PASS refusals=17 (all exit codes matched, stdout empty)
PASS IRSM121 HOST_VERIFIED cases=129 demo=3 regr=8 modules=17 refusals=17 PHYSICAL_GB10=NOT_RUN
```

## Artifact Checksums

Verified from repository root with `shasum -a 256 -c docs/evidence/irsm121-20261129/SHA256SUMS.txt`.
