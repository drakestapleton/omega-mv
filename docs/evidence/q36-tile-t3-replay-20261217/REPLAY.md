# Replaying the Q36 Tile T3 checks

Run the five Bash blocks in order from the root of a clean checkout containing this directory. They use GNU sed, GNU Make, shasum and the seeded AArch64 Linux toolchain. They open no device. GPU verdict=NOT_RUN for these host steps. The [device record](README.md) identifies the hardware runs separately.

Set `O` to a fresh absolute output path outside the checkout, `OMC` to the pinned Linux compiler and `MODEL` to the [FP8 checkpoint](../q36-tile-t01-20261217/checkpoint.sha256). Set `EVROOT` to a checkout of omega-evidentia at `61ed15d6327b2b7d549f6ea6c8b55175175ea467`. Only `specs/native/{induction,arithmetic}.evp` are required from it. Put the independently installed `evidentia_store` and `evidentia_kernel_v2` on PATH. The [host hashes](host.sha256) cover the production binaries, independent server assembly, controls and instruments. The Mac compiler used for portable checks has SHA-256 `31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72`.

## Registry and adjacent builds

The manifest must match all 65 T2 images and retain every T2 graph. The T3 graph file also checks the order of all 27 entries.

The strict Omega Inspector scan passed on the changed implementation units individually. On the assembled server and capture it returned 5 on both the integration parent and T3, with two retry warnings in each. The assembled scan reports only 256 functions and cannot certify the whole program. The new eager accesses were checked against the fixed packet arrays, nonzero launch dimensions and prior slot and word-count guards. The checks below use the complete assembled units.

```bash
set -euo pipefail
export OMC
test "$(sha256sum "$OMC" | cut -d' ' -f1)" = df7fc6588cb997b19993179271e9563af0fbc75ca4e87d600138fd0c57a0e26b
R="$PWD/docs/evidence/q36-tile-t3-20261217"
E="$PWD/docs/evidence/q36-tile-t3-replay-20261217"
(cd "$E" && sha256sum -c SHA256SUMS.txt)
(cd "$R" && sha256sum -c SHA256SUMS.txt)
test -n "$O"
mkdir "$O"
sh om/gpu/q36/build.sh "$O/build"
"$O/build/q36-tile-manifest" > "$O/images.tsv"
"$O/build/q36-tile-manifest" --ir > "$O/graphs.tsv"
cmp "$O/images.tsv" "$R/images.tsv"
cmp "$O/graphs.tsv" "$R/graphs.tsv"
cmp "$O/images.tsv" docs/evidence/q36-tile-t2-20261217/images.tsv
while IFS= read -r row; do grep -Fxq "$row" "$O/graphs.tsv"; done <docs/evidence/q36-tile-t2-20261217/graphs.tsv
cat si/directives/om2.om $(cat gpu/tile/compiler.units) seed/ng/verify/egp3_checker.om gpu/tile/gate.om | "$OMC" > "$O/gate"
cat si/directives/om2.om $(cat gpu/tile/compiler.units) gpu/tile/tilec.om | "$OMC" > "$O/tilec"
chmod +x "$O/gate" "$O/tilec"
"$O/gate"
"$O/tilec" selftest
sh om/gpu/q38/build.sh "$O/q38"
```

## Independent server assembly and controls

The first control uses the tokenizer and checks the launch and cache restrictions. The second changes a logit and then a candidate ID to exercise the head comparison. Its entry point replaces the device main.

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
{
  sed -e 's/^fn qdPktEmitGy /fn qdRawEmitGy /' -e 's/^prc = qsRunSelfTest$/prc = qaRun/' "$O/server.om"
  cat om/gpu/q36/decode/audit.om
} >"$O/audit.om"
{
  sed 's/^fn main to int$/fn qaDeviceMain to int/' "$O/audit.om"
  cat docs/evidence/q36-fp8-tile-20261217/replay/head-control.om
} >"$O/head-control.om"
"$OMC" <"$O/head-control.om" >"$O/head-control"
chmod +x "$O/head-control"
"$O/head-control"
```

## Enforce the Tile path

Trap all 27 legacy whole-kernel entry points together, then force one bypass. Remove the state commit and the persistent loop separately. The expected statuses are 0, 90, 4 and 4. Only the first variant can reproduce the image table.

```bash
{ cat si/directives/om2.om gpu/tile/sha256_dyn.om seed/ng/target/{target_desc,chips_tsv,regalloc}.om gpu/tile/ir.om gpu/tile/sm121_addresses.om om/encoder/bw_enc_sm121.om om/gpu/q36/{emit_fast,emit_prefill,head/emit_head}.om gpu/tile/q36_ir.om gpu/tile/q36_manifest.om
sed -n '/^fn qdEmitAll to void$/,/^note Auto-generated/p' om/gpu/q36/decode/decode_run.om
sed -n '/^fn qdPreEmitKernels to void$/,/^fn qdEmitCopyU32 /p' om/gpu/q36/decode/prefill_host.om | sed '$d'
} >"$O/registry.om"
(
G="$O/registry.om"
E="$O/images.tsv"
O="$O/fallback"
mkdir "$O"
sed -E '/^fn (qBf16GemvFast|qFp8B128GemvFast|qRmsNormAddFast|qMoeCombine9RmsFast|qBf16Gemv1R|qhArgmaxEmbedStep|qPreRmsNormBf16|qPreF32ToBf16|qPreBf16GemmBatch|qPreMoeCombineRmsBf16|qPreGatherEmbeds|qPreFp8GemmHmma|qGdnConvL2Fast|qFaPrepKvGpu|qGdnStepRealBf16|qFaPrepQDecGpu|qFaAttendSplitF32|qFaReduceGateDec|qPreGdnConvBatch|qPreGdnPrepL2Db|qPreGdnStepBatch|qPreGdnNormGateBf16|qPreFaPrepKvBatch|qPreFaAttendBatch|qPreFaPrepQBatch|qPreFaAttendSplitHmma|qPreFaSplitReduceGate) to void$/a\
if gt argcnt 0\
exit 90\
end
' "$G" > "$O/disabled.om"
test "$(grep -c '^if gt argcnt 0$' "$O"/disabled.om)" = 27
sed 's/^ok = tqEmit 21$/ok = q36Kernel uchar 124/' "$O/disabled.om" > "$O/bypass.om"
sed '/^      qPreStateCommit k n$/d' "$G" > "$O/omitted.om"
sed '/^    tqNode TI_PRIM_PERSISTENT_LOOP 1 4 128 g$/d' "$G" > "$O/truncated.om"
for name in disabled bypass omitted truncated;do
 "$OMC" < "$O/$name.om" > "$O/$name"
 chmod +x "$O/$name"
 rc=0
 "$O/$name" > "$O/$name.tsv" || rc=$?
 echo "$name exit=$rc"
 case "$name" in disabled) test "$rc" = 0; cmp "$O/$name.tsv" "$E";;bypass) test "$rc" = 90;;*) test "$rc" = 4;test ! -s "$O/$name.tsv";;esac
done
)
```

## Conformance and adverse cases

Build all four original instruments plus the state and precision hooks. Run the host suites, including invalid schedules, nonfinite values and the independent margin certificate. Negative cases are checked by status. The Linux rounding fixture needs anonymous mapped memory.

```bash
(
  cd bench/q36_conformance
  export OUT="$O/conformance"
  make -sf tile.mk preflight "$OUT"/{capture,bridge,pulse,factor,state,rounding,focus,batch-gate,rounding-check} check-tile
  "$OUT/rounding-check"
  rc=0
  "$OUT/rounding-check" nan || rc=$?
  test "$rc" = 143
  rc=0
  "$OUT/rounding-check" bf overflow || rc=$?
  test "$rc" = 144
  make -sf check.mk check
  make -sf guard.mk check
  make -sf proof.mk check EVROOT="$EVROOT" STORE="$(command -v evidentia_store)" KERNEL="$(command -v evidentia_kernel_v2)"
)
(cd "$O" && sha256sum -c "$E/host.sha256")
```

## Native state certificate

The review bundle contains the proof source and the [expected digest of its serialized bytes](state.omev2.sha256). Rebuild the certificate locally, check its SHA-256 and pass those same bytes to the independent kernel.

The [source](state.evp) extends the immutable [address certificate](../q36-fp8-tile-20261217/addresses.omev2). The parent has 43 declarations and the child has 59. The kernel checks both roots without axioms. A stale tap, a changed earlier row and a missing append must each fail type checking even without the reference root. Truncation and a wrong root must fail separately.

The tail models one channel of [qPreConvLoop](../../../om/gpu/q36/emit_prefill.om). After the output computation, registers 28, 29 and 30 receive the previous 29 and 30 and the new sample in 36. Three updates replace all three taps. The append models a component of [qKvAppend](../../../om/gpu/q36/emit_fast.om) with the current position and a fixed stride. It preserves every earlier row and writes the new component. Values are opaque natural numbers. Address separation, the instruction encoding, actual execution and floating-point arithmetic are outside these equations.

```bash
F="$O/proof"
mkdir "$F"
cp "$E/state.evp" "$F/state.evp"
G="$PWD"/docs/evidence/q36-fp8-tile-20261217/addresses.omev2
test "$(sha256sum "$(command -v evidentia_kernel_v2)" | cut -d' ' -f1)" = a660e71cdff2f96a90afdcac826ab643e9eb45d270e970b9facb5808020f60dc
test "$(sha256sum "$(command -v evidentia_store)" | cut -d' ' -f1)" = f82d0e926b79bbbd3637d01c61d7e3464dbdd94f1900b74b78cfc57448889049
evidentia_store author "$F"/state.evp "$F"/state.omev2 "$G"
(cd "$F" && sha256sum -c "$E/state.omev2.sha256")
evidentia_kernel_v2 --verify-v2 "$G" --require-root edf49a5cf932ce94908f4ab695e498fa52d83ac1b541965825df54a07777cf45 --no-axioms
evidentia_kernel_v2 --verify-v2 "$F"/state.omev2 --require-root 5f3232d18012d639473414683280d27912953bf3d4a7b973a881a6f340181b3b --no-axioms
sed 's/(t TailTap.mid) (t TailTap.new) x i/(t TailTap.old) (t TailTap.new) x i/' "$F"/state.evp >"$F"/stale.evp
sed 's/(fun j Nat Nat) old (fun j Nat (fun r Nat (prev j)))/(fun j Nat Nat) fresh (fun j Nat (fun r Nat (prev j)))/' "$F"/state.evp >"$F"/prefix.evp
sed 's/(fun j Nat Nat) fresh (fun j Nat (fun r Nat old))/(fun j Nat Nat) old (fun j Nat (fun r Nat old))/' "$F"/state.evp >"$F"/append.evp
for n in stale prefix append;do
if cmp -s "$F"/state.evp "$F"/$n.evp; then exit 1; fi
evidentia_store author "$F"/$n.evp "$F"/$n.omev2 "$G"
rc=0;evidentia_kernel_v2 --verify-v2 "$F"/$n.omev2 --no-axioms >"$F"/$n.log 2>&1 || rc=$?
echo "$n $rc";head -c180 "$F"/$n.log;echo;test "$rc" = 76
done
head -c 512 "$F"/state.omev2 >"$F"/truncated.omev2
rc=0;evidentia_kernel_v2 --verify-v2 "$F"/truncated.omev2 --no-axioms >"$F"/truncated.log 2>&1 || rc=$?
echo "truncated $rc";test "$rc" = 74
rc=0;evidentia_kernel_v2 --verify-v2 "$F"/state.omev2 --require-root edf49a5cf932ce94908f4ab695e498fa52d83ac1b541965825df54a07777cf45 --no-axioms >"$F"/root.log 2>&1 || rc=$?
echo "wrong-root $rc";test "$rc" = 74
```

## Device provenance

A device replay requires separate approval, an exclusive GB10 allocation, the sealed ordered IDs and schedules, and a fresh private output directory for every start. Follow the [forced input protocol](../../../bench/q36_conformance/specs/TRACE.md) and [state and rounding protocol](../../../bench/q36_conformance/specs/TILE.md). Keep the four original byte streams separate. Check the full kernel history through a post-shutdown drain and preserve failed attempts. The public material includes digests only for private model and trace data.

| Source revision | Use | UTC window IDs on 2026-12-17 |
| --- | --- | --- |
| `812b10ccfadb4dce5c2ac18e2a4aaeaff9ca85d4` | Server and four frozen inputs | 213215Z-1e5775 |
| Same, with the state hook also built on `18a0a2cc7499af67daba36e015ba1025d0f6faf5` | Paired state streams | 214348Z-b9a457 |
| `812b10ccfadb4dce5c2ac18e2a4aaeaff9ca85d4` | Sequential last input, 128 settings | 214850Z-4f0661, 215148Z-706636, 215636Z-c79498 |
| `7c46c658d56bf2412fe68c55abb42f0f4b7006fa` | Layer and key-row interventions | 220131Z-e16f5a, 220414Z-bb9e40, 221118Z-0bbf77 |
| `269a5d3be3d4e163438df677ec8005f2676f9504` | Batched router interventions | 221542Z-9c6ce1, 221650Z-2a2d65, 221852Z-ec7130 |
| `a9d02d1977b0cf95e7867698cdd8c8c027e3de5e` | Independent checkpoint reader for the saved scores | Host only |

The last three device experiments used one start followed by two pairs of starts. Require equality across all five for each experiment and validate the entire low block before using it to read the layer interventions. The [receipt](README.md) binds the separate setup and restoration records and the private manifest covering all 32 device processes. A host rebuild alone cannot renew those observations.
