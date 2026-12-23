# A measured example of pollination

Studio pairs the OM-2 Rewrite droid with the Repair strand. We measured how
well the pair predicted tokens from the Studio launcher's own source code.
The mix had slightly lower prediction loss on these four windows. A repair
benchmark would be needed to say whether the mix fixes more bugs.

## Replay

Use the [workstation commands](FORGE.md#how-a-hive-pollinates-a-strand) in a
fresh directory. The test input is an unchanged copy of `om/macos/forge_app.om`
saved as `holdout.txt`. The two public packs come from the Studio catalog.
The base checkpoint and matching BPE table are separate local inputs. Their
fingerprints let a holder check whether they have the same files. The table
for the 4,096-token vocabulary encoded 6,257 input bytes into 2,820 tokens.
Decoding reproduced the source byte for byte.

| Run | Repair weight | Rewrite weight | Reported loss in micro-nats |
| --- | --- | --- | --- |
| Repair alone | 1000 | 0 | 4087120 |
| Mix | 700 | 300 | 4082580 |

Raw output in that order follows. A second run in reverse order reproduced
both lines exactly. A smaller value in the third field means lower loss.
Neither run trained, edited or promoted either strand.

```text
SPCLIP_EVAL 4 4087120 2598099 2 0 1000
SPCLIP_EVAL 4 4082580 2595214 2 0 1000
```

## Inputs and controls

The test used the CPU path on Linux AArch64. Helix source
`6a214cffd24ca2bfc99b8755773b828e237f11d2` was built with
`TARGET=aarch64 sh scripts/build.sh`. These are the SHA-256 values of the
compiler, executable, inputs, token stream and recipe. Recipe filenames and
strand order matter.

```text
6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173  omc
3bbd80e7f101ebcd77bc397aafa52acfad163cd365df96a601037dc61d571a85  ollm
68f5a495cdab01a294ff3aa22f622919e75fba3d98ead9504808e47bb49386d4  BASE.ck
889fe7f7a44c737ef2b475ac08abb9a7e735c3534d48eb54ef8a7f712c85e7a5  merges.bin
0e3e1264d0b0c6c89e3f0d94a78d39de4b5cc66cea80c6afd0219bb1449db70c  S4_repair.sp
737f47d0bd5074791173b2ed881ad636614080ad198c3e12c68c7ab937801839  S3_rewrite.sp
63b87419bbe755e68303c20e97e529e9da2f945e2d4286d017cef9ca7ae2f1d3  holdout.txt
e0af5b73faeeba8c31c535ff6365929061361c5b132f9be4736916e3a8eec211  holdout.tok
03aca4c441ee4854dc594d87d9b4fdee08b2384320554fe9f40c37b98876084b  candidate.spclip
```

An incompatible checkpoint failed recipe creation with exit 62. Using
`holdout.txt 4 -` in place of the token stream and merge table failed with
exit 70. Reintroducing the faulty command in a test copy made both Studio
self-tests fail with exit 75. Final input hashes matched the initial hashes.
The second hive uses a different base and was outside this measurement.
