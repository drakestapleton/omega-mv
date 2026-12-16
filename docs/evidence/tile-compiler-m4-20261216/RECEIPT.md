# Verification Receipt: Pure-Omega Tile Compiler Milestone 4 (SM121 Blackwell SASS + Monk Antibodies #1-#17 + Zero-CUDA GB10 Runner)

- **Date:** 2026-12-16
- **Base Commit (Interplane `main`):** `5334e9952b166170f3ea6d1c28624846f98e16a8`
- **Compiler Pin (Spark AArch64 `seed/out/omc`):** `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`
- **Scope:** `HOST_VERIFIED` / `ISA-VALIDATED` (macOS `a64macos`, Spark `a64linux`, `EXERCISED_EMULATED` `x86linux` via `qemu-x86_64`, plus formal `seed/helix/monk_check.om` Antibodies #1-#17 scoreboard verification)
- **Physical NVIDIA GB10 Execution:** `BLOCKED_HARDWARE` (on 2026-12-16T16:32Z Spark booted with `nvidia` kernel module blacklisted during IORT/VFIO boot work per `BOARD.md` `BLOCKED_BOOT_IORT_REQUIRED`; `nvidia-smi` unreachable; static Zero-CUDA `run_gb10` binary built and `--host-only` verified; `XID_DELTA=0`, zero GPU touched)
- **Physical Intel GPU Execution:** `NOT_RUN`
- **Physical AMD GPU Execution:** `NOT_RUN`

## Deliverables

- `gpu/tile/emit_sm121.om` — Proof-gated native NVIDIA Blackwell SM121 128-bit SASS backend (`om/encoder/bw_enc_sm121.om`, zero CUDA/PTX/nvcc) emitting `mxfp4_moe_gemm` (`604` insts, `9,728 B`, `max_reg=54 < 62`), `mxfp4_gemv` (`319` insts, `5,120 B`, `max_reg=54`), and `rope_f32` (`29` insts, `512 B`, `max_reg=25`) with `HXP1` Monk proof certificates and `--mutant` / `--mutant-stall` negative controls.
- `gpu/tile/run_gb10.om` — Static Zero-CUDA AArch64 ELF executor (`ldd: not a dynamic executable`) for 48-SM GB10 `mxfp4_moe_gemm` execution (`--host-only` and live `run` modes).
- `gpu/tile/tilec.om` — Extended CLI with `emit-sm121` (`--hxp`, `--mutant-stall`) and 18 positive/negative `selftest` controls.
- `gpu/tile/emit_spv.om` — Renamed `pred` -> `gpred` in `ts_body_gdn` for clean composition with `om/encoder/bw_enc_sm121.om`.
- `gpu/tile/README.md` — Updated with Milestone 4 architecture, commands, and honest hardware scope.

## Observed Verification Output

| Gate / Check | Host / Tool | Result |
| --- | --- | --- |
| `tilec` 2x deterministic rebuild | Spark `a64linux` | `PASS` (`SHA256=38cb4aa81d58e3b8963187870fa40b85a526a3a2eb13f5af658becc4f3d00fad`) |
| `tilec` 2x deterministic rebuild | Spark `x86linux` static ELF | `PASS` (`SHA256=3bcb1bedb12d06b13ada4d4aa95b461c12ff4d0ba0b4707e54168e199792e73b`) |
| `run_gb10` 2x deterministic rebuild + static ELF check | Spark `a64linux` | `PASS` (`SHA256=ec929ea679c1f849a57aae03b0198080e887e2ca47abaecd2a42fbf55fa1f601`, `ldd: not a dynamic executable`) |
| `run_gb10 --host-only` | Spark `a64linux` | `PASS` (`GB10_TILE_HOST_ONLY PASS op=mxfp4_moe_gemm sass_insts=604 sass_bytes=9728 max_reg=54 sass_sha256=8bd8d3d8e1e98162e5ebe09703a6d9140026ac6baec0d8017b5df879bdbf73c5`) |
| `tilec selftest` | macOS `a64macos`, Spark `a64linux`, `qemu-x86_64` | `PASS` (`positive=46 controls=18/18 zero_spill=PROVED om3c01=96B tamper_kill=8/8 future_chip_2030=OK spv_emit=7/7 xe_isa=7/7 swsb_kill=PASS sm121_sass=3/3`) |
| `seed/helix/monk_check.om` (Antibodies #1-#17) on `mxfp4_moe_gemm.sass` | Spark `a64linux` | `PASS` (`MONK PASS insns=608 swapped=0 stall_ref=3558 stall_cand=3558 hazards=0`) |
| `seed/helix/monk_check.om` on `mxfp4_gemv.sass` & `rope_f32.sass` | Spark `a64linux` | `PASS` (`insns=320 hazards=0` and `insns=32 hazards=0`) |
| Monk Negative Control: `--mutant-stall` (ALU stall=1 < 6) | Spark `a64linux` | `PASS` (`MONK REJECT code=17 reason=sm121-hazard`, `CROSS_MONK_STALL_RC=17`) |
| Monk Negative Control: 1-bit tamper on `mxfp4_moe_gemm.sass` | Spark `a64linux` | `PASS` (`MONK REJECT code=12 reason=digest-spoof`, `MONK_NEG_TAMP_RC=12`) |
| `omega-inspector scan` (`emit_sm121.om`, `run_gb10.om`, `tilec.om`) | macOS | `CLEAN` (`3/3`, `rc=0`, `spill_regs=0`, `nested_new=0`, `unbounded_while=0`) |
