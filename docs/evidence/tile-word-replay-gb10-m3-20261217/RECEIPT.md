# Milestone 3 Receipt: Emitted-Word Semantic Replay, Zero-Axiom Evidentia OMEV02 Proofs, and Live Spark GB10 Silicon Verification

## Scope and Verdicts

- **Date**: 2026-12-18 UTC
- **Repository**: `omega-mv` (`gpu/tile/word_replay.om`, `gpu/tile/gate_word_replay.om`, `gpu/tile/check_hole_gb10.om`, `gpu/tile/hole_synth.om`, `proofs/word_replay/m3_word_replay.evp`, `proofs/word_replay/m3_word_replay.omev2`)
- **Language**: 100% Pure Seeded OM-2 (zero C, zero Python, zero CUDA, zero PTX, zero Lean)
- **Host / Emulated Emitted-Word Replay**: `HOST_VERIFIED` (`a64macos`, `a64linux`) and `EXERCISED_EMULATED` (`x86linux` via `qemu-x86_64`) -- 3-platform bit-exact `hash=0x01ac7f6ffff4cea8`
- **Formal Proof Replay**: `OMEV02_KERNEL_V2_PASS` (`axiom_mask=0`, `declared_axioms=NONE`, `decls=41`, independent `evidentia_kernel_v2` replay)
- **Physical GPU Hardware Scope**: `MICROKERNEL_SASS_PASS` (3 synthesized SM121 micro-kernels: 512B, 512B, 640B SASS; 4096 threads / 128 warps per grid across NVIDIA GB10, driver `580.173.02`, `XID_DELTA=0`, `DELTA_0x51=0`, spark-window `20261218T042244Z-854f84`). These are bounded micro-kernels, not full end-to-end LLM workloads.

## What Was Built

1. **Independent Emitted-Word Decoder and Semantic Replay (`gpu/tile/word_replay.om`)**:
   - Reads only raw emitted machine bytes (`hs_a64_words` 32-bit AArch64 words and `hs_sm_bytes` 128-bit SM121 SASS words) without inspecting token genomes or Tile IR.
   - Independently decodes AArch64 (`MOVZ`, `MOVK`, `AND`, `ORR`, `EOR`, shifted `ADD`/`SUB`, `UBFM` shifts, `RET`) and SM121 SASS (`NOP`, prologue `S2R`/`LDC`/`LDCU`/`ISETP`/`IMAD.WIDE`, `LDG.E`, `STG.E`, `MOV`, `LOP3.LUT` full 8-bit truth table, `IMAD`, `SHF.R`, `SHFL.BFLY`, predicated/unconditional `EXIT`).
   - Enforces Monk Antibody #17 (`stall >= 4` on every non-NOP/non-EXIT word), strict terminator discipline (`RET` / `LDG+STG+unconditional EXIT`), and SM121 `SHFL.BFLY` scoreboard write-barrier (`wb < 6`) + barrier-wait (`wt`) discipline before body consumers.
   - Emits zero-axiom Evidentia `.evp` source directly from the decoded machine-word trace (`wrEmitEvp`).

2. **Real-Silicon Catch and Permanent Guard (`gpu/tile/hole_synth.om`, `gpu/tile/word_replay.om`)**:
   - First live GB10 window (`20261218T041739Z-005ba5`) passed `E2M1_NORM` (`SILICON_PASS`) and `FP8_E4M3_NORM` (`SILICON_PASS`), and caught a real hardware scoreboard hazard on `WARP_REDUCE_XOR` (`MISMATCH idx=0 got=32 want=528`): `hs_sm_shfl_bfly` emitted `wb=7` (no write barrier) without waiting before `IMAD.IADD`.
   - Fixed `hs_sm_shfl_bfly` to arm `wb=0` (`tm_qcw 4 0 7 0 1`) followed by `tm_wait_b0`, upgraded `wrDecodeSm121` to enforce `SHFL.BFLY` scoreboard barrier synchronization statically, and added Negative Control 8 (`wb 0 -> 7` rejected with `WR_ERR_STALL`).

## Verification Receipts

### 1. Three-Platform Bit-Exact Emitted-Word Replay (`gpu/tile/gate_word_replay.om`)

| Platform | Scope | Kernels | Exhaustive Hits | Negative Controls | Replay Digest |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Apple Silicon `a64macos` | `HOST_VERIFIED` | 5/5 | `12`, `238`, `12`, `238`, `128` | 8/8 | `0x01ac7f6ffff4cea8` |
| DGX Spark `a64linux` | `HOST_VERIFIED` | 5/5 | `12`, `238`, `12`, `238`, `128` | 8/8 | `0x01ac7f6ffff4cea8` |
| Linux `x86linux` (`qemu-x86_64`) | `EXERCISED_EMULATED` | 5/5 | `12`, `238`, `12`, `238`, `128` | 8/8 | `0x01ac7f6ffff4cea8` |

8/8 broken machine-word negative controls passed on all 3 platforms:
1. AArch64 `ADD` shift bit flip -> `WR_ERR_SEMANTIC`
2. AArch64 `RET` overwritten with `MOVZ` -> `WR_ERR_NO_TERM`
3. AArch64 illegal word `0xffffffff` -> `WR_ERR_BAD_WORD`
4. SM121 `IMAD` source register tamper -> `WR_ERR_SEMANTIC`
5. SM121 unconditional `EXIT` overwritten with `NOP` -> `WR_ERR_NO_TERM`
6. SM121 Monk stall bits zeroed -> `WR_ERR_STALL`
7. SM121 `SHFL.BFLY` bit 26 cleared (`SHFL.DOWN`) -> `WR_ERR_BAD_WORD`
8. SM121 `SHFL.BFLY` write barrier cleared (`wb=7`) -> `WR_ERR_STALL`

Updated `gate_hole_synth.om` check on Spark `a64linux`:
- `HOLE_SYNTH_GATE PASS kernels=5/5 a64_e2m1=8 a64_fp8=8 sm121_e2m1_b=512 sm121_fp8_b=512 sm121_warp_b=640 neg_controls=5/5 hash=0x3bc85de4b91a3243`
- `nvdisasm -b SM121 sm_warp.bin`: `INVALID=0`

### 2. Independent Zero-Axiom Evidentia OMEV02 Replay

- `proofs/word_replay/m3_word_replay.evp` byte-identical across `a64macos`, `a64linux`, and `x86linux`.
- Positive replay (`evidentia_kernel_v2 --verify-v2 proofs/word_replay/m3_word_replay.omev2 --no-axioms`):
  - `OMEV02_KERNEL_V2_PASS profile=1 decls=41`
  - `slab_merkle_root=9bffb418a4071ef957d8ca50b72bf108bf5b67f7dcf2cf86a37ba2e972c7e2ec`
  - `payload_sha256=1f0710f96b44393fd2c2ef7463e2b3754811149d5f05928d244f3b0835c9d49d`
  - `kernel_sha256=a660e71cdff2f96a90afdcac826ab643e9eb45d270e970b9facb5808020f60dc`
  - `axiom_mask=0 declared_axioms=NONE`
- Broken negative control 1 (stall=0 Monk violation in `.evp`): `OMEV02_KERNEL_V2_REJECT rc=76`
- Broken negative control 2 (1-byte corrupted `.omev2` at offset 40): `OMEV02_KERNEL_V2_REJECT rc=74`

### 3. Live Physical Spark GB10 Silicon Verification (`MICROKERNEL_SASS_PASS`)

Window: `20261218T042244Z-854f84` (`--gb10 exclusive --quiet none --lease 10`, `NVIDIA GB10`, driver `580.173.02`, `45 C`, `XID_BEFORE=0`, `XID_AFTER=0`, `XID_DELTA=0`, `ERR51_BEFORE=0`, `ERR51_AFTER=0`, `DELTA_0x51=0`, `BOARD.md` `CLAIM`/`RELEASE` recorded).

| Spec | Kernel | Threads (Warps) | SASS Bytes (Insts) | Median 64 Grids (ns) | Threads/s | Output == Reference SHA-256 | Verdict |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 1 | `SM121 E2M1_NORM` | 4096 (128) | 512 (32) | 311,058 | 842,749,583 | `26fba5d4a233f06bd63202b1c2e350437dc9ebcd1bfbb9aee27ff445fd4025a5` | `MICROKERNEL_SASS_PASS` (`XID_DELTA=0`) |
| 2 | `SM121 FP8_E4M3_NORM` | 4096 (128) | 512 (32) | 307,683 | 851,993,772 | `0ca8b7cc70c83dd30a1e9de96d293954e425d61e07f4f597dfd23cacf0bb051a` | `MICROKERNEL_SASS_PASS` (`XID_DELTA=0`) |
| 3 | `SM121 WARP_REDUCE_XOR` | 4096 (128) | 640 (40) | 307,122 | 853,550,055 | `997db5bc21ebe00f4fd579a80701ebf164e944200cc42ffda981cf5ab7dd6043` | `MICROKERNEL_SASS_PASS` (`XID_DELTA=0`) |

Host pre-check (`check_hole_gb10 --host-only`): `HOLE_GB10_HOST_PASS specs=3/3 word_replay=3/3 poison=REJECTED`.
