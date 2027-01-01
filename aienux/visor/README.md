<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Visor

Visor is the Aienux program runner. It takes the place of the shell. It is part of the Aienux system (`visor.om`): there
are no files, no process copying, no Linux-style calls and no outside system beneath it.

- Every input, output and program is an object, known by its SHA-256 fingerprint. Names exist only inside a list.
- A program is a signed Aienux program with no rights of its own. It gets its input as memory, leaves its output in
  memory, and is cleared away when it ends. Before a list has built a signer, `trust NAME SHA256` lets one program run
  without a signature, if it has exactly that fingerprint.
- A list is one step per line: `take`, `self`, `join`, `pack`, `run`, `fails`, `same`, `differ`, `is`, `trust`, `say`.
  The first failed step ends it. `visor.om` describes each one.

`seed.list` is the first list. It takes the place of the checks in `seed/a0/test.sh`: the seed builds itself (448
bytes), `seed0` (408 bytes) and `hex1` (776 bytes), and eight bad or hostile programs are refused or stopped.

Boot media: the list is `\EFI\VISOR\LIST`; boot objects are `\EFI\VISOR\O00` to `O31`, found by fingerprint, so their
order does not matter.
`seed.list` needs these files as boot objects: `seed/a0/programs/P02.AIEN` and `P04.AIEN` to `P11.AIEN`,
`seed/a0/seedA0.hex`, `seed/rung0/seed0.hex`, `seed/rung1/hex1.hex`, `aienux/visor/seed0-changed.hex` and
`aienux/visor/tiny`.

## Omega programs

Put `target aienux` before an Omega program and compile it. `sign.om` signs the result with the public test key. Visor
then runs it with `run PROGRAM INPUT > OUTPUT`. `sign.om` and the compiler, `seed/omc/omc.om`, are such programs, and so
is `once.om`, which drops repeated `om2` lines from joined source files.

`compiler.sh` boots the kernel and has the compiler, running on it, build the signer, itself and that kernel. Each
result has to equal, byte for byte, what Linux built. Six more lists have to fail, among them one with a changed
compiler and one with a broken program.

## From the seed to the compiler

`chain.sh` boots one list that starts with the 448-byte seed and ends with the Omega compiler, the signer, the kernel
it runs on and the disk it started from. The steps are those of the Linux ladder (`seed/README.md`), made for Aienux:

| Step | Made from | By |
|---|---|---|
| `editA0`, the editor, 65 instructions | `chain/editA0.hex` | `seedA0` |
| `hexA1` | `seed/rung1/hex1.hex` and `chain/hexA1.edit` | `seedA0` |
| `asmA2` | `seed/rung2/asm2.hex1` and `chain/asmA2.edit` | `hexA1` |
| `omA4` | `seed/rung4/om4.s`, `chain/om4-out.edit` and `chain/om4-in.edit` | `asmA2` |
| the compiler, unsigned | `seed/omc/omc.om` | `omA4` |
| the signer, then the compiler, signed, then the kernel | their sources | that compiler |
| the disk maker | `disk.om` | that compiler |
| the disk | that kernel, the list and the objects | the disk maker |

The seed sources are not copied. An edit file holds only what differs on Aienux: the program header, where memory is,
and how input, output and the end work. The editor applies it inside the list. A line that changes in a seed source and
no longer fits its edit file ends the test.

The list names the fingerprint of each program it trusts. Linux works those out separately: with the 408-byte seed's
own ladder, and with `chain/check.awk` in place of the editor. Twelve more lists have to fail.

## The starting disk

`disk.om` makes the starting disk, on Linux and on Aienux alike. No other disk tool has a part in it, and the same files
give the same disk, byte for byte. The list cannot name the fingerprint of the disk it is on, so `chain.sh` compares the
one the list shows with the disk it booted. `disk.sh` has other tools read the disks back.

    for f in kernel.efi LIST O00 O01; do echo $(($(wc -c < $f))); cat $f; done | ./mkdisk > disk.img

The disk can be written to a USB stick as it is. The stick may be larger.

## The screen

`screen.om` shows on the screen what the kernel writes to its serial line, a crash report too, where the firmware offers
one with 32 bits per dot. The end stays for 5 minutes, then the machine starts again. `screen.sh` compares pictures of
the screen with the serial line, place by place.

## State

Verified on 2026-12-31 (UTC), emulated only (QEMU `virt`): `sh aienux/visor/test.sh TEST_OUT` runs `seed.list` (normal
and reversed object order, 41 steps) and 21 negative and adversarial lists. `sh aienux/visor/compiler.sh TEST_OUT` runs
the compiler lists. Physical hardware: `NOT_RUN`.

Verified on 2027-01-01 (UTC), emulated only (QEMU `virt`), with `trust` in Visor: both of the above again, and
`sh aienux/visor/chain.sh TEST_OUT`, 54 steps and nine lists that fail. Physical hardware: `NOT_RUN`.

Verified on 2027-01-01 (UTC), with the disk maker and the screen: all of the above again with `chain.sh` at 65 steps and
twelve lists that fail, `disk.sh` and `screen.sh`. `VISOR_KVM=1` ran `chain.sh` and `screen.sh` on the processor of a DGX
Spark, with QEMU's board around it. Without that board, on physical hardware: `NOT_RUN`.

Not done yet:

- The first disk, with the kernel on it, is made on Linux, by Omega. The list then makes the same kernel and disk. It
  holds that disk in memory and cannot write it to a drive.
- The kernel's source and the signer's arrive as one file each, joined on Linux.
- Visor runs the core compiler (`seed/omc/omc.om`), not the larger one in `seed/out`.
- Signing uses the public test key, so a signature shows that a file is unchanged, not who made it.
- Objects live in memory. They are not yet kept in the Aienux store, and there is no capability check, typed message or
  event record around a step.
