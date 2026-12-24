<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Intel and UXL Verification Kit

**Host-verified release candidate. Physical Intel GPU execution is NOT_RUN.** This kit verifies six fixed-shape OpenCL SPIR-V 1.2 kernels (plus a pure seeded OM-2 OpenCL 2.2 ICD runner and 64-scenario runtime test double) in software on Linux AArch64 and x86-64. The earlier four-kernel hardware result applies only to its original release (`uxl-opencl-2732192d9`). Keep earlier Intel kits and dated receipts as historical records. Do not use direct Xe submission until physical hardware bring-up is completed.

## Run the host checks

On AArch64 Linux, build from a clean committed checkout with `make -f gpu/spirv/intel-kit.mk intel-host-kit`. The archive includes both seeded Linux compilers, the sources, negative inputs, build recipe and a manifest. Verify the outer checksum against a separately trusted value. Inside the extracted directory, run

```sh
sha256sum -c SHA256SUMS.txt
./run-intel-uxl-kit.sh --omega
```

Linux AArch64 and x86-64 use the same suite. The build shim checks the selected compiler against its pinned hash, compiles each tool twice and requires equal bytes. It needs POSIX sh, coreutils, /usr/bin/timeout and /usr/bin/spirv-val with OpenCL 2.2 and Intel matrix support. The runner checks target validation, bounded lint, output coverage, reference digests, planted faults and the entire mutation sweep. A missing tool, timeout, trap, short file or unwritten output fails the gate. Negative fixtures intentionally produce individual rejection messages. Only the final host verdict covers the suite.

From source, use `sh gpu/spirv/llm-gate.sh`. On AArch64, run the separate historical suites with `sh gpu/intel/gate.sh` and `sh gpu/spirv/check.sh`. They do not count toward the six-kernel matrix. To build an individual Linux tool, feed its source to the compiler. Prepend `si/directives/target-x86linux.om` on x86. Xe front ends also require `gpu/intel/xe/encode.om` before the selected front end.

## Numerical scope

The output and mutant counts in `gpu/spirv/intel-llm.tsv` refer to the Omega software executor. In addition to one planted fault per kernel, it runs 48, 32, 6, 103 and 112 single-operation changes in FP8, MXFP4, RoPE, SDPA and GDN respectively. For XMX it executes a separate BF16-to-FP16 mask change. The strict comparator expects the entire output and a byte-exact SHA-256 match. An expected numerical failure must return 1 with zero unwritten values.

* FP8 and MXFP4 are batched 16-value dot products with a separate activation vector per row. The MX fixture uses a single E8M0 scale for 16 values. This is shorter than a standard 32-element MX block. E4M3 magnitude 127 and E8M0 byte 255 represent NaN. E8M0 byte zero denotes 2⁻¹²⁷ and requires FP32 subnormals.
* RoPE uses two separate products per output. SDPA defines zero output for a fully masked row and uses a clipped rational approximation. Agreement with this reference says nothing about distance to exact softmax. Require correctly rounded division and the matching OpenCL build flag.
* GDN emits 20 floats per tile. Feed the first 16 row-major state values of each tile into the next step. The final four are projections. Previous four-output consumers must change.
* XMX is a K=16, M=8, N=16 fixture with complete SG16 participation and dyadic inputs. No SG8 variant is provided. The mask flip and the planted change to C are separate experiments.

## Device boundary & live OpenCL runner

`--preflight` consumes a complete, successful `clinfo --raw` inventory. Supply a profile (`intel-gpu`, `intel-cpu`, `intel-xmx` or `pocl`) and a quoted selector exactly as shown in that inventory, for example `./run-intel-uxl-kit.sh --preflight intel-xmx '[INTEL/1]' devices.raw`. Keep the original inventory and selector with the result. The preflight prints the selected device, driver and OpenCL version on a match. Vendor fields recognize the exact tokens `Intel` and `Intel(R)`. Exit 0 means a capability match only. Exit 1 means an error and exit 2 indicates absent or unsupported hardware. Failed enumeration invalidates a capture. Never reuse an old inventory to infer current availability.

The old release-only Python adapter is excluded and replaced by a pure seeded OM-2 OpenCL 2.2 ICD binding (`gpu/spirv/icd_slot.om`, `gpu/spirv/icd_link.om`, `gpu/spirv/opencl.om`, `gpu/spirv/opencl_main.om`) that links the 21 fixed `libOpenCL.so.1` symbols directly on Linux AArch64 and x86-64 in standalone Pure Omega or C wrappers:

```sh
./run-intel-uxl-kit.sh --opencl intel-xmx 0 0 [--sweep]
./run-intel-uxl-kit.sh --opencl intel-gpu 0 0 [--sweep]
./run-intel-uxl-kit.sh --opencl-controls pocl-exercise 0 0
```

The runner retains a single device identity, checks every OpenCL API status, records build logs, verifies compiled subgroup width and group count (`CL_KERNEL_COMPILE_SUB_GROUP_SIZE_INTEL == 16` for `intel-xmx`), poisons and restores outputs per run, treats `clCreateProgramWithIL` failure as a hard runtime error with zero fallback, exercises both XMX mutants, and releases all handles on every exit path. The host gate (`--omega`) verifies all 64 runtime control scenarios against a pure-Omega test double (`gpu/spirv/tests/icd_mock.om`, `gpu/spirv/tests/opencl_test.om`) on both AArch64 and emulated x86-64, and verifies the unlinked `icd_slot.om` binary traps before linking. Live execution against physical Intel GPU hardware remains **NOT_RUN** on the build host.

The experimental Xe backend exposes a query through `--xe-probe PATH`. Neither the host suite nor the inventory check opens a physical GPU. Direct dispatch remains disabled. See `gpu/intel/README.md`. No latency, driver portability, application accuracy or benchmark-integrity guarantee is made.
