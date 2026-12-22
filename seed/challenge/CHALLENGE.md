# The seed-chain bootstrap challenge

Rebuild the Omega compiler `omc` from 408 hand-written bytes on your own AArch64 Linux machine, and check
that every rung of the chain comes out byte for byte the same as the published values.

```
seed0.hex --load0.sh (POSIX printf)--> seed0 (408 B) --> hex1 (776 B) --> asm2 (2,464 B)
          --> om4 (14,224 B) --> omc stage1 --> omc stage2 --> omc stage3 (625,676 B)
```

No C compiler, assembler or linker writes a byte of this chain. The one outside step is `load0.sh`, a
POSIX shell script whose `printf` turns the hex words of `seed0.hex` into the first 408 bytes. Each later
rung is a program written by the rung before it.

## Run it

Needs AArch64 Linux (Raspberry Pi 4/5, Ampere, Graviton, arm64 Linux VM, DGX Spark) or x86-64 Linux / WSL 2, with `git`, `sh`, `awk`, `sed`, `tar`, and coreutils. No root, no network after the clone, no compiler.

Get a copy of the project from its page, <https://interplane.io/drakestapleton/omega-mv> (the page shows how), then:

```sh
cd omega-mv
sh seed/challenge/run.sh
```

Without `--expect`, `run.sh` selects `seed/challenge/expected.txt` on `Linux/aarch64` and `seed/challenge/expected-x86_64.txt` on `Linux/x86_64`. With `--expect FILE`, it checks the table's `arch` line (default `aarch64`) against `uname -s`/`uname -m` and prints `CHALLENGE NOT_RUN` (exit 3) on mismatch. It never emulates.

It prints one line per input file and per rung, and ends with `CHALLENGE PASS` (exit 0) or `CHALLENGE FAIL` (exit 1). The full log, with every hash, is `build/seed/challenge/challenge.log`.

The script builds in `build/seed/challenge/` from `git archive <pin>`: it never runs `seed/omega-from-seed.sh` and never rewrites a tracked file.

Use a full clone. In a `git clone --depth 1` the pinned commit is missing, and the script stops with `CHALLENGE NOT_RUN: pin … is not in this clone` (exit 3). Running `git fetch --depth 1 origin <pin>` (the `pin` line of the table) first makes a shallow clone work.

## The published values

The challenge is versioned. Each version is a table naming a pin and the sha256 and size of each input and each rung. Every value was read from the file committed at the pin (`git show <pin>:<path> | sha256sum`) before anything was rebuilt, so a table does not come from the build it checks. A new version adds a table; an old one is never rewritten, so a result reproduced against it stays checkable.

| Version | Table | Arch | Pin | Why |
|---|---|---|---|---|
| v2 (AArch64 default) | `seed/challenge/expected.txt` | `aarch64` | `c945f974674cd5ba0276759d161888bc6735fd56` | om4's function table grows from 512 to 4096 entries (omega#1013) |
| v1 | `seed/challenge/expected-v1.txt` | `aarch64` | `369dbc96daa1684db2d7c2c7085bbf16b3fd77ee` | first published table |
| x86-64 v1 (x86-64 default) | `seed/challenge/expected-x86_64.txt` | `x86_64` | `fdec00b34d770c99a54a8385e59d6b0561130b03` | native x86-64 Linux ladder (`seed0_x86_64` through `omc_uni`) |

`sh seed/challenge/run.sh` checks `expected.txt` on AArch64 or `expected-x86_64.txt` on x86-64; `sh seed/challenge/run.sh --expect seed/challenge/expected-v1.txt` checks v1 on AArch64. Until omega#1013 the v1 table was `expected.txt`.

AArch64 v2:

| Rung | Written by | Bytes | sha256 |
|---|---|---:|---|
| seed0 | `load0.sh` from `seed0.hex` | 408 | `aca00cf3677236809f0f223437398c6bb429e4c65f13d58762bcf96d13799474` |
| hex1 | seed0 from `hex1.hex` | 776 | `920e1756aec399c7c74f5cedd1676abb91b844ea75448e14aa50dcb0bbc7ba5d` |
| asm2 | hex1 from `asm2.hex1` | 2,464 | `6988abe072fac3cdef2240d5ad13a3ecd8fb576fa09112d344b9e7c2315969c4` |
| om4 | asm2 from `table.s2 table3.s2 table4.s2 om4.s` | 14,224 | `bfc1cfd197348c398be19425b21704ad5ea79d28e33c0e1eff676142f47812b7` |
| omc (stages 1, 2 and 3) | om4, then omc itself, from `seed/omc/omc.om` | 625,676 | `3ad9f10f64309e7acf8a725082b28e23a2a4aeb07e98322fb4dc0fcd8fc93194` |

v1 differs in om4 (`d0da40e45f1fcc45d9a39c9c52c9d745b545e076970729e51c12d76ef519efab`, 14,224 B) and omc (`2c82480596bbdc50cda9626866209ef662d5834f278f839ff4ce0250c495029f`, 325,524 B); seed0, hex1 and asm2 are the same.

x86-64 v1 (`seed/x86_64/`):

| Rung | Written by | Bytes | sha256 |
|---|---|---:|---|
| seed0 | `load0.sh` from `seed0_x86_64.hex` | 328 | `8b288c766cdcf5383af109364d7712c5d173fd79925eb7eaa350a9ce4d667d15` |
| hex1 | seed0 from `hex1_x86_64.hex` | 888 | `5afcf55cb4c097ab5c70352d751e65e9613d17199f5718a9fc7cc823136e82e9` |
| asm2 | hex1 from `asm2_x86_64.hex1` | 2,134 | `709b9daf5bd1d8ccc93cbba38b6c009e97862547ee42b38118eb18f653a1edd3` |
| om4 | asm2 from `table_x86_64.s2 om4_x86_64.s` | 15,950 | `45c2542787dea12c6e21a5678c4c8448030ba59cf1ff1154f065d6be7e1d91c3` |
| omc_s1 (stage 1) | om4 from `seed/omc/omc.om` | 1,390,071 | `d01c4350a28d8ae14cfc3b33f89e9c3a3528d97a2d7832c01dd52299c0b11c76` |
| omc (stages 2 and 3) | stage1, then stage2, from `target-x86linux.om seed/omc/omc.om` | 2,361,685 | `d3a63229f3e4c8d28df663004d7c23cdeab068cab6098922f0f763a0bc3c0709` |
| omc_uni | stage3 via `omc_compose.om` + `omc-uni.units` | 5,535,533 | `bba1237726646b8fc24dc585f96c01578eec8f638a109077b0a3bcd197a481b7` |

Besides the hashes, the script checks that seed0 and hex1 rebuild themselves, that `om4.s` `p_filesz` (and on x86-64 `om4_x86_64.s` `p_filesz`/`p_memsz`) already holds the size of the image it describes, that stage3 compiles `seed/rung4/tests/r5b_fwd.om` (with `target-x86linux.om` on x86-64) into a program that exits 7, and on x86-64 that `omc_uni` self-rebuilds identically to `seed/out/omc-x86_64`.

## Pure-Omega log verifier

`si/seed-challenge/challenge.om` requires one `host Linux <release> <machine>` line. The machine field must match the table's architecture exactly (`aarch64` by default or `x86_64`). The verifier ignores architecture names in the kernel release.

After the stage 3 digest and before the `CHALLENGE PASS` footer, the log must contain this exact line once.

```text
PASS stage3 compiles r5b_fwd.om; it runs and exits 7
```

`si/seed-challenge/test.om` runs 22 positive and negative controls covering both architectures.

## Watch it pass, post your result

- Live public GitLab CI (`ubuntu:24.04` x86-64 runner) rebuilds the full seed chain with three negative
  controls (a tampered rung, a wrong published value and a forged log must all fail) plus `result-check`:
  <https://gitlab.com/drakestapleton/omega-seed-challenge/-/pipelines>.
- Mirrored GitHub Actions workflows (`ubuntu-24.04-arm` and `ubuntu-24.04`, same three negative controls
  on each architecture): <https://github.com/drakestapleton/omega-seed-challenge/actions>.
- Post your own run with the "I reproduced it" issue form, or a pull request adding
  `results/<your-run>.log`, at <https://github.com/drakestapleton/omega-seed-challenge> (mirrored at
  <https://gitlab.com/drakestapleton/omega-seed-challenge>). A check compares the hashes in a submitted
  log against the matching published table (`expected.txt`, `expected-x86_64.txt`, or `expected-v1.txt`).

## What a pass shows, and what it does not

- It shows that your machine, starting from 408 bytes that you can read word by word
  (`seed/rung0/seed0.audit`), produced the same compiler binary that is committed in the repository, and
  that the compiler reproduces itself (stage1 = stage2 = stage3).
- A fixed-output match is not general self-hosting, and it is not diverse double compilation: every rung
  is built by the rung before it, so there is only one path. It does not show that `omc` compiles every
  program correctly.
- The pin is fixed. Later commits change `seed/omc/omc.om`, so the omc hash of `main` moves; a new pin
  needs a new table, read from the committed files the same way.
