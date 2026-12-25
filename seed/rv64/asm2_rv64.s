; SPDX-License-Identifier: LicenseRef-SRCL-1.3
; Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
; asm2_rv64.s -- Native RISC-V RV64I Rung-2 assembler written in its own symbolic assembly language.
; Self-hosting fixpoint: cat seed/rv64/table_rv64.s2 seed/rv64/asm2_rv64.s | asm2_rv64.bin == asm2_rv64.bin
  .w 0x464c457f
  .w 0x00010102
  .w 0x00000000
  .w 0x00000000
  .w 0x00f30002
  .w 0x00000001
  .w 0x00400078
  .w 0x00000000
  .w 0x00000040
  .w 0x00000000
  .w 0x00000000
  .w 0x00000000
  .w 0x00000000
  .w 0x00380040
  .w 0x00000001
  .w 0x00000000
  .w 0x00000001
  .w 0x00000005
  .w 0x00000000
  .w 0x00000000
  .w 0x00400000
  .w 0x00000000
  .w 0x00400000
  .w 0x00000000
  .w 0x00000b08
  .w 0x00000000
  .w 0x00000b08
  .w 0x00000000
  .w 0x00001000
  .w 0x00000000
  lui x5 16
  addi x5 x5 -2048
  sub x2 x2 x5
  addi x8 x2 0
  lui x5 2
  add x9 x8 x5
  add x18 x9 x5
  addi x19 x18 512
  lui x5 3
  addi x5 x5 -2048
  add x20 x19 x5
  lui x7 9
  addi x7 x7 -528
  add x7 x20 x7
  addi x21 x20 0
  addi x24 x0 0
  addi x25 x0 0
  addi x26 x0 1
  addi x27 x0 1
:RD
  sub x12 x7 x21
  beq x12 x0 ERR
  addi x10 x0 0
  addi x11 x21 0
  addi x17 x0 63
  ecall
  beq x10 x0 RDDONE
  blt x10 x0 ERR
  add x21 x21 x10
  jal x0 RD
:RDDONE
  addi x5 x20 0
  addi x12 x0 10
:RDCHK
  beq x5 x21 RDOK
  lbu x6 x5 0
  beq x6 x0 ERR
  bne x6 x12 RDCHK1
  addi x26 x26 1
:RDCHK1
  addi x5 x5 1
  jal x0 RDCHK
:RDOK
  addi x5 x0 10
  sb x5 x21 0
  sb x0 x21 1
  addi x22 x0 0
:PASS
  addi x21 x20 0
  addi x23 x0 0
  addi x26 x0 1
:LINE
  jal x1 SKIPSP
  beq x10 x0 PASSEND
  addi x5 x0 10
  beq x10 x5 NL
  addi x5 x0 59
  beq x10 x5 SKIPL
  addi x5 x0 61
  beq x10 x5 TABDEF
  addi x5 x0 58
  beq x10 x5 LABDEF
  addi x5 x0 46
  beq x10 x5 DIR
  jal x0 INSTR
:NL
  addi x21 x21 1
  addi x26 x26 1
  jal x0 LINE
:SKIPL
  lbu x10 x21 0
  beq x10 x0 LINE
  addi x5 x0 10
  beq x10 x5 NL
  addi x21 x21 1
  jal x0 SKIPL
:ENDL
  jal x1 SKIPSP
  beq x10 x0 LINE
  addi x5 x0 10
  beq x10 x5 NL
  addi x5 x0 59
  beq x10 x5 SKIPL
  addi x27 x0 5
  jal x0 ERR
:SKIPSP
  lbu x10 x21 0
  addi x5 x0 32
  beq x10 x5 SS1
  addi x5 x0 9
  beq x10 x5 SS1
  addi x5 x0 44
  beq x10 x5 SS1
  jalr x0 x1 0
:SS1
  addi x21 x21 1
  jal x0 SKIPSP
:TOKEN
  lbu x10 x21 0
  addi x5 x0 32
  beq x10 x5 TK1
  addi x5 x0 9
  beq x10 x5 TK1
  addi x5 x0 44
  beq x10 x5 TK1
  addi x31 x21 0
  addi x28 x0 0
  addi x29 x0 0
  addi x30 x0 0
:TK3
  lbu x10 x21 0
  beq x10 x0 TKR
  addi x5 x0 10
  beq x10 x5 TKR
  addi x5 x0 32
  beq x10 x5 TKR
  addi x5 x0 9
  beq x10 x5 TKR
  addi x5 x0 44
  beq x10 x5 TKR
  addi x5 x0 59
  beq x10 x5 TKR
  addi x27 x0 13
  addi x5 x0 16
  beq x30 x5 ERR
  addi x5 x0 8
  bgeu x30 x5 TK4
  slli x6 x30 3
  sll x7 x10 x6
  or x28 x28 x7
  jal x0 TK5
:TK4
  addi x6 x30 -8
  slli x6 x6 3
  sll x7 x10 x6
  or x29 x29 x7
:TK5
  addi x30 x30 1
  addi x21 x21 1
  jal x0 TK3
:TKR
  jalr x0 x1 0
:TK1
  addi x21 x21 1
  jal x0 TOKEN
:NUM
  addi x27 x0 6
  beq x30 x0 ERR
  addi x11 x31 0
  add x12 x31 x30
  addi x13 x0 0
  addi x10 x0 0
  lbu x5 x11 0
  addi x6 x0 45
  bne x5 x6 N1
  addi x13 x0 1
  addi x11 x11 1
:N1
  beq x11 x12 ERR
  lbu x5 x11 0
  addi x6 x0 48
  bne x5 x6 NDEC
  addi x7 x11 1
  beq x7 x12 NDEC
  lbu x5 x7 0
  addi x6 x0 120
  bne x5 x6 NDEC
  addi x11 x11 2
  beq x11 x12 ERR
:NHEX
  beq x11 x12 NEND
  lbu x5 x11 0
  addi x6 x5 -48
  addi x7 x0 10
  bltu x6 x7 NH1
  addi x6 x5 -97
  addi x7 x0 6
  bltu x6 x7 NH2
  addi x6 x5 -65
  bgeu x6 x7 ERR
:NH2
  addi x6 x6 10
:NH1
  srli x7 x10 60
  bne x7 x0 ERR
  slli x10 x10 4
  or x10 x10 x6
  addi x11 x11 1
  jal x0 NHEX
:NDEC
  beq x11 x12 NEND
  lbu x5 x11 0
  addi x6 x5 -48
  addi x7 x0 10
  bgeu x6 x7 ERR
  srli x7 x10 60
  bne x7 x0 ERR
  slli x5 x10 3
  slli x7 x10 1
  add x10 x5 x7
  add x10 x10 x6
  addi x11 x11 1
  jal x0 NDEC
:NEND
  beq x13 x0 NRET
  sub x10 x0 x10
:NRET
  jalr x0 x1 0
:REG
  addi x27 x0 7
  addi x5 x0 2
  bltu x30 x5 ERR
  addi x5 x0 3
  bltu x5 x30 ERR
  lbu x5 x31 0
  addi x6 x0 120
  bne x5 x6 ERR
  lbu x5 x31 1
  addi x5 x5 -48
  addi x6 x0 10
  bgeu x5 x6 ERR
  addi x6 x0 2
  beq x30 x6 R2
  beq x5 x0 ERR
  lbu x6 x31 2
  addi x6 x6 -48
  addi x7 x0 10
  bgeu x6 x7 ERR
  slli x7 x5 3
  slli x5 x5 1
  add x5 x7 x5
  add x5 x5 x6
:R2
  addi x6 x0 32
  bgeu x5 x6 ERR
  addi x10 x5 0
  jalr x0 x1 0
:FINDTAB
  addi x10 x8 0
  addi x5 x0 0
:FT1
  beq x5 x24 FT0
  ld x6 x10 0
  ld x7 x10 8
  bne x6 x28 FT2
  bne x7 x29 FT2
  jalr x0 x1 0
:FT2
  addi x10 x10 64
  addi x5 x5 1
  jal x0 FT1
:FT0
  addi x10 x0 0
  jalr x0 x1 0
:FINDSYM
  addi x10 x9 0
  addi x5 x0 0
:FS1
  beq x5 x25 FS0
  ld x6 x10 0
  ld x7 x10 8
  bne x6 x28 FS2
  bne x7 x29 FS2
  jalr x0 x1 0
:FS2
  addi x10 x10 32
  addi x5 x5 1
  jal x0 FS1
:FS0
  addi x10 x0 0
  jalr x0 x1 0
:TABDEF
  addi x21 x21 1
  bne x22 x0 SKIPL
  jal x1 TOKEN
  addi x27 x0 12
  beq x30 x0 ERR
  jal x1 FINDTAB
  addi x27 x0 11
  bne x10 x0 ERR
  addi x27 x0 16
  addi x5 x0 128
  bgeu x24 x5 ERR
  slli x14 x24 6
  add x14 x8 x14
  sd x28 x14 0
  sd x29 x14 8
  sd x14 x18 384
  jal x1 TOKEN
  jal x1 NUM
  addi x27 x0 8
  srli x5 x10 32
  bne x5 x0 ERR
  ld x14 x18 384
  sd x10 x14 16
  sd x0 x18 392
:TD1
  jal x1 TOKEN
  beq x30 x0 TD9
  ld x15 x18 392
  addi x27 x0 16
  addi x5 x0 8
  bgeu x15 x5 ERR
  addi x27 x0 12
  lbu x11 x31 0
  addi x5 x0 83
  beq x11 x5 TDS
  addi x5 x0 66
  beq x11 x5 TDS
  addi x5 x0 98
  beq x11 x5 TDS
  addi x5 x0 74
  beq x11 x5 TDS
  addi x5 x0 106
  beq x11 x5 TDS
  addi x5 x0 72
  beq x11 x5 TDS
  addi x5 x0 76
  beq x11 x5 TDS
  addi x5 x0 114
  beq x11 x5 TD2
  addi x5 x0 105
  beq x11 x5 TD2
  addi x5 x0 115
  bne x11 x5 ERR
:TD2
  addi x12 x31 1
  add x13 x31 x30
  beq x12 x13 ERR
  addi x16 x0 0
:TD3
  beq x12 x13 TD5
  lbu x5 x12 0
  addi x6 x0 46
  beq x5 x6 TD4
  addi x5 x5 -48
  addi x6 x0 10
  bgeu x5 x6 ERR
  slli x6 x16 3
  slli x7 x16 1
  add x16 x6 x7
  add x16 x16 x5
  addi x12 x12 1
  jal x0 TD3
:TD4
  addi x5 x31 1
  beq x12 x5 ERR
  addi x12 x12 1
  beq x12 x13 ERR
  addi x17 x0 0
:TD4A
  beq x12 x13 TD6
  lbu x5 x12 0
  addi x5 x5 -48
  addi x6 x0 10
  bgeu x5 x6 ERR
  slli x6 x17 3
  slli x7 x17 1
  add x17 x6 x7
  add x17 x17 x5
  addi x12 x12 1
  jal x0 TD4A
:TD5
  addi x5 x0 114
  bne x11 x5 ERR
  addi x17 x0 5
:TD6
  beq x17 x0 ERR
  add x5 x16 x17
  addi x6 x0 33
  bgeu x5 x6 ERR
  jal x0 TD7
:TDS
  addi x5 x0 1
  bne x30 x5 ERR
  addi x16 x0 0
  addi x17 x0 0
:TD7
  ld x14 x18 384
  slli x5 x15 2
  add x5 x14 x5
  sb x11 x5 32
  sb x16 x5 33
  sb x17 x5 34
  addi x15 x15 1
  sd x15 x18 392
  jal x0 TD1
:TD9
  ld x14 x18 384
  ld x15 x18 392
  sd x15 x14 24
  addi x24 x24 1
  jal x0 ENDL
:LABDEF
  addi x21 x21 1
  jal x1 TOKEN
  addi x27 x0 12
  beq x30 x0 ERR
  bne x22 x0 ENDL
  jal x1 FINDSYM
  addi x27 x0 10
  bne x10 x0 ERR
  addi x27 x0 16
  addi x5 x0 256
  bgeu x25 x5 ERR
  slli x5 x25 5
  add x5 x9 x5
  sd x28 x5 0
  sd x29 x5 8
  sd x23 x5 16
  addi x25 x25 1
  jal x0 ENDL
:DIR
  jal x1 TOKEN
  addi x27 x0 15
  addi x5 x0 2
  bne x30 x5 ERR
  lbu x5 x31 1
  addi x6 x0 98
  beq x5 x6 DB
  addi x6 x0 119
  beq x5 x6 DW
  addi x6 x0 113
  beq x5 x6 DQ
  jal x0 ERR
:DB
  jal x1 TOKEN
  jal x1 NUM
  addi x27 x0 8
  addi x5 x0 256
  bgeu x10 x5 ERR
  addi x27 x0 16
  lui x5 3
  addi x5 x5 -2048
  bgeu x23 x5 ERR
  beq x22 x0 DB1
  add x5 x19 x23
  sb x10 x5 0
:DB1
  addi x23 x23 1
  jal x0 ENDL
:DW
  jal x1 TOKEN
  jal x1 NUM
  addi x27 x0 8
  srli x5 x10 32
  beq x5 x0 DW1
  srai x5 x10 31
  addi x5 x5 1
  bne x5 x0 ERR
:DW1
  jal x0 STOREW
:DQ
  jal x1 TOKEN
  jal x1 NUM
  addi x27 x0 14
  andi x5 x23 3
  bne x5 x0 ERR
  addi x27 x0 16
  lui x5 3
  addi x5 x5 -2048
  addi x6 x23 8
  bltu x5 x6 ERR
  beq x22 x0 DQ1
  add x5 x19 x23
  sw x10 x5 0
  srli x6 x10 32
  sw x6 x5 4
:DQ1
  addi x23 x23 8
  jal x0 ENDL
:STOREW
  addi x27 x0 14
  andi x5 x23 3
  bne x5 x0 ERR
  addi x27 x0 16
  lui x5 3
  addi x5 x5 -2048
  addi x6 x23 4
  bltu x5 x6 ERR
  beq x22 x0 SW1
  add x5 x19 x23
  sw x10 x5 0
:SW1
  addi x23 x23 4
  jal x0 ENDL
:INSTR
  jal x1 TOKEN
  jal x1 FINDTAB
  addi x27 x0 3
  beq x10 x0 ERR
  ld x5 x10 16
  ld x6 x10 24
  addi x7 x10 32
  sd x5 x18 384
  sd x6 x18 392
  sd x7 x18 400
:IF1
  ld x6 x18 392
  beq x6 x0 IDONE
  jal x1 TOKEN
  addi x27 x0 4
  beq x30 x0 ERR
  ld x7 x18 400
  lbu x5 x7 0
  addi x6 x0 114
  beq x5 x6 FR
  addi x6 x0 105
  beq x5 x6 FI
  addi x6 x0 115
  beq x5 x6 FS
  addi x6 x0 83
  beq x5 x6 FSB
  addi x6 x0 66
  beq x5 x6 FB
  addi x6 x0 98
  beq x5 x6 FBR
  addi x6 x0 74
  beq x5 x6 FJ
  addi x6 x0 106
  beq x5 x6 FJR
  addi x6 x0 72
  beq x5 x6 FH
  jal x0 FL
:FR
  jal x1 REG
  jal x0 FU
:FI
  jal x1 NUM
:FU
  ld x7 x18 400
  lbu x5 x7 2
  addi x6 x0 1
  sll x6 x6 x5
  addi x27 x0 8
  bgeu x10 x6 ERR
  jal x0 FINS
:FS
  jal x1 NUM
  ld x7 x18 400
  lbu x5 x7 2
  addi x6 x0 1
  sll x6 x6 x5
  srli x7 x6 1
  add x5 x10 x7
  addi x27 x0 8
  bgeu x5 x6 ERR
  addi x6 x6 -1
  and x10 x10 x6
  jal x0 FINS
:FSB
  jal x1 NUM
  addi x27 x0 8
  lui x6 1
  srli x5 x6 1
  add x7 x10 x5
  bgeu x7 x6 ERR
  srli x5 x10 5
  andi x5 x5 127
  slli x5 x5 25
  andi x6 x10 31
  slli x6 x6 7
  or x5 x5 x6
:FSV
  ld x6 x18 384
  or x6 x6 x5
  sd x6 x18 384
  jal x0 FNEXT
:FB
  beq x22 x0 FNEXT
  jal x1 FINDSYM
  addi x27 x0 9
  beq x10 x0 ERR
  ld x10 x10 16
  sub x10 x10 x23
  jal x0 FBC
:FBR
  jal x1 NUM
:FBC
  addi x27 x0 14
  andi x5 x10 1
  bne x5 x0 ERR
  addi x27 x0 8
  lui x5 1
  add x6 x10 x5
  slli x5 x5 1
  bgeu x6 x5 ERR
  srli x5 x10 12
  andi x5 x5 1
  slli x5 x5 31
  srli x6 x10 5
  andi x6 x6 63
  slli x6 x6 25
  or x5 x5 x6
  srli x6 x10 1
  andi x6 x6 15
  slli x6 x6 8
  or x5 x5 x6
  srli x6 x10 11
  andi x6 x6 1
  slli x6 x6 7
  or x5 x5 x6
  jal x0 FSV
:FJ
  beq x22 x0 FNEXT
  jal x1 FINDSYM
  addi x27 x0 9
  beq x10 x0 ERR
  ld x10 x10 16
  sub x10 x10 x23
  jal x0 FJC
:FJR
  jal x1 NUM
:FJC
  addi x27 x0 14
  andi x5 x10 1
  bne x5 x0 ERR
  addi x27 x0 8
  lui x5 256
  add x6 x10 x5
  slli x5 x5 1
  bgeu x6 x5 ERR
  srli x5 x10 20
  andi x5 x5 1
  slli x5 x5 31
  srli x6 x10 1
  andi x6 x6 1023
  slli x6 x6 21
  or x5 x5 x6
  srli x6 x10 11
  andi x6 x6 1
  slli x6 x6 20
  or x5 x5 x6
  srli x6 x10 12
  andi x6 x6 255
  slli x6 x6 12
  or x5 x5 x6
  jal x0 FSV
:FH
  beq x22 x0 FNEXT
  jal x1 FINDSYM
  addi x27 x0 9
  beq x10 x0 ERR
  ld x10 x10 16
  sub x10 x10 x23
  addi x5 x0 1
  slli x5 x5 11
  add x5 x10 x5
  slli x5 x5 32
  srli x5 x5 44
  slli x5 x5 12
  jal x0 FSV
:FL
  beq x22 x0 FNEXT
  jal x1 FINDSYM
  addi x27 x0 9
  beq x10 x0 ERR
  ld x10 x10 16
  addi x5 x23 -4
  sub x10 x10 x5
  slli x5 x10 52
  srli x5 x5 32
  jal x0 FSV
:FINS
  ld x7 x18 400
  lbu x5 x7 1
  sll x5 x10 x5
  jal x0 FSV
:FNEXT
  ld x6 x18 392
  addi x6 x6 -1
  sd x6 x18 392
  ld x7 x18 400
  addi x7 x7 4
  sd x7 x18 400
  jal x0 IF1
:IDONE
  ld x10 x18 384
  jal x0 STOREW
:PASSEND
  bne x22 x0 WL
  addi x22 x0 1
  jal x0 PASS
:WL
  addi x14 x19 0
  addi x15 x23 0
:WL1
  beq x15 x0 EXIT0
  addi x10 x0 1
  addi x11 x14 0
  addi x12 x15 0
  addi x17 x0 64
  ecall
  addi x27 x0 2
  bge x0 x10 ERR
  add x14 x14 x10
  sub x15 x15 x10
  jal x0 WL1
:EXIT0
  addi x10 x0 0
  addi x17 x0 93
  ecall
:ERR
  addi x14 x18 0
  auipc.la x11 MSG1
  addi.la x11 x11 MSG1
  jal x1 COPYZ
  addi x10 x26 0
  jal x1 PUTDEC
  auipc.la x11 MSG2
  addi.la x11 x11 MSG2
  jal x1 COPYZ
  addi x10 x27 0
  jal x1 PUTDEC
  addi x5 x0 10
  sb x5 x14 0
  addi x14 x14 1
  addi x10 x0 2
  addi x11 x18 0
  sub x12 x14 x18
  addi x17 x0 64
  ecall
  addi x10 x27 0
  addi x17 x0 93
  ecall
:COPYZ
  lbu x5 x11 0
  beq x5 x0 CZR
  sb x5 x14 0
  addi x14 x14 1
  addi x11 x11 1
  jal x0 COPYZ
:CZR
  jalr x0 x1 0
:PUTDEC
  addi x12 x18 368
  addi x13 x12 0
  addi x7 x0 10
:PD1
  addi x5 x0 0
:PD1A
  bltu x10 x7 PD2
  sub x10 x10 x7
  addi x5 x5 1
  jal x0 PD1A
:PD2
  addi x10 x10 48
  addi x13 x13 -1
  sb x10 x13 0
  addi x10 x5 0
  bne x10 x0 PD1
:PDR
  beq x13 x12 CZR
  lbu x5 x13 0
  sb x5 x14 0
  addi x14 x14 1
  addi x13 x13 1
  jal x0 PDR
:MSG1
  .w 0x326d7361
  .w 0x696c203a
  .w 0x0020656e
:MSG2
  .w 0x7265203a
  .w 0x20726f72
  .w 0x00000000
