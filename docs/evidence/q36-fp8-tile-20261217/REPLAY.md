# Reproducing the checks

This is the build recipe. Device verdict=NOT_RUN for these assembly commands. The [receipt](RECEIPT.md) identifies each hardware run and version. The commands below assemble seeded OM-2 units in Bash on AArch64 Linux. Use a fresh export of the named revision for each section. Keep this record's `replay` directory available as `replay` in the export root. Set `OMC` to the executable with the pinned Linux compiler digest and `MODEL` to the frozen checkpoint. The shell only selects source fragments and invokes the existing tools.

## Final server and diagnostics

At `c1f86c136db7f0b8f2590855cba5f64b60b087b6`, the supported server build is `OMC="$OMC" sh om/gpu/q36/build.sh "$PWD/stock"`. The following assembles the same server plus the host controls and the instrumented image. `qdRawEmitGy` is the ordinary emitter with a renamed entry point. The diagnostic adds a wrapper that can split the packet at layer and dispatch boundaries. It also checks normal replay without the wrapper enabled.

```bash
{
  printf 'om2\n'
  cat gpu/nvidia/native/nvrm/context.om gpu/nvidia/native/blackwell/{vector,launch,batch}.om om/encoder/bw_enc_sm121.om om/gpu/q36/{emit_fast,emit_prefill,head/emit_head,arboris/prefetch}.om
  sed '/^fn main to int$/,$d' om/gpu/q36/decode/decode_run.om
  cat om/gpu/q36/decode/prefill_host.om core/sovereign-core/om/vendor/json.om core/sovereign-core/om/vendor/sha256.om core/sovereign-core/om/qwen-native/tokenizer/tokio.om core/sovereign-core/om/qwen-native/tokenizer/model.om core/sovereign-core/om/qwen-native/tokenizer/unicode.om core/sovereign-core/om/qwen-native/tokenizer/unicode-data.om core/sovereign-core/om/qwen-native/tokenizer/tokenizer.om om/gpu/q36/serve/checkpoint_tokenizer.om om/gpu/q36/serve/serve_run.om
} > server.om
{
  sed '/^fn main to int$/,$d' server.om
  cat om/gpu/q36/serve/controls.om
} > control.om
{
  sed -e 's/^fn qdPktEmitGy /fn qdRawEmitGy /' -e 's/^prc = qsRunSelfTest$/prc = qaRun/' server.om
  cat om/gpu/q36/decode/audit.om
} > audit.om
{
  sed 's/^fn main to int$/fn qaDeviceMain to int/' audit.om
  cat replay/head-control.om
} > negative.om
for unit in server control audit negative
do
  "$OMC" < "$unit.om" > "$unit"
  chmod +x "$unit"
  sha256sum "$unit.om" "$unit"
done
cmp server stock/q36-serve
./control --fp8 --model-dir "$MODEL"
./negative
```

The controls run offline. The three expected mismatch diagnostics precede a success line. The last program mutates the final BF16 logit, a W4 screen logit, a candidate score and a candidate ID in turn. It requires each mutation to fail the replay comparison and checks that restoring the original values succeeds.

**Device entry points require an authorized exclusive GB10 window.** In the isolated test directory use `./server --fp8 --verify --model-dir "$MODEL" --self-test` and `./audit --fp8 --verify --model-dir "$MODEL" --self-test`, one at a time. The audit reads the preserved JSON request bodies, each saved with a final LF in `../prompt1` and `../prompt2`. These are the original trial 1 requests for answer IDs 1 and 3 at the 256-token setting, including the deterministic instruction and nonce. They are different files from the source packets. Their SHA-256 values are `09b7680d64175a1568bb33a65654edd74fdd1436d9af4cdb74707643ddff2948` and `dde8d44fa2913403494ed6be7408092102f77929a933829e19aa64e8a5ef71fd`. Use the operator's retained data. No weights, raw bodies or packet captures are redistributed here.

## W4 screen counterexample

Use the assembly recipe above with `a9d1cb34818cb70847ed7a4ad2dfe678482ac1a2`, the last version with a shared scale address. The following produces three measurement programs. The first reproduces the bad screen, the second waits on its read barrier and the third assigns four distinct addresses.

```bash
{
  sed -e '/^fn qaRoll /,$d' -e 's/^prc = qaRun$/prc = waRun/' audit.om
  cat replay/shortlist.om
} > old.om
sed -e 's/^qhicImm 9 16 53 2 4 qhAlu4$/qhicImm 9 16 53 2 4 qhW1/' old.om > wait.om
sed -e 's/^qhicImm 9 16 53 2 4 qhAlu4$/qhicImm 9 add 16 mul r 2 53 2 4 qhAlu4/' -e 's/^qhic 11 add 24 r 16 HQZ 0 qhLd$/qhic 11 add 24 r add 16 mul r 2 HQZ 0 qhLd/' old.om > four.om
```

Compile each unit with `"$OMC" < NAME.om > NAME` and make it executable. The diagnostic invocation is the same as for `audit`. The programs print observations for failing and fixed images. A measurement exit of zero only means the probe finished. The accepted images must have zero changed words and zero failed samples. The [new regression](../../../om/gpu/q36/decode/audit.om) rejects a changed word directly.

| Image | Executable SHA-256 |
|---|---|
| Shared | `9dfa3a2bf13ac3290d2b2add7c55269645a358909413d7912db24cbfea9bf184` |
| Wait | `cce6e0d22e30fc9f6ba028149e7bd7bf847d26458ac191b9ae845bbc9e5acbe6` |
| Distinct | `fc0b380fa516fbd37a7ebcbae2fb1a1f6c29c27f57f243b66a7b3c4613ec7f11` |

The standalone emitter uses mode 106. The separate [before and after log](native-shortlist.log) holds the same hidden row and packed weights fixed. To reproduce it, substitute the following when building the probe, first from `cb3774628822c0d8984a3a7d73a727f82abd823e` and then from `c1f86c136db7f0b8f2590855cba5f64b60b087b6`. This substitutes only the standalone screen for kernel 3 in the checkpoint driver. Its arithmetic order is different.

```bash
{
  sed -e '/^fn qaRoll /,$d' -e 's/^prc = qaRun$/prc = waRun/' -e '/^put qdEntry 3 p$/,/^qhDone$/ { s/^put qhPc /put q36Pc /;s/^put qhGuard /put q36Guard /;s/^ok = qhKernel uchar 99$/ok = q36Kernel uchar 106/;s/^qhDone$/q36Done/; }' audit.om
  cat replay/shortlist.om
} > standalone.om
```

The two probe binary digests in order were `9c6ad3e1122e377622c706194f49f30f763602a4cb167f214984a446df532c64` and `de7a43d1bd2874f28f7bbc94f865f2bdddd2e6c6f3013067b7c083cea208f952`.

## Boundary and precision experiments

Use the server and audit assembly from `25150ebe6f0d016cdaeb4cf0a581116b199bc251`. The resulting `audit.om` must have digest `c74eb7ba517382f3ce2560b60653952d704104bfcd196595107a6e595986e67d`. The checks rerun a fixed token sequence and use the full BF16 head. They predate the independent W4 replay repair.

```bash
{ sed -e 's/^prc = qaRun$/prc = axRun/' -e '/^fn qaOK /,$d' audit.om; cat replay/projection.om; } > projection.om
{ sed -e 's/^prc = qaRun$/prc = axCross/' -e '/^fn qaEdge /,$d' audit.om; cat replay/crossover.om; } > crossover.om
{ head -1 crossover.om; echo "global axRegular ulong 1"; sed -e '1d' -e '/^note Crossover at /,$d' -e '/^fn qdPreEmitFaLayerFp8 /,/^fn qdPreEmitAll40Fp8 /s/^if le B 16$/if and le B 16 eq get axRegular 0 0/' -e 's/^off = mul last 2048$/off = mul add last ulong mapget get qdPreCtlMap 0 QP_POS0 4 2048/' crossover.om; cat replay/partitions.om; } > partitions.om
{ sed -e '/^fn qaRoll /,$d' -e 's/^qaPre qaAtt QP_Y 4096$/axCheck L kid last/' partitions.om; cat replay/attention.om; } > attention.om
```

Compile and run these diagnostic units as above. Each has its own window in the [record](RECEIPT.md). All errors labeled `nano` are measured absolute errors in billionths. The wrong-group attention control swaps the two value groups while holding Q, K and the gate fixed.

| Program | Executable SHA-256 |
|---|---|
| Projection | `f89293cceb66df4b6aa73fb6bb8fb56c603f3c2ed58f7c5dfde6a3f404c04cd6` |
| Crossover | `c4493a9f05fe0ea7f8143125a1d0d0a9cde07eedfb093964e3ac7263cfd01754` |
| Partitions | `b5245dbf42501cc12989e424606405f65791d89b8d47b96901736b74267798da` |
| Attention | `9fe4eee18881954c0d7416b68f2f091a07aae40e622a2f6d522ed803e8223953` |

The Hopper target-offset check runs on the host. At `3ec02144a1b78cd44ebc52569c3367f29cf78374`, set `RECORD` to the directory containing [sm90.targets](sm90.targets). The seeded decoder prints 16 hexadecimal digits per offset. Remove only the leading zero padding to match the disassembler's spelling. Compare all 34 pairs in order.

```bash
cat si/directives/om2.om $(cat gpu/tile/compiler.units) replay/targets.om | "$OMC" > targets
chmod +x targets
./targets > targets.hex
sed -E 's/^0+([0-9a-f])/\1/;s/ 0+([0-9a-f])/ \1/' targets.hex | cmp - "$RECORD/sm90.targets"
```

## Address assignment proof

The [source](addresses.evp) uses the induction library at Omega Evidentia `61ed15d6327b2b7d549f6ea6c8b55175175ea467`. Set `EVIDENTIA` to that checkout and run these commands from this evidence directory. The [binary certificate](addresses.omev2) includes the library and can be checked independently.

```bash
evidentia_kernel_v2 --verify-v2 addresses.omev2 --require-root edf49a5cf932ce94908f4ab695e498fa52d83ac1b541965825df54a07777cf45 --no-axioms
d=$(mktemp -d)
evidentia_store author "$EVIDENTIA/specs/native/induction.evp" "$d/types"
evidentia_store author addresses.evp "$d/rebuilt" "$d/types"
cmp addresses.omev2 "$d/rebuilt"
```

The source SHA-256 of `induction.evp` is `ab7d685d5b12ed88f57867b5562a8da31d7a8074da117dd634a582273a5a7009`. It supplies Nat, equality, addition and induction. The [goals](addresses.goals) use finite case analysis and equality elimination. A left inverse recovers each shared-load slot, and two left inverses recover both the row and the low or high half of each scale address. The three injectivity theorems then follow. Replacing the four LDS addresses by R60, all scale bases by R16, or the high half by the low half produced [three kernel refusals](addresses.refused) with code 76 even without a required root.

The [observed instructions](address-uses.log) bind the chosen register numbers by disassembly inspection. The kernel proves the allocation property of the tables. Compiler correctness, instruction decoding, asynchronous timing, floating-point accuracy and driver behavior are outside that proof.
