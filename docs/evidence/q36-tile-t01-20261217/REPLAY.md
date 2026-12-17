# Replaying the host checks

Use a clean checkout of `22f68c6c15217623b40cdf98fb4195a85a3774aa` for the code. Point `E` to this evidence directory in the documentation commit, `O` to a fresh absolute scratch directory, and `OMC` to the Linux AArch64 seeded compiler. These Bash commands perform host assembly and checking only. Corrected probe hardware verdict=NOT_RUN.

```bash
export OMC
sh om/gpu/q36/build.sh "$O/stock"
"$O/stock/q36-tile-manifest" > "$O/new.tsv"
cmp "$E/candidate.tsv" "$O/new.tsv"
cat si/directives/om2.om $(cat gpu/tile/compiler.units) seed/ng/verify/egp3_checker.om gpu/tile/gate.om | "$OMC" > "$O/gate"
cat si/directives/om2.om $(cat gpu/tile/compiler.units) gpu/tile/tilec.om | "$OMC" > "$O/tilec"
chmod +x "$O/gate" "$O/tilec"
"$O/gate"
"$O/tilec" selftest
```

The unified gate reported all three locks, 5/5 SM121 and 7/7 SM90. The CLI reported 23/23 controls. The gate mutates the high half of a pending store in a real Tile recipe and requires rejection before either public length is set. Synthetic controls exercise a skipped wait, a backedge, wrong barriers, shared address reuse, wide destinations, malformed branches, unsupported calls and a partial instruction. The [existing control assembly](../q36-fp8-tile-20261217/REPLAY.md) also rebuilt the new server exactly. Its offline controls emitted three expected mismatch diagnostics before success.

Build the manifest in isolation. For the parent and historical controls, substitute the two named emitter sources from the specified revision. Both old images must exit 72. Running the candidate coordinator over those same source substitutions in disposable exports also returned 72 before producing a server.

```bash
for rev in 9883af43a 2eff4db66 22f68c6c1
do
  {
    cat si/directives/om2.om gpu/tile/{sha256_dyn,sm121_addresses}.om om/encoder/bw_enc_sm121.om
    git show "$rev:om/gpu/q36/emit_fast.om"
    cat om/gpu/q36/emit_prefill.om
    git show "$rev:om/gpu/q36/head/emit_head.om"
    cat gpu/tile/q36_manifest.om
    sed -n '/^fn qdEmitAll to void$/,/^note Auto-generated/p' om/gpu/q36/decode/decode_run.om
    sed -n '/^fn qdPreEmitKernels to void$/,/^fn qdEmitCopyU32 /p' om/gpu/q36/decode/prefill_host.om | sed '$d'
  } > "$O/$rev.om"
  "$OMC" < "$O/$rev.om" > "$O/$rev"
  chmod +x "$O/$rev"
  rc=0
  "$O/$rev" > "$O/$rev.tsv" || rc=$?
  echo "$rev $rc"
done
cmp "$O/9883af43a.tsv" "$E/historical.tsv"
cmp "$O/2eff4db66.tsv" "$E/parent.tsv"
cmp "$O/22f68c6c1.tsv" "$E/candidate.tsv"
for rev in 2eff4db66 22f68c6c1
do
  { sed '/^fn main to int$/,/^end$/d' "$O/$rev.om"; cat "$E/raw.om"; } | "$OMC" > "$O/$rev-dump"
  chmod +x "$O/$rev-dump"
  "$O/$rev-dump" > "$O/$rev.raw"
done
cmp -l "$O/2eff4db66.raw" "$O/22f68c6c1.raw" > "$O/changes" || test "$?" = 1
diff -w "$E/changes.octal" "$O/changes"
```

The last comparison uses 1-based byte offsets and octal byte values. For Mac replay, prepend `target a64macos` on its own line before `om2`, compile with the Mac compiler, make the output executable, sign with `codesign -f -s -` and verify the signature. Both hosts produced identical TSV and raw images.

## Isolated router probe

```bash
{
cat si/directives/om2.om gpu/tile/{sha256_dyn,sm121_addresses}.om gpu/nvidia/native/nvrm/context.om gpu/nvidia/native/blackwell/{vector,launch,batch}.om om/encoder/bw_enc_sm121.om om/gpu/q36/emit_fast.om
sed -n '1,/^fn q36Write /{ /^fn q36Write /!p; }; /^fn qArg /,/^fn qWriteLut /{ /^fn qWriteLut /!p; }' om/gpu/q36/native_run.om
sed -n '/^fn qdExp64 /,/^fn qdSinCos64 /p' om/gpu/q36/decode/decode_run.om | sed '$d'
cat gpu/tile/q36_router_ab.om
} > "$O/router.om"
"$OMC" < "$O/router.om" > "$O/router"
chmod +x "$O/router"
"$O/router"
rc=0
"$O/router" --nope || rc=$?
test "$rc" = 64
```

No arguments run the hash, verifier and comparator checks. The device mode requires separate authorization, a healthy stock driver and a new FIFO lease. Never use the earlier probe for a device run. The [original observation](README.md#router-investigation) remains attached to its earlier binary.

## Finite proof

The [Evidentia source](router.evp) uses the induction library from Omega Evidentia `61ed15d6327b2b7d549f6ea6c8b55175175ea467`. Its SHA-256 is `ab7d685d5b12ed88f57867b5562a8da31d7a8074da117dd634a582273a5a7009`. Rebuild the OMEV02 bytes and check them independently.

```bash
evidentia_store author "$EVIDENTIA/specs/native/induction.evp" "$O/types"
evidentia_store author "$E/router.evp" "$O/router.omev2" "$O/types"
evidentia_kernel_v2 --verify-v2 "$O/router.omev2" --require-root ab7cbf392b33c6c435f7cbc497e899fe2e09568078c2a946e566e22e2f7507b2 --no-axioms
```

The kernel admitted 25 declarations with axiom mask 0. Changing the final theorem’s wait from on to off produced rejection 76 without a root check. The previous [allocation certificate](../q36-fp8-tile-20261217/addresses.omev2) also replayed with its pinned root and no axioms. The new statement proves the two-half overlap rule given the assumption that waiting on barrier 1 retires its associated store read. The observed store at PC 170 has word 3 `0x0003e800`, and PC 171 changes from `0x000fcc00` to `0x002fcc00`. The proof does not establish decoding, compilation, hardware timing or model accuracy.

## SHA-256 identities

The Linux pin is Omega `f5a2f96e8`. The managed Spark MCP matched the pin, including the eight-slot positive and nine-slot refusal. The older desktop MCP advertised a different compiler and was excluded. For the unified gate the MCP source omitted note-only lines to fit the request limit. The complete source compiled directly to the same binary. The full server used the native builder.

```text
df7fc6588cb997b19993179271e9563af0fbc75ca4e87d600138fd0c57a0e26b  omc-linux
31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72  omc-mac
920b3f328df924b9ab3a116d2d19de45f94b698bac19575429c5ad43409ac35d  gpucoord
ca639924cac59fc1de4fceefdb1273aff7fadea448fabb6756257dd19bf794f9  q36-serve
70295624e3bf72b738e943a1b2cf17d0ffbea005b75cce817be36a59bba6fbab  controls
48bc8265c72b928c6f0fcfa1f0558b926bc72b66c561cb73bcf6ed5de53cda6b  q36-tile-manifest
2c8696741da31f2764d1ec2c072cbaec43ad6d25bf31725086eb4512b5f3b109  gate
1855504c22c81e78ada1e1e098568d0d8de6d8f8c9477351c11a39ebac0cdba9  tilec
abe484abf975f0d8e859132bae323a77224ae69d6bc2e797d0ce65a3e4ce12da  parent.raw
73da0966dd1bf58e47307a8bfa373320521ff5f878f08501a526fc017fb8f4a8  candidate.raw
eeb05e5d18bf14daed144a6ab989115af89e72a2c81f260f089070267ec54d7a  earlier-router
317dc67304574ddf7c16ae40c78fc9c86279b4b6f259eaad10d02f656b830a9c  original-private-receipt
29cda6a7e36bbc7e3db32ec1e4cd08e601abcc56e7f1d943c6abe332df9b8529  revised-router-host-only
7116637600b01018aa408f8173043f7c81c4499fddca6e3a5ede07f27e89ad72  evidentia_store
c67e9f1498eeacaec47315fc9113022805a9ac28a2b9bdfdbd10fb4446554bdc  evidentia_kernel_v2
32a8f66a466364534ccb7613c4dda3a926fb2bd09c54a08749fb2a024a933a61  router.omev2
```
