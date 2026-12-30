<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Version ranges for packages

A project can say which versions of a package it accepts, instead of naming one exact version. `omega-ranges`
picks one version of every package it needs, and writes those exact versions where the package tool (`ompkg`)
already reads them. `ompkg` itself is unchanged and still sees only exact versions.

Put an `omega.want` beside `omega.pkg`, one package a line:

    # what this project needs
    graph   ^3
    shared  >=1.1 <3

Then:

    omega-toolchain resolve .     # writes `deps shared@1.4.2,graph@3.1.0` into omega.pkg
    omega-toolchain build .       # does the same first when there is an omega.want, then builds

`omega.pkg` then holds the exact versions, so keep it with the project: the same file gives the same build.

## Ranges

| Range | Accepts |
|---|---|
| `1.2.3` or `=1.2.3` | that version only |
| `1.2`, `1.2.x`, `1.2.*` | any 1.2 version |
| `*` | any version |
| `^1.2.3` | from 1.2.3 up to, not including, 2.0.0. For `^0.2.3` the limit is 0.3.0, for `^0.0.3` it is 0.0.4 |
| `~1.2.3` | from 1.2.3 up to, not including, 1.3.0 |
| `>=1.1 <3` | all of the conditions |
| `^1 \|\| ^3` | either side |

Versions follow Semantic Versioning 2.0.0: three numbers and an optional prerelease such as `2.0.0-rc.1`. A
prerelease is only picked when a condition names a prerelease of the same three numbers. Packages can use the same
ranges in their own `deps` line.

## What the solver promises

- One version of each package, since an Omega program holds a package once.
- If any choice of versions works, it finds one. If none does, it says so and lists the needs that clash.
- For the first package you list, you get the newest version that can work at all. Others come newest first too.
- Every answer is checked again by separate code before it is written. When nothing fits, `omega.pkg` is left alone.
- The packages are listed in build order, each after the ones it needs. A circle of needs is refused.
- `ompkg` reads at most 255 characters of needs, 63 of a name and 31 of a version, and cuts the rest without a
  word. `resolve` refuses to write more than that, which is about 15 packages.
- After two million search steps it stops and says that the answer is not known. It holds up to 2,048 packages and
  16,384 versions. A made-up set of 1,000 packages and 16,000 versions took 0.2 seconds.

## Files

| File | What it is |
|---|---|
| `tools/omega/ranges_lib.om` | versions, ranges, the search and the separate check |
| `tools/omega/ranges.om` | the command: `solve`, `check PINS`, `resolve DIR MODULES [INTO]` |
| `tools/omega/ranges-test.om`, `ranges.cases`, `ranges-gate.sh` | the tests: `sh tools/omega/ranges-gate.sh [OMC]` |

`resolve` looks for modules at `MODULES/NAME/omega.pkg` and `MODULES/NAME/VERSION/omega.pkg`, and copies the picked
ones into `INTO/NAME`, with their own needs pinned.

## Checked, and not

| Check (2026-12-30, x86-64 Linux) | Result |
|---|---|
| 100,000 version and range pairs against npm's semver 7 (2,000 of them are kept in the test) | PASS |
| 900,000 small problems, each also solved by trying every choice | PASS |
| Four deliberate mistakes in the solver or its table | all caught |
| The Arm build, under QEMU | same files as the x86-64 build |
| `build` with the real `ompkg` (omegese.com commit e91442b, Arm Linux on a DGX Spark, 2026-12-30): two sets of ranges build and run with the versions they should, and a clash stops the build. Set `OMPKG` to its program to repeat this | PASS |

Ranges against the online package list also need `ompkg`: `solve` takes that list as plain text, and `ompkg` has to
supply it. The review of uploaded packages is a job for a person and cannot be built.
