<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# gpu/amd/session-a: Self-Contained MI300X Session A Qualification Bundle

Builds a zero-build-on-target x86-64 tarball (`amd-session-a-bundle.tar.gz`) using pinned `seed/out/omc` so an x86-64 MI300X host needs no Omega compiler and no QEMU to execute a single-pass, unattended qualification run.

## Build & dry-run on DGX Spark (AArch64 Linux, no AMD GPU required)

```sh
sh gpu/amd/session-a/pack.sh /tmp/session-a-out
sh /tmp/session-a-out/amd-session-a-bundle/run-session-a.sh --dry
```

## Run on a physical x86-64 MI300X host (single unattended pass)

1. Copy `amd-session-a-bundle.tar.gz` to the target host and unpack it.
2. Run once:
   ```sh
   tar -xzf amd-session-a-bundle.tar.gz
   cd amd-session-a-bundle
   sh run-session-a.sh
   ```
   To include Stage 5 (interleaved 3x E2 `plan3` vs. baseline `plan` + control), export `AMDSERVE_WEIGHTS`, `AMDSERVE_PLAN`, and optionally `AMDSERVE_CONTROL_PLAN` (and `OMEGA_KFD_NODE=<N>` if already known).
3. Pull `amd-session-a-results.tar.gz` and verify it with `sha256sum -c amd-session-a-results.tar.gz.sha256` (the runner also prints the digest on its last line). A rerun never deletes an earlier run: its `results/`, archive and digest move to `prior-runs/` first.

## Stages

| Stage | What it runs | Offline (`--dry`) | Live MI300X |
|---|---|---|---|
| 0 | `sha256sum -c SHA256SUMS` on every bundled binary and `.hsaco` | `PASS` | `PASS` |
| 1 | Machine facts + one-time `launch-e2-x86 discover` to pin `OMEGA_KFD_NODE` | `DRY_PIN_NODE_2` | Single node pin |
| 2 | `x86linux_qual`, `non_nvidia_qual`, and `targets load AMDGPU_HSACO` (5 objects) | `EMULATED_SELFTEST_PASS` | `PHYSICAL_X86_64_PASS` |
| 3 | `OMEGA_KFD_NODE` refusal controls (`node-unset`, `node-bad`, `node-empty`) + `vadd.hsaco` smoke (`10 s` timeout) | `exit 66` / `exit 77` | `OMEGA vadd=PASS count=256` |
| 4 | `fp8gemv_check` CPU reference + `time_fp8gemv` (`fp8gemv_stream.hsaco` vs. `hipBLASLt`, hot & 512 MiB cold) | CPU `PASS`, GPU `NOT_RUN` | Live correctness + GB/s |
| 5 | Optional interleaved 3x `launch-e2-x86 plan3` (`hsaco/e2/`) vs. `launch-base-x86 plan` (`hsaco/base/`) + control | `NOT_RUN` | E2 vs. baseline parity + timings |
| 6 | Seals `results/SHA256SUMS` and `amd-session-a-results.tar.gz` | `SESSION-A-DRY PASS` | `SESSION-A COMPLETE` |
