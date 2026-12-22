<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Clean-Room Blind-Spec Rung-0 Seed Challenge Specification

## 1. Purpose

To eliminate single-author correlation in Omega's cold bootstrap root without giving external implementers access to `seed/rung0/` or `seed/helix/rung0/`, an independent author receives **only this 1-page byte-stream contract** and the public target ISA manual (Arm DDI 0487 for AArch64, Intel SDM Vol. 2 for x86-64, or the Unprivileged RISC-V Specification for RV64I).

Any binary meeting Sections 2 through 4 is verified mechanically by `gate_m1_authorship` (zero human discretion) and enters the `omega-seed-challenge` ladder.

## 2. Functional Byte-Stream Contract

The program reads raw bytes from standard input (file descriptor `0`) until `EOF` (`read` returns `0`) and writes packed 32-bit words to standard output (file descriptor `1`).

1. **Comments:** Outside a comment, byte `0x23` (`'#'`) enters comment mode. Inside comment mode, every byte other than `0x0a` (`'\n'`) is ignored without altering accumulated hex state. Byte `0x0a` exits comment mode.
2. **Whitespace:** Outside comment mode, bytes `0x20` (`' '`), `0x09` (`'\t'`), and `0x0a` (`'\n'`) are skipped without altering accumulated hex state.
3. **Hexadecimal digits:** Outside comment mode:
   - `0x30..0x39` (`'0'..'9'`) contribute nybble value `0..9`.
   - `0x61..0x66` (`'a'..'f'`) contribute nybble value `10..15`.
   - `0x41..0x46` (`'A'..'F'`) contribute nybble value `10..15`.
   Each accepted nybble shifts the active 32-bit accumulator left by 4 bits and inserts the nybble into bits `[3..0]`. Upon accumulating 8 hex digits, the 32-bit word is written to fd `1` as 4 little-endian bytes (`bits[7..0]` first, `bits[31..24]` fourth), and both the accumulator and digit counter reset to `0`.
4. **Refusal and exit codes (fail-closed):**
   - `exit 0`: `EOF` reached with `0` pending hex digits in the current word.
   - `exit 1`: `EOF` reached with `1..7` pending hex digits (truncated word).
   - `exit 2`: `read` system call returned a negative value.
   - `exit 3`: `write` system call failed to write all 4 bytes (`ret != 4`).
   - `exit 4`: Any byte outside the sets in rules 1-3 encountered outside comment mode.

## 3. Binary & Security Constraints

1. **Static standalone ELF64:** Size `<= 1,024` bytes, zero `PT_INTERP`, zero shared libraries, `W^X` preferred (`PF_R | PF_X = 5`, stack scratch only).
2. **Strict syscall isolation:** Only `read`, `write`, and `exit` system calls may appear in the executable segment.
3. **Self-reproduction:** Feeding the author's hex source into the compiled seed binary must reproduce the binary byte-for-byte (`seedX0 < seedX0.hex == seedX0.bin`).

## 4. Automated Referee Acceptance Criteria (`gate_m1_authorship`)

1. **Opcode allowlist & W^X audit:** Every instruction word in `[e_entry, p_vaddr + p_filesz)` decodes cleanly under the target ISA allowlist with zero unknown encodings.
2. **Anti-clone structural independence:** Rolling 3-instruction opcode n-gram Jaccard overlap against `seed0.bin` must be `<= 35%` (copy-pasted, NOP-padded, or register-renamed clones fail with `exit 41`).
3. **Exhaustive 4,096-transition equivalence:** Software-emulated single-byte stepping across all `2 * 8 * 256 = 4,096` `(comment_bit, digit_count, byte)` states plus `EOF` and error states must agree `100%` with the `Seed0.specStep` / `Seed0.specEof` Evidentia `OMEV02` formal specification (`seed0_equiv.evp`).
4. **Bootstrap ladder convergence (`omega-seed-challenge` alignment):** Starting from the candidate seed, rebuilding `hex1 -> asm2 -> om4 -> omc` produces the exact published `SHA-256` digests.
