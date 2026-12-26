<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Go bootstrap tools for Omega

The first target is the official Go 1.27.5 Linux amd64 toolchain. The lock is a
standalone seeded Omega program. It reads its inputs as data. The Go binaries
belong in a separate comparison directory and never need to enter the build path.

## Inputs

Use an empty archive directory. Download the following exact files from
[Go downloads](https://go.dev/dl/) or its [archive index](https://go.dev/dl/?mode=json&include=all).
The [Go bootstrap instructions](https://go.dev/doc/install/source#go14) link
the older C source distribution. Preserve the Go license and notices when
extracting or redistributing upstream code.

| Stage | Archive |
| --- | --- |
| Bootstrap | [go1.4-bootstrap-20171003.tar.gz](https://dl.google.com/go/go1.4-bootstrap-20171003.tar.gz) |
| Intermediate | go1.17.13.src.tar.gz |
| Intermediate | go1.20.14.src.tar.gz |
| Intermediate | go1.22.12.src.tar.gz |
| Intermediate | go1.24.13.src.tar.gz |
| Target source | go1.27.5.src.tar.gz |
| Independent reference | go1.27.5.linux-amd64.tar.gz |

The bootstrap archive contains a VERSION file that says
`go1.4-bootstrap-20170531`. Use the archive digest to select the input.
The bootstrap digest in [lock.om](lock.om) pins the bytes obtained from the
Go project. The modern archive digests come from its release index.
Keep all extracted trees separate. Source archives include the compiler,
standard library, runtime, generated files and build tools for that step.

## Build and verify

From the repository root on Linux ARM64 or Linux x86-64, set `OMC` to the
pinned host compiler (`seed/out/omc` or `seed/out/omc-x86_64`). Set `D` to a
fresh working directory and `A` to the archive directory. Set `TARGET` to
`a64linux` on ARM64 or `x86linux` on x86-64. Build with the
same composer as the unified Omega compiler.

```sh
"$OMC" --target "$TARGET" < seed/omc/uni/omc_compose.om > "$D/compose"
chmod +x "$D/compose"
"$D/compose" --manifest tools/goboot/lock.units > "$D/lock.om"
"$OMC" --target "$TARGET" < "$D/lock.om" > "$D/lock"
chmod +x "$D/lock"
"$D/lock" sources "$A"
"$D/lock" distribution "$A"
```

Check each exit status. After verifying the distribution archive, extract it
under `$D/official`. Set `C` to the GOROOT produced by the independent build.

```sh
"$D/lock" compiler "$D/official/go"
"$D/lock" compare "$D/official/go" "$C"
```

The first command checks the extracted Go driver, compiler, assembler and linker
against their individual SHA-256 digests. The second also compares each whole
file byte for byte. Exit 1 indicates a missing file, read error, digest mismatch
or byte difference. Exit 2 indicates invalid usage.

For a negative control, compare a disposable copy with one byte appended to
`pkg/tool/linux_amd64/compile`. Both `compiler` on the copy and `compare`
against the reference must return 1. A missing source archive must also return 1.

A successful comparison establishes file content only. To claim a build from
the Omega seed, retain independent execution logs for each stage, including the
input digests, tool identities, clean output directories, exact commands,
environment, target, start and end times, exit statuses, controls and outputs.
Keep any build started by the host C or Go toolchain labeled as a reference.
