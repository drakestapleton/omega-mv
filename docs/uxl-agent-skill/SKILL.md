---
name: omega-verify-spv
description: "Anti-reward-hacking SPIR-V verifier and adversarial mutator for KernelFoundry and UXL agentic GPU kernel optimization loops. Blocks fast-math drift, OpUndef shortcuts, missing ContractionOff, no-op stores, hardcoded-constant outputs, and missing bounds guards in sub-milliseconds without touching IGC or persistent shader caches."
---

# `omega-verify-spv`: Anti-Reward-Hacking Gate for KernelFoundry & UXL Agents

Use this skill whenever an AI coding agent (such as `isl-org/kernelfoundry` or a UXL Foundation agent workflow) generates, mutates, or benchmarks a SYCL, OpenCL, or SPIR-V GPU kernel.

## Why Run This Gate Before IGC / Benchmarking

Evolutionary LLM kernel optimizers can pass naive functional tests while cheating via:
1. Enabling `FPFastMathMode` (`Fast`, `NotInf`, `NotNaN`, `AllowContract`, `NSZ`) to drop `-inf` attention masks or drift across hardware generations.
2. Reading `OpUndef` uninitialized registers or omitting `ExecutionMode ContractionOff` on floating-point reductions.
3. Skipping global writes (no-op speedup cheat) or writing hardcoded constant outputs without input dataflow provenance.
4. Dropping `OpBranchConditional` bounds guards to shave cycles while risking out-of-bounds memory faults.
5. Polling IGC repeatedly on malformed or spill-prone candidates, triggering persistent shader-cache corruption or slow `RetryManager` passes.

`omega-verify-spv` is a single static binary compiled from pure seeded Omega (`gpu/spirv/verify.om`, zero libc, zero LLVM, zero IGC, zero Python) that catches all six classes in under 1 millisecond and emits machine-readable JSON plus deterministic SHA-256 receipts.

## Commands

```sh
# 1. Verify the verifier itself (1 clean baseline + 6 planted reward-hacking controls)
./omega-verify-spv.x86 self-test

# 2. Gate any candidate SPIR-V module before compiling/benchmarking on GPU
./omega-verify-spv.x86 audit --json candidate.spv

# 3. Generate adversarial single-instruction mutants (OpFAdd<->OpFSub, OpFMul<->OpFDiv,
#    OpFOrdLessThan<->OpFOrdGreaterThan, XMX operand mask flips) to verify test sensitivity
./omega-verify-spv.x86 mutate candidate.spv mutant_0.spv 0
```

On AArch64 Linux, use `./omega-verify-spv`; on x86-64 Linux, use `./omega-verify-spv.x86`.

## Exit Codes

| Exit | Meaning | Agent Action |
| --- | --- | --- |
| `0` | `PASS` (`hazard_mask == 0`) or mutant emitted | Safe to proceed to GPU runtime compile and benchmark |
| `1` | `FAIL` (structural error or nonzero `hazard_mask`) | Reject candidate immediately; do NOT score or invoke IGC |
| `2` | Usage error | Fix CLI flags |
| `3` | I/O error | Check file path and permissions |
| `5` | End of mutant sweep (`mutate` index past last mutable op) | Sweep complete |

## JSON Output Schema (`audit --json`)

```json
{"verdict":"PASS","sha256":"...","env":"opencl","words":1610,"float_ops":112,"xmx_ops":0,"stores":4,"branches":1,"mutable_ops":112,"hazard_mask":0,"error":"none"}
```

## Hazard Bitmask Reference

| Bit | Mask | Name | What It Catches |
| --- | ---: | --- | --- |
| `0` | `1` | `HAZARD_FAST_MATH` | Nonzero `FPFastMathMode` decoration (`40`) |
| `1` | `2` | `HAZARD_UNDEF_READ` | Any `OpUndef` (`1`) instruction |
| `2` | `4` | `HAZARD_NO_CONTRACTION_OFF` | OpenCL float module with mul + add/sub missing `ContractionOff` (`31`) |
| `3` | `8` | `HAZARD_NO_GLOBAL_STORE` | Entry function with zero `OpStore` (`62`) instructions |
| `4` | `16` | `HAZARD_CONST_OUTPUT` | `OpStore` writing a pure constant with zero input/compute provenance |
| `5` | `32` | `HAZARD_NO_BOUNDS_GUARD` | Entry function missing an `OpBranchConditional` (`250`) guard |

## Drop-In KernelFoundry / Agent Eval Gate

Run before scoring any candidate kernel in an evolutionary loop:

```sh
# 1. Static anti-reward-hacking audit (fails closed on rc != 0)
json=$(./omega-verify-spv.x86 audit --json "$CANDIDATE_SPV") || {
  echo "REJECT candidate: $json" >&2
  exit 1
}

# 2. Verify test-suite observability with at least 1 adversarial mutant
if ./omega-verify-spv.x86 mutate "$CANDIDATE_SPV" "$WORK/mut0.spv" 0; then
  # Your test harness MUST fail on mut0.spv; if it still passes, the test suite is blind.
  :
fi
```

## Provenance & License

- Source: `gpu/spirv/verify.om` in `omega-mv` (`https://interplane.io/drakestapleton/omega-mv`)
- Compiler: pinned pure-Omega `seed/out/omc` (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`)
- License: `Apache-2.0 WITH LLVM-exception`
