<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Aienux SI2 admission and execution

The host checker reads one packet from standard input. It checks an
OMRC01 receipt and a separate authorization for an exact executable page.
The Linux runtime repeats both checks before allocating the mapping.
The seeded compiler builds the checker. The local omgc build emits the
Linux AArch64 runtime.

## Run offline

```sh
make -f gpu/tile/omgc.mk OUT_DIR=build/offline check-si2
d=build/offline/si2
"$d/test-check.host" < "$d/packet"
"$d/check.host" < "$d/packet"
```

The first checker accepts the packet. The second must exit 62. The packet
uses the public RFC 8032 section 7.1 test identity. Only the test build
trusts that identity. The production build trusts the [existing public
key](authority.om). There is no runtime key switch or default authorization.
The build checks that the two Linux runtime binaries differ only in
those public key bytes. The old fixture remains a receipt test. Its axiom
mask of 7 excludes execution.

To exercise the runtimes in Linux, supply a local uncompressed AArch64
Linux Image with 4 KiB pages, PL011, procfs and initramfs support.
The make target needs cpio, timeout and qemu-system-aarch64.

```sh
make -f gpu/tile/omgc.mk OUT_DIR=build/offline \
  ARM64_KERNEL=/absolute/path/to/Image check-si2-guest
```

The [tests](../../tests/si2/) run from a RAM disk with one emulated CPU,
no network adapter, no host disk and no GPU. Guest init mounts procfs
and checks the suite's exit status before shutting down the VM. The suite
checks each child exit and rejects signals. The log includes intentional
rejections. One authorized test case should reach the SI2 calls. A missing
live temperature is reported as NOT_RUN. The thermal policy tests use
synthetic readings.

## Packet format

A packet contains exactly 4,768 bytes. The first 512 hold an OMRC01
receipt. The next 160 hold OMWX01. The last 4,096 hold the entire page.
Integers are little endian. Offsets below are relative to OMWX01.

| Bytes | Field |
| --- | --- |
| 0 to 7 | ASCII `OMWX01` and two zero bytes |
| 8 to 11 | ELF machine 183, AArch64 |
| 12 to 15 | Profile 1, Linux AAPCS64 with a 4 KiB page |
| 16 to 23 | Code length 8 |
| 24 to 31 | Entry offset 0 |
| 32 to 63 | SHA-256 of the page, including padding |
| 64 to 95 | SHA-256 of the full receipt |
| 96 to 159 | Strict Ed25519 signature on bytes 0 through 95 by the same authority |

The [verifier](omrc01_verify.om) checks the OMRC01 header, seal, signature,
trusted key, zero sorry count and nonempty complete mutant count. Historical
receipts may carry masks 0 through 7. Execution requires mask 0 and both
signatures. These signed counts are attestations. The checker does not
independently replay a theorem.

Exit 61 means malformed receipt or seal, 62 means signature or key error,
63 means proof policy, 64 means binding or profile, 65 means framing,
66 means mapping or permission checks, 67 means a wrong call result,
and 68 means a runtime report write failed.

## What executes

The [guard](omrc01_wx_gate.om) checks AT_PAGESZ and requires a private
anonymous mapping. It compares the page to the signed bytes before and
after sealing. The maps reader requires rw-p and then r-xp for the
full range. It rejects writable executable regions anywhere in the
process. Errors, incomplete lines, duplicate matches and missing data fail.

The [omgc backend](../../gpu/tile/omgc_wx.om) tracks the generation of
each eligible allocation. It changes RW to R before checking the
immutable page, then R to RX. Only `ADD X0,X0,X1`, `RET` and zero padding
are allowed. It checks the live generation and RX state on each call.
The existing store and bind guards reject writes and replacements.
Dropping the handle retires it. These checks apply within a standalone
cooperative Omega process. They do not protect against an external
debugger. The two compiler operations alone do no receipt verification.

This host facility is separate from the freestanding RV64 [L554
manager](../gsp/l554/README.md). A test packet cannot authorize physical
firmware, verify a live thermal sensor or demonstrate a production grant.
