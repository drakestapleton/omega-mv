<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# What was verified before handoff

## Hardware status

Both physical GTX 1080 Ti runs and the WSL2 run are **NOT_RUN**.
The development machine is x86-64 Linux without an NVIDIA device. Running
the real helper there yielded `BLOCKED_HARDWARE` with exit 3. There are no
measured Pascal performance results in this document.

## MEASURED on the build host

- `make test` passed with the x86-64 Omega compiler and CUDA 12 tools
  identified in [README.md](README.md). The same suite also passed using
  the local x86 compiler with SHA-256
  `3b145ba1d8a82453fec5b542d2ae6ed8faf744eeb1d82cf19b41186249f73fcc`.
- `ptxas -arch=sm_61 -O3 -v` assembled all four entries. `nvdisasm` showed
  `IDP.4A.S8.S8` in the signed dot and both quantized kernels. Q6_K uses
  16-bit loads for the packed weights. Successive 210-byte blocks cannot
  all support naturally aligned 32-bit weight loads.
- The host PTX subset checker matched the scalar answers. It rejected
  changes to the Q4_K minimum correction, Q6_K centering, activation stride,
  shuffle distance, row bound, signed dot accumulator and output store.
- The packed fixture and all stored answers together had SHA-256
  `32b6df7ecef7aa9e6dc55359c873f4403c427bedd1811f788587c35e0a32a6d0`.
  An independent off-tree comparison used the unmodified
  [b13448 CPU dequantizers](https://github.com/ggml-org/llama.cpp/blob/3ea58b123c87a5a9f414fd9cd7476092655e6b8f/ggml/src/ggml-quants.c)
  and [GGML block definitions](https://github.com/ggml-org/llama.cpp/blob/3ea58b123c87a5a9f414fd9cd7476092655e6b8f/ggml/src/ggml-common.h).
  All 257 rows matched for both formats, as did the signed dots and Q8_K
  sums. To repeat, read `fixtures.bin` as consecutive arrays of 771 Q4_K
  blocks, 771 Q6_K blocks, three Q8_K blocks, two 1028-byte int8 inputs and
  three 257-word outputs (FP32 Q4_K, FP32 Q6_K and int32 dot). Copy each
  array to aligned memory. Call `dequantize_row_q4_K` and
  `dequantize_row_q6_K` for 768 columns per row, then dot the results with
  the three blocks of activations using each Q8_K scale and signed bytes.
- A separate host test double checked the generated Driver API calls with
  CUDA 12 headers and host memory. Wrong device count and architecture
  blocked. Corrupted dot, Q4_K, Q6_K, tail guard and peer data failed.
  Failed module loads, launches, advertised peer enable and invalid timing
  failed. An unsupported peer route preserved the staged checks. The test
  double and its synthetic timings are excluded from the kit.
- A locally built CPU-only `llama-bench` at b13448 exercised the arguments
  and JSONL format on a small synthetic GGUF. CPU-only results were
  rejected. Synthetic CUDA-format rows tested parsing and omission of
  private model paths. Real CUDA model baselines remain **NOT_RUN**.

## MODELED checks for the fixture and units

The following Wolfram Language evaluator queries document design checks,
not hardware measurements. Shapes count elements, file and buffer sizes
count bytes, and sign and scale constants are dimensionless.

| Query | Result | Purpose |
|---|---|---|
| `{257*3*144,257*3*210,3*292,4*257,257*3*(144+210)+3*292,Ceiling[257/4],Ceiling[257/128],16*2^20,16*2^20/4,16*2^20/(4*128)}` | `{111024,161910,876,1028,273810,65,3,16777216,4194304,32768}` | Block array sizes, vector sizes and grid dimensions |
| `{(254*2+127+128)*3*32*128,(254*2+127+128)*3*(15*63+63),2^24,4*128*128,16^^0f0f0f0f,16^^03030303,16^^20202020,16^^01010101}` | `{9375744,2307312,16777216,65536,252645135,50529027,538976288,16843009}` | Bounds on integer sums, FP32 precision, dot bound and packed constants |
| `Table[{j,2^(j-15),j*2^10},{j,13,16}]` | `{{13,1/4,13312},{14,1/2,14336},{15,1,15360},{16,2,16384}}` | Half-precision scale encodings |
| `{16^^80808080,257*3*144+257*3*210,257*3*(144+210)+3*292+5*257*4,2*16*2^20/65536,65536/4,3*256,127-15}` | `{2155905152,272934,278950,512,16384,768,112}` | Signed extreme, fixture layout, pattern chunks and exponent bias |
| `UnitConvert[Quantity[20*16777216,"Bytes"]/Quantity[1,"Milliseconds"],"Gigabytes"/"Seconds"]` | `1048576/3125` GB/s | Divide this coefficient by the measured batch time in ms |
| `{QuantityMagnitude[UnitConvert[Quantity[1,"Seconds"],"Nanoseconds"]],QuantityMagnitude[UnitConvert[Quantity[1,"Milliseconds"],"Nanoseconds"]],20*2^24}` | `{1000000000,1000000,335544320}` | Host timer conversions and bytes per batch |
| `{257*3,2*2307312,2*2307312<2^24,9375744<2^24,20*16777216/10^6}` | `{771,4614624,True,True,1048576/3125}` | Blocks and exactness checks, decimal rate coefficient |

The reference uses binary scales with weight and vector products of
magnitude one half or zero. Q4_K's minimum term can also use one quarter.
Even allowing a factor of two on the Q4_K bound to express all terms in
quarters, these fixture sums fit the exact FP32 integer range before the
power-of-two rescaling. Real weights have no such guarantee.
