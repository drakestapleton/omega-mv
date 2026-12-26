<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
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

## Standalone x86-64

From a standalone checkout or an unpacked source package with [CURRENT.tsv](../../si/release/CURRENT.tsv), run the following command on Linux x86-64 or Linux AArch64. AArch64 requires `qemu-x86_64` and an enabled x86-64 binfmt handler. The gate uses POSIX sh, GNU coreutils, awk, sed, grep, cmp and od.

```sh
sh seed/challenge/test-seed-x86.sh --fast
```

The gate decodes the 328-byte x86 seed and checks each bootstrap stage against the release table. It then uses the rebuilt x86 compiler to reproduce the Linux x86-64, Linux AArch64 and macOS ARM64 compiler hashes and sizes. On AArch64 it also runs the rebuilt ARM64 compiler to reproduce the x86 executable. It checks any local binaries and checksum files under `seed/out`. A damaged pin or mismatched binary fails the check.

Omit `--fast` to compare relative and absolute output paths. Use `--only seed0`, `--only challenges`, `--only convergence` or `--only negatives` to run one section. On Linux x86-64, `sh seed/challenge/run.sh` runs only the current tree's bootstrap and keeps the hash log in `build/seed/challenge/challenge.log`. To replay a historical standalone table in a full clone, pass its path to `--expect`.

A standalone pass covers the source package. The monorepo's historical Git pins, SI log verifier and EFI fixtures require the full monorepo. The gate reports these as `NOT_RUN` in the standalone package. A QEMU run reports `EMULATOR_VERIFIED`.

### Preparing a standalone release

In a fresh standalone export on Linux AArch64, run `sh seed/build-hosts.sh --release-pins X.Y.Z` with the new version number. This requires QEMU and binfmt. It creates the versioned x86 table and `si/release/CURRENT.tsv`, then verifies them with a cold x86 rebuild before retaining either file. It refuses to replace existing pins. The packaging tool accepts nonempty inputs smaller than 16 MiB each. Ordinary builds and challenge runs never regenerate the reference values.

## Full monorepo

Needs AArch64 Linux (Raspberry Pi 4/5, Ampere, Graviton, arm64 Linux VM, DGX Spark) or x86-64 Linux / WSL 2, with `git`, `sh`, `awk`, `sed`, `tar`, and coreutils. No root, no network after the clone, no compiler.

Get a copy of the project from its page, <https://interplane.io/drakestapleton/omega-mv> (the page shows how), then:

```sh
cd omega-mv
sh seed/challenge/run.sh
```

Without `--expect`, [the launcher](run.sh) selects the reference for the native host. With `--expect FILE`, it checks the table's `arch` line (default `aarch64`) against `uname -s`/`uname -m` and prints `CHALLENGE NOT_RUN` (exit 3) on mismatch. It never emulates.

It prints one line per input file and per rung, and ends with `CHALLENGE PASS` (exit 0) or `CHALLENGE FAIL` (exit 1). The full log, with every hash, is `build/seed/challenge/challenge.log`.

The script builds in `build/seed/challenge/` from `git archive <pin>`: it never runs `seed/omega-from-seed.sh` and never rewrites a tracked file.

Use a full clone. In a `git clone --depth 1` the pinned commit is missing, and the script stops with `CHALLENGE NOT_RUN: pin … is not in this clone` (exit 3). Running `git fetch --depth 1 origin <pin>` (the `pin` line of the table) first makes a shallow clone work.

## The published values

The monorepo tables pair a Git commit with the SHA-256 and size of each input and rung. The standalone tables use the exported source and the compiler shipped inside the corresponding platform archive. Keep earlier tables unchanged so historical results remain reproducible.

| Version | Table | Arch | Pin | Why |
|---|---|---|---|---|
| Omega 2.0.0 AArch64 (`seed0`, default on ARM64) | [expected-a64-v2.0.0.txt](expected-a64-v2.0.0.txt) | `aarch64` | `0ed6a73bcb7ecb4892989d9dd422b76a7a16733c` | Full 408 B cold-birth through Rung-5 `omc` + Rung-6 `omc_uni` (`b6ae8265fecd...`, `7,285,292` B) |
| Omega 2.0.0 x86-64 (`seed0_x86_64`, monorepo default on x86-64) | [expected-x86_64-v2.0.0.txt](expected-x86_64-v2.0.0.txt) | `x86_64` | `0ed6a73bcb7ecb4892989d9dd422b76a7a16733c` | Full 328 B cold-birth through Rung-5 `omc` + Rung-6 `omc_uni` (`7d543cafbcf8...`, `8,507,035` B) |
| Omega 2.0.0 Clean-Room AArch64 (`seedE0`) | [expected-e0-v2.0.0.txt](expected-e0-v2.0.0.txt) | `aarch64` | `0ed6a73bcb7ecb4892989d9dd422b76a7a16733c` | 608 B Table-DFA W^X clean-room seed + Evidentia `OMEV02` (`axiom_mask=0`) -> `omc_uni` + 3-host cross-emit |
| Omega 2.0.0 Helix Strand B (`seedB0`) | [expected-b0-v2.0.0.txt](expected-b0-v2.0.0.txt) | `aarch64` | `0ed6a73bcb7ecb4892989d9dd422b76a7a16733c` | 396 B W^X Predator seed -> `omB2` -> Direct & Double Helix Twist (`ng_B` -> `A_fast_B`) -> `omc_uni` |
| Omega 2.0.0 Helix Strand C (`seedC0`) | [expected-c0-v2.0.0.txt](expected-c0-v2.0.0.txt) | `aarch64` | `0ed6a73bcb7ecb4892989d9dd422b76a7a16733c` | 404 B W^X Trickster seed -> `omC2` -> Direct & Trickster-NG Twist -> `omc_uni` |
| Omega 2.0.0 Helix Strand D (`seedD0`) | [expected-d0-v2.0.0.txt](expected-d0-v2.0.0.txt) | `aarch64` | `0ed6a73bcb7ecb4892989d9dd422b76a7a16733c` | 404 B W^X Ascetic bytecode-VM seed -> `omD2_vm` -> `omc_uni` |
| Omega 2.0.0 RISC-V RV64 (`seed0_rv64i`, partial ladder) | [expected-rv64-v2.0.0.txt](expected-rv64-v2.0.0.txt) | `riscv64` | `0ed6a73bcb7ecb4892989d9dd422b76a7a16733c` | `PARTIAL_LADDER` Rung 0..2 (`seed0_rv64i` 372 B -> `hex1_rv64` 1,108 B -> `asm2_rv64` 2,824 B; `NO_OM4_RV64`, `NO_OMC_RV64_SELF_HOST`) |
| Historical v2 (AArch64) | `seed/challenge/expected.txt` | `aarch64` | `c945f974674cd5ba0276759d161888bc6735fd56` | om4's function table grows from 512 to 4096 entries (omega#1013) |
| Historical v1 (AArch64) | `seed/challenge/expected-v1.txt` | `aarch64` | `369dbc96daa1684db2d7c2c7085bbf16b3fd77ee` | first published table |
| Historical Guarded calls on Omega 1.6 (x86-64) | [expected-x86_64-guard16.txt](expected-x86_64-guard16.txt) | `x86_64` | See the linked pin | Check dynamic indices after inlining |
| Historical Omega 1.6 submission (x86-64) | [expected-x86_64.txt](expected-x86_64.txt) | `x86_64` | See the linked pin | Original bootstrap before the index repair |

### Honest Seven-Seed Verification Matrix (Omega 2.0.0, Pin `0ed6a73bcb7e`)

| Seed | Root Source & Size | Ladder Scope & Honest Verdict | Standalone Gate |
|---|---|---|---|
| `seed0` (Primary AArch64) | `seed/rung0/seed0.hex` (`408 B`) | `FULL_LADDER_VERIFIED`, `HOST_VERIFIED` (`omc_uni` `b6ae8265fecd...`, `7,285,292` B + 3-host cross-emit) | `sh seed/challenge/test-seed-a64.sh` |
| `seed0_x86_64` (Primary x86-64) | `seed/substrate/m2_multi_isa/seed0_x86_64.hex` (`328 B`) | `FULL_LADDER_VERIFIED`, `EMULATOR_VERIFIED` (`qemu-x86_64` on Spark), `NATIVE_X86_64=NOT_RUN` (wired in GitLab CI `linux-x86_64-seed-verify`, pending native runner receipt; `omc_uni` `7d543cafbcf8...`, `8,507,035` B) | `sh seed/challenge/test-seed-x86.sh` |
| `seedE0` (Clean-Room AArch64) | `seed/substrate/m1_authorship/seedE0.hex` (`608 B` W^X) | `FULL_LADDER_VERIFIED`, `HOST_VERIFIED`, `OMEV02 axiom_mask=0` (`evidentia_root 5d08d81390b1...`, `omc_uni` `b6ae8265fecd...`) | `sh seed/challenge/test-seed-e0.sh` |
| `seedB0` (Helix Strand B Predator) | `seed/helix/rung0/seedB0.b0` (`396 B` W^X) | `FULL_LADDER_VERIFIED`, `HOST_VERIFIED` (Direct + Double Helix Twist `omB2 -> ng_B -> A_fast_B` `866,716` B -> `omc_uni` `b6ae8265fecd...`) | `sh seed/challenge/test-seed-b0.sh` |
| `seedC0` (Helix Strand C Trickster) | `seed/helix/strand3_trickster/seedC0.c0` (`404 B` W^X) | `FULL_LADDER_VERIFIED`, `HOST_VERIFIED` (Direct + Direct Trickster-NG Twist `omC2 -> ng_C -> A_fast_C` -> `omc_uni` `b6ae8265fecd...`) | `sh seed/challenge/test-seed-c0.sh` |
| `seedD0` (Helix Strand D Ascetic) | `seed/helix/strand4_ascetic/seedD0.d0` (`404 B` W^X) | `FULL_LADDER_VERIFIED`, `HOST_VERIFIED` (Bytecode VM `hexD1 -> omD2_vm` -> `omc_uni` `b6ae8265fecd...`) | `sh seed/challenge/test-seed-d0.sh` |
| `seed0_rv64i` (RISC-V RV64) | `seed/substrate/m2_multi_isa/seed0_rv64i.hex` (`372 B`) | `PARTIAL_LADDER`, `RUNG0_VERIFIED`, `RUNG1_VERIFIED`, `RUNG2_VERIFIED`, `EMULATOR_VERIFIED`, `SIMULATOR_VERIFIED`, `RTL_SIM_IVERILOG`, `NO_OM4_RV64`, `NO_OMC_RV64_SELF_HOST` (`seed0_rv64i` -> `hex1_rv64` 1,108 B -> `asm2_rv64` 2,824 B; bounded OSC1IR 32 KiB `--target rv64` only, not a full `omc` ladder) | `sh seed/challenge/test-seed-rv64.sh` |

Use `sh seed/challenge/run.sh --expect seed/challenge/expected-v1.txt` to check v1 on AArch64.

AArch64 v2:

| Rung | Written by | Bytes | sha256 |
|---|---|---:|---|
| seed0 | `load0.sh` from `seed0.hex` | 408 | `aca00cf3677236809f0f223437398c6bb429e4c65f13d58762bcf96d13799474` |
| hex1 | seed0 from `hex1.hex` | 776 | `920e1756aec399c7c74f5cedd1676abb91b844ea75448e14aa50dcb0bbc7ba5d` |
| asm2 | hex1 from `asm2.hex1` | 2,464 | `6988abe072fac3cdef2240d5ad13a3ecd8fb576fa09112d344b9e7c2315969c4` |
| om4 | asm2 from `table.s2 table3.s2 table4.s2 om4.s` | 14,224 | `bfc1cfd197348c398be19425b21704ad5ea79d28e33c0e1eff676142f47812b7` |
| omc (stages 1, 2 and 3) | om4, then omc itself, from `seed/omc/omc.om` | 625,676 | `3ad9f10f64309e7acf8a725082b28e23a2a4aeb07e98322fb4dc0fcd8fc93194` |

v1 differs in om4 (`d0da40e45f1fcc45d9a39c9c52c9d745b545e076970729e51c12d76ef519efab`, 14,224 B) and omc (`2c82480596bbdc50cda9626866209ef662d5834f278f839ff4ce0250c495029f`, 325,524 B); seed0, hex1 and asm2 are the same.

Each x86-64 reference lists its source pin, inputs and reconstructed binaries. The guarded compiler was reconstructed under QEMU on AArch64 Linux. Native x86-64 replay and external acceptance remain open.

Besides the hashes, the script checks that seed0 and hex1 rebuild themselves, that `om4.s` `p_filesz` (and on x86-64 `om4_x86_64.s` `p_filesz`/`p_memsz`) already holds the size of the image it describes, that stage3 compiles `seed/rung4/tests/r5b_fwd.om` (with `target-x86linux.om` on x86-64) into a program that exits 7, and on x86-64 that `omc_uni` self-rebuilds identically to `seed/out/omc-x86_64`.

## Pure-Omega log verifier

`si/seed-challenge/challenge.om` requires one `host Linux <release> <machine>` line. The machine field must match the table's architecture exactly (`aarch64` by default or `x86_64`). The verifier ignores architecture names in the kernel release.

After the stage 3 digest and before the `CHALLENGE PASS` footer, the log must contain this exact line once.

```text
PASS stage3 compiles r5b_fwd.om; it runs and exits 7
```

`si/seed-challenge/test.om` runs 23 positive and negative controls covering both architectures (including optional AArch64 `rung omc_uni`).

## Watch it pass, post your result

- Live public GitLab CI (`ubuntu:24.04` x86-64 runner) rebuilds the full seed chain with three negative
  controls (a tampered rung, a wrong published value and a forged log must all fail) plus `result-check`:
  <https://gitlab.com/drakestapleton/omega-seed-challenge/-/pipelines>.
- Post your own run by opening a GitLab merge request adding `results/<your-run>.log` (checked
  automatically by GitLab CI `result-check` against the matching published table: `expected.txt`,
  `expected-x86_64.txt`, or `expected-v1.txt`) or with the "I reproduced it" issue template at
  <https://gitlab.com/drakestapleton/omega-seed-challenge> (mirrored at
  <https://github.com/drakestapleton/omega-seed-challenge>).

## What a pass shows, and what it does not

- It shows that your machine, starting from 408 bytes that you can read word by word
  (`seed/rung0/seed0.audit`), produced the same compiler binary that is committed in the repository, and
  that the compiler reproduces itself (stage1 = stage2 = stage3).
- A fixed-output match is not general self-hosting, and it is not diverse double compilation: every rung
  is built by the rung before it, so there is only one path. It does not show that `omc` compiles every
  program correctly.
- The pin is fixed. Later commits change `seed/omc/omc.om`, so the omc hash of `main` moves; a new pin
  needs a new table, read from the committed files the same way.
