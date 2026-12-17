# Intel Xe2 & Xe3 Architectural ISA Constants (Phase 0 Pin)

- **Pinned IGC Commit:** `7d929913109308dde3bf6e7c6ca3bb69eb56bba2` (`intel/intel-graphics-compiler`, container `v2.43.9` `1.1.0-68759eeda`)
- **Pinned `compute-runtime` / `ocloc`:** `26.44.40734.8`
- **Pinned Mesa Commit:** `d3833b65ac4afaaa97aa26cd38b9c3a40a1c910a` (`mesa/mesa`)
- **Pinned Container Image:** `omega-intel-xe:26.44.40734.8-igc2.43.9` (`sha256:430372de8dbef92100c12f132725db587ffaa3c003c9d3cd56b3c16a84ec6ae4`, `linux/amd64`)

## 1. Verified `iga64 -h=p` & `ocloc` Platform Mapping

| Profile (`chips.tsv`) | Architecture | `iga64 -p` Flag | `ocloc -device` | `chips.tsv` `(backend, isa, sg, ngpr)` | GRF Size | Max GRF | SBID Count | SWSB Encode Mode (`Models.hpp`) |
|---|---|---|---|---|---|---|---|---|
| `intel-xe-alchemist` | Xe1 (DG2) | `12p71` (`xehpg`) | `dg2` | `intel-xe, 21, 8, 128` | `32 B` | `128` | `16` | `ThreeDistPipe` (`2`) |
| `intel-xe2` | Xe2 (BMG/LNL) | `2` (`xe2`/`lnl`) | `bmg`, `lnl` | `intel-xe, 21, 16, 128` | `64 B` | `128` (default) / `256` | `32` | `FourDistPipeReduction` (`6`) |
| `intel-xe2-b60` | Xe2 (BMG B60) | `2` (`xe2`/`lnl`) | `bmg` | `intel-xe, 21, 16, 256` | `64 B` | `256` | `32` | `FourDistPipeReduction` (`6`) |
| `intel-xe3-ptl` | Xe3 (PTL) | `3` (`xe3`/`ptl`) | `ptl` | `intel-xe, 22, 16, 128` | `64 B` | `128` (variable GRF) | `32` | `FiveDistPipe` (`8`) |
| `intel-xe3p-cri` | Xe3P (CRI) | `3pxpc` (`xe3pxpc`) | `cri` / Xe3P | `intel-xe, 22, 16, 256` | `64 B` | `256` (`512` in `ModelXe3pXPC`) | `32` | `FiveDistPipeCvtToIntNoFwd` (`12`) |

Note on `chips.tsv` discrimination: `intel-xe-alchemist` and `intel-xe2` both set `isa=21`. Downstream tools MUST discriminate generation using `(ctBackend, ctIsa, ctSubgroup, ctNgpr)` (`SG=8` -> Xe1, `SG=16 && isa==21` -> Xe2, `SG=16 && isa==22` -> Xe3).

## 2. SWSB Pipe & Bitfield Constants (`iga_types_swsb.cpp` & `RegDeps.cpp`)

- **Max RegDist (`Models.hpp:396`):** `getSWSBMaxValidDistance() = 7` (`@1..@7`).
- **Max SBID (`Models.hpp:375`):** `32` (`0..31`, 5-bit `DIST4_FOOTPRINT_SBID = 0x1F`) for `FourDistPipeReduction` (Xe2) and `FiveDistPipe` (Xe3).
- **10-bit SWSB Bitfields (`iga_types_swsb.cpp:39-61`):**
  - `DIST4_REG_DIST = 0x00` (`@N`), `DIST4_REG_DIST_ALL = 0x08` (`A@N`), `DIST4_REG_DIST_FLOAT = 0x10` (`F@N`), `DIST4_REG_DIST_INT = 0x18` (`I@N`), `DIST4_REG_DIST_LONG = 0x20` (`L@N`), `DIST4_REG_DIST_MATH = 0x28` (`M@N`)
  - `DIST5_REG_DIST_SCALAR = 0x30` (`S@N`, Xe3 `FiveDistPipe` scalar pipe: `mov s0, imm`, cannot combine with SBID token)
  - `DIST5_SBID_INC_SET = 0x40` (`FiveDistPipeSWSBCntr` / Xe3P `send` only)
  - `DIST4_SBID_DST = 0x80` (`$id.dst`), `DIST4_SBID_SRC = 0xA0` (`$id.src`), `DIST4_SBID_SET = 0xC0` (`$id`), `DIST4_NOACEESBSET = 0xF0`
  - Dual RegDist + SBID (`minDist << 5 | sbid | tag`):
    - `DIST4_SBID_BOTH_01 = 0x100`: DPAS `REG_DIST + SET`; SEND `REG_DIST_ALL + SET`; Others `REG_DIST + DST`
    - `DIST4_SBID_BOTH_10 = 0x200`: SEND `REG_DIST_FLOAT + SET`; DPAS/Others `REG_DIST + SRC`
    - `DIST4_SBID_BOTH_11 = 0x300`: DPAS `REG_DIST + DST`; SEND `REG_DIST_INT + SET`; Others `REG_DIST_ALL + DST`
- **Pipe Classification (`RegDeps.cpp:249-384`):**
  - **Xe2 (`FourDistPipeReduction`):** `MATH` is `IN_ORDER` (`MATH_INORDER`); only `f64` dst goes to `LONG64` (`i64` dst goes to `INTEGER`); `f32`/`f16`/`bf16`/`fp8` dst goes to `FLOAT`; `send`/`sendc` goes to `SEND` (`SEND_SLM` if `SFID::SLM` or SLM BTI `0xFE`); `dpas` goes to `DPAS` (`OUT_OF_ORDER`).
  - **Xe3 (`FiveDistPipe`):** Same as `FourDistPipeReduction` plus `mov` with `ARF_S` (`s0`) dst and `imm` src enters `SCALAR` (`IN_ORDER`). `ModelXe3.hpp` adds `HF8` support on `mov` (`HF8 <- HF`, `HF <- HF8`) and removes legacy `brc`/`brd` (`Op::BRC`/`Op::BRD` are `INVALID` on Xe3, keeping `Op::JMPI`, `Op::IF`, `Op::ELSE`, `Op::ENDIF`, `Op::WHILE`, `Op::GOTO`, `Op::JOIN`, `Op::CALL`, `Op::CALLA`, `Op::RET`, `Op::HALT`).
  - **Byte Dst RMW (`Models.hpp:402`, `SWSBSetter.cpp:950`):** On 64-B GRF architectures (`Xe2`, `Xe3`), byte (`ub`/`b`) GRF destination writes perform read-modify-write on the containing register, generating a read dependency on the destination GRF.

## 3. XMX `DPAS` (`0x59`) Constants (`ModelXe2.hpp`, `ModelXe3.hpp`, `RegDeps.cpp:430-567`)

- **Opcode:** `Op::DPAS = 0x59` (`TERNARY_REGIMM_REG_REGIMM`, no predication).
- **ExecSize:** `16` (`grf_bytes / 4 = 64 / 4 = 16`) for standard types (`8` only for `DF`).
- **Ops-per-Channel (`getDPASOpsPerChan`):** `HF`/`BF` -> `2`; `BF8`/`HF8` -> `4`; `TF32` -> `1`; `UB`/`B` -> `4`; `U4`/`S4`/`U2`/`S2` -> `8`.
- **Register Footprint (`getDPASSrcDepUpBound`):**
  - `dst` (`src0` size match): `execSize * sizeof(dst_type) * repeatCount` bytes
  - `src0` (accumulator): `execSize * sizeof(src0_type) * repeatCount` bytes
  - `src1` (A matrix): `execSize * sizeof(src1_type) * opsPerChan * systolicDepth` bytes
  - `src2` (B matrix): `((repeatCount - 1) * opsPerChan * 8 + opsPerChan * systolicDepth) * sizeof(src2_type)` bytes
- **Macro Formation (`DpasMacroBuilder`):** Requires `systolicDepth == 8`, identical `MaskCtrl`, predication, `ChannelOffset`, `systolicDepth`, and types (`src0`/`dst` `bf`/`f` mixing allowed only on `> XE3`, false on `<= XE3`); intermediate instructions carry `{Atomic}` (`{Fwd}` when continuous accumulator forwarding is safe).

## 4. Compaction & Disassembly Findings (`gen_compact.cpp`, `gen_encoding.cpp`, `anv_probe`)

- **Instruction Width:** Bit `29` (`Cmpt`): `0` = 128-bit (`16 B`), `1` = 64-bit (`8 B`).
- **Xe2/Xe3 Compaction Index Tables (`mesa/src/intel/compiler/gen/gen_compact.cpp:380-815`):**
  - 2-src: `xe2_control_index_table[32]`, `xe2_datatype_table[32]`, `xe2_subreg_table[16]`, `xe2_src0_index_table[8]`, `xe2_src1_index_table[16]`.
  - 3-src / DPAS: `xe2_3src_control_index_table[16]`, `xe2_3src_dpas_control_index_table[16]`, `xe2_3src_source_index_table[16]`, `xe2_3src_dpas_source_index_table[16]`, `xe2_3src_subreg_table[32]`.
- **Phase 0 Observed Mesa Jay vs `iga64` Interop Finding:**
  - `mesa/src/intel/compiler/gen/gen_encoding.cpp:2014` pads odd 8-byte compacted shader binaries to a 16-byte boundary with a trailing compacted `NOP` (`0x60000020 00000000`, `opcode=0x60, Cmpt=1`).
  - `iga64 -p=2 -d` and `-p=3 -d` (`v2.43.9`) fail at that trailing byte with `error decoding instruction (no compacted form)`, whereas stripping the trailing 8-byte compact-NOP alignment word after `send.gtwy {EOT}` produces clean 100% `iga64` disassembly (`jay_bmg_120.bin`, `jay_ptl.bin`).
- **Phase 0 Observed Mesa `aarch64` Findings:**
  - `anv_physical_device.c:2708` (`#ifdef SUPPORT_INTEL_INTEGRATED_GPUS`) disables non-coherent integrated memory types (`has_local_mem == false`, i.e., `lnl` and `ptl`) on `aarch64`; `bmg` works directly under `INTEL_STUB_GPU_PLATFORM=bmg`, while `ptl` works offline under `INTEL_STUB_GPU_JSON` with `has_local_mem=true`.
  - `src/intel/tools/intel_dev_info.c:196` uses `char c = getopt_long(...)`, which loops infinitely on `aarch64` (`unsigned char` != `-1`).
