---
name: omega-verify-spv
description: Run bounded static lint and negative controls for the six fixed OpenCL SPIR-V fixtures. Never use an audit result as permission to execute or score an unknown kernel.
---
<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->

# Review a kernel before scoring

Run the following from the source root on Linux AArch64. On x86-64 prepend `si/directives/target-x86linux.om` to the verifier source and use `seed/out/omc-x86_64` from the host package.

```sh
set -eu
sh gpu/spirv/llm-gate.sh
mkdir -p build
seed/out/omc < gpu/spirv/verify.om > build/verify
chmod 755 build/verify
spirv-val --target-env opencl2.2 "$module"
build/verify audit --json "$module"
```

Fail closed on nonzero status, malformed JSON or unsupported input. Accept only a single OpenCL Kernel entry with the kit's four parameters and simple guarded body. The lint checks direct fast-math decoration, undef, contraction mode, output layout, limited input dataflow and the global-index comparison. It cannot establish general memory safety, full semantic dependence, freedom from cancellation, or correctness on hidden inputs.

For the six known fixtures the seeded runner in `gpu/spirv/kit.om` validates and executes each mutant and checks the exact sweep length. A mismatch only counts with complete writes and comparator status 1. Generation status 5 is valid only immediately after the expected last index. Do not count a build failure, validator error, timeout, trap, short read or missing write as a killed mutant.

Unknown kernels stay unscored. Require a separately reviewed execution environment, independent held-out inputs, a trusted reference, per-output coverage and bounds checks, meaningful executed mutants and matching device and arithmetic records. Keep inputs hidden from the generator. Preserve candidate, compiler, driver, options and output digests for every score. A zero hazard mask alone never authorizes dispatch or benchmarking.
