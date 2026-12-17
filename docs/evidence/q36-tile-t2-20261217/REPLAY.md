# Reproducing Q36 Tile T2

The code under test is `6d49c07693a53674691b53ed26d18b7704e94f46`. Use a clean export, the seeded AArch64 Linux compiler pinned by Omega Harness at `f5a2f96e8`, a fresh absolute output path `O` and this documentation directory `E`. The host commands below open no GPU. The environment variable `MODEL` identifies the original FP8 checkpoint.

## Host build and controls

These steps use Bash with GNU sed and stop on unexpected errors. GPU verdict=NOT_RUN for the host checks.

```bash
set -euo pipefail
export OMC
mkdir -p "$O"
sh om/gpu/q36/build.sh "$O/build"
"$O/build/q36-tile-manifest" > "$O/images.tsv"
"$O/build/q36-tile-manifest" --ir > "$O/graphs.tsv"
cmp "$O/images.tsv" "$E/images.tsv"
cmp "$O/graphs.tsv" "$E/graphs.tsv"
cmp "$O/images.tsv" docs/evidence/q36-tile-t01-20261217/candidate.tsv
cat si/directives/om2.om $(cat gpu/tile/compiler.units) seed/ng/verify/egp3_checker.om gpu/tile/gate.om | "$OMC" > "$O/gate"
cat si/directives/om2.om $(cat gpu/tile/compiler.units) gpu/tile/tilec.om | "$OMC" > "$O/tilec"
chmod +x "$O/gate" "$O/tilec"
"$O/gate"
"$O/tilec" selftest
sh om/gpu/q38/build.sh "$O/q38"
```

The table from `--ir` reports slot, emitted stages, token tile M, row tile N, block threads, bound 32-bit words, shared bytes and OXIR1 SHA-256. It also checks the SM121 target in `seed/ng/target/chips.tsv`. Run it in the repository root. The ordinary mode emits the [T1 image format](../q36-tile-t01-20261217/README.md) and runs on the build path. Both modes reject a missing dependency, changed width, unknown primitive and duplicate stage. Each rejection must occur before writing the first instruction. Packet controls exercise wrong argument counts, shared bytes, block sizes, grid Y and out-of-range packed input and F32 output offsets.

For the separate tokenizer and parity controls, assemble the same serve unit as the coordinator and substitute its main function.

```bash
{
  printf 'om2\n'
  cat gpu/nvidia/native/nvrm/context.om gpu/nvidia/native/blackwell/{vector,launch,batch}.om gpu/tile/sha256_dyn.om seed/ng/target/{target_desc,chips_tsv,regalloc}.om gpu/tile/ir.om om/encoder/bw_enc_sm121.om om/gpu/q36/{emit_fast,emit_prefill,head/emit_head}.om gpu/tile/q36_ir.om om/gpu/q36/arboris/prefetch.om
  sed '/^fn main to int$/,$d' om/gpu/q36/decode/decode_run.om
  cat om/gpu/q36/decode/prefill_host.om core/sovereign-core/om/vendor/json.om core/sovereign-core/om/vendor/sha256.om core/sovereign-core/om/qwen-native/tokenizer/tokio.om core/sovereign-core/om/qwen-native/tokenizer/model.om core/sovereign-core/om/qwen-native/tokenizer/unicode.om core/sovereign-core/om/qwen-native/tokenizer/unicode-data.om core/sovereign-core/om/qwen-native/tokenizer/tokenizer.om om/gpu/q36/serve/checkpoint_tokenizer.om om/gpu/q36/serve/serve_run.om
} > "$O/server.om"
{
  sed '/^fn main to int$/,$d' "$O/server.om"
  cat om/gpu/q36/serve/controls.om
} > "$O/control.om"
"$OMC" < "$O/server.om" > "$O/serve"
cmp "$O/serve" "$O/build/q36-serve"
"$OMC" < "$O/control.om" > "$O/control"
chmod +x "$O/control"
"$O/control" --fp8 --model-dir "$MODEL"
```

Three deliberately broken parity cases print mismatches before the success line. The full serve assembly exceeded the MCP source limit of 524,288 bytes. The native builder and independently assembled source produced the same server executable. The managed Spark MCP matched the pinned compiler for the actual Tile registry and instrumented decoder. The Mac manifest used `target a64macos`, the seeded Mac compiler, ad hoc signing and signature verification. Both TSV files matched the Linux results.

## Detecting a fallback

The independent control disables all twelve old whole-kernel routines in a disposable manifest. The real build still emits the exact images. Deliberately routing slot 1 back to the old FP8 routine trips exit 90. Deleting the Tile gather widening stage trips exit 4 before any manifest row. The commands below use Bash with GNU sed.

```bash
{ cat si/directives/om2.om gpu/tile/sha256_dyn.om seed/ng/target/{target_desc,chips_tsv,regalloc}.om gpu/tile/ir.om gpu/tile/sm121_addresses.om om/encoder/bw_enc_sm121.om om/gpu/q36/{emit_fast,emit_prefill,head/emit_head}.om
cat gpu/tile/q36_ir.om gpu/tile/q36_manifest.om
sed -n '/^fn qdEmitAll to void$/,/^note Auto-generated/p' om/gpu/q36/decode/decode_run.om
sed -n '/^fn qdPreEmitKernels to void$/,/^fn qdEmitCopyU32 /p' om/gpu/q36/decode/prefill_host.om | sed '$d'
} |sed -E '/^fn (qBf16GemvFast|qFp8B128GemvFast|qRmsNormAddFast|qMoeCombine9RmsFast|qBf16Gemv1R|qhArgmaxEmbedStep|qPreRmsNormBf16|qPreF32ToBf16|qPreBf16GemmBatch|qPreMoeCombineRmsBf16|qPreGatherEmbeds|qPreFp8GemmHmma) to void$/a\
if gt argcnt 0\
exit 90\
end
' > "$O/disabled.om"
sed 's/^ok = tqEmit 1$/ok = q36Kernel uchar 98/' "$O/disabled.om" > "$O/bypass.om"
{ cat si/directives/om2.om gpu/tile/sha256_dyn.om seed/ng/target/{target_desc,chips_tsv,regalloc}.om gpu/tile/ir.om gpu/tile/sm121_addresses.om om/encoder/bw_enc_sm121.om om/gpu/q36/{emit_fast,emit_prefill,head/emit_head}.om
cat gpu/tile/q36_ir.om gpu/tile/q36_manifest.om
sed -n '/^fn qdEmitAll to void$/,/^note Auto-generated/p' om/gpu/q36/decode/decode_run.om
sed -n '/^fn qdPreEmitKernels to void$/,/^fn qdEmitCopyU32 /p' om/gpu/q36/decode/prefill_host.om | sed '$d'
} |sed '/^      qGatherWiden div n mul lanes k$/d' > "$O/omitted.om"
for name in disabled bypass omitted
do
  "$OMC" < "$O/$name.om" > "$O/$name"
  chmod +x "$O/$name"
  rc=0
  "$O/$name" > "$O/$name.tsv" || rc=$?
  echo "$name $rc"
  case "$name $rc" in
    "disabled 0"|"bypass 90"|"omitted 4") ;;
    *) exit 1 ;;
  esac
done
cmp "$O/disabled.tsv" "$E/images.tsv"
test ! -s "$O/bypass.tsv"
test ! -s "$O/omitted.tsv"
```

## Gather proof

[The source](gather.evp) extends the [existing allocation certificate](../q36-fp8-tile-20261217/addresses.omev2). The graph uses its finite Row and Half types, the pair and parity decoders and equality recovery lemma. For one slot 41 thread the output offset is twice the packed word index plus the half selector. Both indices can be recovered. This proves distinct positions for eight local outputs. It does not prove the compiler, device addressing, numerical conversion or inter-thread behavior.

```bash
base=docs/evidence/q36-fp8-tile-20261217/addresses.omev2
evidentia_kernel_v2 --verify-v2 "$base" --require-root edf49a5cf932ce94908f4ab695e498fa52d83ac1b541965825df54a07777cf45 --no-axioms
evidentia_store author "$E/gather.evp" "$O/gather.omev2" "$base"
evidentia_kernel_v2 --verify-v2 "$O/gather.omev2" --require-root ccf286be7f73f848b9c6584fd4f0c9914dea9fb6db7911ac7058d007d3aaa160 --no-axioms
```

The Mac and Linux kernels admitted the same 49 declarations with no axioms. Both rejected two mutations with exit 76 even without the required root. One maps word 3 to 2. The other removes the high-half increment.

## Device replay conditions

Only inside a separately authorized exclusive stock GB10 window. Use `q36-serve --fp8 --verify --model-dir "$MODEL" --self-test` from the clean build. This mode never listens on a port. Match each checked embedding against the checkpoint little-endian BF16 words, with zero low halves in the widened values. Check IDs 0 and 248319, refuse ID 248320, corrupt the last element of one row and restore it, and check the asynchronous output rows before another submit. Any failed read, comparison or self-test shutdown must fail the process.

The original OIMS inputs and capture instrumentation remain private. They are necessary for the original two-prompt tensor replay. Use the frozen capture source at `2eff4db66` and validate the original assembly before swapping in the T2 stack. Preserve the capture hooks and jobs. Use the same server stack through the prefill host, excluding the server and tokenizer, and require a successful `nvstop` at exit. Compare the entire raw stream for each job list with its own reference. Do not compare sequential results to batched results as if they shared an arithmetic order.

## Artifact SHA-256

```text
df7fc6588cb997b19993179271e9563af0fbc75ca4e87d600138fd0c57a0e26b  omc-linux
31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72  omc-mac
6b08419b4644f2bf9e4606b26c8df9ab89e9ca5faac8e8b343ab097b805340d9  q36-tile-manifest
c894efab6007a5848f623dc94b5bcf7990343134827be7cd8cba88ffb8b841a0  q36-decode
48b90bdc5c2d3a025058662cfb77ebdc08061882ef2f52fe8618ab8dcbff0ea7  q36-serve
19a8e2056bebce4c0e8607defd1de87366a6bb58f49551910ebd95014c9a1096  server.om
db1ce897b568a65b7e3c795ebec54745c3962bf7ed2617fb91f3f4c6f9cfccf6  control
e46117ee2d25607d4bf4080c8bc6554dcb54e58a68318f4a0ab59bb3b9d9c52a  frozen-capture.om
162ca39824c909efa8657a04feee5e45ce3ea2ca3e9d99ca1d036d70f1990df6  frozen-capture
7bf1dea59383e65cb503cdd8162b443568e132e08ce0321329b2e222cffac5ea  t2-capture.om
9a73ad56c1a06abca9cba8101a733d471985a333725b7377f34aecfb6d819ca6  t2-capture
0ef7caf87def7e992252e8a4212f1cf59890dde1d06834afbc492db17f1982e7  gather.omev2
a660e71cdff2f96a90afdcac826ab643e9eb45d270e970b9facb5808020f60dc  evidentia_kernel_v2-linux
c67e9f1498eeacaec47315fc9113022805a9ac28a2b9bdfdbd10fb4446554bdc  evidentia_kernel_v2-mac
```
