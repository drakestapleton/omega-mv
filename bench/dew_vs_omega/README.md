<!-- SPDX-License-Identifier: MIT -->
# Dew scratch frames and workers

This experiment uses the unified Omega 2.1 compiler rebuilt from this branch
and Dewdrop 0.7.0. The checked-in release compilers remain unchanged.

[![Measured memory on Linux x86-64. The two-task median peak PSS was 59 KiB for Omega and 156 KiB for Dewdrop. Scalar median peak RSS was 12 KiB for Omega and 80 to 88 KiB for Dewdrop.](memory.png)](memory.pdf)

[Measured results and exit codes](memory.csv) |
[Worker runs](worker-runs.csv) |
[Scalar runs](scalar-runs.csv)

## What was measured

All memory readings came from Linux x86-64 in a KVM VM. The files report KiB.
For each program and compiler, the chart shows the median of the sampled
peak in each run. Brief peaks between stops can be missed.

- For [one task](context.dew) and [two tasks](two.dew), the monitor followed
  the parent and workers at exec, syscall, fork, clone and exit stops. It
  summed Linux `smaps_rollup` PSS once per live thread group at each sample,
  then took the maximum over that run. This apportions shared pages across
  processes and counts the threads of a process together. Reads are sequential
  and rounded down to KiB per process. Each case ran 50 times per compiler.
  Both Omega workers overlapped in 48 of the 50 two-task runs.
- For the six [scalar programs](workloads/), the monitor sampled the single
  process's RSS at exec and syscall stops in five runs per compiler.
- The RV64 check compared exit codes under QEMU 10.0.13 with native x86-64
  for all eight programs. It measured no memory on RISC-V hardware.
  `run.sh` is the original timing harness. Its timings are separate from
  these memory measurements.

## Runtime scope

The unified CLI lowers local `Array<U32>` values and direct bindings of
`spawn` to named U32-to-U32 functions. Each process has a separate zero-fill
scratch region with 256 slots shared by arrays and tasks. Each array holds
up to 1,024 elements. Frame exit joins outstanding tasks and restores the
scratch mark. At most two child processes run concurrently. Each inherits a
copy-on-write stack and resets its scratch depth. Nested and excess tasks
run inline, as do tasks when worker creation fails. A successful child sends
a four-byte result through a pipe. Scalar programs omit this runtime.

## Check the candidate on Linux x86-64

Run from the repository root with QEMU user-mode runners on PATH for the
cross-target checks.

```sh
set -eu
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
seed/out/omc-x86_64 --target x86linux --out "$out/compose" < seed/omc/uni/omc_compose.om
"$out/compose" --manifest seed/omc/uni/omc-uni.units --target x86linux --out "$out/uni.om"
export OMC="$out/omc"
seed/out/omc-x86_64 --target x86linux --out "$OMC" < "$out/uni.om"
"$OMC" --target x86linux --out "$out/rebuilt" < "$out/uni.om"
cmp "$OMC" "$out/rebuilt"
sh seed/uncol/test_dew_frames.sh
TARGET=rv64 RUNNER=qemu-riscv64 sh seed/uncol/test_dew_frames.sh
TARGET=a64linux RUNNER=qemu-aarch64 sh seed/uncol/test_dew_frames.sh
sh seed/uncol/test_dew_proof.sh
```

The Evidentia proof establishes scratch depth restoration for well-nested
reservations under the abstract pop rule. The test also checks that the
kernel rejects a broken unwind. Lowering, machine code and OS behavior
remain outside the proof.
