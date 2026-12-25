; SPDX-License-Identifier: LicenseRef-SRCL-1.3
; Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
; seed0_rv64i.s -- Symbolic RV64I assembly source of Rung-0 seed0_rv64i.bin (372 B, pure W^X).
; Assembled by asm2_rv64.bin with table_rv64.s2 to bit-exact seed/substrate/m2_multi_isa/seed0_rv64i.bin:
;   cat seed/rv64/table_rv64.s2 seed/rv64/seed0_rv64i.s | asm2_rv64.bin == seed0_rv64i.bin
  .w 0x464c457f
  .w 0x00010102
  .w 0x00000000
  .w 0x00000000
  .w 0x00f30002
  .w 0x00000001
  .q 0x00400078
  .q 0x00000040
  .q 0x00000000
  .w 0x00000000
  .w 0x00380040
  .w 0x00000001
  .w 0x00000000
  .w 0x00000001
  .w 0x00000005
  .q 0x00000000
  .q 0x00400000
  .q 0x00400000
  .q 372
  .q 372
  .q 0x1000
  addi x2 x2 -16
  addi x18 x0 0
  addi x19 x0 0
  addi x20 x0 0
  addi x21 x0 10
  addi x22 x0 6
  addi x23 x0 8
  addi x24 x0 1
  addi x25 x0 4
  addi x26 x0 35
  addi x27 x0 32
  addi x9 x0 9
:loop
  addi x10 x0 0
  addi x11 x2 0
  addi x12 x0 1
  addi x17 x0 63
  ecall
  beq x10 x0 eof
  blt x10 x0 err_read
  lbu x5 x2 0
  beq x18 x0 clear
  beq x5 x21 exit_cmt
  jal x0 loop
:exit_cmt
  addi x18 x0 0
  jal x0 loop
:clear
  bne x5 x26 not_hash
  addi x18 x0 1
  jal x0 loop
:not_hash
  addi x6 x5 -48
  bltu x6 x21 dig
  addi x6 x5 -97
  bltu x6 x22 hex
  addi x6 x5 -65
  bltu x6 x22 hex
  beq x5 x27 loop
  beq x5 x21 loop
  beq x5 x9 loop
  addi x10 x0 4
  jal x0 exit_sys
:hex
  addi x6 x6 10
:dig
  slli x19 x19 4
  or x19 x19 x6
  addi x20 x20 1
  bne x20 x23 loop
  sw x19 x2 4
  addi x10 x0 1
  addi x11 x2 4
  addi x12 x0 4
  addi x17 x0 64
  ecall
  bne x10 x25 err_write
  addi x19 x0 0
  addi x20 x0 0
  jal x0 loop
:eof
  addi x10 x0 0
  beq x20 x0 exit_sys
  addi x10 x0 1
  jal x0 exit_sys
:err_read
  addi x10 x0 2
  jal x0 exit_sys
:err_write
  addi x10 x0 3
:exit_sys
  addi x17 x0 93
  ecall
