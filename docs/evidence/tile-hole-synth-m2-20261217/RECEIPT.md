# Receipt: Milestone 2 -- Pure Seeded-OM-2 Typed-Hole 16-bit Token Micro-Kernel Synthesizer

- Date: `2026-12-17`
- Base commit: `d6130cdaf`
- Scope: `gpu/tile/hole_synth.om`, `gpu/tile/gate_hole_synth.om`
- Hardware scope:
  - `host_cpu_macos_a64`: `HOST_VERIFIED` (Apple Silicon macOS arm64)
  - `host_cpu_spark_a64`: `HOST_VERIFIED` (NVIDIA DGX Spark, Linux aarch64)
  - `qemu_x86_64`: `EXERCISED_EMULATED` (`qemu-x86_64 8.2.2` on DGX Spark)
  - `sm121_nvdisasm`: `ISA_VALIDATED` (`/usr/local/cuda-13.0/bin/nvdisasm -b SM121`, `0 INVALID` on all 3 SM121 kernels)
  - `physical_gb10_gpu`: `NOT_RUN` (live GB10 silicon execution runs in Milestone 3)

## Summary of Implementation

1. **16-Bit Packed Instruction Token ISA (`gpu/tile/hole_synth.om`)**: Packs `(op:4, dst:3, s1:3, arg:6)` into `ushort` tokens covering `ANDI`, `SHLI`, `SHRI`, `ADDI`, `OR`, `XOR`, `ADD`, fused `SHL_ADD`, `MOVC`, `SHFL_BFLY` (SM121 warp butterfly), and `SUB`.
2. **Enumerative + Evolutionary Synthesis & Fail-Closed Promotion Gate**: Searches bounded token programs against exhaustive bit-exact specs (`E2M1_NORM` 12/12 states, `FP8_E4M3_NORM` 238/238 states, `WARP_REDUCE_XOR` 4x32=128 lane checks) and refuses to emit bytes unless token validation (`hsValidateTokens`), typed bit-width check (`hsCheckWidths`), independent exhaustive oracle re-verification (`hs_score_spec`), and SM121 Monk Antibody #17 stall floor auditing (`hsAuditSm121`) all pass.
3. **Real Machine-Word Lowering**:
   - **AArch64 (`hsLowerA64` via `gpu/tile/emit_a64.om`)**: Emits real 32-bit ARM64 words (`MOVZ`, `AND`, shifted-register `ADD Wd, Ws2, Ws1, LSL #sh`, `RET`), verified with `objdump -D -b binary -m aarch64` (8 instructions each for `E2M1_NORM` and `FP8_E4M3_NORM`).
   - **Blackwell SM121 (`hsLowerSm121` via `om/encoder/bw_enc_sm121.om` + `gpu/tile/emit_sm121.om`)**: Emits full GB10-launchable 128-bit SM121 SASS kernels (`LDCU.64 UR4`, `LDG.E`, `LOP3.LUT`, `MOV`, `IMAD` / `IMAD.IADD`, `SHFL.BFLY`, `STG.E`, `EXIT`), verified `0 INVALID` by `/usr/local/cuda-13.0/bin/nvdisasm -b SM121`.

## Verification Receipts

- **3-Platform Bit-Exact Determinism (`gate_hole_synth.om`):**
  - `a64macos`: `HOLE_SYNTH_GATE PASS kernels=5/5 a64_e2m1=8 a64_fp8=8 sm121_e2m1_b=512 sm121_fp8_b=512 sm121_warp_b=512 neg_controls=5/5 hash=0x2b45b3bac882783e`
  - `a64linux` (Spark): `HOLE_SYNTH_GATE PASS kernels=5/5 a64_e2m1=8 a64_fp8=8 sm121_e2m1_b=512 sm121_fp8_b=512 sm121_warp_b=512 neg_controls=5/5 hash=0x2b45b3bac882783e`
  - `qemu-x86_64` (Spark): `HOLE_SYNTH_GATE PASS kernels=5/5 a64_e2m1=8 a64_fp8=8 sm121_e2m1_b=512 sm121_fp8_b=512 sm121_warp_b=512 neg_controls=5/5 hash=0x2b45b3bac882783e`
- **5/5 Fail-Closed Negative Controls (`0` bytes emitted on rejection):**
  - `NEG 1`: Invalid token opcode `15` -> `HS_ERR_BAD_TOKEN`
  - `NEG 2`: Width mismatch (`outBits=64`) -> `HS_ERR_WIDTH`, `a64_ninst=0`
  - `NEG 3`: Unsatisfiable spec with `maxIns=1` -> `HS_ERR_UNSAT`, `sm_nbytes=0`
  - `NEG 4`: 1-bit mutant in promoted FP8 candidate -> caught by independent oracle
  - `NEG 5`: Stall=0 Monk Antibody #17 breach on SM121 -> `HS_ERR_STALL`, `sm_nbytes=0`
- **SM121 Disassembly (`/usr/local/cuda-13.0/bin/nvdisasm -b SM121`):**
  - `sm_e2m1.bin` (`512 B`): `INVALID=0`
  - `sm_fp8.bin` (`512 B`): `INVALID=0`
  - `sm_warp.bin` (`512 B`): `INVALID=0`
