<!-- SPDX-License-Identifier: MIT -->
# Blood GPU kernels, compiled by Omega

This turns a Blood `@kernel` function into a GPU program for the Spark (SM121). It needs the Omega
compiler and nothing else: no Clang, no PTX, no CUDA Toolkit. Running the result needs the normal
NVIDIA driver.

```sh
{ echo om2; cat gpu/spark/cubin_pack.om gpu/blood/kernel.om gpu/blood/kernel_main.om; } | omc --out kernel
chmod +x kernel
./kernel divide < gpu/blood/tests/ops.blood > divide.cubin
```

Add `--raw` after the name to get the machine code without the cubin around it.

## What it accepts

- `u32`, `u64`, `f64`, `bool` values and `std.gpu.Ptr` of the three number types
- `let`, assignment, `+=` and the like, `if` and `else`, `return`
- `+ - *` on numbers, `/` on `f64`, comparisons of `u32` and `f64`, `&& || !`
- `.to_u64()`, `.to_u32()`, and `tid`, `bid`, `bdim`, `gdim` and `global_id` of `std.gpu`
- calls of `@device` functions that only read memory; each call is compiled in place

Everything else is refused with the line and the reason (status 3) and no output. Not there yet:
loops, shared memory, barriers, atomics, `f32`, whole-number division, `u64` comparisons, `bool`
parameters, and memory reads inside `&&` or `||`.

## Division

The GPU has no divide instruction. The compiler builds one from the reciprocal estimate and fused
multiply-adds, and it rounds as IEEE 754 asks for every pair of inputs, including the smallest
numbers, zeros, infinities and NaN. The bits inside a NaN are not promised. The comments on
`bg_quot` and `bg_tiny` give the argument. The argument is not machine-checked.

## Checks

`make test-blood-kernel-host` opens no device. `make test-blood-kernel-gpu` runs the kernels on the
Spark GPU, compares every result with the CPU bit for bit, and then does the same with sabotaged
compilers, which must fail. Set `GRID_DIR` to the `gpu` directory of a CUDA.blood checkout to add
its grid kernels. Only SM121 is covered. Speed has not been measured.
