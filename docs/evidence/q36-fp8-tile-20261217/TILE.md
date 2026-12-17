# Tile numerical and scheduling checks

The physical GB10 passed all five kernels on 17 December 2026. The Hopper checks cover emission, control flow and disassembly. H100 and H200 numerical execution remains **BLOCKED_HARDWARE**.

## GB10

`workload_scope=MICROKERNEL_SASS_PASS` · `workload_kind=sm121_tile_kernels` · `kernels=5` · `code_bytes=31872` including end padding · `XID_DELTA=0`

The five-kernel run used commit `74b4b4aff8b7b78908fe31928148f9bd06276955` and window `20261217T161953Z-982e28`. Its [program output](SM121.log) gives the input, reference, machine code and output SHA-256 values and the individual submission times. The executable SHA-256 was `8e972428e238b29f960fecaa412aa7f19f85b6842993c7bdefc9843c18d20a09` from assembly `749a971dd9d3c7be7ebcdc79ae2d3e4e22a35f58e9a3eac10916c343f38b47f1`. The later SM90 audit changes the linked host program. Its five emitted SM121 images still match these exact bytes.

| Op | Kernel | Inputs | Output words | Highest general register | Comparison |
|---|---|---:|---:|---:|---|
| 2 | MXFP4 GEMV | 4,096 | 4,096 | 54 | Bitwise equal |
| 3 | RoPE | 4,096 | 8,192 | 25 | Bitwise equal |
| 7 | MXFP4 MoE | 4,096 | 4,096 | 54 | Bitwise equal |
| 8 | RMSNorm and MXFP4 MoE | 4,096 | 4,096 | 54 | Within tolerance |
| 21 | SU3 SD5 score | 384 | 7,680 | 43 | Bitwise equal |

The RMSNorm test covers zero, uniform, near-zero, mixed-sign and seeded inputs in the range −16 to 16. A binary64 reference computes the square root by division, using the mean square of 16 inputs plus 1e−6. Each dot product must agree within `1e-6 + 2e-6 × sum(abs(terms))`. The emitted four-step reciprocal square root gave a peak absolute error of 30,123 billionths, down from 38,484 with three steps. The host gate also replays the encoded arithmetic on four fixed cases. The original scale used the mean square directly.

The checker rejected the underscheduled mutant for each operation before GPU initialization. Each image was independently disassembled using CUDA 13 `nvdisasm -b SM121`. The decoded instruction streams had no explicit local-memory loads or stores (`LDL` or `STL`). The register column is the emitter's maximum register index. These checks do not establish physical register occupancy or the absence of all possible stalls.

## Cost of the fourth refinement

Commit `3ec02144a1b78cd44ebc52569c3367f29cf78374`, window `20261217T165251Z-3e61ce`, compared both checked images in one context per run. The seeded driver SHA-256 was `1fa5b5eac9084feeeb4e74a79a7ec4d69dd20d525d269d3677080a071fa064ea`. The input was identical for every pair. The driver checks the output of both images and refuses a changed digest.

Each run warmed up for 16 pairs, then alternated ABBA and BAAB for 101 timed pairs. A sample includes 128 grids of 4,096 vectors, submission, completion fence and host polling. The final column is the median of the individual paired latency ratios, expressed in parts per million. Dividing the two marginal medians can give a different number.

| Raw pairs | Three steps, median ns | Four steps, median ns | Four / three, paired ppm |
|---|---:|---:|---:|
| [Run 1](refine-1.log) | 939,178 | 950,809 | 1,002,179 |
| [Run 2](refine-2.log) | 926,313 | 929,898 | 1,000,714 |
| [Run 3](refine-3.log) | 927,194 | 927,210 | 1,000,781 |

The fourth refinement reduced the worst observed error. Each paired median showed a small latency increase. The measurements include host costs and support no claim about model throughput or energy efficiency.

## Host checks and Hopper

The [unified gate](gate.log) passed all three locks, 61 positives, five SM121 and seven SM90 emitters, ten SPIR-V and eight Xe cases, eight adversarial controls, 4,368 search states and four regression controls. The [compiler self-test](self.log) passed 57 positives and 23 controls. Its older SM121 counter covers four cases. The five-operation result comes from the unified gate and the separate hardware driver.

A host test changed the normalized scale, removed epsilon, disabled the stall check, disabled the address check, skipped a branch edge and skipped a return edge. The respective failure codes were 125, 126, 73, 122, 127 and 127. The schedule check reads actual encoded stalls and enforces the six-cycle policy. The address check tracks pending global and shared address reads, including both halves of a global pointer, through matching waits, direct branches, loops, calls and returns. It keeps uniform destinations distinct. Returns conservatively join the possible continuations. Unsupported transfers fail closed.

The seven SM90 images matched for the H100 and H200 targets on Mac and Spark. See [emitted image digests](sass-digests.txt). CUDA 13 `nvdisasm -b SM90` independently decoded the instructions. All 31 branch and three call targets agreed with the seeded decoder. [Source and destination byte offsets](sm90.targets) are in hexadecimal, in operation and instruction order. Their SHA-256 is `a5fed3c32aa641b8491eaeb4be1749d5ac3347108f1f17e7ceae4f41f4568493`. There were no explicit LDL or STL instructions. Hardware scheduling, reconvergence semantics, general uniform-register safety and Hopper numerics remain unverified.

## Reproduction

Use the pinned compiler in the [main record](RECEIPT.md) from the repository root. Use the five-kernel commit for its original binary and the paired-driver commit for the following full set. The block builds host tools. The last four commands use no GPU.

```bash
cat si/directives/om2.om $(cat gpu/tile/compiler.units) seed/ng/verify/egp3_checker.om gpu/tile/gate.om | "$OMC" > tile-gate
cat si/directives/om2.om $(cat gpu/tile/compiler.units) gpu/tile/tilec.om | "$OMC" > tilec
{
  cat si/directives/om2.om gpu/tile/sha256_dyn.om seed/ng/target/{target_desc,chips_tsv,regalloc}.om gpu/nvidia/native/nvrm/context.om gpu/nvidia/native/blackwell/{vector,launch,batch}.om om/encoder/bw_enc_sm121.om gpu/tile/{ir,budget,emit_sm121}.om
  sed '/^fn main /,$d' gpu/tile/run_gb10.om
  sed '/^fn main /,$d' gpu/tile/oracle.om
  cat gpu/tile/check_gb10.om
} > check.om
"$OMC" < check.om > check
{ sed '/^fn main /,$d' check.om
  cat gpu/tile/check_refine.om
} | "$OMC" > pairs
chmod +x tile-gate tilec check pairs
./tile-gate
./tilec selftest
./check --host-only
./pairs --host-only
```

In an authorized exclusive GB10 window, run `./check run OP_ID` separately for each ID above, then `taskset -c 5 ./pairs run` three times. The archived timings use the stock NVIDIA kernel driver. The host gate, device checker and decoder tests exercise different obligations. The historical Xe proof covers its own rules only.
