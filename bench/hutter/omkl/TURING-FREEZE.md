<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# OMK-M trial 1 before test

Profile `2374df3e4c6b515eea823124329b432ff698b8e2`. At freeze the sealed measurement was NOT_RUN. The only access to that slice by this trial was its SHA-256 commitment. The local selection directory contains the two model files, the comparisons and the complete executable and input hashes. The freeze manifest includes source paths specific to the build machine. Individual tool and model hashes below identify the replayable content.

Both selectors chose ID 5 out of six candidates. Both models are `9d44a787c2d3b732a1415e7adb592cbf299c795acb07868c7cb9561d85722e0d`. Score that file once and share its result. The local `freeze.manifest` is `ca8454819e554b5fcc3dffef6b6b2daa9662671b3ca5b8f0e3518373f29d5586`.

| Arm | Five pair queries in order | Order comparisons | Top votes | Orders left |
|---|---|---:|---:|---:|
| Active | 01, 23, 02, 45, 15 | 22,545 | 15 | 26 |
| Random | 45, 01, 05, 25, 35 | 3,036 | 60 | 84 |

ID 5 uses S1 and a limit of 12. It kept nine rules and rejected the tenth. In order, replace disjoint calls to the following shapes. Each slot is a complete argument tree. All base operations and slots stay in order. The last 510 model bytes are 255 little-endian Q16 probabilities of branch one for prefixes 1 through 255. The independent histogram check passed for all 75,860,408 fitted binary decisions. The 16-byte model header, 50-byte policy, 650-byte grammar and 510-byte prediction table cost 1,226 bytes, or 9,808 bits.

```text
def m277 4 @270 @256 $1 $2 @275 $3 $4
def m278 7 @265 $1 @277 $2 $3 $4 $5 @260 $6 $7
def m279 1 @268 @262 $1 @269
def m280 1 @271 @265 $1 @271
def m281 1 @262 $1 @269
def m282 7 @263 $1 @277 $2 $3 $4 $5 @260 $6 $7
def m283 2 @267 $1 @266 $2
def m284 1 @265 $1 @272
def m285 6 @265 $1 @277 $2 $3 $4 $5 @261 $6
```

On discovery the selected fit used 6,667,113 probes and 189,707,824 checked bytes. The resulting program used 908,486 VM dispatches and 1,214,425 expression nodes. On the null input it lost 4,034,085.921734 ideal Turings to the uniform code. All composed sources passed strict Omega Inspector. The standalone scorer passed 8/8.

On the separate 2,000,000-byte selection input, using `omkt strict` between the two 12-round policies chose S1. Total stored bytes went from 1,239,853 to 1,239,804. The ideal gain was 388.700510 bits. VM dispatches fell from 162,724 to 160,994, with 215,968 expression nodes in each run. Feeding the chosen policy back into the proposer returned S1 unchanged.

## Frozen binaries

```text
0963ef56a7accc50e2f172ed25879d9e18b43139edc28a7442358f56a81569b0  omkl
8d32bde15045a24c172899973c47e6a3be49439443650827e20b8764b335edf1  omkm
8af9a63bcd898031257d1f086a039c9b628d36711dc58b13dd43e6d987f2897e  omkt
60576bf0d0bf54703101e35b6bbdbccb2b298d7a5976df6453ea90ea966d1f43  omselect
83547c3ebfac0f6269a3592cfd65802286d8a2774102492076bf4ba182687dbc  omcheck
4b0c2135c396338221d827760a1a208bf4c7f073e63dd672185d701877c6077a  turing_score
```
