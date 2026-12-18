# Evidence Receipt: Google 2027 StableHLO + PJRT Pure-OM-2 Wedge

- **Date:** 2026-12-18
- **Base Commit (`omega-mv`):** `8cfdebb9c005979ee80c2986ff9240280af553ee`
- **Canonical Verification Scope:** `HOST_VERIFIED` on Apple Silicon (`Darwin arm64`, `~/.local/bin/omc`), `EXERCISED_EMULATED` on static Linux x86-64 (`qemu-x86_64` + real GNU `ld-linux-x86-64.so.2`), and `OMEV02_KERNEL_V2_PASS` via independent zero-axiom Evidentia kernel replay.
- **Physical Cloud TPU Execution (`v5e-1` / `v6e-1`):** `NOT_RUN` in this host receipt (queued in `docs/colab/Omega_Google_2027_StableHLO_PJRT_Wedge.ipynb`; host and emulated checks are never reported as Cloud TPU qualification).
- **Physical NVIDIA / Intel GPU Execution:** `NOT_RUN` in this host receipt (zero GPU devices opened; `h200-sxm`, `sm121`, `rtx5090`, and `intel-xe3-ptl` checks in `shlo_rsi_gate` are offline static `OM3C01` zero-spill budget checks).

---

## 1. Zero-Axiom Evidentia `OMEV02` Proof (`seed/stablehlo/proofs/shlo_rsi_gate.{evp,omev2}`)

- **Command:** `~/workspace/omega-evidentia/build/macos/evidentia_kernel_v2 --verify-v2 seed/stablehlo/proofs/shlo_rsi_gate.omev2 --no-axioms --require-root 595ae0b0374d7489a3649ef1cd8dccc493994accba006c674448cecd1114e1c5`
- **Observed Result:** `OMEV02_KERNEL_V2_PASS profile=1 decls=43 slab_merkle_root=595ae0b0374d7489a3649ef1cd8dccc493994accba006c674448cecd1114e1c5 payload_sha256=a53eb517b353de36e2c7bd0e6054a536aa68e87483cf9457fe9eccc5c1bb2afa axiom_mask=0 declared_axioms=NONE`
- **Negative Control (`ShloRsiGate.brokenSdcAdmit` claiming `num_ok=off` admits):** `OMEV02_KERNEL_V2_REJECT rc=76`

## 2. Pure-OM-2 Four-Lock StableHLO RSI Proof Gate (`seed/stablehlo/shlo_rsi_gate.om`)

- **Command:** `sh seed/stablehlo/gate-google-wedge.sh`
- **Apple Silicon (`Darwin arm64`) Observed Output:**
  - `PASS irstablehlo cases=7/7 deterministic=EXACT`
  - `SHLO_RSI_GATE_SELFTEST PASS positive=10 neg_kills=7 targets=4/4 egp3=PASS om3c01=96B omev02=PASS superopt=4368`
  - `SHLO_RSI_GATE ADMIT ops=2 elems=8 dtype=i32 chip=h200-sxm tile_op=14 spills=0 om3c01=0x7fa5aa8160e064cf egp3=PASS omev02=PASS root=595ae0b0374d7489a3649ef1cd8dccc493994accba006c674448cecd1114e1c5 time_us=362`
  - `SHLO_RSI_GATE ADMIT ops=2 elems=8 dtype=i32 chip=sm121 tile_op=3 spills=0 om3c01=0xeffd159f76e1b637 egp3=PASS omev02=PASS root=595ae0b0374d7489a3649ef1cd8dccc493994accba006c674448cecd1114e1c5 time_us=366`
- **Linux x86-64 Static ELF (`qemu-x86_64`) Observed Output:**
  - `SHLO_RSI_GATE_SELFTEST PASS positive=10 neg_kills=7 targets=4/4 egp3=PASS om3c01=96B omev02=PASS superopt=4368`
- **7/7 Negative Controls Killed Fail-Closed:**
  1. Wrong op mutant (`stablehlo.add` -> `stablehlo.subtract`)
  2. Non-commutative operand swap (`sub(p0,p1)` -> `sub(p1,p0)`)
  3. Silent constant/offset drift (`-3` -> `-4`)
  4. Hallucinated unknown op (`stablehlo.hallucinated_op`)
  5. Tensor shape mismatch (`tensor<8xi32>` vs `tensor<16xi32>`)
  6. Register spill overflow (`+1` GPR past offline SM121 register cap, `rc=72`)
  7. 1-bit tamper on sealed 96-byte `OM3C01` certificate (`rc=61`)

## 3. Pure-OM-2 16 KiB OpenXLA PJRT C API Plugin (`seed/stablehlo/pjrt_shlib_x86.om` -> `libomega_pjrt.so`)

- **Cross-Host Deterministic SHA-256 (`Apple Silicon ~/.local/bin/omc` == `seed/out/omc-x86_64`):** `21324f80e765e05ab9e50a1960e09cdda62e365fadd04cfd6d4b1a4e3ea966cc` (`16,384` bytes, `138` PJRT slots, `struct_size=1144`, `api=0.76`, `DT_NEEDED=none`, `readelf` 0 warnings, `objdump` 0 decode errors, `ld-linux-x86-64.so.2 --list` = `statically linked`).
- **Live GNU `ld-linux-x86-64.so.2` Dynamic-Loader Probe (`seed/stablehlo/pjrt_probe_x86.om`, `EXERCISED_EMULATED` via `qemu-x86_64`):**
  - `libomega_pjrt.so => /tmp/libomega_pjrt.so`
  - `SHLO_RSI_GATE ADMIT ops=2 elems=8 dtype=i32 chip=h200-sxm tile_op=14 spills=0 om3c01=0x7fa5aa8160e064cf egp3=PASS omev02=PASS root=595ae0b0374d7489a3649ef1cd8dccc493994accba006c674448cecd1114e1c5 time_us=1472`
  - `SHLO_RSI_GATE REJECT reason=103` (hallucinated op -> non-null `PJRT_Error*`, `PJRT_Error_Code_INVALID_ARGUMENT=3`)
  - `SHLO_RSI_GATE REJECT reason=120` (shape mismatch -> non-null `PJRT_Error*`)
  - `OMEGA_PJRT_LIVE_PROBE PASS api=0.76 platform=omega madi32=BITEXACT rsi_neg_kills=2/2` (`rc=0`)

## 4. Deliverable Notebook & Checksum Verification

- **Executive 3-Pillar Colab Notebook:** `docs/colab/Omega_Google_2027_StableHLO_PJRT_Wedge.ipynb`
- **Digest Check:** `shasum -a 256 -c docs/evidence/google-stablehlo-pjrt-wedge-20261218/SHA256SUMS.txt` (`8/8 OK` from repo root).
