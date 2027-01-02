# Experimental gfx1100 target (Navi 31)

The seeded compiler packages Wave32 ISA tables as AMD HSA v5 objects. No LLVM or HIP installation is required to emit the embedded operations. This is not a general translation of other architectures' ISA or a GPU-hosted compiler.

From the repository root on Linux x86-64, use the standalone release's x86 bootstrap driver with this checkout's seed and compiler sources. The workshop's `seed/omega-from-seed.sh` at 6570977 is AArch64-only. The following commands verify the driver and run the host checks:

```sh
set -eu
t=$(mktemp -d)
driver=$(mktemp seed/x86-bootstrap.XXXXXX)
trap 'rm -rf "$t"; rm -f "$driver"' EXIT
curl -fsSL https://raw.githubusercontent.com/drakestapleton/omega-compiler/1321fd260dbf064a7b752779315d79c2c7999df8/seed/omega-from-seed.sh -o "$driver"
printf '%s  %s\n' b278ef368360ff3b7f99e6efd5c9b54c2417b514fb94afe0d7ed47a1bfcb2f91 "$driver" | sha256sum -c -
sh "$driver"
omc=seed/out/omc-x86_64
"$omc" --build-app amd-rdna3 --target x86linux --out "$t/rd3"
chmod +x "$t/rd3"
"$t/rd3" selftest
for op in vadd_f32 matmul_f32 wmma_bf16 wmma_fp8 gemv_i4; do
    "$omc" --target gfx1100 --op "$op" > "$t/module.hsaco"
    "$t/rd3" check "$op" "$t/module.hsaco"
    "$omc" --target amd-gfx1100 --chip amd-rx7900xt < "gpu/amd/gfx1100/${op%_f32}.isa" | cmp - "$t/module.hsaco"
done
```

The checker compares against known objects; it is not a GPU execution test or an RDNA3 emulator. Use ROCm-managed queues for hardware tests. Do not use the RDNA4 raw launcher: unmanaged submission caused a GPU reset during development.

Launch 32 threads per group, Y=Z=1. See `A` records in the tables for argument layouts. Use ceil(n/32) groups for vector addition and one group per output row for row-major FP32 matmul and signed int4 GEMV. The latter uses 128 packed signed values plus a little-endian BF16 scale per block. Both WMMA operations use one group per 16×16×16 tile with transposed B and FP32 accumulation. E4M3 is expanded to BF16, not native FP8 math. Dimensions and byte offsets must fit unsigned 32-bit arithmetic.
