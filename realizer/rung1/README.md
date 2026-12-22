<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Realizer Rung 1: Grounded Neural `PROPOSE -> ADMIT -> SEAL` Harness

**What this unlocks:** A neural strand only enters Sovereign Intelligence training or promotion after passing four mechanical gates in pure seeded Omega: exact base-checkpoint pinning, zero held-out data leakage, strict `ADMIT` filtering of candidate fixes into positive targets, and cryptographic 1-bit tamper plus monotonic promotion checks.

Zero Python. Zero C. Zero `gcc`. CPU-only. Never touches the GPU, live `:18080`, or `BOARD.md`.

## Build

```sh
sh realizer/rung1/build.sh
```

Set `OMC=/path/to/omc` and `R1_BUILD_DIR=/tmp/r1_build` to build in an isolated directory (for example on DGX Spark).

## Subcommands & Exit Codes

| Subcommand | Purpose | Exit codes |
| :--- | :--- | :--- |
| `r1_pipeline sha256 FILE` | Streaming FIPS 180-4 SHA-256 via `om/sha256/sha256-om2.om` | `0` ok, `67` I/O |
| `r1_pipeline verify-ck CK_PATH EXPECTED_HEX64` | Verify `OLLMCK03` 8-byte magic + streaming SHA-256 pin | `0` ok, `62` mismatch, `67` I/O |
| `r1_pipeline leak-check HELDOUT_SHAS.txt HELDOUT_SPLIT.tsv CANDIDATE_LIST` | Refuse if ANY 64-hex SHA or absolute path overlaps held-out sets | `0` `LEAK_PASS`, `63` `LEAK_FAIL` |
| `r1_pipeline sp2-verify FILE.sp2` | Verify `OLLMSP02` magic, header/payload FNV-1a-64, size, print SHA-256 | `0` ok, `60` bad format, `61` tamper |
| `r1_pipeline tamper-bit IN.sp2 OUT.sp2 BYTE_OFF` | Pure-OM-2 1-bit flip (`xor 1`) for tamper negative controls | `0` ok, `2` bad offset |
| `r1_pipeline promote-gate PARENT.tsv CAND.tsv` | Enforce `cand > parent` AND `regressions == 0` AND matching task IDs | `0` allow, `64` regression, `65` no gain, `66` mismatch |
| `r1_pipeline admit-filter OMC_BIN MANIFEST.tsv` | Bounded best-of-K `omc` + safety-hazard filter; outputs `ADMIT_POS` or `COUNTEREX` | `0` summary emitted |

## Live `omega-helix` CPU Crystallization Command

To crystallize a clean, leakage-audited positive-target `.tok` corpus into an `OLLMSP02` W4 strand (`~5 KB` to `30 KB`) on Spark CPU (using the binary that implements `spcryst`, `spweval`, `spwsamp`, and `bpeenc`):

```sh
OLLM=/home/drakestapleton/.local/opt/omega-helix/bin/ollm
BPE=/home/drakestapleton/work/ollm-loop-20261121/data/omega4096.bin
CK=/home/drakestapleton/work/ollm-apu-phase2-20261124/ckpt/champ_r17_p21_h2315347.ck
"$OLLM" bpeenc "$BPE" 4096 positive_targets.om domain.tok
"$OLLM" spcryst "$CK" domain.tok cand.sp2 8 1000 512 1 4
"$OLLM" spweval "$CK" eval.tok 1 1 cand.sp2
```

*Note:* `~/.local/bin/ollm` on Spark currently points to an older build (`~/work/ollm-helix-rlvr-20261121/bin/ollm`) that lacks `spcryst`/`spweval`/`spwsamp`. Use `~/.local/opt/omega-helix/bin/ollm`.

## License

Apache-2.0 WITH LLVM-exception.
