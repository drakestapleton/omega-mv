---
verdict: NOT_RUN
host_gate_verdict: HOST_VERIFIED
gpu_silicon_verdict: NOT_RUN
---

# Receipt: Omega Forge Track 3 Phase 3 M2.2 + M2.3 Host (`codex/forge-t3-sm90`)

## What This Unlocks

This milestone prepares the complete host-side Pure Seeded OM-2 SM90 (Hopper H100/H200) kernel emitter library and Zero-CUDA runner binary for Track 3 `GPT(50304, 12, 768)` training, stacked cleanly on `codex/forge-t3-gpt2` (`367a089305065a914e870841686129c530aaa7e7`). It reuses the live-proven `gpu/nvidia/hopper/{context,qmd,sm90_enc}.om` stack untouched, cross-compiles to a static `target x86linux` ELF64 binary with zero `libcuda.so` and zero huge static BSS, and enforces strict instruction/barrier/SMEM/QMD/arena invariants before any ephemeral H200 droplet is launched.

## Exact Scope and Honest Hardware Labels

| Scope Label | Status | Evidence |
|---|---|---|
| `host_cpu_macos_a64` | `HOST_VERIFIED` | Apple Silicon `arm64`: `sh train/forge/t3/gate_m22_host.sh` -> `GATE_M22_HOST PASS kernels=20 mutants_killed=5` (using temp host-only shim in `/tmp` for Linux NVRM ioctls) |
| `x86linux_cross_build` | `HOST_VERIFIED` | Unmodified `context.om`, `qmd.om`, `sm90_enc.om`, `fineweb_bin.om`, `model_t3_ref.om`, `sm90_kernels.om`, `h200_t3_runner.om` compiled via `target x86linux` to static ELF64 x86-64 (`428692` B); `test_m22_host_x86` (`404115` B) |
| `sm90_nvdisasm` | `NOT_RUN` | `nvdisasm` is not installed on this macOS host; `--dump-sass` writes all 20 `.sass` files + `manifest.tsv` (`14464` B total) ready for `nvdisasm --binary SM90` on Spark or H200 |
| `qemu_x86_64` | `NOT_RUN` | `qemu-x86_64` is not installed on this macOS host |
| `physical_gb10_gpu` | `NOT_RUN` | No Spark GB10 GPU claim taken |
| `physical_h200_gpu` | `NOT_RUN` | No cloud H200/H100 droplet provisioned by this milestone; live modes (`--selftest-kernels`, `--verify-step`, `--train-steps`, `--eval-val`) fail closed with exit `75` (`BLOCKED_HARDWARE`) when `/dev/nvidiactl` is absent |
| `XID_DELTA` | `NOT_RUN` | No GPU opened (`xid_delta=NOT_RUN`; live runner emits `xid_source="host_dmesg_required"`) |

## Honest Note on Live H200 Modes

- `--dry`, `--dump-sass <dir>`, and `--selftest-parity` execute fully offline.
- `--selftest-kernels` opens NVRM, uploads all 20 kernels, prefills VRAM with FP32 quiet NaN (`0x7fc00000`) sentinels, launches each kernel via `QMDV04_00`, reads back and counts remaining NaN sentinels, and reports `xid_source="host_dmesg_required"`.
- `--verify-step`, `--train-steps N`, and `--eval-val` validate NVRM/arena/val-shard setup and honestly return exit `78` (`"status":"NOT_RUN"`) until `nvdisasm --binary SM90` and the live H200 step loop are executed in the authorized H200 session. No stubbed `"PASS"` output is emitted.

## Files Added

- `train/forge/t3/sm90_kernels.om`: Pure-OM-2 SM90 SASS emitter library (`20` kernels, `14464` B total, 128-byte aligned slots `<= 16384` B). Reuses `sm90_enc.om` byte-for-byte for `vecadd` (`<= 512 B`), `hbm3_copy`, and `bf16_gemm` (`HMMA.16816.F32.BF16`). Adds documented emitters for `embed_fwd`, `embed_bwd_seg` (deterministic CSR), `rmsnorm_fwd`/`bwd` (learnable + parameterless QK), `rope_fwd`/`bwd` (half-truncate `E=128`), `causal_attn_fwd`/`bwd` (`scale=0.12`), `linear_bias_add`, `relu2_fwd`/`bwd`, `softcap_fwd` (`15*x*rsqrt(x^2+225)`), `kahan_ce_fb` (`V=50304`, Kahan sum + softcap derivative `3375*ir^3`), `grad_accum`, `adamw_step`, `row_col_scale`, and `nan_check`, plus `t3s_audit_kernel` and `t3s_pack_qmd`. All primary opcodes were cross-checked against live-proven `gpu/nvidia/hopper/sm90_enc.om`, `gpu/nvidia/hopper/infer/sm90_q38_k*.om`, `gpu/tile/emit_sm90.om`, and `train/omega-llm/native/gpu/gr.om`.
- `train/forge/t3/h200_t3_runner.om`: Arena-backed Zero-CUDA SM90 runner (zero static globals `> 4096` elems). Dynamic 64B/128B/256B aligned non-overlapping arena planner for `GPT(50304, 12, 768)`: `29388` MiB (`mbs=16, grad_accum=32, eff_bs=524288`) and `108261` MiB (`mbs=64, grad_accum=8, eff_bs=524288`), both fitting inside H200 141 GB VRAM.
- `train/forge/t3/test_m22_host.om`: `141`-check offline verification suite covering all 20 kernel audits, QMDV04_00 (`qtype=2, maj=4`), byte-for-byte reused kernel parity, opcode/immediate checks (`ReLU^2`, softcap, `scale=0.12`, `LDG.E.U16`, `MUFU.SQRT/RCP/EX2/RSQ`, `EXPMASK`), 9 negative controls, FineWeb10B/Track 3 `162354816`-param check, and mini `GPT(32,1,16)` finite fwd/bwd check.
- `train/forge/t3/gate_m22_host.sh`: 8-stage gate including `omega-inspector scan --strict`, 672B `OMSC01` capsule (`tamper_rc=61`), static BSS guard, host execution, `x86linux` ELF64 header verification, pinned hopper diff check, and 5/5 Rule 24 source-level mutants in `/tmp`.

## Static Audit (`omega-inspector scan --strict`)

| File | Verdict | `rc` | `functions` | `max_regs` | `reg_over` | `param_over6` | `nested_new` |
|---|---|---|---:|---:|---:|---:|---:|
| `train/forge/t3/sm90_kernels.om` | `CLEAN` | `0` | `68` | `14` | `0` | `0` | `0` |
| `train/forge/t3/h200_t3_runner.om` | `CLEAN` | `0` | `38` | `14` | `0` | `0` | `0` |
| `train/forge/t3/test_m22_host.om` | `CLEAN` | `0` | `18` | `12` | `0` | `0` | `0` |

- 672B `OMSC01` capsule (`h200_t3_runner.om`): verified clean, flipped byte 16 rejected with `tamper_rc=61`.
- Pinned Hopper files untouched: `gpu/nvidia/hopper/{context,qmd,sm90_enc,h100_bringup}.om`.

## Rule 24 Mutation Self-Check (5/5 Killed)

During initial testing, `M1_MISSING_EXIT` survived because `t3s_audit_inst` masked `lo & 0x1ff == 0x14d`, allowing the guarded bounds-check `@P0 EXIT` (`0x094d`) to mask a missing unconditional terminal `EXIT` (`0x794d`). `t3s_audit_inst` and NC3 in `test_m22_host.om` were tightened to require `lo & 0xffff == 0x794d`. Re-running `sh train/forge/t3/gate_m22_host.sh` killed all 5 mutants:

- `M1_MISSING_EXIT`: killed (`rc=1`, `TEST_M22 FAIL check=24`)
- `M2_RELU2_NO_FMAX`: killed (`rc=1`, `TEST_M22 FAIL check=60`)
- `M3_SOFTCAP_WRONG_MUFU`: killed (`rc=1`, `TEST_M22 FAIL check=68`)
- `M4_CORRUPT_QMD_GRID`: killed (`rc=2`, `H200_T3_DRY=FAIL code=2`)
- `M5_OVERLAP_ARENA`: killed (`rc=3`, `H200_T3_DRY=FAIL code=3`)

## Reproduction Command

```sh
sh train/forge/t3/gate_m22_host.sh
```

Output summary:
- `TEST_M22 PASS checks=141`
- `h200_t3_runner_x86=PASS elf64_x86_64_static bytes=428692`
- `test_m22_host_x86=PASS bytes=404115`
- `H200_T3_DRY=PASS kernels=20 code_bytes=14464 qmd_ok=20 arena_mbs16_mib=29388 arena_mbs64_mib=108261 drv_unwind=1`
- `H200_T3_PARITY=PASS mini_loss_bits=4615646803377624659 relu2_ok=1 softcap_ok=1 arena_ok=1`
- `H200_T3_DUMP_SASS=PASS kernels=20 code_bytes=14464`
- `no_gpu_fail_closed=PASS rc=75`
- `GATE_M22_HOST PASS kernels=20 mutants_killed=5`
