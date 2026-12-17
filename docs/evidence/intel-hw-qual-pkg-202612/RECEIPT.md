# Self-Contained Intel Hardware Qualification Package Receipt (R6)

**What this unlocks for you:** You have a standalone, pure-Omega qualification package (`gpu/intel/hw_qual/`) ready to drop onto physical Intel Arc B580/B60, Lunar Lake, or Panther Lake systems. Offline validation passes on both Apple Silicon macOS and DGX Spark Grace Linux while keeping physical Intel silicon execution explicitly marked `BLOCKED_HARDWARE`.

- **Scope Label:** `HOST_OFFLINE_VERIFIED` (`PHYSICAL_EXECUTION=BLOCKED_HARDWARE`)
- **Base Repository Commit (`omega-mv`):** `50232cc46fb1d0789b5ce2e3b0f0cc3a1b743782`
- **Pinned Compilers:**
  - MacBook (`a64macos`): `~/.local/bin/omc` (`31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72`)
  - DGX Spark (`a64linux`): `seed/out/omc` (`df7fc6588cb997b19993179271e9563af0fbc75ca4e87d600138fd0c57a0e26b`)
- **SPIR-V Validation:** `spirv-val v2026.4` (MacBook) and `spirv-val v2025.4` (DGX Spark) across all 5 `.spv` modules

## 1. Corpus & Package Verification Matrix

| Check | MacBook (`a64macos`) | DGX Spark (`a64linux`) | Exit Code |
| --- | --- | --- | ---: |
| `sh gpu/intel/hw_qual/run_intel_hw_qual.sh --dry-run` | `INTEL_HW_QUAL_DRY_RUN PASS corpus_files=12 spv=5 ref=5 neg_tamper_rc=61` | `INTEL_HW_QUAL_DRY_RUN PASS corpus_files=12 spv=5 ref=5 neg_tamper_rc=61` | `0` |
| `det_sha256` (two-pass Omega reference determinism) | `63f45e6172bdca040b718fd36579a223abd33f7e79ecef5d9c20d543ef1d8c71` | `63f45e6172bdca040b718fd36579a223abd33f7e79ecef5d9c20d543ef1d8c71` | `0` |
| `sh gpu/intel/hw_qual/run_intel_hw_qual.sh --verify-tamper` | `TAMPER_NEG_CONTROL KILLED rc=61` | `TAMPER_NEG_CONTROL KILLED rc=61` | `61` |
| 1-bit flipped `coopvec_matvec.ref.bin` corpus check | `INTEL_HW_QUAL FAIL rc=61 sha256_mismatch=...` | `INTEL_HW_QUAL FAIL rc=61 sha256_mismatch=...` | `61` |
| `sh gpu/intel/hw_qual/run_intel_hw_qual.sh --live` (real host, zero Intel GPU) | `PHYSICAL_EXECUTION=BLOCKED_HARDWARE` | `INTEL_PCI_TARGET_COUNT=0 INTEL_NVIDIA_PCI_COUNT=1 PHYSICAL_EXECUTION=BLOCKED_HARDWARE` | `79` |
| `make -C gpu/intel/hw_qual test` | `HW_QUAL_MAKE_TEST PASS` | `HW_QUAL_MAKE_TEST PASS` | `0` |

## 2. Offline Synthetic Linux Harness Exercise (Zero Silicon Claims)

To exercise the Linux `qual_linux.om` sysfs/DRM/hwmon and `fork` + `pipefds` + `dupfd` + `execprog` + `waitpid` code paths offline on DGX Spark without touching physical GPU hardware, synthetic sysfs trees and a pure-OM-2 mock runner were tested in `/tmp/hw_qual_spark_test`:

- **Synthetic NVIDIA (`0x10de:0x2e12` + `/dev/dri/renderD128`):** refused cleanly (`rc=79`, `PHYSICAL_EXECUTION=BLOCKED_HARDWARE`).
- **Synthetic Lunar Lake (`0x8086:0x64a0`) & Panther Lake (`0x8086:0xb080`):** classified cleanly (`INTEL_TARGET_ARCH=lnl`, `INTEL_TARGET_ARCH=ptl`).
- **Synthetic Battlemage (`0x8086:0xe20b`) without external runner:** refused fail-closed (`rc=73`, `LIVE_EXEC_REFUSED`).
- **Synthetic Battlemage (`0x8086:0xe20b`) with mock runner:** executed 5 workloads x 5 iterations via `fork` + `execprog` + `waitpid`, recorded `p50_ns`/`p95_ns`/`p99_ns` + `power_uw=25000000` + `vram_bytes=536870912`, sealed `XEVB01` + `SHA256SUMS.txt` (`sha256sum -c`: `3/3 OK`).
- **Synthetic corrupted-output runner (`--corrupt`):** detected 1-bit output mismatch and failed closed (`rc=72`).

Physical execution on Intel Arc B580/B60, Lunar Lake, and Panther Lake remains `BLOCKED_HARDWARE` until an operator runs `gpu/intel/hw_qual/run_intel_hw_qual.sh --live` on physical Intel silicon.

## 3. Pinned Artifacts

| File | SHA-256 |
| --- | --- |
| `gpu/intel/hw_qual/README.md` | `027418c93a1b48a0ee7bb20e220348b5592f53150ca497e804c5c07b51e84ca7` |
| `gpu/intel/hw_qual/Makefile` | `a91255ef281a7c267feddc76d9d8b8fa896efa323b4b08adca83975fb2526c64` |
| `gpu/intel/hw_qual/run_intel_hw_qual.sh` | `c8495d196bf2258f4181da8e64ce3deb986938670c736682e6c194c91f508a4c` |
| `gpu/intel/hw_qual/qual_core.om` | `efeb571075b62ead26c4722e17a44438e02dc76c42e3aa0d68b5eac56db7260f` |
| `gpu/intel/hw_qual/qual_linux.om` | `db287484fea65a202cd7062758fb501ed9b5cbddb1db6d4071225129a557d1ea` |
| `gpu/intel/hw_qual/qual_macos.om` | `13ae8043dd03ad041e44532f8fbf1ed28d51c295e3309167625478ac72870711` |
| `gpu/intel/hw_qual/qual_runner.om` | `ef008f3ed0797aa3025605e27a56e06003d038287597c3c2c760573922e6fcf4` |
| `gpu/intel/hw_qual/corpus/corpus.tsv` | `fbe4c92b73fb913c565c83dc3229c3cc2bbea9d760445720f71dbeec6911805e` |
| `gpu/intel/hw_qual/corpus/coopvec_matvec.spv` | `f39e0c04b69d714c902c2c549a119e1d32f363b08c3878babe2ec26ea9f919e7` |
| `gpu/intel/hw_qual/corpus/matmul_dpas_bf16.spv` | `6bc0744fad681a4da9d33049cc05032d72a40475471129be349ffade7f4ec4bd` |
| `gpu/intel/hw_qual/corpus/tsnc_mlp_decode.spv` | `644943a66cf259e071a472e165dde5233fbeabceebb9f982d45357961f811671` |
| `gpu/intel/hw_qual/corpus/quant_int4_gemm.spv` | `b0574d4d648313a586a42e3ebcf4d89eac9c84f33d8155556b89b8152192f7f5` |
| `gpu/intel/hw_qual/corpus/flash_attn_coop.spv` | `f9de58af750bb00305d7afe75870468927cd0cc49b02cd9bd3f2a6a6d359a60d` |
| `gpu/intel/hw_qual/corpus/tsnc_bundle.tsnc` | `7c90fc7e97e12e9a2cc0383a85ea2bf33f56fa8167ad3c554c5440d6103e5d6f` |
