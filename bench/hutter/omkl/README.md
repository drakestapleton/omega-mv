<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# OMK-L

Write a message as calls to rules. The receiver can run the calls exactly, including whitespace and spelling. It can also return just one kind of record, change the order of its fields or apply a new presentation rule. OMK-L is a local experiment in Pure Seeded OM-2. The name and formats are provisional.

## First message

```text
def category 1 "[[Category:" $1 "]]\n"
say category "Art"
say category "United States"
```

This program uses a single rule with one slot. The names are for the writer. The two strings are part of the message. It compiles to 55 bytes, including 16 bytes of framing and 19 bytes of rule. The two lines it prints take 44 bytes. The framing costs more than it saves at this size.

On AArch64 Linux, from this directory, use a tested seeded compiler. Both compiler hashes are checked by [check.sh](check.sh).

```bash
set -euo pipefail
omc=${OMC:-"$HOME/.local/bin/omc"}
timeout 20 "$omc" <omkl.om >omkl
timeout 20 "$omc" <small.om >small
chmod +x omkl small
./omkl build <direct.omkl >message
./small run <message
./small stats <message
```

`small run` can execute a flat program directly with zero history and no dynamic allocation. For longer traffic, `small send 64` encodes repeated instruction bytes as backward copies. The receiver needs the frame, fixed scratch space and a 64 KiB history. No topics, learned word list or pair graph are installed. Each message starts fresh.

## Ask for new output

The [request](project.omkl) describes two forms. The first matches the shape of a stored page record. The second arranges the same fields in a format the archive did not have when it was created.

```text
def page 2 "  <page>\n    <title>" $1 "</title>\n    <id>" $2 "</id>\n"
def listing 2 $1 " (#" $2 ")\n"
```

Here the archive is an ordinary file, and the request is a file containing just the two compiled rules. The commands simulate the two sides on one machine.

```bash
./omkl teach <project.omkl >request
./omkl respond request <m10.omkl2 | ./small send >reply
./small run <reply >pages
head -3 pages
```

```text
AaA (#1)
AlgeriA (#5)
AmericanSamoa (#6)
```

This client needs the exact source form, including its literal boundaries, slot order and arity. It needs no global IDs or shared vocabulary. The archive reads the directory, definitions and page fields. The reply carries one new rule and the actual values. A missing or ambiguous source form fails. The binary request can only select and reformat one kind of top-level call. It cannot run arbitrary Omega code.

## Build the archive

```bash
m10="$HOME/datasets/hutter/m10"
./omkl teach <wiki.omkl >basis
cat basis "$m10" | ./omkl record >program
timeout 110 ./omkl pack <program >m10.omkl2
./omkl sections <m10.omkl2
timeout 110 ./omkl unpack <m10.omkl2 | cmp - program
./omkl run <program | cmp - "$m10"
```

The grammar recognizes particular byte patterns. It does not implement a complete XML or MediaWiki parser. The unmatched bytes are preserved. For example, `count '[[Category:'` reports 2,663 occurrences, while `calls 257` reports 2,659 top-level category calls. Four occur inside comments.

## Remove a large vocabulary

```bash
./omkl learn 16384 <"$m10" >learned
./omkl basis <learned >motifs
cat motifs spoken.omkl | ./omkl speak >packet
cat motifs packet | ./omkl join >spoken
./omkl local <spoken | ./small run
./omkl local <learned | ./small send 256 >standalone
./small run <standalone | cmp - "$m10"
```

`spoken.omkl` uses the exact symbol numbers learned from this particular m10. The nine instruction bytes require a 74,303-byte basis and a 16-byte packet header. `local` resolves content references, keeps only flat slot rules and writes ordinary values into the program. `prune` retains all definitions transitively reachable from calls. The sender can rebuild the same zero-definition archive directly with `./small pack 256 <"$m10"`. This shortcut needs a seekable file positioned at byte zero.

## Shared grammar option

When both parties already use the same basis, this version can forward the stored range-coded field payload directly. The receiving side uses `omkl` and its own copy of the basis.

```bash
{ cat wiki.omkl; echo 'ask page indexRow'; } | ./omkl send >query
./omkl answer query <m10.omkl2 >response
cat basis response | ./omkl join | ./omkl run >index.tsv
```

## Reproduce the tests

```bash
timeout 60 bash check.sh
timeout 115 bash check.sh m10 "$m10"
timeout 115 bash check.sh windows "$m10"
# Optional original Helix .omk files and their five damaged controls
timeout 45 bash check.sh legacy "$HOME/work/omk-seed-helix/omk"
```

Use [the language and wire reference](WIRE.md) for the other commands and resource limits. Check a pipeline's exit status before accepting output. The streaming receiver can emit data before discovering a bad checksum. For unknown data, write to a separate temporary file and use it only on success. The checksums detect accidental corruption. They provide no authentication.

## Read rewritten programs in the original vocabulary (`omview`)

When a learned suffix vocabulary hides top-level base calls from direct `omkl` queries (for example, `omkl calls 256` saw only `9` of `3,121` page records on the frozen `sealed.5.ml` Wikipedia program), `omview` projects the learned suffix back into the caller basis before executing `restore`, `calls`, `only`, `field`, or `rewrite`. `build-view.sh` compiles `view.om` together with the unchanged `omcheck.om` parser and finite definition flattener, checking both the parser SHA-256 and the pinned `omc` SHA-256.

```bash
OUT_DIR=. bash build-view.sh
timeout 180 bash verify-view.sh /tmp/omview-check "$wiki_dir" "$experiment_dir"
timeout 180 bash verify-meta.sh /tmp/ommeta-check "$m10"
timeout 120 bash recount.sh "$experiment_dir"
timeout 180 bash check-context.sh /tmp/omctx-check "$m10"
```

Verified on AArch64 Linux with `seed/out/omc` (`1ab34108e7a96436cabbf530e3201349681534dafbeb2e8c68937d44e1221782`):

* `verify-view.sh`: `PASS queries=387 controls=10 exact projection and reconstruction` (`omview.scan` `CLEAN`), recovering all `1,326` listings on `verify-meta-1` (`11,523`-byte reply) and all `3,121` page calls on `experiment/sealed.5.ml` (vs `9` with `omkl`). Fixed the `sed` escaping in the `wide` fixture generator to match `"v24" ` portably.
* `verify-meta.sh`: `PASS` on transform, proposal, inversion, rename, chunking, fit, pricing, packet, `controls=10`, and `m10` reversal (`1,326` calls recovered; all `6` inspector scans `CLEAN`).
* `recount.sh`: `PASS integrity, gains, independent audit, exact decoding, budgets, controls and indexed regression` on the frozen `experiment` directory.
* `check-context.sh`: `PASS` on empty/binary/mixed fixtures, `5` damaged records, exact `1,928,569`-byte `m10` archive (`24f86b095e7d7ccfc861b01654fd1c736211fc73e88a40f94ce1980570ae1d2d`), and inverse `cmp` roundtrip (`context.scan` `CLEAN`).
* Mutation checks on `view.om`: `3/3` killed (`changed-basis` `exit 32 -> 0`, `hidden-root` `exit 27 -> 0`, and `vHits` `+1 -> +2`).
