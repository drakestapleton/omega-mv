; om4_x86_64.s -- Native x86-64 Rung-4 Omegese compiler (pure W^X static ELF64).
; Built by asm2_x86_64 from table_x86_64.s2 + om4_x86_64.s.
; Compiles the om4 subset (incl. global *, enlarge, envcnt/envread, bound, long/int)
; directly to native W^X x86-64 Linux ELF64 executables.
;
; ---- ELF-64 header (64B) + 2 PT_LOAD program headers (112B) = 176B ----
  .w 0x464c457f
  .w 0x00010102
  .w 0x00000000
  .w 0x00000000
  .w 0x003e0002
  .w 0x00000001
  .q 0x004000b0
  .q 0x00000040
  .q 0x00000000
  .w 0x00000000
  .w 0x00380040
  .w 0x00000002
  .w 0x00000000
; PHDR[0]: PF_R|PF_X at 0x400000 (code + data tables)
  .w 0x00000001
  .w 0x00000005
  .q 0x00000000
  .q 0x00400000
  .q 0x00400000
  .w 0x00003e4e ; p_filesz = 15950 bytes
  .w 0x00000000
  .w 0x00003e4e ; p_memsz = 15950 bytes
  .w 0x00000000
  .q 0x00001000
; PHDR[1]: PF_R|PF_W BSS at 0x500000 (24 MiB)
  .w 0x00000001
  .w 0x00000006
  .q 0x00000000
  .q 0x00500000
  .q 0x00500000
  .q 0x00000000
  .q 0x01800000
  .q 0x00001000
;
:START
  48 83 ec 40  ; alu5 rsp, 64
  41 be 00 00 50 00  ; mov r14, 0x500000
  41 bc 00 00 64 00  ; mov r12, 0x640000
  41 bd 00 00 64 00  ; mov r13, 0x640000
  41 bf 00 00 a4 00  ; mov r15, 0xa40000
:RD_LOOP
  ba 01 00 a4 00  ; mov rdx, 0xa40001
  4c 29 ea  ; alu29 rdx, r13
  test.rdx.rdx
  je.rel  ; -> ERR_INBIG
  %ERR_INBIG
  xor.rax32
  xor.rdi32
  mov.rsi.r13
  syscall
  test.rax.rax
  js.rel  ; -> ERR_IO
  %ERR_IO
  je.rel  ; -> RD_DONE
  %RD_DONE
  49 01 c5  ; alu1 r13, rax
  mov.rax.r13
  4c 29 e0  ; alu29 rax, r12
  48 81 f8 00 00 40 00  ; alu7 rax, 4194304
  ja.rel  ; -> ERR_INBIG
  %ERR_INBIG
  jmp.rel  ; -> RD_LOOP
  %RD_LOOP
:RD_DONE
  4d 89 2e  ; mov [r14+0], r13
  49 c7 46 78 ff ff ff ff  ; mov qword [r14+120], -1
  49 c7 46 58 10 00 00 00  ; mov qword [r14+88], 16
  4d 89 66 08  ; mov [r14+8], r12
  49 c7 46 10 01 00 00 00  ; mov qword [r14+16], 1
  49 c7 86 a8 00 00 00 00 00 00 00  ; mov qword [r14+168], 0
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> NO_TGT
  %NO_TGT
  call.rel  ; -> LOOKUP_KW
  %LOOKUP_KW
  48 83 f8 58  ; alu7 rax, 88
  jne.rel  ; -> NO_TGT
  %NO_TGT
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> ERR_TGT
  %ERR_TGT
  48 8d 3d  ; lea rdi, [rip+S_X86LINUX]
  %S_X86LINUX
  call.rel  ; -> TOK_EQ_STR
  %TOK_EQ_STR
  test.rax.rax
  je.rel  ; -> ERR_TGT
  %ERR_TGT
  mov.r12.r12
  49 8b 46 08  ; mov rax, [r14+8]
  mov.r12.rax
  jmp.rel  ; -> PASS0_INIT
  %PASS0_INIT
:NO_TGT
:PASS0_INIT
  49 c7 86 88 00 00 00 00 00 00 00  ; mov qword [r14+136], 0
  4d 89 66 08  ; mov [r14+8], r12
  49 c7 46 10 01 00 00 00  ; mov qword [r14+16], 1
  49 c7 86 a8 00 00 00 00 00 00 00  ; mov qword [r14+168], 0
  call.rel  ; -> NAMES_PASS
  %NAMES_PASS
  49 8b 46 78  ; mov rax, [r14+120]
  48 83 f8 00  ; alu7 rax, 0
  jl.rel  ; -> ERR_NOMAIN
  %ERR_NOMAIN
  49 c7 86 88 00 00 00 01 00 00 00  ; mov qword [r14+136], 1
  49 c7 46 18 00 00 00 00  ; mov qword [r14+24], 0
  call.rel  ; -> EMIT_PROLOG_BIN
  %EMIT_PROLOG_BIN
  4d 89 66 08  ; mov [r14+8], r12
  49 c7 46 10 01 00 00 00  ; mov qword [r14+16], 1
  49 c7 86 a8 00 00 00 00 00 00 00  ; mov qword [r14+168], 0
  call.rel  ; -> CODE_PASS
  %CODE_PASS
  call.rel  ; -> FINISH_BIN
  %FINISH_BIN
  xor.rbx32
  4d 8b 6e 18  ; mov r13, [r14+24]
:WR_LOOP
  4c 39 eb  ; alu39 rbx, r13
  jae.rel  ; -> EXIT_OK
  %EXIT_OK
  b8 01 00 00 00  ; mov rax, 0x1
  bf 01 00 00 00  ; mov rdi, 0x1
  49 8d 34 1f  ; lea rsi, [r15+rbx+0]
  mov.rdx.r13
  48 29 da  ; alu29 rdx, rbx
  syscall
  test.rax.rax
  jle.rel  ; -> ERR_IO
  %ERR_IO
  48 01 c3  ; alu1 rbx, rax
  jmp.rel  ; -> WR_LOOP
  %WR_LOOP
:EXIT_OK
  xor.rdi32
  b8 3c 00 00 00  ; mov rax, 0x3c
  syscall
:ERR_INBIG
  bf 0e 00 00 00  ; mov rdi, 0xe
  jmp.rel  ; -> DIE
  %DIE
:ERR_OUTBIG
  bf 0e 00 00 00  ; mov rdi, 0xe
  jmp.rel  ; -> DIE
  %DIE
:ERR_IO
  bf 02 00 00 00  ; mov rdi, 0x2
  jmp.rel  ; -> DIE
  %DIE
:ERR_SYN
  bf 01 00 00 00  ; mov rdi, 0x1
  jmp.rel  ; -> DIE
  %DIE
:ERR_UNDEF
  bf 03 00 00 00  ; mov rdi, 0x3
  jmp.rel  ; -> DIE
  %DIE
:ERR_DUP
  bf 04 00 00 00  ; mov rdi, 0x4
  jmp.rel  ; -> DIE
  %DIE
:ERR_TYPE
  bf 07 00 00 00  ; mov rdi, 0x7
  jmp.rel  ; -> DIE
  %DIE
:ERR_NOMAIN
  bf 09 00 00 00  ; mov rdi, 0x9
  jmp.rel  ; -> DIE
  %DIE
:ERR_BADFN
  bf 0a 00 00 00  ; mov rdi, 0xa
  jmp.rel  ; -> DIE
  %DIE
:ERR_RANGE
  bf 0b 00 00 00  ; mov rdi, 0xb
  jmp.rel  ; -> DIE
  %DIE
:ERR_CAP
  bf 0e 00 00 00  ; mov rdi, 0xe
  jmp.rel  ; -> DIE
  %DIE
:ERR_CHAR
  bf 10 00 00 00  ; mov rdi, 0x10
  jmp.rel  ; -> DIE
  %DIE
:ERR_RO
  bf 14 00 00 00  ; mov rdi, 0x14
  jmp.rel  ; -> DIE
  %DIE
:ERR_TEXT
  bf 16 00 00 00  ; mov rdi, 0x16
  jmp.rel  ; -> DIE
  %DIE
:ERR_TGT
  bf 19 00 00 00  ; mov rdi, 0x19
  jmp.rel  ; -> DIE
  %DIE
:DIE
  push.rdi
  b8 01 00 00 00  ; mov rax, 0x1
  bf 02 00 00 00  ; mov rdi, 0x2
  48 8d 35  ; lea rsi, [rip+S_MSG1]
  %S_MSG1
  ba 0a 00 00 00  ; mov rdx, 0xa
  syscall
  49 8b 46 10  ; mov rax, [r14+16]
  call.rel  ; -> WR_DEC_ERR
  %WR_DEC_ERR
  b8 01 00 00 00  ; mov rax, 0x1
  bf 02 00 00 00  ; mov rdi, 0x2
  48 8d 35  ; lea rsi, [rip+S_MSG2]
  %S_MSG2
  ba 08 00 00 00  ; mov rdx, 0x8
  syscall
  48 8b 04 24  ; mov rax, [rsp+0]
  call.rel  ; -> WR_DEC_ERR
  %WR_DEC_ERR
  b8 01 00 00 00  ; mov rax, 0x1
  bf 02 00 00 00  ; mov rdi, 0x2
  48 8d 35  ; lea rsi, [rip+S_NL]
  %S_NL
  ba 01 00 00 00  ; mov rdx, 0x1
  syscall
  pop.rdi
  b8 3c 00 00 00  ; mov rax, 0x3c
  syscall
:WR_DEC_ERR
  bf 20 20 50 00  ; mov rdi, 0x502020
  b9 0a 00 00 00  ; mov rcx, 0xa
:WDE_L
  48 31 d2  ; alu31 rdx, rdx
  48 f7 f1  ; div rcx
  48 83 c2 30  ; alu0 rdx, 48
  48 83 ef 01  ; alu5 rdi, 1
  88 17  ; mov [rdi+0], rdxb
  test.rax.rax
  jne.rel  ; -> WDE_L
  %WDE_L
  ba 20 20 50 00  ; mov rdx, 0x502020
  48 29 fa  ; alu29 rdx, rdi
  mov.rsi.rdi
  bf 02 00 00 00  ; mov rdi, 0x2
  b8 01 00 00 00  ; mov rax, 0x1
  syscall
  ret
:EMIT_B
  49 8b 4e 18  ; mov rcx, [r14+24]
  48 81 f9 00 00 00 01  ; alu7 rcx, 16777216
  jae.rel  ; -> ERR_OUTBIG
  %ERR_OUTBIG
  41 88 04 0f  ; mov [r15+0], raxb
  48 83 c1 01  ; alu0 rcx, 1
  49 89 4e 18  ; mov [r14+24], rcx
  ret
:EMIT_W
  49 8b 4e 18  ; mov rcx, [r14+24]
  48 8d 51 04  ; lea rdx, [rcx+None+4]
  48 81 fa 00 00 00 01  ; alu7 rdx, 16777216
  ja.rel  ; -> ERR_OUTBIG
  %ERR_OUTBIG
  41 89 04 0f  ; mov [r15+0], raxd
  49 89 56 18  ; mov [r14+24], rdx
  ret
:EMIT_Q
  49 8b 4e 18  ; mov rcx, [r14+24]
  48 8d 51 08  ; lea rdx, [rcx+None+8]
  48 81 fa 00 00 00 01  ; alu7 rdx, 16777216
  ja.rel  ; -> ERR_OUTBIG
  %ERR_OUTBIG
  49 89 04 0f  ; mov [r15+0], rax
  49 89 56 18  ; mov [r14+24], rdx
  ret
:EMIT_BUF
  push.rbx
  push.r12
  mov.r12.rsi
  mov.rbx.rcx
:EB_L
  test.rbx.rbx
  je.rel  ; -> EB_D
  %EB_D
  41 0f b6 04 24  ; movzx rax, byte [r12+None+0]
  call.rel  ; -> EMIT_B
  %EMIT_B
  49 83 c4 01  ; alu0 r12, 1
  48 83 eb 01  ; alu5 rbx, 1
  jmp.rel  ; -> EB_L
  %EB_L
:EB_D
  pop.r12
  pop.rbx
  ret
:PATCH_REL32
  48 29 c8  ; alu29 rax, rcx
  48 83 e8 04  ; alu5 rax, 4
  41 89 04 0f  ; mov [r15+0], raxd
  ret
:EM_MOV_RAX_IMM
  push.rax
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 b8 00 00 00  ; mov rax, 0xb8
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rax
  call.rel  ; -> EMIT_Q
  %EMIT_Q
  ret
:EM_MOV_RCX_IMM
  push.rax
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 b9 00 00 00  ; mov rax, 0xb9
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rax
  call.rel  ; -> EMIT_Q
  %EMIT_Q
  ret
:EM_MOV_RDX_IMM
  push.rax
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 ba 00 00 00  ; mov rax, 0xba
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rax
  call.rel  ; -> EMIT_Q
  %EMIT_Q
  ret
:EM_LOAD_SLOT
  48 83 c0 01  ; alu0 rax, 1
  48 c1 e0 03  ; shl rax, 3
  48 f7 d8  ; neg rax
  push.rax
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 8b 00 00 00  ; mov rax, 0x8b
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 85 00 00 00  ; mov rax, 0x85
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rax
  call.rel  ; -> EMIT_W
  %EMIT_W
  ret
:EM_STORE_SLOT
  48 83 c0 01  ; alu0 rax, 1
  48 c1 e0 03  ; shl rax, 3
  48 f7 d8  ; neg rax
  push.rax
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 89 00 00 00  ; mov rax, 0x89
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 85 00 00 00  ; mov rax, 0x85
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rax
  call.rel  ; -> EMIT_W
  %EMIT_W
  ret
:EM_JCC_TRAP
  push.rdi
  push.rax
  b8 0f 00 00 00  ; mov rax, 0xf
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rax
  call.rel  ; -> EMIT_B
  %EMIT_B
  49 8b 4e 18  ; mov rcx, [r14+24]
  push.rcx
  xor.rax32
  call.rel  ; -> EMIT_W
  %EMIT_W
  pop.rcx
  pop.rdi
  48 83 ef 01  ; alu5 rdi, 1
  48 6b ff 0c  ; imul rdi, rdi, 12
  49 8b 86 d8 00 00 00  ; mov rax, [r14+216]
  48 01 f8  ; alu1 rax, rdi
  call.rel  ; -> PATCH_REL32
  %PATCH_REL32
  ret
:PUSHBACK
  49 c7 86 a8 00 00 00 01 00 00 00  ; mov qword [r14+168], 1
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  49 89 86 b0 00 00 00  ; mov [r14+176], rax
  49 8b 86 90 00 00 00  ; mov rax, [r14+144]
  49 89 86 b8 00 00 00  ; mov [r14+184], rax
  49 8b 86 a0 00 00 00  ; mov rax, [r14+160]
  49 89 86 c0 00 00 00  ; mov [r14+192], rax
  be 00 10 50 00  ; mov rsi, 0x501000
  bf 80 10 50 00  ; mov rdi, 0x501080
  48 8b 06  ; mov rax, [rsi+0]
  48 89 07  ; mov [rdi+0], rax
  48 8b 46 08  ; mov rax, [rsi+8]
  48 89 47 08  ; mov [rdi+8], rax
  48 8b 46 10  ; mov rax, [rsi+16]
  48 89 47 10  ; mov [rdi+16], rax
  48 8b 46 18  ; mov rax, [rsi+24]
  48 89 47 18  ; mov [rdi+24], rax
  ret
:NEXT_TOK
  49 8b 86 a8 00 00 00  ; mov rax, [r14+168]
  test.rax.rax
  je.rel  ; -> NT_FRESH
  %NT_FRESH
  49 c7 86 a8 00 00 00 00 00 00 00  ; mov qword [r14+168], 0
  49 8b 86 b0 00 00 00  ; mov rax, [r14+176]
  49 89 86 98 00 00 00  ; mov [r14+152], rax
  49 8b 86 b8 00 00 00  ; mov rax, [r14+184]
  49 89 86 90 00 00 00  ; mov [r14+144], rax
  49 8b 86 c0 00 00 00  ; mov rax, [r14+192]
  49 89 86 a0 00 00 00  ; mov [r14+160], rax
  be 80 10 50 00  ; mov rsi, 0x501080
  bf 00 10 50 00  ; mov rdi, 0x501000
  48 8b 06  ; mov rax, [rsi+0]
  48 89 07  ; mov [rdi+0], rax
  48 8b 46 08  ; mov rax, [rsi+8]
  48 89 47 08  ; mov [rdi+8], rax
  48 8b 46 10  ; mov rax, [rsi+16]
  48 89 47 10  ; mov [rdi+16], rax
  48 8b 46 18  ; mov rax, [rsi+24]
  48 89 47 18  ; mov [rdi+24], rax
  ret
:NT_FRESH
  49 8b 76 08  ; mov rsi, [r14+8]
  49 8b 3e  ; mov rdi, [r14+0]
:NT_WS
  48 39 fe  ; alu39 rsi, rdi
  jae.rel  ; -> NT_EOF
  %NT_EOF
  0f b6 06  ; movzx rax, byte [rsi+None+0]
  3c 20  ; cmp al, 32
  je.rel  ; -> NT_ADV
  %NT_ADV
  3c 09  ; cmp al, 9
  je.rel  ; -> NT_ADV
  %NT_ADV
  3c 0d  ; cmp al, 13
  je.rel  ; -> NT_ADV
  %NT_ADV
  3c 0a  ; cmp al, 10
  jne.rel  ; -> NT_NOWS
  %NT_NOWS
  49 8b 4e 10  ; mov rcx, [r14+16]
  48 83 c1 01  ; alu0 rcx, 1
  49 89 4e 10  ; mov [r14+16], rcx
:NT_ADV
  48 83 c6 01  ; alu0 rsi, 1
  jmp.rel  ; -> NT_WS
  %NT_WS
:NT_EOF
  49 89 76 08  ; mov [r14+8], rsi
  49 c7 86 98 00 00 00 00 00 00 00  ; mov qword [r14+152], 0
  ret
:NT_NOWS
  b9 00 10 50 00  ; mov rcx, 0x501000
  48 31 c0  ; alu31 rax, rax
  48 89 01  ; mov [rcx+0], rax
  48 89 41 08  ; mov [rcx+8], rax
  48 89 41 10  ; mov [rcx+16], rax
  48 89 41 18  ; mov [rcx+24], rax
  49 c7 86 08 01 00 00 00 00 00 00  ; mov qword [r14+264], 0
  0f b6 06  ; movzx rax, byte [rsi+None+0]
  3c 3d  ; cmp al, 61
  jne.rel  ; -> NT_NOTEQ
  %NT_NOTEQ
  48 83 c6 01  ; alu0 rsi, 1
  49 89 76 08  ; mov [r14+8], rsi
  49 c7 86 98 00 00 00 03 00 00 00  ; mov qword [r14+152], 3
  ret
:NT_NOTEQ
  3c 28  ; cmp al, 40
  jne.rel  ; -> NT_NOTLP
  %NT_NOTLP
  48 83 c6 01  ; alu0 rsi, 1
  49 89 76 08  ; mov [r14+8], rsi
  49 c7 86 98 00 00 00 05 00 00 00  ; mov qword [r14+152], 5
  ret
:NT_NOTLP
  3c 29  ; cmp al, 41
  jne.rel  ; -> NT_NOTRP
  %NT_NOTRP
  48 83 c6 01  ; alu0 rsi, 1
  49 89 76 08  ; mov [r14+8], rsi
  49 c7 86 98 00 00 00 06 00 00 00  ; mov qword [r14+152], 6
  ret
:NT_NOTRP
  3c 2a  ; cmp al, 42
  jne.rel  ; -> NT_NOTST
  %NT_NOTST
  48 83 c6 01  ; alu0 rsi, 1
  49 89 76 08  ; mov [r14+8], rsi
  49 c7 86 98 00 00 00 08 00 00 00  ; mov qword [r14+152], 8
  ret
:NT_NOTST
  3c 22  ; cmp al, 34
  jne.rel  ; -> NT_NOTSTR
  %NT_NOTSTR
  49 89 76 08  ; mov [r14+8], rsi
  49 c7 86 98 00 00 00 04 00 00 00  ; mov qword [r14+152], 4
  ret
:NT_NOTSTR
  3c 2d  ; cmp al, 45
  jne.rel  ; -> NT_NOTNEG
  %NT_NOTNEG
  48 83 c6 01  ; alu0 rsi, 1
  48 39 fe  ; alu39 rsi, rdi
  jae.rel  ; -> ERR_CHAR
  %ERR_CHAR
  0f b6 06  ; movzx rax, byte [rsi+None+0]
  48 8d 48 d0  ; lea rcx, [rax+None+-48]
  48 83 f9 0a  ; alu7 rcx, 10
  jae.rel  ; -> ERR_CHAR
  %ERR_CHAR
  49 c7 86 08 01 00 00 01 00 00 00  ; mov qword [r14+264], 1
  jmp.rel  ; -> NT_NUM
  %NT_NUM
:NT_NOTNEG
  48 8d 48 d0  ; lea rcx, [rax+None+-48]
  48 83 f9 0a  ; alu7 rcx, 10
  jb.rel  ; -> NT_NUM
  %NT_NUM
  call.rel  ; -> IS_ID_START
  %IS_ID_START
  test.rax.rax
  je.rel  ; -> ERR_CHAR
  %ERR_CHAR
  41 b8 00 10 50 00  ; mov r8, 0x501000
  4d 31 c9  ; alu31 r9, r9
:NT_IDL
  48 39 fe  ; alu39 rsi, rdi
  jae.rel  ; -> NT_IDD
  %NT_IDD
  0f b6 06  ; movzx rax, byte [rsi+None+0]
  call.rel  ; -> IS_ID_CONT
  %IS_ID_CONT
  test.rax.rax
  je.rel  ; -> NT_IDD
  %NT_IDD
  49 83 f9 1f  ; alu7 r9, 31
  jae.rel  ; -> ERR_CAP
  %ERR_CAP
  0f b6 06  ; movzx rax, byte [rsi+None+0]
  43 88 04 08  ; mov [r8+0], raxb
  49 83 c1 01  ; alu0 r9, 1
  48 83 c6 01  ; alu0 rsi, 1
  jmp.rel  ; -> NT_IDL
  %NT_IDL
:NT_IDD
  49 89 76 08  ; mov [r14+8], rsi
  4d 89 8e 90 00 00 00  ; mov [r14+144], r9
  49 c7 86 98 00 00 00 01 00 00 00  ; mov qword [r14+152], 1
  call.rel  ; -> LOOKUP_KW
  %LOOKUP_KW
  48 83 f8 53  ; alu7 rax, 83
  jne.rel  ; -> NT_RET
  %NT_RET
  49 8b 76 08  ; mov rsi, [r14+8]
  49 8b 3e  ; mov rdi, [r14+0]
:NT_NOTE_L
  48 39 fe  ; alu39 rsi, rdi
  jae.rel  ; -> NT_NOTE_D
  %NT_NOTE_D
  0f b6 06  ; movzx rax, byte [rsi+None+0]
  48 83 c6 01  ; alu0 rsi, 1
  3c 0a  ; cmp al, 10
  jne.rel  ; -> NT_NOTE_L
  %NT_NOTE_L
  49 8b 4e 10  ; mov rcx, [r14+16]
  48 83 c1 01  ; alu0 rcx, 1
  49 89 4e 10  ; mov [r14+16], rcx
:NT_NOTE_D
  49 89 76 08  ; mov [r14+8], rsi
  jmp.rel  ; -> NT_FRESH
  %NT_FRESH
:NT_RET
  ret
:NT_NUM
  push.rbx
  48 31 db  ; alu31 rbx, rbx
  0f b6 06  ; movzx rax, byte [rsi+None+0]
  3c 30  ; cmp al, 48
  jne.rel  ; -> NT_DEC
  %NT_DEC
  48 8d 4e 01  ; lea rcx, [rsi+None+1]
  48 39 f9  ; alu39 rcx, rdi
  jae.rel  ; -> NT_DEC
  %NT_DEC
  0f b6 01  ; movzx rax, byte [rcx+None+0]
  48 83 c8 20  ; alu1 rax, 32
  3c 78  ; cmp al, 120
  jne.rel  ; -> NT_DEC
  %NT_DEC
  48 83 c6 02  ; alu0 rsi, 2
:NT_HEXL
  48 39 fe  ; alu39 rsi, rdi
  jae.rel  ; -> NT_NUMD
  %NT_NUMD
  0f b6 06  ; movzx rax, byte [rsi+None+0]
  48 8d 48 d0  ; lea rcx, [rax+None+-48]
  48 83 f9 0a  ; alu7 rcx, 10
  jb.rel  ; -> NT_HD
  %NT_HD
  48 83 c8 20  ; alu1 rax, 32
  48 8d 48 a9  ; lea rcx, [rax+None+-87]
  48 83 f9 0a  ; alu7 rcx, 10
  jb.rel  ; -> NT_NUMD
  %NT_NUMD
  48 83 f9 10  ; alu7 rcx, 16
  jae.rel  ; -> NT_NUMD
  %NT_NUMD
:NT_HD
  48 c1 e3 04  ; shl rbx, 4
  48 09 cb  ; alu9 rbx, rcx
  48 83 c6 01  ; alu0 rsi, 1
  jmp.rel  ; -> NT_HEXL
  %NT_HEXL
:NT_DEC
:NT_DECL
  48 39 fe  ; alu39 rsi, rdi
  jae.rel  ; -> NT_NUMD
  %NT_NUMD
  0f b6 06  ; movzx rax, byte [rsi+None+0]
  48 8d 48 d0  ; lea rcx, [rax+None+-48]
  48 83 f9 0a  ; alu7 rcx, 10
  jae.rel  ; -> NT_NUMD
  %NT_NUMD
  48 6b db 0a  ; imul rbx, rbx, 10
  48 01 cb  ; alu1 rbx, rcx
  48 83 c6 01  ; alu0 rsi, 1
  jmp.rel  ; -> NT_DECL
  %NT_DECL
:NT_NUMD
  49 89 76 08  ; mov [r14+8], rsi
  49 8b 86 08 01 00 00  ; mov rax, [r14+264]
  test.rax.rax
  je.rel  ; -> NT_NUMP
  %NT_NUMP
  48 f7 db  ; neg rbx
  49 c7 86 98 00 00 00 07 00 00 00  ; mov qword [r14+152], 7
  49 89 9e a0 00 00 00  ; mov [r14+160], rbx
  pop.rbx
  ret
:NT_NUMP
  49 c7 86 98 00 00 00 02 00 00 00  ; mov qword [r14+152], 2
  49 89 9e a0 00 00 00  ; mov [r14+160], rbx
  pop.rbx
  ret
:IS_ID_START
  3c 5f  ; cmp al, 95
  je.rel  ; -> IS_Y
  %IS_Y
  48 8d 48 bf  ; lea rcx, [rax+None+-65]
  48 83 f9 1a  ; alu7 rcx, 26
  jb.rel  ; -> IS_Y
  %IS_Y
  48 8d 48 9f  ; lea rcx, [rax+None+-97]
  48 83 f9 1a  ; alu7 rcx, 26
  jb.rel  ; -> IS_Y
  %IS_Y
  48 31 c0  ; alu31 rax, rax
  ret
:IS_ID_CONT
  3c 5f  ; cmp al, 95
  je.rel  ; -> IS_Y
  %IS_Y
  48 8d 48 d0  ; lea rcx, [rax+None+-48]
  48 83 f9 0a  ; alu7 rcx, 10
  jb.rel  ; -> IS_Y
  %IS_Y
  48 8d 48 bf  ; lea rcx, [rax+None+-65]
  48 83 f9 1a  ; alu7 rcx, 26
  jb.rel  ; -> IS_Y
  %IS_Y
  48 8d 48 9f  ; lea rcx, [rax+None+-97]
  48 83 f9 1a  ; alu7 rcx, 26
  jb.rel  ; -> IS_Y
  %IS_Y
  48 31 c0  ; alu31 rax, rax
  ret
:IS_Y
  b8 01 00 00 00  ; mov rax, 0x1
  ret
:TOK_EQ_STR
  be 00 10 50 00  ; mov rsi, 0x501000
  48 31 c9  ; alu31 rcx, rcx
:TES_L
  0f b6 04 0e  ; movzx rax, byte [rsi+rcx+0]
  0f b6 14 0f  ; movzx rdx, byte [rdi+rcx+0]
  48 39 d0  ; alu39 rax, rdx
  jne.rel  ; -> TES_N
  %TES_N
  test.rax.rax
  je.rel  ; -> TES_Y
  %TES_Y
  48 83 c1 01  ; alu0 rcx, 1
  jmp.rel  ; -> TES_L
  %TES_L
:TES_Y
  b8 01 00 00 00  ; mov rax, 0x1
  ret
:TES_N
  48 31 c0  ; alu31 rax, rax
  ret
:LOOKUP_KW
  48 8d 35  ; lea rsi, [rip+KWTAB]
  %KWTAB
  bf 00 10 50 00  ; mov rdi, 0x501000
:LKW_L
  48 8b 06  ; mov rax, [rsi+0]
  test.rax.rax
  je.rel  ; -> LKW_MISS
  %LKW_MISS
  48 8b 0f  ; mov rcx, [rdi+0]
  48 39 c8  ; alu39 rax, rcx
  jne.rel  ; -> LKW_NX
  %LKW_NX
  48 8b 46 08  ; mov rax, [rsi+8]
  48 8b 4f 08  ; mov rcx, [rdi+8]
  48 39 c8  ; alu39 rax, rcx
  jne.rel  ; -> LKW_NX
  %LKW_NX
  48 8b 46 10  ; mov rax, [rsi+16]
  ret
:LKW_NX
  48 83 c6 18  ; alu0 rsi, 24
  jmp.rel  ; -> LKW_L
  %LKW_L
:LKW_MISS
  48 31 c0  ; alu31 rax, rax
  ret
:SEARCH32
  bf 00 10 50 00  ; mov rdi, 0x501000
  48 31 d2  ; alu31 rdx, rdx
:S32_L
  48 39 ca  ; alu39 rdx, rcx
  jae.rel  ; -> S32_M
  %S32_M
  4c 8b 00  ; mov r8, [rax+0]
  4c 8b 0f  ; mov r9, [rdi+0]
  4d 39 c8  ; alu39 r8, r9
  jne.rel  ; -> S32_N
  %S32_N
  4c 8b 40 08  ; mov r8, [rax+8]
  4c 8b 4f 08  ; mov r9, [rdi+8]
  4d 39 c8  ; alu39 r8, r9
  jne.rel  ; -> S32_N
  %S32_N
  4c 8b 40 10  ; mov r8, [rax+16]
  4c 8b 4f 10  ; mov r9, [rdi+16]
  4d 39 c8  ; alu39 r8, r9
  jne.rel  ; -> S32_N
  %S32_N
  4c 8b 40 18  ; mov r8, [rax+24]
  4c 8b 4f 18  ; mov r9, [rdi+24]
  4d 39 c8  ; alu39 r8, r9
  je.rel  ; -> S32_H
  %S32_H
:S32_N
  48 83 c0 40  ; alu0 rax, 64
  48 83 c2 01  ; alu0 rdx, 1
  jmp.rel  ; -> S32_L
  %S32_L
:S32_M
  48 31 c0  ; alu31 rax, rax
:S32_H
  ret
:COPY_TOK32
  be 00 10 50 00  ; mov rsi, 0x501000
  48 8b 06  ; mov rax, [rsi+0]
  48 89 07  ; mov [rdi+0], rax
  48 8b 46 08  ; mov rax, [rsi+8]
  48 89 47 08  ; mov [rdi+8], rax
  48 8b 46 10  ; mov rax, [rsi+16]
  48 89 47 10  ; mov [rdi+16], rax
  48 8b 46 18  ; mov rax, [rsi+24]
  48 89 47 18  ; mov [rdi+24], rax
  ret
:FIND_G
  b8 00 00 55 00  ; mov rax, 0x550000
  49 8b 4e 20  ; mov rcx, [r14+32]
  jmp.rel  ; -> SEARCH32
  %SEARCH32
:FIND_F
  b8 00 00 56 00  ; mov rax, 0x560000
  49 8b 4e 28  ; mov rcx, [r14+40]
  jmp.rel  ; -> SEARCH32
  %SEARCH32
:FIND_L
  b8 00 00 58 00  ; mov rax, 0x580000
  49 8b 4e 30  ; mov rcx, [r14+48]
  jmp.rel  ; -> SEARCH32
  %SEARCH32
:ELEM_SHIFT
  48 83 f8 01  ; alu7 rax, 1
  je.rel  ; -> ES_0
  %ES_0
  48 83 f8 02  ; alu7 rax, 2
  je.rel  ; -> ES_0
  %ES_0
  48 83 f8 06  ; alu7 rax, 6
  je.rel  ; -> ES_0
  %ES_0
  48 83 f8 03  ; alu7 rax, 3
  je.rel  ; -> ES_1
  %ES_1
  48 83 f8 07  ; alu7 rax, 7
  je.rel  ; -> ES_1
  %ES_1
  48 83 f8 04  ; alu7 rax, 4
  je.rel  ; -> ES_2
  %ES_2
  48 83 f8 08  ; alu7 rax, 8
  je.rel  ; -> ES_2
  %ES_2
  b8 03 00 00 00  ; mov rax, 0x3
  ret
:ES_2
  b8 02 00 00 00  ; mov rax, 0x2
  ret
:ES_1
  b8 01 00 00 00  ; mov rax, 0x1
  ret
:ES_0
  xor.rax32
  ret
:TYPE_WIDTH
  48 83 f8 01  ; alu7 rax, 1
  je.rel  ; -> TW_1
  %TW_1
  48 83 f8 02  ; alu7 rax, 2
  je.rel  ; -> TW_8
  %TW_8
  48 83 f8 06  ; alu7 rax, 6
  je.rel  ; -> TW_8
  %TW_8
  48 83 f8 03  ; alu7 rax, 3
  je.rel  ; -> TW_16
  %TW_16
  48 83 f8 07  ; alu7 rax, 7
  je.rel  ; -> TW_16
  %TW_16
  48 83 f8 04  ; alu7 rax, 4
  je.rel  ; -> TW_32
  %TW_32
  48 83 f8 08  ; alu7 rax, 8
  je.rel  ; -> TW_32
  %TW_32
  b8 40 00 00 00  ; mov rax, 0x40
  ret
:TW_32
  b8 20 00 00 00  ; mov rax, 0x20
  ret
:TW_16
  b8 10 00 00 00  ; mov rax, 0x10
  ret
:TW_8
  b8 08 00 00 00  ; mov rax, 0x8
  ret
:TW_1
  b8 01 00 00 00  ; mov rax, 0x1
  ret
:TYPE_SIGNED
  48 83 f8 06  ; alu7 rax, 6
  jb.rel  ; -> TS_N
  %TS_N
  48 83 f8 09  ; alu7 rax, 9
  ja.rel  ; -> TS_N
  %TS_N
  b8 01 00 00 00  ; mov rax, 0x1
  ret
:TS_N
  48 31 c0  ; alu31 rax, rax
  ret
:READ_TEXT_LIT
  49 8b 76 08  ; mov rsi, [r14+8]
  49 8b 3e  ; mov rdi, [r14+0]
  0f b6 06  ; movzx rax, byte [rsi+None+0]
  3c 22  ; cmp al, 34
  jne.rel  ; -> ERR_TEXT
  %ERR_TEXT
  48 83 c6 01  ; alu0 rsi, 1
  4d 8b 46 50  ; mov r8, [r14+80]
  push.r8
  41 b9 00 00 51 00  ; mov r9, 0x510000
:RTL_L
  48 39 fe  ; alu39 rsi, rdi
  jae.rel  ; -> ERR_TEXT
  %ERR_TEXT
  0f b6 06  ; movzx rax, byte [rsi+None+0]
  48 83 c6 01  ; alu0 rsi, 1
  3c 22  ; cmp al, 34
  je.rel  ; -> RTL_D
  %RTL_D
  3c 5c  ; cmp al, 92
  jne.rel  ; -> RTL_PUT
  %RTL_PUT
  48 39 fe  ; alu39 rsi, rdi
  jae.rel  ; -> ERR_TEXT
  %ERR_TEXT
  0f b6 06  ; movzx rax, byte [rsi+None+0]
  48 83 c6 01  ; alu0 rsi, 1
  3c 6e  ; cmp al, 110
  jne.rel  ; -> RTL_T
  %RTL_T
  b8 0a 00 00 00  ; mov rax, 0xa
  jmp.rel  ; -> RTL_PUT
  %RTL_PUT
:RTL_T
  3c 74  ; cmp al, 116
  jne.rel  ; -> RTL_R
  %RTL_R
  b8 09 00 00 00  ; mov rax, 0x9
  jmp.rel  ; -> RTL_PUT
  %RTL_PUT
:RTL_R
  3c 72  ; cmp al, 114
  jne.rel  ; -> RTL_0
  %RTL_0
  b8 0d 00 00 00  ; mov rax, 0xd
  jmp.rel  ; -> RTL_PUT
  %RTL_PUT
:RTL_0
  3c 30  ; cmp al, 48
  jne.rel  ; -> RTL_PUT
  %RTL_PUT
  48 31 c0  ; alu31 rax, rax
:RTL_PUT
  49 81 f8 00 00 04 00  ; alu7 r8, 262144
  jae.rel  ; -> ERR_CAP
  %ERR_CAP
  43 88 04 01  ; mov [r9+0], raxb
  49 83 c0 01  ; alu0 r8, 1
  jmp.rel  ; -> RTL_L
  %RTL_L
:RTL_D
  49 89 76 08  ; mov [r14+8], rsi
  4d 89 46 50  ; mov [r14+80], r8
  pop.rax
  mov.rdx.r8
  48 29 c2  ; alu29 rdx, rax
  ret
:NAMES_PASS
:NP_L
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  test.rax.rax
  je.rel  ; -> NP_DONE
  %NP_DONE
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> NP_L
  %NP_L
  call.rel  ; -> LOOKUP_KW
  %LOOKUP_KW
  48 83 f8 4e  ; alu7 rax, 78
  je.rel  ; -> NP_GLOBAL
  %NP_GLOBAL
  48 83 f8 4f  ; alu7 rax, 79
  je.rel  ; -> NP_TEXT
  %NP_TEXT
  48 83 f8 40  ; alu7 rax, 64
  je.rel  ; -> NP_FN
  %NP_FN
  jmp.rel  ; -> NP_L
  %NP_L
:NP_GLOBAL
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> ERR_SYN
  %ERR_SYN
  call.rel  ; -> FIND_G
  %FIND_G
  test.rax.rax
  jne.rel  ; -> ERR_DUP
  %ERR_DUP
  49 8b 4e 20  ; mov rcx, [r14+32]
  48 81 f9 00 04 00 00  ; alu7 rcx, 1024
  jae.rel  ; -> ERR_CAP
  %ERR_CAP
  48 6b f9 40  ; imul rdi, rcx, 64
  48 81 c7 00 00 55 00  ; alu0 rdi, 5570560
  48 83 c1 01  ; alu0 rcx, 1
  49 89 4e 20  ; mov [r14+32], rcx
  push.rdi
  call.rel  ; -> COPY_TOK32
  %COPY_TOK32
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> ERR_SYN
  %ERR_SYN
  call.rel  ; -> LOOKUP_KW
  %LOOKUP_KW
  48 83 f8 01  ; alu7 rax, 1
  jb.rel  ; -> ERR_TYPE
  %ERR_TYPE
  48 83 f8 09  ; alu7 rax, 9
  ja.rel  ; -> ERR_TYPE
  %ERR_TYPE
  pop.rdi
  push.rdi
  89 47 24  ; mov [rdi+36], raxd
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 08  ; alu7 rax, 8
  je.rel  ; -> NPG_POOL
  %NPG_POOL
  48 83 f8 02  ; alu7 rax, 2
  jne.rel  ; -> ERR_SYN
  %ERR_SYN
  49 8b 9e a0 00 00 00  ; mov rbx, [r14+160]
  pop.rdi
  c7 47 20 01 00 00 00  ; mov dword [rdi+32], 1
  48 89 5f 28  ; mov [rdi+40], rbx
  49 8b 4e 58  ; mov rcx, [r14+88]
  48 8d 91 00 00 80 10  ; lea rdx, [rcx+None+276824064]
  48 89 57 30  ; mov [rdi+48], rdx
  8b 47 24  ; mov raxd, [rdi+36]
  call.rel  ; -> ELEM_SHIFT
  %ELEM_SHIFT
  push.rcx
  mov.rcx.rax
  48 d3 e3  ; shl rbx, cl
  pop.rcx
  48 83 c3 07  ; alu0 rbx, 7
  48 83 e3 f8  ; alu4 rbx, -8
  48 01 d9  ; alu1 rcx, rbx
  49 89 4e 58  ; mov [r14+88], rcx
  jmp.rel  ; -> NP_L
  %NP_L
:NPG_POOL
  pop.rdi
  c7 47 20 02 00 00 00  ; mov dword [rdi+32], 2
  48 c7 47 28 00 00 00 00  ; mov qword [rdi+40], 0
  49 8b 4e 58  ; mov rcx, [r14+88]
  48 8d 91 00 00 80 10  ; lea rdx, [rcx+None+276824064]
  48 89 57 30  ; mov [rdi+48], rdx
  48 83 c1 10  ; alu0 rcx, 16
  49 89 4e 58  ; mov [r14+88], rcx
  jmp.rel  ; -> NP_L
  %NP_L
:NP_TEXT
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> ERR_SYN
  %ERR_SYN
  call.rel  ; -> FIND_G
  %FIND_G
  test.rax.rax
  jne.rel  ; -> ERR_DUP
  %ERR_DUP
  49 8b 4e 20  ; mov rcx, [r14+32]
  48 81 f9 00 04 00 00  ; alu7 rcx, 1024
  jae.rel  ; -> ERR_CAP
  %ERR_CAP
  48 6b f9 40  ; imul rdi, rcx, 64
  48 81 c7 00 00 55 00  ; alu0 rdi, 5570560
  48 83 c1 01  ; alu0 rcx, 1
  49 89 4e 20  ; mov [r14+32], rcx
  push.rdi
  call.rel  ; -> COPY_TOK32
  %COPY_TOK32
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 04  ; alu7 rax, 4
  jne.rel  ; -> ERR_TEXT
  %ERR_TEXT
  call.rel  ; -> READ_TEXT_LIT
  %READ_TEXT_LIT
  pop.rdi
  c7 47 20 03 00 00 00  ; mov dword [rdi+32], 3
  c7 47 24 02 00 00 00  ; mov dword [rdi+36], 2
  48 89 57 28  ; mov [rdi+40], rdx
  48 89 47 30  ; mov [rdi+48], rax
  jmp.rel  ; -> NP_L
  %NP_L
:NP_FN
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> ERR_SYN
  %ERR_SYN
  call.rel  ; -> FIND_F
  %FIND_F
  test.rax.rax
  jne.rel  ; -> ERR_DUP
  %ERR_DUP
  49 8b 4e 28  ; mov rcx, [r14+40]
  48 81 f9 00 08 00 00  ; alu7 rcx, 2048
  jae.rel  ; -> ERR_CAP
  %ERR_CAP
  mov.rbx.rcx
  48 6b f9 40  ; imul rdi, rcx, 64
  48 81 c7 00 00 56 00  ; alu0 rdi, 5636096
  48 83 c1 01  ; alu0 rcx, 1
  49 89 4e 28  ; mov [r14+40], rcx
  push.rdi
  call.rel  ; -> COPY_TOK32
  %COPY_TOK32
  48 8d 3d  ; lea rdi, [rip+S_MAIN]
  %S_MAIN
  call.rel  ; -> TOK_EQ_STR
  %TOK_EQ_STR
  test.rax.rax
  je.rel  ; -> NPF_ARGS
  %NPF_ARGS
  49 89 5e 78  ; mov [r14+120], rbx
:NPF_ARGS
  48 31 db  ; alu31 rbx, rbx
:NPF_AL
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> ERR_SYN
  %ERR_SYN
  call.rel  ; -> LOOKUP_KW
  %LOOKUP_KW
  48 83 f8 41  ; alu7 rax, 65
  je.rel  ; -> NPF_RET
  %NPF_RET
  48 83 fb 06  ; alu7 rbx, 6
  jae.rel  ; -> ERR_CAP
  %ERR_CAP
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> ERR_SYN
  %ERR_SYN
  call.rel  ; -> LOOKUP_KW
  %LOOKUP_KW
  48 83 f8 01  ; alu7 rax, 1
  jb.rel  ; -> ERR_TYPE
  %ERR_TYPE
  48 83 f8 09  ; alu7 rax, 9
  ja.rel  ; -> ERR_TYPE
  %ERR_TYPE
  48 8b 3c 24  ; mov rdi, [rsp+0]
  88 44 1f 30  ; mov [rdi+48], raxb
  48 83 c3 01  ; alu0 rbx, 1
  jmp.rel  ; -> NPF_AL
  %NPF_AL
:NPF_RET
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> ERR_SYN
  %ERR_SYN
  call.rel  ; -> LOOKUP_KW
  %LOOKUP_KW
  48 83 f8 01  ; alu7 rax, 1
  jb.rel  ; -> ERR_TYPE
  %ERR_TYPE
  48 83 f8 0a  ; alu7 rax, 10
  ja.rel  ; -> ERR_TYPE
  %ERR_TYPE
  pop.rdi
  89 47 20  ; mov [rdi+32], raxd
  89 5f 24  ; mov [rdi+36], rbxd
  bb 01 00 00 00  ; mov rbx, 0x1
:NPF_SK
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  test.rax.rax
  je.rel  ; -> ERR_SYN
  %ERR_SYN
  48 83 f8 04  ; alu7 rax, 4
  jne.rel  ; -> NPF_SK1
  %NPF_SK1
  call.rel  ; -> READ_TEXT_LIT
  %READ_TEXT_LIT
  jmp.rel  ; -> NPF_SK
  %NPF_SK
:NPF_SK1
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> NPF_SK
  %NPF_SK
  call.rel  ; -> LOOKUP_KW
  %LOOKUP_KW
  48 83 f8 43  ; alu7 rax, 67
  je.rel  ; -> NPF_INC
  %NPF_INC
  48 83 f8 45  ; alu7 rax, 69
  je.rel  ; -> NPF_INC
  %NPF_INC
  48 83 f8 47  ; alu7 rax, 71
  je.rel  ; -> NPF_INC
  %NPF_INC
  48 83 f8 42  ; alu7 rax, 66
  jne.rel  ; -> NPF_SK
  %NPF_SK
  48 83 eb 01  ; alu5 rbx, 1
  test.rbx.rbx
  jne.rel  ; -> NPF_SK
  %NPF_SK
  jmp.rel  ; -> NP_L
  %NP_L
:NPF_INC
  48 83 c3 01  ; alu0 rbx, 1
  jmp.rel  ; -> NPF_SK
  %NPF_SK
:NP_DONE
  ret
:EMIT_PROLOG_BIN
  48 8d 35  ; lea rsi, [rip+OUT_ELF_HDR]
  %OUT_ELF_HDR
  b9 b0 00 00 00  ; mov rcx, 0xb0
  call.rel  ; -> EMIT_BUF
  %EMIT_BUF
  48 8d 35  ; lea rsi, [rip+H_START1]
  %H_START1
  b9 49 00 00 00  ; mov ecx, 73
  call.rel  ; -> EMIT_BUF
  %EMIT_BUF
  b8 e8 00 00 00  ; mov rax, 0xe8
  call.rel  ; -> EMIT_B
  %EMIT_B
  49 8b 4e 18  ; mov rcx, [r14+24]
  49 8b 56 78  ; mov rdx, [r14+120]
  call.rel  ; -> ADD_CFIX
  %ADD_CFIX
  xor.rax32
  call.rel  ; -> EMIT_W
  %EMIT_W
  48 8d 35  ; lea rsi, [rip+H_EXIT]
  %H_EXIT
  b9 09 00 00 00  ; mov rcx, 0x9
  call.rel  ; -> EMIT_BUF
  %EMIT_BUF
  49 8b 46 18  ; mov rax, [r14+24]
  49 89 86 d8 00 00 00  ; mov [r14+216], rax
  bb 01 00 00 00  ; mov rbx, 0x1
:ET_STUB
  48 83 fb 08  ; alu7 rbx, 8
  jae.rel  ; -> ET_DONE
  %ET_DONE
  b8 bf 00 00 00  ; mov rax, 0xbf
  call.rel  ; -> EMIT_B
  %EMIT_B
  48 8d 43 64  ; lea rax, [rbx+None+100]
  call.rel  ; -> EMIT_W
  %EMIT_W
  b8 b8 00 00 00  ; mov rax, 0xb8
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 3c 00 00 00  ; mov rax, 0x3c
  call.rel  ; -> EMIT_W
  %EMIT_W
  b8 0f 00 00 00  ; mov rax, 0xf
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 05 00 00 00  ; mov rax, 0x5
  call.rel  ; -> EMIT_B
  %EMIT_B
  48 83 c3 01  ; alu0 rbx, 1
  jmp.rel  ; -> ET_STUB
  %ET_STUB
:ET_DONE
  49 8b 46 18  ; mov rax, [r14+24]
  49 89 86 e0 00 00 00  ; mov [r14+224], rax
  call.rel  ; -> EMIT_ENLARGE_HELPER
  %EMIT_ENLARGE_HELPER
  49 8b 46 18  ; mov rax, [r14+24]
  49 89 86 e8 00 00 00  ; mov [r14+232], rax
  call.rel  ; -> EMIT_ENVREAD_HELPER
  %EMIT_ENVREAD_HELPER
  ret
:ADD_CFIX
  49 8b 46 60  ; mov rax, [r14+96]
  48 81 f8 00 80 00 00  ; alu7 rax, 32768
  jae.rel  ; -> ERR_CAP
  %ERR_CAP
  4c 6b c0 10  ; imul r8, rax, 16
  49 81 c0 00 00 59 00  ; alu0 r8, 5832704
  49 89 08  ; mov [r8+0], rcx
  49 89 50 08  ; mov [r8+8], rdx
  48 83 c0 01  ; alu0 rax, 1
  49 89 46 60  ; mov [r14+96], rax
  ret
:ADD_TFIX
  49 8b 46 68  ; mov rax, [r14+104]
  48 81 f8 00 04 00 00  ; alu7 rax, 1024
  jae.rel  ; -> ERR_CAP
  %ERR_CAP
  4c 6b c0 10  ; imul r8, rax, 16
  49 81 c0 00 00 61 00  ; alu0 r8, 6356992
  49 89 08  ; mov [r8+0], rcx
  49 89 50 08  ; mov [r8+8], rdx
  48 83 c0 01  ; alu0 rax, 1
  49 89 46 68  ; mov [r14+104], rax
  ret
:CODE_PASS
:CP_L
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  test.rax.rax
  je.rel  ; -> CP_DONE
  %CP_DONE
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> ERR_SYN
  %ERR_SYN
  call.rel  ; -> LOOKUP_KW
  %LOOKUP_KW
  48 83 f8 4e  ; alu7 rax, 78
  je.rel  ; -> CP_SK_GLOBAL
  %CP_SK_GLOBAL
  48 83 f8 4f  ; alu7 rax, 79
  je.rel  ; -> CP_SK_TEXT
  %CP_SK_TEXT
  48 83 f8 40  ; alu7 rax, 64
  je.rel  ; -> CP_FN
  %CP_FN
  jmp.rel  ; -> ERR_SYN
  %ERR_SYN
:CP_SK_GLOBAL
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  jmp.rel  ; -> CP_L
  %CP_L
:CP_SK_TEXT
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  call.rel  ; -> READ_TEXT_LIT
  %READ_TEXT_LIT
  jmp.rel  ; -> CP_L
  %CP_L
:CP_FN
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  call.rel  ; -> FIND_F
  %FIND_F
  test.rax.rax
  je.rel  ; -> ERR_UNDEF
  %ERR_UNDEF
  49 89 96 f8 00 00 00  ; mov [r14+248], rdx
  49 89 46 70  ; mov [r14+112], rax
  mov.rbx.rax
  49 8b 4e 18  ; mov rcx, [r14+24]
  48 89 4b 28  ; mov [rbx+40], rcx
  8b 43 20  ; mov raxd, [rbx+32]
  49 89 46 70  ; mov [r14+112], rax
  49 c7 46 30 00 00 00 00  ; mov qword [r14+48], 0
  49 c7 46 38 00 00 00 00  ; mov qword [r14+56], 0
  49 c7 46 40 00 00 00 00  ; mov qword [r14+64], 0
  49 c7 46 48 00 00 00 00  ; mov qword [r14+72], 0
  4d 31 e4  ; alu31 r12, r12
:CPF_PL
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> ERR_SYN
  %ERR_SYN
  call.rel  ; -> LOOKUP_KW
  %LOOKUP_KW
  48 83 f8 41  ; alu7 rax, 65
  je.rel  ; -> CPF_RET
  %CPF_RET
  49 8b 4e 30  ; mov rcx, [r14+48]
  48 6b f9 40  ; imul rdi, rcx, 64
  48 81 c7 00 00 58 00  ; alu0 rdi, 5767168
  48 83 c1 01  ; alu0 rcx, 1
  49 89 4e 30  ; mov [r14+48], rcx
  push.rdi
  call.rel  ; -> COPY_TOK32
  %COPY_TOK32
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  call.rel  ; -> LOOKUP_KW
  %LOOKUP_KW
  pop.rdi
  89 47 20  ; mov [rdi+32], raxd
  44 89 67 24  ; mov [rdi+36], r12d
  c7 47 28 00 00 00 00  ; mov dword [rdi+40], 0
  49 83 c4 01  ; alu0 r12, 1
  4d 89 66 38  ; mov [r14+56], r12
  jmp.rel  ; -> CPF_PL
  %CPF_PL
:CPF_RET
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  48 8d 35  ; lea rsi, [rip+H_FNPRO]
  %H_FNPRO
  b9 0e 00 00 00  ; mov rcx, 0xe
  call.rel  ; -> EMIT_BUF
  %EMIT_BUF
  b8 82 00 00 00  ; mov rax, 0x82
  bf 06 00 00 00  ; mov rdi, 0x6
  call.rel  ; -> EM_JCC_TRAP
  %EM_JCC_TRAP
  48 8d 35  ; lea rsi, [rip+H_FNZERO]
  %H_FNZERO
  b9 0d 00 00 00  ; mov rcx, 0xd
  call.rel  ; -> EMIT_BUF
  %EMIT_BUF
  48 31 db  ; alu31 rbx, rbx
:CPF_CP
  4c 39 e3  ; alu39 rbx, r12
  jae.rel  ; -> CPF_BODY
  %CPF_BODY
  mov.rdx.r12
  48 29 da  ; alu29 rdx, rbx
  48 83 ea 01  ; alu5 rdx, 1
  48 c1 e2 03  ; shl rdx, 3
  48 83 c2 10  ; alu0 rdx, 16
  push.rdx
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 8b 00 00 00  ; mov rax, 0x8b
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 85 00 00 00  ; mov rax, 0x85
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rax
  call.rel  ; -> EMIT_W
  %EMIT_W
  mov.rax.rbx
  call.rel  ; -> EM_STORE_SLOT
  %EM_STORE_SLOT
  48 83 c3 01  ; alu0 rbx, 1
  jmp.rel  ; -> CPF_CP
  %CPF_CP
:CPF_BODY
  call.rel  ; -> PARSE_STMTS
  %PARSE_STMTS
  48 8d 35  ; lea rsi, [rip+H_FNEPI]
  %H_FNEPI
  b9 04 00 00 00  ; mov rcx, 0x4
  call.rel  ; -> EMIT_BUF
  %EMIT_BUF
  jmp.rel  ; -> CP_L
  %CP_L
:CP_DONE
  ret
:PARSE_STMTS
:PS_L
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  test.rax.rax
  je.rel  ; -> ERR_SYN
  %ERR_SYN
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> ERR_SYN
  %ERR_SYN
  call.rel  ; -> LOOKUP_KW
  %LOOKUP_KW
  48 83 f8 42  ; alu7 rax, 66
  je.rel  ; -> PS_END
  %PS_END
  48 83 f8 44  ; alu7 rax, 68
  je.rel  ; -> PS_ELSE
  %PS_ELSE
  48 83 f8 43  ; alu7 rax, 67
  je.rel  ; -> PS_IF
  %PS_IF
  48 83 f8 45  ; alu7 rax, 69
  je.rel  ; -> PS_WHILE
  %PS_WHILE
  48 83 f8 47  ; alu7 rax, 71
  je.rel  ; -> PS_FOR
  %PS_FOR
  48 83 f8 48  ; alu7 rax, 72
  je.rel  ; -> PS_RET
  %PS_RET
  48 83 f8 50  ; alu7 rax, 80
  je.rel  ; -> PS_PUT
  %PS_PUT
  48 83 f8 52  ; alu7 rax, 82
  je.rel  ; -> PS_EXIT
  %PS_EXIT
  48 83 ec 20  ; alu5 rsp, 32
  be 00 10 50 00  ; mov rsi, 0x501000
  48 8b 06  ; mov rax, [rsi+0]
  48 89 04 24  ; mov [rsp+0], rax
  48 8b 46 08  ; mov rax, [rsi+8]
  48 89 44 24 08  ; mov [rsp+8], rax
  48 8b 46 10  ; mov rax, [rsi+16]
  48 89 44 24 10  ; mov [rsp+16], rax
  48 8b 46 18  ; mov rax, [rsi+24]
  48 89 44 24 18  ; mov [rsp+24], rax
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 03  ; alu7 rax, 3
  je.rel  ; -> PS_ASSIGN
  %PS_ASSIGN
  call.rel  ; -> PUSHBACK
  %PUSHBACK
  bf 00 10 50 00  ; mov rdi, 0x501000
  48 8b 04 24  ; mov rax, [rsp+0]
  48 89 07  ; mov [rdi+0], rax
  48 8b 44 24 08  ; mov rax, [rsp+8]
  48 89 47 08  ; mov [rdi+8], rax
  48 8b 44 24 10  ; mov rax, [rsp+16]
  48 89 47 10  ; mov [rdi+16], rax
  48 8b 44 24 18  ; mov rax, [rsp+24]
  48 89 47 18  ; mov [rdi+24], rax
  48 83 c4 20  ; alu0 rsp, 32
  call.rel  ; -> FIND_F
  %FIND_F
  test.rax.rax
  je.rel  ; -> ERR_UNDEF
  %ERR_UNDEF
  push.rax
  push.rdx
  49 c7 86 80 00 00 00 00 00 00 00  ; mov qword [r14+128], 0
  mov.rbx.rax
  44 8b 63 24  ; mov r12d, [rbx+36]
  call.rel  ; -> EMIT_DIRECT_CALL
  %EMIT_DIRECT_CALL
  pop.rdx
  pop.rax
  jmp.rel  ; -> PS_L
  %PS_L
:EMIT_DIRECT_CALL
  push.rdx
  push.rbx
  push.r12
  4d 31 ed  ; alu31 r13, r13
:EDC_AL
  4c 8b 24 24  ; mov r12, [rsp+0]
  4d 39 e5  ; alu39 r13, r12
  jae.rel  ; -> EDC_DO
  %EDC_DO
  48 8b 5c 24 08  ; mov rbx, [rsp+8]
  42 0f b6 7c 2b 30  ; movzx rdi, byte [rbx+r13+48]
  push.r13
  call.rel  ; -> COMPILE_EXPR
  %COMPILE_EXPR
  b8 50 00 00 00  ; mov rax, 0x50
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.r13
  49 83 c5 01  ; alu0 r13, 1
  jmp.rel  ; -> EDC_AL
  %EDC_AL
:EDC_DO
  pop.r12
  pop.rbx
  pop.rdx
  push.r12
  b8 e8 00 00 00  ; mov rax, 0xe8
  call.rel  ; -> EMIT_B
  %EMIT_B
  49 8b 4e 18  ; mov rcx, [r14+24]
  call.rel  ; -> ADD_CFIX
  %ADD_CFIX
  xor.rax32
  call.rel  ; -> EMIT_W
  %EMIT_W
  pop.r12
  test.r12.r12
  je.rel  ; -> EDC_D
  %EDC_D
  49 c1 e4 03  ; shl r12, 3
  push.r12
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 81 00 00 00  ; mov rax, 0x81
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c4 00 00 00  ; mov rax, 0xc4
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rax
  call.rel  ; -> EMIT_W
  %EMIT_W
:EDC_D
  ret
:PS_ASSIGN
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> PSA_EXPR
  %PSA_EXPR
  call.rel  ; -> LOOKUP_KW
  %LOOKUP_KW
  48 83 f8 54  ; alu7 rax, 84
  je.rel  ; -> PSA_NEW
  %PSA_NEW
  48 83 f8 55  ; alu7 rax, 85
  je.rel  ; -> PSA_ENLARGE
  %PSA_ENLARGE
  48 83 f8 56  ; alu7 rax, 86
  je.rel  ; -> PSA_ENVCNT
  %PSA_ENVCNT
  48 83 f8 57  ; alu7 rax, 87
  je.rel  ; -> PSA_ENVREAD
  %PSA_ENVREAD
  48 83 f8 35  ; alu7 rax, 53
  je.rel  ; -> PSA_READ
  %PSA_READ
  48 83 f8 36  ; alu7 rax, 54
  je.rel  ; -> PSA_WRITE
  %PSA_WRITE
:PSA_EXPR
  call.rel  ; -> PUSHBACK
  %PUSHBACK
  mov.rsi.rsp
  call.rel  ; -> FIND_L_PTR
  %FIND_L_PTR
  48 31 ff  ; alu31 rdi, rdi
  test.rax.rax
  je.rel  ; -> PSA_E1
  %PSA_E1
  8b 78 20  ; mov rdid, [rax+32]
:PSA_E1
  call.rel  ; -> COMPILE_EXPR
  %COMPILE_EXPR
:PSA_STORE
  push.rax
  48 8d 74 24 08  ; lea rsi, [rsp+None+8]
  call.rel  ; -> FIND_L_PTR
  %FIND_L_PTR
  pop.rbx
  test.rax.rax
  jne.rel  ; -> PSA_EXIST
  %PSA_EXIST
  49 8b 4e 30  ; mov rcx, [r14+48]
  48 81 f9 00 01 00 00  ; alu7 rcx, 256
  jae.rel  ; -> ERR_CAP
  %ERR_CAP
  48 6b f9 40  ; imul rdi, rcx, 64
  48 81 c7 00 00 58 00  ; alu0 rdi, 5767168
  48 83 c1 01  ; alu0 rcx, 1
  49 89 4e 30  ; mov [r14+48], rcx
  48 8b 04 24  ; mov rax, [rsp+0]
  48 89 07  ; mov [rdi+0], rax
  48 8b 44 24 08  ; mov rax, [rsp+8]
  48 89 47 08  ; mov [rdi+8], rax
  48 8b 44 24 10  ; mov rax, [rsp+16]
  48 89 47 10  ; mov [rdi+16], rax
  48 8b 44 24 18  ; mov rax, [rsp+24]
  48 89 47 18  ; mov [rdi+24], rax
  89 5f 20  ; mov [rdi+32], rbxd
  49 8b 4e 38  ; mov rcx, [r14+56]
  48 83 f9 78  ; alu7 rcx, 120
  jae.rel  ; -> ERR_CAP
  %ERR_CAP
  89 4f 24  ; mov [rdi+36], rcxd
  48 83 c1 01  ; alu0 rcx, 1
  49 89 4e 38  ; mov [r14+56], rcx
  49 8b 4e 40  ; mov rcx, [r14+64]
  89 4f 28  ; mov [rdi+40], rcxd
  8b 47 24  ; mov raxd, [rdi+36]
  jmp.rel  ; -> PSA_EMIT_ST
  %PSA_EMIT_ST
:PSA_EXIST
  8b 48 20  ; mov rcxd, [rax+32]
  48 39 d9  ; alu39 rcx, rbx
  jne.rel  ; -> ERR_TYPE
  %ERR_TYPE
  8b 40 24  ; mov raxd, [rax+36]
:PSA_EMIT_ST
  call.rel  ; -> EM_STORE_SLOT
  %EM_STORE_SLOT
  48 83 c4 20  ; alu0 rsp, 32
  jmp.rel  ; -> PS_L
  %PS_L
:PSA_NEW
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> ERR_SYN
  %ERR_SYN
  call.rel  ; -> LOOKUP_KW
  %LOOKUP_KW
  48 83 f8 01  ; alu7 rax, 1
  jb.rel  ; -> ERR_TYPE
  %ERR_TYPE
  48 83 f8 09  ; alu7 rax, 9
  ja.rel  ; -> ERR_TYPE
  %ERR_TYPE
  push.rax
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 02  ; alu7 rax, 2
  jne.rel  ; -> ERR_SYN
  %ERR_SYN
  49 8b 86 a0 00 00 00  ; mov rax, [r14+160]
  push.rax
  48 8b 7c 24 08  ; mov rdi, [rsp+8]
  call.rel  ; -> COMPILE_EXPR
  %COMPILE_EXPR
  pop.r12
  pop.r13
  49 8b 4e 30  ; mov rcx, [r14+48]
  48 81 f9 00 01 00 00  ; alu7 rcx, 256
  jae.rel  ; -> ERR_CAP
  %ERR_CAP
  48 6b f9 40  ; imul rdi, rcx, 64
  48 81 c7 00 00 58 00  ; alu0 rdi, 5767168
  48 83 c1 01  ; alu0 rcx, 1
  49 89 4e 30  ; mov [r14+48], rcx
  48 8b 04 24  ; mov rax, [rsp+0]
  48 89 07  ; mov [rdi+0], rax
  48 8b 44 24 08  ; mov rax, [rsp+8]
  48 89 47 08  ; mov [rdi+8], rax
  48 8b 44 24 10  ; mov rax, [rsp+16]
  48 89 47 10  ; mov [rdi+16], rax
  48 8b 44 24 18  ; mov rax, [rsp+24]
  48 89 47 18  ; mov [rdi+24], rax
  44 89 6f 20  ; mov [rdi+32], r13d
  49 8b 4e 38  ; mov rcx, [r14+56]
  48 83 f9 78  ; alu7 rcx, 120
  jae.rel  ; -> ERR_CAP
  %ERR_CAP
  89 4f 24  ; mov [rdi+36], rcxd
  mov.rbx.rcx
  48 83 c1 01  ; alu0 rcx, 1
  49 89 4e 38  ; mov [r14+56], rcx
  49 8b 4e 40  ; mov rcx, [r14+64]
  89 4f 28  ; mov [rdi+40], rcxd
  c7 47 2c 01 00 00 00  ; mov dword [rdi+44], 1
  4c 89 67 30  ; mov [rdi+48], r12
  mov.rax.r13
  call.rel  ; -> ELEM_SHIFT
  %ELEM_SHIFT
  mov.rcx.rax
  mov.rdx.r12
  48 d3 e2  ; shl rdx, cl
  48 83 c2 0f  ; alu0 rdx, 15
  48 83 e2 f0  ; alu4 rdx, -16
  push.rdx
  push.rbx
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 81 00 00 00  ; mov rax, 0x81
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 ec 00 00 00  ; mov rax, 0xec
  call.rel  ; -> EMIT_B
  %EMIT_B
  48 8b 44 24 08  ; mov rax, [rsp+8]
  call.rel  ; -> EMIT_W
  %EMIT_W
  b8 4c 00 00 00  ; mov rax, 0x4c
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 39 00 00 00  ; mov rax, 0x39
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 fc 00 00 00  ; mov rax, 0xfc
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 82 00 00 00  ; mov rax, 0x82
  bf 06 00 00 00  ; mov rdi, 0x6
  call.rel  ; -> EM_JCC_TRAP
  %EM_JCC_TRAP
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 89 00 00 00  ; mov rax, 0x89
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 e7 00 00 00  ; mov rax, 0xe7
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 31 00 00 00  ; mov rax, 0x31
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c0 00 00 00  ; mov rax, 0xc0
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 b9 00 00 00  ; mov rax, 0xb9
  call.rel  ; -> EMIT_B
  %EMIT_B
  48 8b 44 24 08  ; mov rax, [rsp+8]
  48 c1 e8 03  ; shr rax, 3
  call.rel  ; -> EMIT_W
  %EMIT_W
  b8 f3 00 00 00  ; mov rax, 0xf3
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 ab 00 00 00  ; mov rax, 0xab
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 89 00 00 00  ; mov rax, 0x89
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 e0 00 00 00  ; mov rax, 0xe0
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rax
  call.rel  ; -> EM_STORE_SLOT
  %EM_STORE_SLOT
  pop.rdx
  48 83 c4 20  ; alu0 rsp, 32
  jmp.rel  ; -> PS_L
  %PS_L
:PSA_ENLARGE
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  call.rel  ; -> FIND_G
  %FIND_G
  test.rax.rax
  je.rel  ; -> ERR_UNDEF
  %ERR_UNDEF
  8b 48 20  ; mov rcxd, [rax+32]
  48 83 f9 02  ; alu7 rcx, 2
  jne.rel  ; -> ERR_TYPE
  %ERR_TYPE
  push.rax
  bf 05 00 00 00  ; mov rdi, 0x5
  call.rel  ; -> COMPILE_EXPR
  %COMPILE_EXPR
  b8 50 00 00 00  ; mov rax, 0x50
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rbx
  48 8b 43 30  ; mov rax, [rbx+48]
  call.rel  ; -> EM_MOV_RAX_IMM
  %EM_MOV_RAX_IMM
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 89 00 00 00  ; mov rax, 0x89
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c7 00 00 00  ; mov rax, 0xc7
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 5e 00 00 00  ; mov rax, 0x5e
  call.rel  ; -> EMIT_B
  %EMIT_B
  8b 43 24  ; mov raxd, [rbx+36]
  call.rel  ; -> ELEM_SHIFT
  %ELEM_SHIFT
  push.rax
  b8 ba 00 00 00  ; mov rax, 0xba
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rax
  call.rel  ; -> EMIT_W
  %EMIT_W
  b8 e8 00 00 00  ; mov rax, 0xe8
  call.rel  ; -> EMIT_B
  %EMIT_B
  49 8b 4e 18  ; mov rcx, [r14+24]
  xor.rax32
  call.rel  ; -> EMIT_W
  %EMIT_W
  49 8b 86 e0 00 00 00  ; mov rax, [r14+224]
  call.rel  ; -> PATCH_REL32
  %PATCH_REL32
  b8 09 00 00 00  ; mov rax, 0x9
  jmp.rel  ; -> PSA_STORE
  %PSA_STORE
:PSA_ENVCNT
  b8 08 00 80 10  ; mov rax, 0x10800008
  call.rel  ; -> EM_MOV_RAX_IMM
  %EM_MOV_RAX_IMM
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 8b 00 00 00  ; mov rax, 0x8b
  call.rel  ; -> EMIT_B
  %EMIT_B
  xor.rax32
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 09 00 00 00  ; mov rax, 0x9
  jmp.rel  ; -> PSA_STORE
  %PSA_STORE
:PSA_ENVREAD
  bf 05 00 00 00  ; mov rdi, 0x5
  call.rel  ; -> COMPILE_EXPR
  %COMPILE_EXPR
  b8 50 00 00 00  ; mov rax, 0x50
  call.rel  ; -> EMIT_B
  %EMIT_B
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  call.rel  ; -> FIND_G
  %FIND_G
  test.rax.rax
  je.rel  ; -> ERR_UNDEF
  %ERR_UNDEF
  push.rax
  bf 05 00 00 00  ; mov rdi, 0x5
  call.rel  ; -> COMPILE_EXPR
  %COMPILE_EXPR
  b8 50 00 00 00  ; mov rax, 0x50
  call.rel  ; -> EMIT_B
  %EMIT_B
  bf 05 00 00 00  ; mov rdi, 0x5
  call.rel  ; -> COMPILE_EXPR
  %COMPILE_EXPR
  b8 50 00 00 00  ; mov rax, 0x50
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rbx
  b8 41 00 00 00  ; mov rax, 0x41
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 58 00 00 00  ; mov rax, 0x58
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 59 00 00 00  ; mov rax, 0x59
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 5f 00 00 00  ; mov rax, 0x5f
  call.rel  ; -> EMIT_B
  %EMIT_B
  8b 43 20  ; mov raxd, [rbx+32]
  48 83 f8 02  ; alu7 rax, 2
  je.rel  ; -> ER_POOL
  %ER_POOL
  48 8b 43 30  ; mov rax, [rbx+48]
  call.rel  ; -> EM_MOV_RAX_IMM
  %EM_MOV_RAX_IMM
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 89 00 00 00  ; mov rax, 0x89
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c6 00 00 00  ; mov rax, 0xc6
  call.rel  ; -> EMIT_B
  %EMIT_B
  48 8b 43 28  ; mov rax, [rbx+40]
  call.rel  ; -> EM_MOV_RDX_IMM
  %EM_MOV_RDX_IMM
  jmp.rel  ; -> ER_CALL
  %ER_CALL
:ER_POOL
  48 8b 43 30  ; mov rax, [rbx+48]
  call.rel  ; -> EM_MOV_RAX_IMM
  %EM_MOV_RAX_IMM
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 8b 00 00 00  ; mov rax, 0x8b
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 30 00 00 00  ; mov rax, 0x30
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 8b 00 00 00  ; mov rax, 0x8b
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 50 00 00 00  ; mov rax, 0x50
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 08 00 00 00  ; mov rax, 0x8
  call.rel  ; -> EMIT_B
  %EMIT_B
:ER_CALL
  b8 e8 00 00 00  ; mov rax, 0xe8
  call.rel  ; -> EMIT_B
  %EMIT_B
  49 8b 4e 18  ; mov rcx, [r14+24]
  xor.rax32
  call.rel  ; -> EMIT_W
  %EMIT_W
  49 8b 86 e8 00 00 00  ; mov rax, [r14+232]
  call.rel  ; -> PATCH_REL32
  %PATCH_REL32
  b8 09 00 00 00  ; mov rax, 0x9
  jmp.rel  ; -> PSA_STORE
  %PSA_STORE
:PSA_READ
  xor.r1232
  jmp.rel  ; -> PS_RW
  %PS_RW
:PSA_WRITE
  41 bc 01 00 00 00  ; mov r12, 0x1
:PS_RW
  push.r12
  bf 08 00 00 00  ; mov rdi, 0x8
  call.rel  ; -> COMPILE_EXPR
  %COMPILE_EXPR
  b8 50 00 00 00  ; mov rax, 0x50
  call.rel  ; -> EMIT_B
  %EMIT_B
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  call.rel  ; -> FIND_G
  %FIND_G
  test.rax.rax
  je.rel  ; -> ERR_UNDEF
  %ERR_UNDEF
  push.rax
  bf 05 00 00 00  ; mov rdi, 0x5
  call.rel  ; -> COMPILE_EXPR
  %COMPILE_EXPR
  b8 50 00 00 00  ; mov rax, 0x50
  call.rel  ; -> EMIT_B
  %EMIT_B
  bf 05 00 00 00  ; mov rdi, 0x5
  call.rel  ; -> COMPILE_EXPR
  %COMPILE_EXPR
  b8 50 00 00 00  ; mov rax, 0x50
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rbx
  pop.r12
  8b 4b 20  ; mov rcxd, [rbx+32]
  48 83 f9 03  ; alu7 rcx, 3
  jne.rel  ; -> RW_OK0
  %RW_OK0
  test.r12.r12
  je.rel  ; -> ERR_RO
  %ERR_RO
:RW_OK0
  b8 5a 00 00 00  ; mov rax, 0x5a
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 59 00 00 00  ; mov rax, 0x59
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 5f 00 00 00  ; mov rax, 0x5f
  call.rel  ; -> EMIT_B
  %EMIT_B
  8b 43 20  ; mov raxd, [rbx+32]
  48 83 f8 02  ; alu7 rax, 2
  je.rel  ; -> RW_POOL
  %RW_POOL
  48 83 f8 03  ; alu7 rax, 3
  je.rel  ; -> RW_TEXT
  %RW_TEXT
  48 8b 43 30  ; mov rax, [rbx+48]
  call.rel  ; -> EM_MOV_RAX_IMM
  %EM_MOV_RAX_IMM
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 89 00 00 00  ; mov rax, 0x89
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c6 00 00 00  ; mov rax, 0xc6
  call.rel  ; -> EMIT_B
  %EMIT_B
  jmp.rel  ; -> RW_LEN
  %RW_LEN
:RW_TEXT
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 b8 00 00 00  ; mov rax, 0xb8
  call.rel  ; -> EMIT_B
  %EMIT_B
  49 8b 4e 18  ; mov rcx, [r14+24]
  48 8b 53 30  ; mov rdx, [rbx+48]
  call.rel  ; -> ADD_TFIX
  %ADD_TFIX
  xor.rax32
  call.rel  ; -> EMIT_Q
  %EMIT_Q
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 89 00 00 00  ; mov rax, 0x89
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c6 00 00 00  ; mov rax, 0xc6
  call.rel  ; -> EMIT_B
  %EMIT_B
  jmp.rel  ; -> RW_LEN
  %RW_LEN
:RW_POOL
  48 8b 43 30  ; mov rax, [rbx+48]
  call.rel  ; -> EM_MOV_RAX_IMM
  %EM_MOV_RAX_IMM
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 8b 00 00 00  ; mov rax, 0x8b
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 30 00 00 00  ; mov rax, 0x30
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 4c 00 00 00  ; mov rax, 0x4c
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 8b 00 00 00  ; mov rax, 0x8b
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 40 00 00 00  ; mov rax, 0x40
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 08 00 00 00  ; mov rax, 0x8
  call.rel  ; -> EMIT_B
  %EMIT_B
  jmp.rel  ; -> RW_CHK
  %RW_CHK
:RW_LEN
  48 8b 43 28  ; mov rax, [rbx+40]
  call.rel  ; -> EM_MOV_RAX_IMM
  %EM_MOV_RAX_IMM
  b8 49 00 00 00  ; mov rax, 0x49
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 89 00 00 00  ; mov rax, 0x89
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c0 00 00 00  ; mov rax, 0xc0
  call.rel  ; -> EMIT_B
  %EMIT_B
:RW_CHK
  b8 4c 00 00 00  ; mov rax, 0x4c
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 39 00 00 00  ; mov rax, 0x39
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c1 00 00 00  ; mov rax, 0xc1
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 87 00 00 00  ; mov rax, 0x87
  bf 03 00 00 00  ; mov rdi, 0x3
  call.rel  ; -> EM_JCC_TRAP
  %EM_JCC_TRAP
  b8 49 00 00 00  ; mov rax, 0x49
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 29 00 00 00  ; mov rax, 0x29
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c8 00 00 00  ; mov rax, 0xc8
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 4c 00 00 00  ; mov rax, 0x4c
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 39 00 00 00  ; mov rax, 0x39
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c2 00 00 00  ; mov rax, 0xc2
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 87 00 00 00  ; mov rax, 0x87
  bf 03 00 00 00  ; mov rdi, 0x3
  call.rel  ; -> EM_JCC_TRAP
  %EM_JCC_TRAP
  8b 43 24  ; mov raxd, [rbx+36]
  call.rel  ; -> ELEM_SHIFT
  %ELEM_SHIFT
  test.rax.rax
  je.rel  ; -> RW_NOSC
  %RW_NOSC
  push.rax
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c1 00 00 00  ; mov rax, 0xc1
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 e1 00 00 00  ; mov rax, 0xe1
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rax
  call.rel  ; -> EMIT_B
  %EMIT_B
:RW_NOSC
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 01 00 00 00  ; mov rax, 0x1
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 ce 00 00 00  ; mov rax, 0xce
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 b8 00 00 00  ; mov rax, 0xb8
  call.rel  ; -> EMIT_B
  %EMIT_B
  mov.rax.r12
  call.rel  ; -> EMIT_W
  %EMIT_W
  b8 0f 00 00 00  ; mov rax, 0xf
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 05 00 00 00  ; mov rax, 0x5
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 09 00 00 00  ; mov rax, 0x9
  jmp.rel  ; -> PSA_STORE
  %PSA_STORE
:FIND_L_PTR
  b8 00 00 58 00  ; mov rax, 0x580000
  49 8b 4e 30  ; mov rcx, [r14+48]
  48 31 d2  ; alu31 rdx, rdx
:FLP_L
  48 39 ca  ; alu39 rdx, rcx
  jae.rel  ; -> FLP_M
  %FLP_M
  4c 8b 00  ; mov r8, [rax+0]
  4c 8b 0e  ; mov r9, [rsi+0]
  4d 39 c8  ; alu39 r8, r9
  jne.rel  ; -> FLP_N
  %FLP_N
  4c 8b 40 08  ; mov r8, [rax+8]
  4c 8b 4e 08  ; mov r9, [rsi+8]
  4d 39 c8  ; alu39 r8, r9
  jne.rel  ; -> FLP_N
  %FLP_N
  4c 8b 40 10  ; mov r8, [rax+16]
  4c 8b 4e 10  ; mov r9, [rsi+16]
  4d 39 c8  ; alu39 r8, r9
  jne.rel  ; -> FLP_N
  %FLP_N
  4c 8b 40 18  ; mov r8, [rax+24]
  4c 8b 4e 18  ; mov r9, [rsi+24]
  4d 39 c8  ; alu39 r8, r9
  je.rel  ; -> FLP_H
  %FLP_H
:FLP_N
  48 83 c0 40  ; alu0 rax, 64
  48 83 c2 01  ; alu0 rdx, 1
  jmp.rel  ; -> FLP_L
  %FLP_L
:FLP_M
  48 31 c0  ; alu31 rax, rax
:FLP_H
  ret
:PS_PUT
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  call.rel  ; -> FIND_L
  %FIND_L
  test.rax.rax
  je.rel  ; -> PT_GLOB
  %PT_GLOB
  8b 48 2c  ; mov rcxd, [rax+44]
  48 83 f9 01  ; alu7 rcx, 1
  jne.rel  ; -> PT_GLOB
  %PT_GLOB
  push.rax
  41 bc 01 00 00 00  ; mov r12, 0x1
  8b 78 20  ; mov rdid, [rax+32]
  jmp.rel  ; -> PT_GOT
  %PT_GOT
:PT_GLOB
  call.rel  ; -> FIND_G
  %FIND_G
  test.rax.rax
  je.rel  ; -> ERR_UNDEF
  %ERR_UNDEF
  8b 48 20  ; mov rcxd, [rax+32]
  48 83 f9 03  ; alu7 rcx, 3
  je.rel  ; -> ERR_RO
  %ERR_RO
  push.rax
  xor.r1232
  8b 78 24  ; mov rdid, [rax+36]
:PT_GOT
  push.r12
  push.rdi
  bf 05 00 00 00  ; mov rdi, 0x5
  call.rel  ; -> COMPILE_EXPR
  %COMPILE_EXPR
  b8 50 00 00 00  ; mov rax, 0x50
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rdi
  call.rel  ; -> COMPILE_EXPR
  %COMPILE_EXPR
  pop.r12
  pop.rbx
  b8 59 00 00 00  ; mov rax, 0x59
  call.rel  ; -> EMIT_B
  %EMIT_B
  push.r12
  test.r12.r12
  je.rel  ; -> PT_GLD
  %PT_GLD
  push.rax
  8b 43 24  ; mov raxd, [rbx+36]
  call.rel  ; -> EM_LOAD_SLOT
  %EM_LOAD_SLOT
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 89 00 00 00  ; mov rax, 0x89
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c2 00 00 00  ; mov rax, 0xc2
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 49 00 00 00  ; mov rax, 0x49
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 b8 00 00 00  ; mov rax, 0xb8
  call.rel  ; -> EMIT_B
  %EMIT_B
  48 8b 43 30  ; mov rax, [rbx+48]
  call.rel  ; -> EMIT_Q
  %EMIT_Q
  pop.rax
  jmp.rel  ; -> PT_CHK
  %PT_CHK
:PT_GLD
  8b 4b 20  ; mov rcxd, [rbx+32]
  48 83 f9 02  ; alu7 rcx, 2
  je.rel  ; -> PT_POOL
  %PT_POOL
  push.rax
  48 8b 43 30  ; mov rax, [rbx+48]
  call.rel  ; -> EM_MOV_RDX_IMM
  %EM_MOV_RDX_IMM
  48 8b 43 28  ; mov rax, [rbx+40]
  b8 49 00 00 00  ; mov rax, 0x49
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 b8 00 00 00  ; mov rax, 0xb8
  call.rel  ; -> EMIT_B
  %EMIT_B
  48 8b 43 28  ; mov rax, [rbx+40]
  call.rel  ; -> EMIT_Q
  %EMIT_Q
  pop.rax
  jmp.rel  ; -> PT_CHK
  %PT_CHK
:PT_POOL
  push.rax
  48 8b 43 30  ; mov rax, [rbx+48]
  call.rel  ; -> EM_MOV_RDX_IMM
  %EM_MOV_RDX_IMM
  b8 4c 00 00 00  ; mov rax, 0x4c
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 8b 00 00 00  ; mov rax, 0x8b
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 42 00 00 00  ; mov rax, 0x42
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 08 00 00 00  ; mov rax, 0x8
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 8b 00 00 00  ; mov rax, 0x8b
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 12 00 00 00  ; mov rax, 0x12
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rax
:PT_CHK
  b8 4c 00 00 00  ; mov rax, 0x4c
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 39 00 00 00  ; mov rax, 0x39
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c1 00 00 00  ; mov rax, 0xc1
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 83 00 00 00  ; mov rax, 0x83
  bf 03 00 00 00  ; mov rdi, 0x3
  call.rel  ; -> EM_JCC_TRAP
  %EM_JCC_TRAP
  pop.r12
  test.r12.r12
  je.rel  ; -> PT_ETG
  %PT_ETG
  8b 43 20  ; mov raxd, [rbx+32]
  jmp.rel  ; -> PT_ETS
  %PT_ETS
:PT_ETG
  8b 43 24  ; mov raxd, [rbx+36]
:PT_ETS
  call.rel  ; -> ELEM_SHIFT
  %ELEM_SHIFT
  48 83 f8 00  ; alu7 rax, 0
  je.rel  ; -> PT_S1
  %PT_S1
  48 83 f8 01  ; alu7 rax, 1
  je.rel  ; -> PT_S2
  %PT_S2
  48 83 f8 02  ; alu7 rax, 2
  je.rel  ; -> PT_S4
  %PT_S4
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 89 00 00 00  ; mov rax, 0x89
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 04 00 00 00  ; mov rax, 0x4
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 ca 00 00 00  ; mov rax, 0xca
  call.rel  ; -> EMIT_B
  %EMIT_B
  jmp.rel  ; -> PS_L
  %PS_L
:PT_S4
  b8 89 00 00 00  ; mov rax, 0x89
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 04 00 00 00  ; mov rax, 0x4
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 8a 00 00 00  ; mov rax, 0x8a
  call.rel  ; -> EMIT_B
  %EMIT_B
  jmp.rel  ; -> PS_L
  %PS_L
:PT_S2
  b8 66 00 00 00  ; mov rax, 0x66
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 89 00 00 00  ; mov rax, 0x89
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 04 00 00 00  ; mov rax, 0x4
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 4a 00 00 00  ; mov rax, 0x4a
  call.rel  ; -> EMIT_B
  %EMIT_B
  jmp.rel  ; -> PS_L
  %PS_L
:PT_S1
  b8 88 00 00 00  ; mov rax, 0x88
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 04 00 00 00  ; mov rax, 0x4
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 0a 00 00 00  ; mov rax, 0xa
  call.rel  ; -> EMIT_B
  %EMIT_B
  jmp.rel  ; -> PS_L
  %PS_L
:PS_RET
  49 8b 7e 70  ; mov rdi, [r14+112]
  48 83 ff 0a  ; alu7 rdi, 10
  je.rel  ; -> PSR_VOID
  %PSR_VOID
  call.rel  ; -> COMPILE_EXPR
  %COMPILE_EXPR
  b8 c9 00 00 00  ; mov rax, 0xc9
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c3 00 00 00  ; mov rax, 0xc3
  call.rel  ; -> EMIT_B
  %EMIT_B
  jmp.rel  ; -> PS_L
  %PS_L
:PSR_VOID
  b8 31 00 00 00  ; mov rax, 0x31
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c0 00 00 00  ; mov rax, 0xc0
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c9 00 00 00  ; mov rax, 0xc9
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c3 00 00 00  ; mov rax, 0xc3
  call.rel  ; -> EMIT_B
  %EMIT_B
  jmp.rel  ; -> PS_L
  %PS_L
:PS_EXIT
  bf 08 00 00 00  ; mov rdi, 0x8
  call.rel  ; -> COMPILE_EXPR
  %COMPILE_EXPR
  b8 89 00 00 00  ; mov rax, 0x89
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c7 00 00 00  ; mov rax, 0xc7
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 b8 00 00 00  ; mov rax, 0xb8
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 3c 00 00 00  ; mov rax, 0x3c
  call.rel  ; -> EMIT_W
  %EMIT_W
  b8 0f 00 00 00  ; mov rax, 0xf
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 05 00 00 00  ; mov rax, 0x5
  call.rel  ; -> EMIT_B
  %EMIT_B
  jmp.rel  ; -> PS_L
  %PS_L
:PS_IF
  bf 01 00 00 00  ; mov rdi, 0x1
  call.rel  ; -> COMPILE_EXPR
  %COMPILE_EXPR
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> ERR_TYPE
  %ERR_TYPE
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 85 00 00 00  ; mov rax, 0x85
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c0 00 00 00  ; mov rax, 0xc0
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 0f 00 00 00  ; mov rax, 0xf
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 84 00 00 00  ; mov rax, 0x84
  call.rel  ; -> EMIT_B
  %EMIT_B
  49 8b 4e 18  ; mov rcx, [r14+24]
  push.rcx
  xor.rax32
  call.rel  ; -> EMIT_W
  %EMIT_W
  pop.rcx
  49 8b 5e 48  ; mov rbx, [r14+72]
  48 6b fb 30  ; imul rdi, rbx, 48
  48 81 c7 00 80 61 00  ; alu0 rdi, 6389760
  48 83 c3 01  ; alu0 rbx, 1
  49 89 5e 48  ; mov [r14+72], rbx
  48 c7 07 01 00 00 00  ; mov qword [rdi+0], 1
  49 8b 46 30  ; mov rax, [r14+48]
  48 89 47 08  ; mov [rdi+8], rax
  49 8b 46 38  ; mov rax, [r14+56]
  48 89 47 10  ; mov [rdi+16], rax
  48 89 4f 18  ; mov [rdi+24], rcx
  49 8b 46 40  ; mov rax, [r14+64]
  48 83 c0 01  ; alu0 rax, 1
  49 89 46 40  ; mov [r14+64], rax
  jmp.rel  ; -> PS_L
  %PS_L
:PS_ELSE
  49 8b 5e 48  ; mov rbx, [r14+72]
  test.rbx.rbx
  je.rel  ; -> ERR_SYN
  %ERR_SYN
  48 83 eb 01  ; alu5 rbx, 1
  48 6b fb 30  ; imul rdi, rbx, 48
  48 81 c7 00 80 61 00  ; alu0 rdi, 6389760
  48 8b 07  ; mov rax, [rdi+0]
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> ERR_SYN
  %ERR_SYN
  48 8b 47 08  ; mov rax, [rdi+8]
  49 89 46 30  ; mov [r14+48], rax
  48 8b 47 10  ; mov rax, [rdi+16]
  49 89 46 38  ; mov [r14+56], rax
  push.rdi
  b8 e9 00 00 00  ; mov rax, 0xe9
  call.rel  ; -> EMIT_B
  %EMIT_B
  4d 8b 66 18  ; mov r12, [r14+24]
  xor.rax32
  call.rel  ; -> EMIT_W
  %EMIT_W
  pop.rdi
  48 8b 4f 18  ; mov rcx, [rdi+24]
  49 8b 46 18  ; mov rax, [r14+24]
  call.rel  ; -> PATCH_REL32
  %PATCH_REL32
  48 c7 07 02 00 00 00  ; mov qword [rdi+0], 2
  4c 89 67 18  ; mov [rdi+24], r12
  jmp.rel  ; -> PS_L
  %PS_L
:PS_WHILE
  4d 8b 66 18  ; mov r12, [r14+24]
  push.r12
  bf 01 00 00 00  ; mov rdi, 0x1
  call.rel  ; -> COMPILE_EXPR
  %COMPILE_EXPR
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> ERR_TYPE
  %ERR_TYPE
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 85 00 00 00  ; mov rax, 0x85
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c0 00 00 00  ; mov rax, 0xc0
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 0f 00 00 00  ; mov rax, 0xf
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 84 00 00 00  ; mov rax, 0x84
  call.rel  ; -> EMIT_B
  %EMIT_B
  4d 8b 6e 18  ; mov r13, [r14+24]
  push.r13
  xor.rax32
  call.rel  ; -> EMIT_W
  %EMIT_W
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> PSW_NOB
  %PSW_NOB
  call.rel  ; -> LOOKUP_KW
  %LOOKUP_KW
  48 83 f8 46  ; alu7 rax, 70
  jne.rel  ; -> PSW_NOB
  %PSW_NOB
  bf 05 00 00 00  ; mov rdi, 0x5
  call.rel  ; -> COMPILE_EXPR
  %COMPILE_EXPR
  49 8b 4e 38  ; mov rcx, [r14+56]
  48 83 f9 78  ; alu7 rcx, 120
  jae.rel  ; -> ERR_CAP
  %ERR_CAP
  push.rcx
  48 83 c1 01  ; alu0 rcx, 1
  49 89 4e 38  ; mov [r14+56], rcx
  b8 50 00 00 00  ; mov rax, 0x50
  call.rel  ; -> EMIT_B
  %EMIT_B
  48 8b 04 24  ; mov rax, [rsp+0]
  call.rel  ; -> EM_LOAD_SLOT
  %EM_LOAD_SLOT
  b8 59 00 00 00  ; mov rax, 0x59
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 39 00 00 00  ; mov rax, 0x39
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c8 00 00 00  ; mov rax, 0xc8
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 83 00 00 00  ; mov rax, 0x83
  bf 04 00 00 00  ; mov rdi, 0x4
  call.rel  ; -> EM_JCC_TRAP
  %EM_JCC_TRAP
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 ff 00 00 00  ; mov rax, 0xff
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c0 00 00 00  ; mov rax, 0xc0
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rbx
  push.rbx
  mov.rax.rbx
  call.rel  ; -> EM_STORE_SLOT
  %EM_STORE_SLOT
  pop.r8
  jmp.rel  ; -> PSW_PUSH
  %PSW_PUSH
:PSW_NOB
  call.rel  ; -> PUSHBACK
  %PUSHBACK
  49 c7 c0 ff ff ff ff  ; mov r8, -1
:PSW_PUSH
  pop.r13
  pop.r12
  49 8b 5e 48  ; mov rbx, [r14+72]
  48 6b fb 30  ; imul rdi, rbx, 48
  48 81 c7 00 80 61 00  ; alu0 rdi, 6389760
  48 83 c3 01  ; alu0 rbx, 1
  49 89 5e 48  ; mov [r14+72], rbx
  48 c7 07 03 00 00 00  ; mov qword [rdi+0], 3
  49 8b 46 30  ; mov rax, [r14+48]
  48 89 47 08  ; mov [rdi+8], rax
  49 8b 46 38  ; mov rax, [r14+56]
  48 89 47 10  ; mov [rdi+16], rax
  4c 89 6f 18  ; mov [rdi+24], r13
  4c 89 67 20  ; mov [rdi+32], r12
  4c 89 47 28  ; mov [rdi+40], r8
  49 8b 46 40  ; mov rax, [r14+64]
  48 83 c0 01  ; alu0 rax, 1
  49 89 46 40  ; mov [r14+64], rax
  jmp.rel  ; -> PS_L
  %PS_L
:PS_FOR
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> ERR_SYN
  %ERR_SYN
  48 83 ec 20  ; alu5 rsp, 32
  be 00 10 50 00  ; mov rsi, 0x501000
  48 8b 06  ; mov rax, [rsi+0]
  48 89 04 24  ; mov [rsp+0], rax
  48 8b 46 08  ; mov rax, [rsi+8]
  48 89 44 24 08  ; mov [rsp+8], rax
  48 8b 46 10  ; mov rax, [rsi+16]
  48 89 44 24 10  ; mov [rsp+16], rax
  48 8b 46 18  ; mov rax, [rsi+24]
  48 89 44 24 18  ; mov [rsp+24], rax
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  call.rel  ; -> LOOKUP_KW
  %LOOKUP_KW
  push.rax
  48 8b 3c 24  ; mov rdi, [rsp+0]
  call.rel  ; -> COMPILE_EXPR
  %COMPILE_EXPR
  4d 8b 66 30  ; mov r12, [r14+48]
  4d 8b 6e 38  ; mov r13, [r14+56]
  mov.rbx.r13
  49 83 c5 01  ; alu0 r13, 1
  4d 89 6e 38  ; mov [r14+56], r13
  push.rbx
  mov.rax.rbx
  call.rel  ; -> EM_STORE_SLOT
  %EM_STORE_SLOT
  pop.rbx
  pop.r8
  49 6b fc 40  ; imul rdi, r12, 64
  48 81 c7 00 00 58 00  ; alu0 rdi, 5767168
  push.r12
  49 83 c4 01  ; alu0 r12, 1
  4d 89 66 30  ; mov [r14+48], r12
  48 8b 44 24 08  ; mov rax, [rsp+8]
  48 89 07  ; mov [rdi+0], rax
  48 8b 44 24 10  ; mov rax, [rsp+16]
  48 89 47 08  ; mov [rdi+8], rax
  48 8b 44 24 18  ; mov rax, [rsp+24]
  48 89 47 10  ; mov [rdi+16], rax
  48 8b 44 24 20  ; mov rax, [rsp+32]
  48 89 47 18  ; mov [rdi+24], rax
  44 89 47 20  ; mov [rdi+32], r8d
  44 89 6f 24  ; mov [rdi+36], r13d
  8b 47 24  ; mov raxd, [rdi+36]
  push.rax
  49 83 c5 01  ; alu0 r13, 1
  4d 89 6e 38  ; mov [r14+56], r13
  b8 31 00 00 00  ; mov rax, 0x31
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c0 00 00 00  ; mov rax, 0xc0
  call.rel  ; -> EMIT_B
  %EMIT_B
  48 8b 04 24  ; mov rax, [rsp+0]
  call.rel  ; -> EM_STORE_SLOT
  %EM_STORE_SLOT
  4d 8b 46 18  ; mov r8, [r14+24]
  push.r8
  push.rbx
  48 8b 44 24 10  ; mov rax, [rsp+16]
  call.rel  ; -> EM_LOAD_SLOT
  %EM_LOAD_SLOT
  b8 50 00 00 00  ; mov rax, 0x50
  call.rel  ; -> EMIT_B
  %EMIT_B
  48 8b 04 24  ; mov rax, [rsp+0]
  call.rel  ; -> EM_LOAD_SLOT
  %EM_LOAD_SLOT
  b8 59 00 00 00  ; mov rax, 0x59
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 39 00 00 00  ; mov rax, 0x39
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c1 00 00 00  ; mov rax, 0xc1
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 0f 00 00 00  ; mov rax, 0xf
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 83 00 00 00  ; mov rax, 0x83
  call.rel  ; -> EMIT_B
  %EMIT_B
  4d 8b 4e 18  ; mov r9, [r14+24]
  xor.rax32
  call.rel  ; -> EMIT_W
  %EMIT_W
  pop.rbx
  pop.r8
  pop.r10
  pop.r12
  48 83 c4 20  ; alu0 rsp, 32
  4d 8d 6a ff  ; lea r13, [r10+None+-1]
  49 8b 5e 48  ; mov rbx, [r14+72]
  48 6b fb 30  ; imul rdi, rbx, 48
  48 81 c7 00 80 61 00  ; alu0 rdi, 6389760
  48 83 c3 01  ; alu0 rbx, 1
  49 89 5e 48  ; mov [r14+72], rbx
  48 c7 07 04 00 00 00  ; mov qword [rdi+0], 4
  4c 89 67 08  ; mov [rdi+8], r12
  4c 89 6f 10  ; mov [rdi+16], r13
  4c 89 4f 18  ; mov [rdi+24], r9
  4c 89 47 20  ; mov [rdi+32], r8
  4c 89 57 28  ; mov [rdi+40], r10
  49 8b 46 40  ; mov rax, [r14+64]
  48 83 c0 01  ; alu0 rax, 1
  49 89 46 40  ; mov [r14+64], rax
  jmp.rel  ; -> PS_L
  %PS_L
:PS_END
  49 8b 5e 48  ; mov rbx, [r14+72]
  test.rbx.rbx
  je.rel  ; -> PSE_FN
  %PSE_FN
  48 83 eb 01  ; alu5 rbx, 1
  49 89 5e 48  ; mov [r14+72], rbx
  48 6b fb 30  ; imul rdi, rbx, 48
  48 81 c7 00 80 61 00  ; alu0 rdi, 6389760
  4c 8b 27  ; mov r12, [rdi+0]
  49 8b 46 40  ; mov rax, [r14+64]
  48 83 e8 01  ; alu5 rax, 1
  49 89 46 40  ; mov [r14+64], rax
  48 8b 47 08  ; mov rax, [rdi+8]
  49 89 46 30  ; mov [r14+48], rax
  48 8b 47 10  ; mov rax, [rdi+16]
  49 89 46 38  ; mov [r14+56], rax
  49 83 fc 01  ; alu7 r12, 1
  je.rel  ; -> PSE_IF
  %PSE_IF
  49 83 fc 02  ; alu7 r12, 2
  je.rel  ; -> PSE_IF
  %PSE_IF
  49 83 fc 03  ; alu7 r12, 3
  je.rel  ; -> PSE_WHILE
  %PSE_WHILE
  push.rdi
  48 8b 47 28  ; mov rax, [rdi+40]
  call.rel  ; -> EM_LOAD_SLOT
  %EM_LOAD_SLOT
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 ff 00 00 00  ; mov rax, 0xff
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c0 00 00 00  ; mov rax, 0xc0
  call.rel  ; -> EMIT_B
  %EMIT_B
  48 8b 3c 24  ; mov rdi, [rsp+0]
  48 8b 47 28  ; mov rax, [rdi+40]
  call.rel  ; -> EM_STORE_SLOT
  %EM_STORE_SLOT
  b8 e9 00 00 00  ; mov rax, 0xe9
  call.rel  ; -> EMIT_B
  %EMIT_B
  49 8b 4e 18  ; mov rcx, [r14+24]
  push.rcx
  xor.rax32
  call.rel  ; -> EMIT_W
  %EMIT_W
  pop.rcx
  pop.rdi
  48 8b 47 20  ; mov rax, [rdi+32]
  push.rdi
  call.rel  ; -> PATCH_REL32
  %PATCH_REL32
  pop.rdi
  48 8b 4f 18  ; mov rcx, [rdi+24]
  49 8b 46 18  ; mov rax, [r14+24]
  call.rel  ; -> PATCH_REL32
  %PATCH_REL32
  jmp.rel  ; -> PS_L
  %PS_L
:PSE_WHILE
  push.rdi
  b8 e9 00 00 00  ; mov rax, 0xe9
  call.rel  ; -> EMIT_B
  %EMIT_B
  49 8b 4e 18  ; mov rcx, [r14+24]
  push.rcx
  xor.rax32
  call.rel  ; -> EMIT_W
  %EMIT_W
  pop.rcx
  pop.rdi
  48 8b 47 20  ; mov rax, [rdi+32]
  push.rdi
  call.rel  ; -> PATCH_REL32
  %PATCH_REL32
  pop.rdi
  48 8b 4f 18  ; mov rcx, [rdi+24]
  49 8b 46 18  ; mov rax, [r14+24]
  push.rdi
  call.rel  ; -> PATCH_REL32
  %PATCH_REL32
  pop.rdi
  48 8b 47 28  ; mov rax, [rdi+40]
  48 83 f8 00  ; alu7 rax, 0
  jl.rel  ; -> PS_L
  %PS_L
  push.rax
  b8 31 00 00 00  ; mov rax, 0x31
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c0 00 00 00  ; mov rax, 0xc0
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rax
  call.rel  ; -> EM_STORE_SLOT
  %EM_STORE_SLOT
  jmp.rel  ; -> PS_L
  %PS_L
:PSE_IF
  48 8b 4f 18  ; mov rcx, [rdi+24]
  49 8b 46 18  ; mov rax, [r14+24]
  call.rel  ; -> PATCH_REL32
  %PATCH_REL32
  jmp.rel  ; -> PS_L
  %PS_L
:PSE_FN
  ret
:COMPILE_EXPR
  push.rdi
  49 c7 86 80 00 00 00 00 00 00 00  ; mov qword [r14+128], 0
  call.rel  ; -> AST_PARSE
  %AST_PARSE
  pop.rdi
  push.rax
  mov.rsi.rax
  call.rel  ; -> AST_INFER
  %AST_INFER
  pop.rsi
  push.rax
  call.rel  ; -> AST_EMIT
  %AST_EMIT
  pop.rax
  ret
:AST_NEW
  49 8b 86 80 00 00 00  ; mov rax, [r14+128]
  48 81 f8 00 01 00 00  ; alu7 rax, 256
  jae.rel  ; -> ERR_CAP
  %ERR_CAP
  48 83 c0 01  ; alu0 rax, 1
  49 89 86 80 00 00 00  ; mov [r14+128], rax
  48 83 e8 01  ; alu5 rax, 1
  48 6b f8 40  ; imul rdi, rax, 64
  48 81 c7 00 00 62 00  ; alu0 rdi, 6422528
  48 c7 07 00 00 00 00  ; mov qword [rdi+0], 0
  48 c7 47 08 00 00 00 00  ; mov qword [rdi+8], 0
  48 c7 47 10 00 00 00 00  ; mov qword [rdi+16], 0
  48 c7 47 18 00 00 00 00  ; mov qword [rdi+24], 0
  48 c7 47 20 00 00 00 00  ; mov qword [rdi+32], 0
  48 c7 47 28 00 00 00 00  ; mov qword [rdi+40], 0
  48 c7 47 30 00 00 00 00  ; mov qword [rdi+48], 0
  ret
:AST_PARSE
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  49 8b 86 98 00 00 00  ; mov rax, [r14+152]
  48 83 f8 02  ; alu7 rax, 2
  je.rel  ; -> AP_NUM
  %AP_NUM
  48 83 f8 07  ; alu7 rax, 7
  je.rel  ; -> AP_NEGNUM
  %AP_NEGNUM
  48 83 f8 01  ; alu7 rax, 1
  jne.rel  ; -> ERR_SYN
  %ERR_SYN
  call.rel  ; -> LOOKUP_KW
  %LOOKUP_KW
  48 83 f8 37  ; alu7 rax, 55
  je.rel  ; -> AP_TRUE
  %AP_TRUE
  48 83 f8 38  ; alu7 rax, 56
  je.rel  ; -> AP_FALSE
  %AP_FALSE
  48 83 f8 01  ; alu7 rax, 1
  jb.rel  ; -> AP_ID
  %AP_ID
  48 83 f8 09  ; alu7 rax, 9
  jbe.rel  ; -> AP_CAST
  %AP_CAST
  48 83 f8 21  ; alu7 rax, 33
  jb.rel  ; -> AP_ID
  %AP_ID
  48 83 f8 30  ; alu7 rax, 48
  jbe.rel  ; -> AP_BINOP
  %AP_BINOP
  48 83 f8 31  ; alu7 rax, 49
  je.rel  ; -> AP_UNOP
  %AP_UNOP
  48 83 f8 32  ; alu7 rax, 50
  je.rel  ; -> AP_UNOP
  %AP_UNOP
  48 83 f8 33  ; alu7 rax, 51
  je.rel  ; -> AP_GET
  %AP_GET
  48 83 f8 34  ; alu7 rax, 52
  je.rel  ; -> AP_LEN
  %AP_LEN
  jmp.rel  ; -> AP_ID
  %AP_ID
:AP_NUM
  call.rel  ; -> AST_NEW
  %AST_NEW
  c7 07 01 00 00 00  ; mov dword [rdi+0], 1
  c7 47 08 00 00 00 00  ; mov dword [rdi+8], 0
  49 8b 8e a0 00 00 00  ; mov rcx, [r14+160]
  48 89 4f 10  ; mov [rdi+16], rcx
  ret
:AP_NEGNUM
  call.rel  ; -> AST_NEW
  %AST_NEW
  c7 07 01 00 00 00  ; mov dword [rdi+0], 1
  c7 47 04 01 00 00 00  ; mov dword [rdi+4], 1
  c7 47 08 09 00 00 00  ; mov dword [rdi+8], 9
  49 8b 8e a0 00 00 00  ; mov rcx, [r14+160]
  48 89 4f 10  ; mov [rdi+16], rcx
  ret
:AP_TRUE
  call.rel  ; -> AST_NEW
  %AST_NEW
  c7 07 03 00 00 00  ; mov dword [rdi+0], 3
  c7 47 08 01 00 00 00  ; mov dword [rdi+8], 1
  48 c7 47 10 01 00 00 00  ; mov qword [rdi+16], 1
  ret
:AP_FALSE
  call.rel  ; -> AST_NEW
  %AST_NEW
  c7 07 03 00 00 00  ; mov dword [rdi+0], 3
  c7 47 08 01 00 00 00  ; mov dword [rdi+8], 1
  48 c7 47 10 00 00 00 00  ; mov qword [rdi+16], 0
  ret
:AP_CAST
  push.rax
  call.rel  ; -> AST_NEW
  %AST_NEW
  pop.rcx
  c7 07 06 00 00 00  ; mov dword [rdi+0], 6
  89 4f 04  ; mov [rdi+4], rcxd
  89 4f 08  ; mov [rdi+8], rcxd
  push.rax
  push.rdi
  call.rel  ; -> AST_PARSE
  %AST_PARSE
  pop.rdi
  89 47 18  ; mov [rdi+24], raxd
  pop.rax
  ret
:AP_BINOP
  push.rax
  call.rel  ; -> AST_NEW
  %AST_NEW
  pop.rcx
  c7 07 04 00 00 00  ; mov dword [rdi+0], 4
  89 4f 04  ; mov [rdi+4], rcxd
  push.rax
  push.rdi
  call.rel  ; -> AST_PARSE
  %AST_PARSE
  48 8b 3c 24  ; mov rdi, [rsp+0]
  89 47 18  ; mov [rdi+24], raxd
  call.rel  ; -> AST_PARSE
  %AST_PARSE
  pop.rdi
  89 47 1c  ; mov [rdi+28], raxd
  pop.rax
  ret
:AP_UNOP
  push.rax
  call.rel  ; -> AST_NEW
  %AST_NEW
  pop.rcx
  c7 07 05 00 00 00  ; mov dword [rdi+0], 5
  89 4f 04  ; mov [rdi+4], rcxd
  push.rax
  push.rdi
  call.rel  ; -> AST_PARSE
  %AST_PARSE
  pop.rdi
  89 47 18  ; mov [rdi+24], raxd
  pop.rax
  ret
:AP_GET
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  call.rel  ; -> FIND_L
  %FIND_L
  test.rax.rax
  je.rel  ; -> APG_G
  %APG_G
  8b 48 2c  ; mov rcxd, [rax+44]
  48 83 f9 01  ; alu7 rcx, 1
  jne.rel  ; -> APG_G
  %APG_G
  push.rax
  call.rel  ; -> AST_NEW
  %AST_NEW
  pop.rcx
  c7 07 07 00 00 00  ; mov dword [rdi+0], 7
  c7 47 0c 01 00 00 00  ; mov dword [rdi+12], 1
  48 89 4f 10  ; mov [rdi+16], rcx
  8b 51 20  ; mov rdxd, [rcx+32]
  89 57 08  ; mov [rdi+8], rdxd
  jmp.rel  ; -> APG_IDX
  %APG_IDX
:APG_G
  call.rel  ; -> FIND_G
  %FIND_G
  test.rax.rax
  je.rel  ; -> ERR_UNDEF
  %ERR_UNDEF
  push.rax
  call.rel  ; -> AST_NEW
  %AST_NEW
  pop.rcx
  c7 07 07 00 00 00  ; mov dword [rdi+0], 7
  c7 47 0c 00 00 00 00  ; mov dword [rdi+12], 0
  48 89 4f 10  ; mov [rdi+16], rcx
  8b 51 24  ; mov rdxd, [rcx+36]
  89 57 08  ; mov [rdi+8], rdxd
:APG_IDX
  push.rax
  push.rdi
  call.rel  ; -> AST_PARSE
  %AST_PARSE
  pop.rdi
  89 47 18  ; mov [rdi+24], raxd
  pop.rax
  ret
:AP_LEN
  call.rel  ; -> NEXT_TOK
  %NEXT_TOK
  call.rel  ; -> FIND_L
  %FIND_L
  test.rax.rax
  je.rel  ; -> APL_G
  %APL_G
  8b 48 2c  ; mov rcxd, [rax+44]
  48 83 f9 01  ; alu7 rcx, 1
  jne.rel  ; -> APL_G
  %APL_G
  push.rax
  call.rel  ; -> AST_NEW
  %AST_NEW
  pop.rcx
  c7 07 08 00 00 00  ; mov dword [rdi+0], 8
  c7 47 0c 01 00 00 00  ; mov dword [rdi+12], 1
  48 89 4f 10  ; mov [rdi+16], rcx
  c7 47 08 05 00 00 00  ; mov dword [rdi+8], 5
  ret
:APL_G
  call.rel  ; -> FIND_G
  %FIND_G
  test.rax.rax
  je.rel  ; -> ERR_UNDEF
  %ERR_UNDEF
  push.rax
  call.rel  ; -> AST_NEW
  %AST_NEW
  pop.rcx
  c7 07 08 00 00 00  ; mov dword [rdi+0], 8
  c7 47 0c 00 00 00 00  ; mov dword [rdi+12], 0
  48 89 4f 10  ; mov [rdi+16], rcx
  c7 47 08 05 00 00 00  ; mov dword [rdi+8], 5
  ret
:AP_ID
  call.rel  ; -> FIND_L
  %FIND_L
  test.rax.rax
  je.rel  ; -> AP_CALL
  %AP_CALL
  push.rax
  call.rel  ; -> AST_NEW
  %AST_NEW
  pop.rcx
  c7 07 02 00 00 00  ; mov dword [rdi+0], 2
  8b 51 20  ; mov rdxd, [rcx+32]
  89 57 08  ; mov [rdi+8], rdxd
  8b 51 24  ; mov rdxd, [rcx+36]
  48 89 57 10  ; mov [rdi+16], rdx
  ret
:AP_CALL
  call.rel  ; -> FIND_F
  %FIND_F
  test.rax.rax
  je.rel  ; -> ERR_UNDEF
  %ERR_UNDEF
  push.rdx
  push.rax
  call.rel  ; -> AST_NEW
  %AST_NEW
  pop.rbx
  pop.rdx
  c7 07 09 00 00 00  ; mov dword [rdi+0], 9
  48 89 57 10  ; mov [rdi+16], rdx
  8b 4b 20  ; mov rcxd, [rbx+32]
  89 4f 08  ; mov [rdi+8], rcxd
  8b 4b 24  ; mov rcxd, [rbx+36]
  89 4f 30  ; mov [rdi+48], rcxd
  push.r12
  push.rax
  push.rdi
  push.rcx
  4d 31 e4  ; alu31 r12, r12
:APC_L
  48 8b 0c 24  ; mov rcx, [rsp+0]
  49 39 cc  ; alu39 r12, rcx
  jae.rel  ; -> APC_D
  %APC_D
  push.r12
  call.rel  ; -> AST_PARSE
  %AST_PARSE
  pop.r12
  48 8b 7c 24 08  ; mov rdi, [rsp+8]
  42 89 44 a7 18  ; mov [rdi+24], raxd
  49 83 c4 01  ; alu0 r12, 1
  jmp.rel  ; -> APC_L
  %APC_L
:APC_D
  48 83 c4 10  ; alu0 rsp, 16
  pop.rax
  pop.r12
  ret
:AST_INFER
  4c 6b c6 40  ; imul r8, rsi, 64
  49 81 c0 00 00 62 00  ; alu0 r8, 6422528
  41 8b 08  ; mov rcxd, [r8+0]
  48 83 f9 01  ; alu7 rcx, 1
  je.rel  ; -> AI_NUM
  %AI_NUM
  48 83 f9 02  ; alu7 rcx, 2
  je.rel  ; -> AI_SELF
  %AI_SELF
  48 83 f9 03  ; alu7 rcx, 3
  je.rel  ; -> AI_SELF
  %AI_SELF
  48 83 f9 04  ; alu7 rcx, 4
  je.rel  ; -> AI_BINOP
  %AI_BINOP
  48 83 f9 05  ; alu7 rcx, 5
  je.rel  ; -> AI_UNOP
  %AI_UNOP
  48 83 f9 06  ; alu7 rcx, 6
  je.rel  ; -> AI_CAST
  %AI_CAST
  48 83 f9 07  ; alu7 rcx, 7
  je.rel  ; -> AI_GET
  %AI_GET
  48 83 f9 08  ; alu7 rcx, 8
  je.rel  ; -> AI_SELF
  %AI_SELF
  48 83 f9 09  ; alu7 rcx, 9
  je.rel  ; -> AI_CALL
  %AI_CALL
  jmp.rel  ; -> ERR_SYN
  %ERR_SYN
:AI_NUM
  test.rdi.rdi
  jne.rel  ; -> AI_NH
  %AI_NH
  41 8b 40 08  ; mov raxd, [r8+8]
  ret
:AI_NH
  41 89 78 08  ; mov [r8+8], rdid
  mov.rax.rdi
  ret
:AI_SELF
  41 8b 40 08  ; mov raxd, [r8+8]
  ret
:AI_CAST
  push.r8
  41 8b 70 18  ; mov rsid, [r8+24]
  41 8b 78 04  ; mov rdid, [r8+4]
  call.rel  ; -> AST_INFER
  %AST_INFER
  pop.r8
  41 8b 40 04  ; mov raxd, [r8+4]
  ret
:AI_UNOP
  push.r8
  push.rdi
  41 8b 70 18  ; mov rsid, [r8+24]
  call.rel  ; -> AST_INFER
  %AST_INFER
  pop.rdi
  pop.r8
  test.rax.rax
  jne.rel  ; -> AIU_OK
  %AIU_OK
  b8 05 00 00 00  ; mov rax, 0x5
  test.rdi.rdi
  je.rel  ; -> AIU_OK
  %AIU_OK
  mov.rax.rdi
:AIU_OK
  41 89 40 08  ; mov [r8+8], raxd
  ret
:AI_GET
  push.r8
  41 8b 70 18  ; mov rsid, [r8+24]
  bf 05 00 00 00  ; mov rdi, 0x5
  call.rel  ; -> AST_INFER
  %AST_INFER
  pop.r8
  41 8b 40 08  ; mov raxd, [r8+8]
  ret
:AI_CALL
  push.r8
  49 8b 50 10  ; mov rdx, [r8+16]
  48 6b da 40  ; imul rbx, rdx, 64
  48 81 c3 00 00 56 00  ; alu0 rbx, 5636096
  45 8b 60 30  ; mov r12d, [r8+48]
  push.r12
  push.r13
  push.rbx
  push.r12
  4d 31 ed  ; alu31 r13, r13
:AIC_L
  4c 8b 24 24  ; mov r12, [rsp+0]
  4d 39 e5  ; alu39 r13, r12
  jae.rel  ; -> AIC_D
  %AIC_D
  48 8b 5c 24 08  ; mov rbx, [rsp+8]
  4c 8b 44 24 20  ; mov r8, [rsp+32]
  42 0f b6 7c 2b 30  ; movzx rdi, byte [rbx+r13+48]
  43 8b 74 a8 18  ; mov rsid, [r8+24]
  push.r13
  call.rel  ; -> AST_INFER
  %AST_INFER
  pop.r13
  49 83 c5 01  ; alu0 r13, 1
  jmp.rel  ; -> AIC_L
  %AIC_L
:AIC_D
  48 83 c4 10  ; alu0 rsp, 16
  pop.r13
  pop.r12
  pop.r8
  41 8b 40 08  ; mov raxd, [r8+8]
  ret
:AI_BINOP
  push.r8
  push.rdi
  41 8b 48 04  ; mov rcxd, [r8+4]
  48 83 f9 2b  ; alu7 rcx, 43
  jb.rel  ; -> AIB_H
  %AIB_H
  48 83 f9 30  ; alu7 rcx, 48
  ja.rel  ; -> AIB_H
  %AIB_H
  48 31 ff  ; alu31 rdi, rdi
:AIB_H
  48 83 f9 29  ; alu7 rcx, 41
  je.rel  ; -> AIB_SH
  %AIB_SH
  48 83 f9 2a  ; alu7 rcx, 42
  je.rel  ; -> AIB_SH
  %AIB_SH
  push.rdi
  41 8b 70 18  ; mov rsid, [r8+24]
  call.rel  ; -> AST_INFER
  %AST_INFER
  4c 8b 44 24 10  ; mov r8, [rsp+16]
  push.rax
  48 8b 7c 24 08  ; mov rdi, [rsp+8]
  41 8b 70 1c  ; mov rsid, [r8+28]
  call.rel  ; -> AST_INFER
  %AST_INFER
  pop.r9
  pop.rdi
  pop.rdi
  pop.r8
  test.r9.r9
  jne.rel  ; -> AIB_U1
  %AIB_U1
  mov.r9.rax
:AIB_U1
  test.rax.rax
  jne.rel  ; -> AIB_U2
  %AIB_U2
  mov.rax.r9
:AIB_U2
  test.r9.r9
  jne.rel  ; -> AIB_U3
  %AIB_U3
  41 b9 05 00 00 00  ; mov r9, 0x5
  b8 05 00 00 00  ; mov rax, 0x5
:AIB_U3
  push.r8
  push.r9
  41 8b 70 18  ; mov rsid, [r8+24]
  mov.rdi.r9
  call.rel  ; -> AI_PATCH_NUM
  %AI_PATCH_NUM
  4c 8b 44 24 08  ; mov r8, [rsp+8]
  48 8b 3c 24  ; mov rdi, [rsp+0]
  41 8b 70 1c  ; mov rsid, [r8+28]
  call.rel  ; -> AI_PATCH_NUM
  %AI_PATCH_NUM
  pop.r9
  pop.r8
  41 8b 48 04  ; mov rcxd, [r8+4]
  48 83 f9 2b  ; alu7 rcx, 43
  jb.rel  ; -> AIB_RES
  %AIB_RES
  48 83 f9 30  ; alu7 rcx, 48
  ja.rel  ; -> AIB_RES
  %AIB_RES
  4d 89 48 10  ; mov [r8+16], r9
  41 c7 40 08 01 00 00 00  ; mov dword [r8+8], 1
  b8 01 00 00 00  ; mov rax, 0x1
  ret
:AIB_RES
  45 89 48 08  ; mov [r8+8], r9d
  mov.rax.r9
  ret
:AIB_SH
  41 8b 70 18  ; mov rsid, [r8+24]
  call.rel  ; -> AST_INFER
  %AST_INFER
  test.rax.rax
  jne.rel  ; -> AIB_SH1
  %AIB_SH1
  b8 05 00 00 00  ; mov rax, 0x5
:AIB_SH1
  push.rax
  4c 8b 44 24 10  ; mov r8, [rsp+16]
  41 8b 70 1c  ; mov rsid, [r8+28]
  bf 05 00 00 00  ; mov rdi, 0x5
  call.rel  ; -> AST_INFER
  %AST_INFER
  pop.r9
  pop.rdi
  pop.r8
  45 89 48 08  ; mov [r8+8], r9d
  mov.rax.r9
  ret
:AI_PATCH_NUM
  4c 6b d6 40  ; imul r10, rsi, 64
  49 81 c2 00 00 62 00  ; alu0 r10, 6422528
  45 8b 1a  ; mov r11d, [r10+0]
  49 83 fb 01  ; alu7 r11, 1
  jne.rel  ; -> AIPN_D
  %AIPN_D
  45 8b 5a 08  ; mov r11d, [r10+8]
  test.r11.r11
  jne.rel  ; -> AIPN_D
  %AIPN_D
  41 89 7a 08  ; mov [r10+8], rdid
:AIPN_D
  ret
:AST_EMIT
  4c 6b c6 40  ; imul r8, rsi, 64
  49 81 c0 00 00 62 00  ; alu0 r8, 6422528
  41 8b 08  ; mov rcxd, [r8+0]
  48 83 f9 01  ; alu7 rcx, 1
  je.rel  ; -> AE_NUM
  %AE_NUM
  48 83 f9 02  ; alu7 rcx, 2
  je.rel  ; -> AE_VAR
  %AE_VAR
  48 83 f9 03  ; alu7 rcx, 3
  je.rel  ; -> AE_BOOL
  %AE_BOOL
  48 83 f9 04  ; alu7 rcx, 4
  je.rel  ; -> AE_BINOP
  %AE_BINOP
  48 83 f9 05  ; alu7 rcx, 5
  je.rel  ; -> AE_UNOP
  %AE_UNOP
  48 83 f9 06  ; alu7 rcx, 6
  je.rel  ; -> AE_CAST
  %AE_CAST
  48 83 f9 07  ; alu7 rcx, 7
  je.rel  ; -> AE_GET
  %AE_GET
  48 83 f9 08  ; alu7 rcx, 8
  je.rel  ; -> AE_LEN
  %AE_LEN
  48 83 f9 09  ; alu7 rcx, 9
  je.rel  ; -> AE_CALL
  %AE_CALL
  jmp.rel  ; -> ERR_SYN
  %ERR_SYN
:AE_NUM
:AE_BOOL
  49 8b 40 10  ; mov rax, [r8+16]
  jmp.rel  ; -> EM_MOV_RAX_IMM
  %EM_MOV_RAX_IMM
:AE_VAR
  49 8b 40 10  ; mov rax, [r8+16]
  jmp.rel  ; -> EM_LOAD_SLOT
  %EM_LOAD_SLOT
:AE_CAST
  push.r8
  41 8b 70 18  ; mov rsid, [r8+24]
  call.rel  ; -> AST_EMIT
  %AST_EMIT
  pop.r8
  41 8b 48 04  ; mov rcxd, [r8+4]
  push.rcx
  41 8b 70 18  ; mov rsid, [r8+24]
  4c 6b ce 40  ; imul r9, rsi, 64
  49 81 c1 00 00 62 00  ; alu0 r9, 6422528
  45 8b 11  ; mov r10d, [r9+0]
  45 8b 59 08  ; mov r11d, [r9+8]
  pop.rcx
  49 83 fa 01  ; alu7 r10, 1
  je.rel  ; -> AEC_D
  %AEC_D
  4c 39 d9  ; alu39 rcx, r11
  je.rel  ; -> AEC_D
  %AEC_D
  48 83 f9 05  ; alu7 rcx, 5
  je.rel  ; -> AEC_U64
  %AEC_U64
  48 83 f9 09  ; alu7 rcx, 9
  je.rel  ; -> AEC_S64
  %AEC_S64
  48 83 f9 04  ; alu7 rcx, 4
  je.rel  ; -> AEC_U32
  %AEC_U32
  48 83 f9 08  ; alu7 rcx, 8
  je.rel  ; -> AEC_S32
  %AEC_S32
  48 83 f9 02  ; alu7 rcx, 2
  je.rel  ; -> AEC_U8
  %AEC_U8
  48 83 f9 03  ; alu7 rcx, 3
  je.rel  ; -> AEC_U16
  %AEC_U16
  jmp.rel  ; -> AEC_D
  %AEC_D
:AEC_U64
  mov.rax.r11
  call.rel  ; -> TYPE_SIGNED
  %TYPE_SIGNED
  test.rax.rax
  je.rel  ; -> AEC_D
  %AEC_D
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 85 00 00 00  ; mov rax, 0x85
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c0 00 00 00  ; mov rax, 0xc0
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 88 00 00 00  ; mov rax, 0x88
  bf 05 00 00 00  ; mov rdi, 0x5
  call.rel  ; -> EM_JCC_TRAP
  %EM_JCC_TRAP
  jmp.rel  ; -> AEC_D
  %AEC_D
:AEC_S64
  mov.rax.r11
  call.rel  ; -> TYPE_SIGNED
  %TYPE_SIGNED
  test.rax.rax
  jne.rel  ; -> AEC_D
  %AEC_D
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 85 00 00 00  ; mov rax, 0x85
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c0 00 00 00  ; mov rax, 0xc0
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 88 00 00 00  ; mov rax, 0x88
  bf 05 00 00 00  ; mov rdi, 0x5
  call.rel  ; -> EM_JCC_TRAP
  %EM_JCC_TRAP
  jmp.rel  ; -> AEC_D
  %AEC_D
:AEC_U32
  b8 ff ff ff ff  ; mov rax, 0xffffffff
  call.rel  ; -> EM_MOV_RCX_IMM
  %EM_MOV_RCX_IMM
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 39 00 00 00  ; mov rax, 0x39
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c8 00 00 00  ; mov rax, 0xc8
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 87 00 00 00  ; mov rax, 0x87
  bf 05 00 00 00  ; mov rdi, 0x5
  call.rel  ; -> EM_JCC_TRAP
  %EM_JCC_TRAP
  jmp.rel  ; -> AEC_D
  %AEC_D
:AEC_S32
  b8 ff ff ff 7f  ; mov rax, 0x7fffffff
  call.rel  ; -> EM_MOV_RCX_IMM
  %EM_MOV_RCX_IMM
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 39 00 00 00  ; mov rax, 0x39
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c8 00 00 00  ; mov rax, 0xc8
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 8f 00 00 00  ; mov rax, 0x8f
  bf 05 00 00 00  ; mov rdi, 0x5
  call.rel  ; -> EM_JCC_TRAP
  %EM_JCC_TRAP
  jmp.rel  ; -> AEC_D
  %AEC_D
:AEC_U16
  b8 ff ff 00 00  ; mov rax, 0xffff
  call.rel  ; -> EM_MOV_RCX_IMM
  %EM_MOV_RCX_IMM
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 39 00 00 00  ; mov rax, 0x39
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c8 00 00 00  ; mov rax, 0xc8
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 87 00 00 00  ; mov rax, 0x87
  bf 05 00 00 00  ; mov rdi, 0x5
  call.rel  ; -> EM_JCC_TRAP
  %EM_JCC_TRAP
  jmp.rel  ; -> AEC_D
  %AEC_D
:AEC_U8
  b8 ff 00 00 00  ; mov rax, 0xff
  call.rel  ; -> EM_MOV_RCX_IMM
  %EM_MOV_RCX_IMM
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 39 00 00 00  ; mov rax, 0x39
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c8 00 00 00  ; mov rax, 0xc8
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 87 00 00 00  ; mov rax, 0x87
  bf 05 00 00 00  ; mov rdi, 0x5
  call.rel  ; -> EM_JCC_TRAP
  %EM_JCC_TRAP
:AEC_D
  ret
:AE_UNOP
  push.r8
  41 8b 70 18  ; mov rsid, [r8+24]
  call.rel  ; -> AST_EMIT
  %AST_EMIT
  pop.r8
  41 8b 48 04  ; mov rcxd, [r8+4]
  48 83 f9 31  ; alu7 rcx, 49
  je.rel  ; -> AEU_NEG
  %AEU_NEG
  41 8b 48 08  ; mov rcxd, [r8+8]
  48 83 f9 01  ; alu7 rcx, 1
  jne.rel  ; -> AEU_BNOT
  %AEU_BNOT
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 83 00 00 00  ; mov rax, 0x83
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 f0 00 00 00  ; mov rax, 0xf0
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 01 00 00 00  ; mov rax, 0x1
  call.rel  ; -> EMIT_B
  %EMIT_B
  ret
:AEU_BNOT
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 f7 00 00 00  ; mov rax, 0xf7
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 d0 00 00 00  ; mov rax, 0xd0
  call.rel  ; -> EMIT_B
  %EMIT_B
  41 8b 40 08  ; mov raxd, [r8+8]
  jmp.rel  ; -> EM_MASK_TYPE
  %EM_MASK_TYPE
:AEU_NEG
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 f7 00 00 00  ; mov rax, 0xf7
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 d8 00 00 00  ; mov rax, 0xd8
  call.rel  ; -> EMIT_B
  %EMIT_B
  ret
:AE_LEN
  49 8b 58 10  ; mov rbx, [r8+16]
  41 8b 48 0c  ; mov rcxd, [r8+12]
  48 83 f9 01  ; alu7 rcx, 1
  je.rel  ; -> AEL_LOC
  %AEL_LOC
  8b 43 20  ; mov raxd, [rbx+32]
  48 83 f8 02  ; alu7 rax, 2
  je.rel  ; -> AEL_POOL
  %AEL_POOL
:AEL_LOC
  48 8b 43 28  ; mov rax, [rbx+40]
  jmp.rel  ; -> EM_MOV_RAX_IMM
  %EM_MOV_RAX_IMM
:AEL_POOL
  48 8b 43 30  ; mov rax, [rbx+48]
  call.rel  ; -> EM_MOV_RAX_IMM
  %EM_MOV_RAX_IMM
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 8b 00 00 00  ; mov rax, 0x8b
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 40 00 00 00  ; mov rax, 0x40
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 08 00 00 00  ; mov rax, 0x8
  call.rel  ; -> EMIT_B
  %EMIT_B
  ret
:AE_GET
  push.r8
  41 8b 70 18  ; mov rsid, [r8+24]
  call.rel  ; -> AST_EMIT
  %AST_EMIT
  pop.r9
  45 8b 61 0c  ; mov r12d, [r9+12]
  49 8b 59 10  ; mov rbx, [r9+16]
  push.r12
  b8 50 00 00 00  ; mov rax, 0x50
  call.rel  ; -> EMIT_B
  %EMIT_B
  4c 8b 24 24  ; mov r12, [rsp+0]
  test.r12.r12
  je.rel  ; -> AEG_GLOB
  %AEG_GLOB
  8b 43 24  ; mov raxd, [rbx+36]
  call.rel  ; -> EM_LOAD_SLOT
  %EM_LOAD_SLOT
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 89 00 00 00  ; mov rax, 0x89
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c2 00 00 00  ; mov rax, 0xc2
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 49 00 00 00  ; mov rax, 0x49
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 b8 00 00 00  ; mov rax, 0xb8
  call.rel  ; -> EMIT_B
  %EMIT_B
  48 8b 43 30  ; mov rax, [rbx+48]
  call.rel  ; -> EMIT_Q
  %EMIT_Q
  jmp.rel  ; -> AEG_CHK
  %AEG_CHK
:AEG_GLOB
  8b 43 20  ; mov raxd, [rbx+32]
  48 83 f8 02  ; alu7 rax, 2
  je.rel  ; -> AEG_POOL
  %AEG_POOL
  48 83 f8 03  ; alu7 rax, 3
  je.rel  ; -> AEG_TEXT
  %AEG_TEXT
  48 8b 43 30  ; mov rax, [rbx+48]
  call.rel  ; -> EM_MOV_RDX_IMM
  %EM_MOV_RDX_IMM
  b8 49 00 00 00  ; mov rax, 0x49
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 b8 00 00 00  ; mov rax, 0xb8
  call.rel  ; -> EMIT_B
  %EMIT_B
  48 8b 43 28  ; mov rax, [rbx+40]
  call.rel  ; -> EMIT_Q
  %EMIT_Q
  jmp.rel  ; -> AEG_CHK
  %AEG_CHK
:AEG_TEXT
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 ba 00 00 00  ; mov rax, 0xba
  call.rel  ; -> EMIT_B
  %EMIT_B
  49 8b 4e 18  ; mov rcx, [r14+24]
  48 8b 53 30  ; mov rdx, [rbx+48]
  call.rel  ; -> ADD_TFIX
  %ADD_TFIX
  xor.rax32
  call.rel  ; -> EMIT_Q
  %EMIT_Q
  b8 49 00 00 00  ; mov rax, 0x49
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 b8 00 00 00  ; mov rax, 0xb8
  call.rel  ; -> EMIT_B
  %EMIT_B
  48 8b 43 28  ; mov rax, [rbx+40]
  call.rel  ; -> EMIT_Q
  %EMIT_Q
  jmp.rel  ; -> AEG_CHK
  %AEG_CHK
:AEG_POOL
  48 8b 43 30  ; mov rax, [rbx+48]
  call.rel  ; -> EM_MOV_RDX_IMM
  %EM_MOV_RDX_IMM
  b8 4c 00 00 00  ; mov rax, 0x4c
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 8b 00 00 00  ; mov rax, 0x8b
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 42 00 00 00  ; mov rax, 0x42
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 08 00 00 00  ; mov rax, 0x8
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 8b 00 00 00  ; mov rax, 0x8b
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 12 00 00 00  ; mov rax, 0x12
  call.rel  ; -> EMIT_B
  %EMIT_B
:AEG_CHK
  b8 59 00 00 00  ; mov rax, 0x59
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 4c 00 00 00  ; mov rax, 0x4c
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 39 00 00 00  ; mov rax, 0x39
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c1 00 00 00  ; mov rax, 0xc1
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 83 00 00 00  ; mov rax, 0x83
  bf 03 00 00 00  ; mov rdi, 0x3
  call.rel  ; -> EM_JCC_TRAP
  %EM_JCC_TRAP
  pop.r12
  test.r12.r12
  je.rel  ; -> AEG_ETG
  %AEG_ETG
  8b 43 20  ; mov raxd, [rbx+32]
  jmp.rel  ; -> AEG_ETS
  %AEG_ETS
:AEG_ETG
  8b 43 24  ; mov raxd, [rbx+36]
:AEG_ETS
  call.rel  ; -> ELEM_SHIFT
  %ELEM_SHIFT
  48 83 f8 00  ; alu7 rax, 0
  je.rel  ; -> AEG_L1
  %AEG_L1
  48 83 f8 01  ; alu7 rax, 1
  je.rel  ; -> AEG_L2
  %AEG_L2
  48 83 f8 02  ; alu7 rax, 2
  je.rel  ; -> AEG_L4
  %AEG_L4
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 8b 00 00 00  ; mov rax, 0x8b
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 04 00 00 00  ; mov rax, 0x4
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 ca 00 00 00  ; mov rax, 0xca
  call.rel  ; -> EMIT_B
  %EMIT_B
  ret
:AEG_L4
  b8 8b 00 00 00  ; mov rax, 0x8b
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 04 00 00 00  ; mov rax, 0x4
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 8a 00 00 00  ; mov rax, 0x8a
  call.rel  ; -> EMIT_B
  %EMIT_B
  ret
:AEG_L2
  b8 0f 00 00 00  ; mov rax, 0xf
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 b7 00 00 00  ; mov rax, 0xb7
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 04 00 00 00  ; mov rax, 0x4
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 4a 00 00 00  ; mov rax, 0x4a
  call.rel  ; -> EMIT_B
  %EMIT_B
  ret
:AEG_L1
  b8 0f 00 00 00  ; mov rax, 0xf
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 b6 00 00 00  ; mov rax, 0xb6
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 04 00 00 00  ; mov rax, 0x4
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 0a 00 00 00  ; mov rax, 0xa
  call.rel  ; -> EMIT_B
  %EMIT_B
  ret
:AE_CALL
  push.r8
  45 8b 60 30  ; mov r12d, [r8+48]
  push.r12
  push.r13
  push.r12
  4d 31 ed  ; alu31 r13, r13
:AECL_L
  4c 8b 24 24  ; mov r12, [rsp+0]
  4d 39 e5  ; alu39 r13, r12
  jae.rel  ; -> AECL_D
  %AECL_D
  4c 8b 44 24 18  ; mov r8, [rsp+24]
  43 8b 74 a8 18  ; mov rsid, [r8+24]
  push.r13
  call.rel  ; -> AST_EMIT
  %AST_EMIT
  pop.r13
  b8 50 00 00 00  ; mov rax, 0x50
  call.rel  ; -> EMIT_B
  %EMIT_B
  49 83 c5 01  ; alu0 r13, 1
  jmp.rel  ; -> AECL_L
  %AECL_L
:AECL_D
  pop.r12
  pop.r13
  pop.r12
  pop.r8
  push.r12
  49 8b 50 10  ; mov rdx, [r8+16]
  b8 e8 00 00 00  ; mov rax, 0xe8
  call.rel  ; -> EMIT_B
  %EMIT_B
  49 8b 4e 18  ; mov rcx, [r14+24]
  call.rel  ; -> ADD_CFIX
  %ADD_CFIX
  xor.rax32
  call.rel  ; -> EMIT_W
  %EMIT_W
  pop.r12
  test.r12.r12
  je.rel  ; -> AECL_RET
  %AECL_RET
  49 c1 e4 03  ; shl r12, 3
  push.r12
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 81 00 00 00  ; mov rax, 0x81
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c4 00 00 00  ; mov rax, 0xc4
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rax
  call.rel  ; -> EMIT_W
  %EMIT_W
:AECL_RET
  ret
:AE_BINOP
  push.r8
  41 8b 70 18  ; mov rsid, [r8+24]
  call.rel  ; -> AST_EMIT
  %AST_EMIT
  b8 50 00 00 00  ; mov rax, 0x50
  call.rel  ; -> EMIT_B
  %EMIT_B
  4c 8b 04 24  ; mov r8, [rsp+0]
  41 8b 70 1c  ; mov rsid, [r8+28]
  call.rel  ; -> AST_EMIT
  %AST_EMIT
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 89 00 00 00  ; mov rax, 0x89
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c1 00 00 00  ; mov rax, 0xc1
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 58 00 00 00  ; mov rax, 0x58
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.r8
  41 8b 58 04  ; mov rbxd, [r8+4]
  45 8b 60 08  ; mov r12d, [r8+8]
  48 83 fb 21  ; alu7 rbx, 33
  je.rel  ; -> AEB_ADD
  %AEB_ADD
  48 83 fb 22  ; alu7 rbx, 34
  je.rel  ; -> AEB_SUB
  %AEB_SUB
  48 83 fb 23  ; alu7 rbx, 35
  je.rel  ; -> AEB_MUL
  %AEB_MUL
  48 83 fb 24  ; alu7 rbx, 36
  je.rel  ; -> AEB_DIV
  %AEB_DIV
  48 83 fb 25  ; alu7 rbx, 37
  je.rel  ; -> AEB_REM
  %AEB_REM
  48 83 fb 26  ; alu7 rbx, 38
  je.rel  ; -> AEB_AND
  %AEB_AND
  48 83 fb 27  ; alu7 rbx, 39
  je.rel  ; -> AEB_OR
  %AEB_OR
  48 83 fb 28  ; alu7 rbx, 40
  je.rel  ; -> AEB_XOR
  %AEB_XOR
  48 83 fb 29  ; alu7 rbx, 41
  je.rel  ; -> AEB_SHL
  %AEB_SHL
  48 83 fb 2a  ; alu7 rbx, 42
  je.rel  ; -> AEB_SHR
  %AEB_SHR
  4d 8b 60 10  ; mov r12, [r8+16]
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 39 00 00 00  ; mov rax, 0x39
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c8 00 00 00  ; mov rax, 0xc8
  call.rel  ; -> EMIT_B
  %EMIT_B
  mov.rax.r12
  call.rel  ; -> TYPE_SIGNED
  %TYPE_SIGNED
  mov.r13.rax
  48 83 fb 2b  ; alu7 rbx, 43
  je.rel  ; -> SET_E
  %SET_E
  48 83 fb 2c  ; alu7 rbx, 44
  je.rel  ; -> SET_NE
  %SET_NE
  test.r13.r13
  jne.rel  ; -> SET_S
  %SET_S
  48 83 fb 2d  ; alu7 rbx, 45
  je.rel  ; -> SET_B
  %SET_B
  48 83 fb 2e  ; alu7 rbx, 46
  je.rel  ; -> SET_BE
  %SET_BE
  48 83 fb 2f  ; alu7 rbx, 47
  je.rel  ; -> SET_A
  %SET_A
  ba 93 00 00 00  ; mov rdx, 0x93
  jmp.rel  ; -> SET_EM
  %SET_EM
:SET_E
  ba 94 00 00 00  ; mov rdx, 0x94
  jmp.rel  ; -> SET_EM
  %SET_EM
:SET_NE
  ba 95 00 00 00  ; mov rdx, 0x95
  jmp.rel  ; -> SET_EM
  %SET_EM
:SET_B
  ba 92 00 00 00  ; mov rdx, 0x92
  jmp.rel  ; -> SET_EM
  %SET_EM
:SET_BE
  ba 96 00 00 00  ; mov rdx, 0x96
  jmp.rel  ; -> SET_EM
  %SET_EM
:SET_A
  ba 97 00 00 00  ; mov rdx, 0x97
  jmp.rel  ; -> SET_EM
  %SET_EM
:SET_S
  48 83 fb 2d  ; alu7 rbx, 45
  je.rel  ; -> SET_L
  %SET_L
  48 83 fb 2e  ; alu7 rbx, 46
  je.rel  ; -> SET_LE
  %SET_LE
  48 83 fb 2f  ; alu7 rbx, 47
  je.rel  ; -> SET_G
  %SET_G
  ba 9d 00 00 00  ; mov rdx, 0x9d
  jmp.rel  ; -> SET_EM
  %SET_EM
:SET_L
  ba 9c 00 00 00  ; mov rdx, 0x9c
  jmp.rel  ; -> SET_EM
  %SET_EM
:SET_LE
  ba 9e 00 00 00  ; mov rdx, 0x9e
  jmp.rel  ; -> SET_EM
  %SET_EM
:SET_G
  ba 9f 00 00 00  ; mov rdx, 0x9f
:SET_EM
  b8 0f 00 00 00  ; mov rax, 0xf
  call.rel  ; -> EMIT_B
  %EMIT_B
  mov.rax.rdx
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c0 00 00 00  ; mov rax, 0xc0
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 0f 00 00 00  ; mov rax, 0xf
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 b6 00 00 00  ; mov rax, 0xb6
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c0 00 00 00  ; mov rax, 0xc0
  call.rel  ; -> EMIT_B
  %EMIT_B
  ret
:AEB_ADD
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 01 00 00 00  ; mov rax, 0x1
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c8 00 00 00  ; mov rax, 0xc8
  call.rel  ; -> EMIT_B
  %EMIT_B
  mov.rax.r12
  jmp.rel  ; -> EM_MASK_TYPE
  %EM_MASK_TYPE
:AEB_SUB
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 29 00 00 00  ; mov rax, 0x29
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c8 00 00 00  ; mov rax, 0xc8
  call.rel  ; -> EMIT_B
  %EMIT_B
  mov.rax.r12
  jmp.rel  ; -> EM_MASK_TYPE
  %EM_MASK_TYPE
:AEB_MUL
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 0f 00 00 00  ; mov rax, 0xf
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 af 00 00 00  ; mov rax, 0xaf
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c1 00 00 00  ; mov rax, 0xc1
  call.rel  ; -> EMIT_B
  %EMIT_B
  mov.rax.r12
  jmp.rel  ; -> EM_MASK_TYPE
  %EM_MASK_TYPE
:AEB_AND
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 21 00 00 00  ; mov rax, 0x21
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c8 00 00 00  ; mov rax, 0xc8
  call.rel  ; -> EMIT_B
  %EMIT_B
  mov.rax.r12
  jmp.rel  ; -> EM_MASK_TYPE
  %EM_MASK_TYPE
:AEB_OR
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 09 00 00 00  ; mov rax, 0x9
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c8 00 00 00  ; mov rax, 0xc8
  call.rel  ; -> EMIT_B
  %EMIT_B
  mov.rax.r12
  jmp.rel  ; -> EM_MASK_TYPE
  %EM_MASK_TYPE
:AEB_XOR
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 31 00 00 00  ; mov rax, 0x31
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c8 00 00 00  ; mov rax, 0xc8
  call.rel  ; -> EMIT_B
  %EMIT_B
  mov.rax.r12
  jmp.rel  ; -> EM_MASK_TYPE
  %EM_MASK_TYPE
:AEB_DIV
:AEB_REM
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 85 00 00 00  ; mov rax, 0x85
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c9 00 00 00  ; mov rax, 0xc9
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 84 00 00 00  ; mov rax, 0x84
  bf 02 00 00 00  ; mov rdi, 0x2
  call.rel  ; -> EM_JCC_TRAP
  %EM_JCC_TRAP
  mov.rax.r12
  call.rel  ; -> TYPE_SIGNED
  %TYPE_SIGNED
  test.rax.rax
  jne.rel  ; -> AEBD_S
  %AEBD_S
  b8 31 00 00 00  ; mov rax, 0x31
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 d2 00 00 00  ; mov rax, 0xd2
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 f7 00 00 00  ; mov rax, 0xf7
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 f1 00 00 00  ; mov rax, 0xf1
  call.rel  ; -> EMIT_B
  %EMIT_B
  jmp.rel  ; -> AEBD_R
  %AEBD_R
:AEBD_S
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 99 00 00 00  ; mov rax, 0x99
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 f7 00 00 00  ; mov rax, 0xf7
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 f9 00 00 00  ; mov rax, 0xf9
  call.rel  ; -> EMIT_B
  %EMIT_B
:AEBD_R
  48 83 fb 25  ; alu7 rbx, 37
  jne.rel  ; -> AEBD_Q
  %AEBD_Q
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 89 00 00 00  ; mov rax, 0x89
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 d0 00 00 00  ; mov rax, 0xd0
  call.rel  ; -> EMIT_B
  %EMIT_B
:AEBD_Q
  mov.rax.r12
  jmp.rel  ; -> EM_MASK_TYPE
  %EM_MASK_TYPE
:AEB_SHL
:AEB_SHR
  mov.rax.r12
  call.rel  ; -> TYPE_WIDTH
  %TYPE_WIDTH
  push.rax
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 83 00 00 00  ; mov rax, 0x83
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 f9 00 00 00  ; mov rax, 0xf9
  call.rel  ; -> EMIT_B
  %EMIT_B
  pop.rax
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 83 00 00 00  ; mov rax, 0x83
  bf 07 00 00 00  ; mov rdi, 0x7
  call.rel  ; -> EM_JCC_TRAP
  %EM_JCC_TRAP
  48 83 fb 29  ; alu7 rbx, 41
  je.rel  ; -> AEBS_L
  %AEBS_L
  mov.rax.r12
  call.rel  ; -> TYPE_SIGNED
  %TYPE_SIGNED
  test.rax.rax
  jne.rel  ; -> AEBS_SAR
  %AEBS_SAR
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 d3 00 00 00  ; mov rax, 0xd3
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 e8 00 00 00  ; mov rax, 0xe8
  call.rel  ; -> EMIT_B
  %EMIT_B
  jmp.rel  ; -> AEBS_M
  %AEBS_M
:AEBS_SAR
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 d3 00 00 00  ; mov rax, 0xd3
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 f8 00 00 00  ; mov rax, 0xf8
  call.rel  ; -> EMIT_B
  %EMIT_B
  jmp.rel  ; -> AEBS_M
  %AEBS_M
:AEBS_L
  b8 48 00 00 00  ; mov rax, 0x48
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 d3 00 00 00  ; mov rax, 0xd3
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 e0 00 00 00  ; mov rax, 0xe0
  call.rel  ; -> EMIT_B
  %EMIT_B
:AEBS_M
  mov.rax.r12
  jmp.rel  ; -> EM_MASK_TYPE
  %EM_MASK_TYPE
:EM_MASK_TYPE
  48 83 f8 02  ; alu7 rax, 2
  je.rel  ; -> EMT_8
  %EMT_8
  48 83 f8 03  ; alu7 rax, 3
  je.rel  ; -> EMT_16
  %EMT_16
  48 83 f8 04  ; alu7 rax, 4
  je.rel  ; -> EMT_32
  %EMT_32
  ret
:EMT_8
  b8 0f 00 00 00  ; mov rax, 0xf
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 b6 00 00 00  ; mov rax, 0xb6
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c0 00 00 00  ; mov rax, 0xc0
  call.rel  ; -> EMIT_B
  %EMIT_B
  ret
:EMT_16
  b8 0f 00 00 00  ; mov rax, 0xf
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 b7 00 00 00  ; mov rax, 0xb7
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c0 00 00 00  ; mov rax, 0xc0
  call.rel  ; -> EMIT_B
  %EMIT_B
  ret
:EMT_32
  b8 89 00 00 00  ; mov rax, 0x89
  call.rel  ; -> EMIT_B
  %EMIT_B
  b8 c0 00 00 00  ; mov rax, 0xc0
  call.rel  ; -> EMIT_B
  %EMIT_B
  ret
:FINISH_BIN
  49 8b 4e 60  ; mov rcx, [r14+96]
  48 31 db  ; alu31 rbx, rbx
:FB_CL
  48 39 cb  ; alu39 rbx, rcx
  jae.rel  ; -> FB_CD
  %FB_CD
  48 6b fb 10  ; imul rdi, rbx, 16
  48 81 c7 00 00 59 00  ; alu0 rdi, 5832704
  4c 8b 07  ; mov r8, [rdi+0]
  4c 8b 4f 08  ; mov r9, [rdi+8]
  49 6b f1 40  ; imul rsi, r9, 64
  48 81 c6 00 00 56 00  ; alu0 rsi, 5636096
  48 8b 46 28  ; mov rax, [rsi+40]
  push.rcx
  mov.rcx.r8
  call.rel  ; -> PATCH_REL32
  %PATCH_REL32
  pop.rcx
  48 83 c3 01  ; alu0 rbx, 1
  jmp.rel  ; -> FB_CL
  %FB_CL
:FB_CD
  49 8b 46 18  ; mov rax, [r14+24]
  48 81 c0 00 00 40 00  ; alu0 rax, 4194304
  49 89 86 f0 00 00 00  ; mov [r14+240], rax
  be 00 00 51 00  ; mov rsi, 0x510000
  49 8b 4e 50  ; mov rcx, [r14+80]
  call.rel  ; -> EMIT_BUF
  %EMIT_BUF
  49 8b 4e 68  ; mov rcx, [r14+104]
  4d 8b a6 f0 00 00 00  ; mov r12, [r14+240]
  48 31 db  ; alu31 rbx, rbx
:FB_TL
  48 39 cb  ; alu39 rbx, rcx
  jae.rel  ; -> FB_TD
  %FB_TD
  48 6b fb 10  ; imul rdi, rbx, 16
  48 81 c7 00 00 61 00  ; alu0 rdi, 6356992
  4c 8b 07  ; mov r8, [rdi+0]
  48 8b 47 08  ; mov rax, [rdi+8]
  4c 01 e0  ; alu1 rax, r12
  4b 89 04 07  ; mov [r15+0], rax
  48 83 c3 01  ; alu0 rbx, 1
  jmp.rel  ; -> FB_TL
  %FB_TL
:FB_TD
  49 8b 46 18  ; mov rax, [r14+24]
  49 89 47 60  ; mov [r15+96], rax
  49 89 47 68  ; mov [r15+104], rax
  49 8b 46 58  ; mov rax, [r14+88]
  48 81 c0 ff 0f 80 00  ; alu0 rax, 8392703
  48 81 e0 00 f0 ff ff  ; alu4 rax, -4096
  49 89 87 a0 00 00 00  ; mov [r15+160], rax
  ret
:EMIT_ENLARGE_HELPER
  48 8d 35  ; lea rsi, [rip+H_ENL_BYTES]
  %H_ENL_BYTES
  b9 8e 00 00 00  ; mov ecx, 142
  call.rel  ; -> EMIT_BUF
  %EMIT_BUF
  ret
:EMIT_ENVREAD_HELPER
  48 8d 35  ; lea rsi, [rip+H_ENV_BYTES]
  %H_ENV_BYTES
  b9 71 00 00 00  ; mov ecx, 113
  call.rel  ; -> EMIT_BUF
  %EMIT_BUF
  ret
:OUT_ELF_HDR
  7f 45 4c 46 02 01 01 00 00 00 00 00 00 00 00 00
  02 00 3e 00 01 00 00 00 b0 00 40 00 00 00 00 00
  40 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
  00 00 00 00 40 00 38 00 02 00 00 00 00 00 00 00
  01 00 00 00 05 00 00 00 00 00 00 00 00 00 00 00
  00 00 40 00 00 00 00 00 00 00 40 00 00 00 00 00
  00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
  00 10 00 00 00 00 00 00 01 00 00 00 06 00 00 00
  00 00 00 00 00 00 00 00 00 00 00 10 00 00 00 00
  00 00 00 10 00 00 00 00 00 00 00 00 00 00 00 00
  00 00 80 00 00 00 00 00 00 10 00 00 00 00 00 00
:H_START1
  48 8b 04 24 48 8d 34 c4 48 83 c6 10 48 89 f2 48
  31 c9 48 83 3a 00 74 09 48 83 c2 08 48 ff c1 eb
  f1 48 bf 00 00 80 10 00 00 00 00 48 89 37 48 89
  4f 08 49 bf 00 00 00 10 00 00 00 00 48 bc 00 00
  80 10 00 00 00 00 48 89 e5
:H_EXIT
  89 c7 b8 3c 00 00 00 0f 05
:H_FNPRO
  55 48 89 e5 48 81 ec 00 04 00 00 4c 39 fc
:H_FNZERO
  48 89 e7 31 c0 b9 80 00 00 00 f3 48 ab
:H_FNEPI
  31 c0 c9 c3
:H_ENL_BYTES
  48 3b 77 08 77 03 31 c0 c3 b9 3f 00 00 00 29 d1
  48 89 f0 48 d3 e8 74 08 48 c7 c0 ea ff ff ff c3
  53 41 54 48 89 fb 49 89 f4 89 d1 48 89 f2 48 d3
  e2 48 8b 3b 48 85 ff 75 23 31 ff 48 89 d6 ba 03
  00 00 00 41 ba 22 00 00 00 49 c7 c0 ff ff ff ff
  45 31 c9 b8 09 00 00 00 0f 05 eb 14 48 8b 73 08
  48 d3 e6 41 ba 01 00 00 00 b8 19 00 00 00 0f 05
  48 3d 01 f0 ff ff 72 09 48 c7 c0 f4 ff ff ff eb
  09 48 89 03 4c 89 63 08 31 c0 41 5c 5b c3
:H_ENV_BYTES
  48 39 d1 77 08 48 29 ca 49 39 d0 76 0c bf 67 00
  00 00 b8 3c 00 00 00 0f 05 48 b8 00 00 80 10 00
  00 00 00 48 3b 78 08 72 08 48 c7 c0 ff ff ff ff
  c3 48 8b 00 4c 8b 0c f8 45 31 d2 43 80 3c 11 00
  74 05 49 ff c2 eb f4 4d 39 c2 76 08 48 c7 c0 ff
  ff ff ff c3 48 01 ce 45 31 db 4d 39 d3 73 0e 43
  0f b6 04 19 42 88 04 1e 49 ff c3 eb ed 4c 89 d0
  c3
:S_MSG1
  .s "om4: line "
:S_MSG2
  .s ": error "
:S_NL
  .s "\n"
:S_MAIN
  .s "main\0"
:S_X86LINUX
  .s "x86linux\0"
:KWTAB
  62 6f 6f 6c 00 00 00 00 00 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00  ; kw bool=1
  75 63 68 61 72 00 00 00 00 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00  ; kw uchar=2
  75 38 00 00 00 00 00 00 00 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00  ; kw u8=2
  75 73 68 6f 72 74 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00  ; kw ushort=3
  75 31 36 00 00 00 00 00 00 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00  ; kw u16=3
  75 69 6e 74 00 00 00 00 00 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00  ; kw uint=4
  75 33 32 00 00 00 00 00 00 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00  ; kw u32=4
  75 6c 6f 6e 67 00 00 00 00 00 00 00 00 00 00 00 05 00 00 00 00 00 00 00  ; kw ulong=5
  75 36 34 00 00 00 00 00 00 00 00 00 00 00 00 00 05 00 00 00 00 00 00 00  ; kw u64=5
  62 79 74 65 00 00 00 00 00 00 00 00 00 00 00 00 06 00 00 00 00 00 00 00  ; kw byte=6
  69 38 00 00 00 00 00 00 00 00 00 00 00 00 00 00 06 00 00 00 00 00 00 00  ; kw i8=6
  73 68 6f 72 74 00 00 00 00 00 00 00 00 00 00 00 07 00 00 00 00 00 00 00  ; kw short=7
  69 31 36 00 00 00 00 00 00 00 00 00 00 00 00 00 07 00 00 00 00 00 00 00  ; kw i16=7
  69 6e 74 00 00 00 00 00 00 00 00 00 00 00 00 00 08 00 00 00 00 00 00 00  ; kw int=8
  69 33 32 00 00 00 00 00 00 00 00 00 00 00 00 00 08 00 00 00 00 00 00 00  ; kw i32=8
  6c 6f 6e 67 00 00 00 00 00 00 00 00 00 00 00 00 09 00 00 00 00 00 00 00  ; kw long=9
  69 36 34 00 00 00 00 00 00 00 00 00 00 00 00 00 09 00 00 00 00 00 00 00  ; kw i64=9
  76 6f 69 64 00 00 00 00 00 00 00 00 00 00 00 00 0a 00 00 00 00 00 00 00  ; kw void=10
  61 64 64 00 00 00 00 00 00 00 00 00 00 00 00 00 21 00 00 00 00 00 00 00  ; kw add=33
  73 75 62 00 00 00 00 00 00 00 00 00 00 00 00 00 22 00 00 00 00 00 00 00  ; kw sub=34
  6d 75 6c 00 00 00 00 00 00 00 00 00 00 00 00 00 23 00 00 00 00 00 00 00  ; kw mul=35
  64 69 76 00 00 00 00 00 00 00 00 00 00 00 00 00 24 00 00 00 00 00 00 00  ; kw div=36
  72 65 6d 00 00 00 00 00 00 00 00 00 00 00 00 00 25 00 00 00 00 00 00 00  ; kw rem=37
  61 6e 64 00 00 00 00 00 00 00 00 00 00 00 00 00 26 00 00 00 00 00 00 00  ; kw and=38
  6f 72 00 00 00 00 00 00 00 00 00 00 00 00 00 00 27 00 00 00 00 00 00 00  ; kw or=39
  78 6f 72 00 00 00 00 00 00 00 00 00 00 00 00 00 28 00 00 00 00 00 00 00  ; kw xor=40
  73 68 6c 00 00 00 00 00 00 00 00 00 00 00 00 00 29 00 00 00 00 00 00 00  ; kw shl=41
  73 68 72 00 00 00 00 00 00 00 00 00 00 00 00 00 2a 00 00 00 00 00 00 00  ; kw shr=42
  65 71 00 00 00 00 00 00 00 00 00 00 00 00 00 00 2b 00 00 00 00 00 00 00  ; kw eq=43
  6e 65 00 00 00 00 00 00 00 00 00 00 00 00 00 00 2c 00 00 00 00 00 00 00  ; kw ne=44
  6c 74 00 00 00 00 00 00 00 00 00 00 00 00 00 00 2d 00 00 00 00 00 00 00  ; kw lt=45
  6c 65 00 00 00 00 00 00 00 00 00 00 00 00 00 00 2e 00 00 00 00 00 00 00  ; kw le=46
  67 74 00 00 00 00 00 00 00 00 00 00 00 00 00 00 2f 00 00 00 00 00 00 00  ; kw gt=47
  67 65 00 00 00 00 00 00 00 00 00 00 00 00 00 00 30 00 00 00 00 00 00 00  ; kw ge=48
  6e 65 67 00 00 00 00 00 00 00 00 00 00 00 00 00 31 00 00 00 00 00 00 00  ; kw neg=49
  6e 6f 74 00 00 00 00 00 00 00 00 00 00 00 00 00 32 00 00 00 00 00 00 00  ; kw not=50
  67 65 74 00 00 00 00 00 00 00 00 00 00 00 00 00 33 00 00 00 00 00 00 00  ; kw get=51
  6c 65 6e 00 00 00 00 00 00 00 00 00 00 00 00 00 34 00 00 00 00 00 00 00  ; kw len=52
  72 65 61 64 00 00 00 00 00 00 00 00 00 00 00 00 35 00 00 00 00 00 00 00  ; kw read=53
  77 72 69 74 65 00 00 00 00 00 00 00 00 00 00 00 36 00 00 00 00 00 00 00  ; kw write=54
  74 72 75 65 00 00 00 00 00 00 00 00 00 00 00 00 37 00 00 00 00 00 00 00  ; kw true=55
  66 61 6c 73 65 00 00 00 00 00 00 00 00 00 00 00 38 00 00 00 00 00 00 00  ; kw false=56
  66 6e 00 00 00 00 00 00 00 00 00 00 00 00 00 00 40 00 00 00 00 00 00 00  ; kw fn=64
  74 6f 00 00 00 00 00 00 00 00 00 00 00 00 00 00 41 00 00 00 00 00 00 00  ; kw to=65
  65 6e 64 00 00 00 00 00 00 00 00 00 00 00 00 00 42 00 00 00 00 00 00 00  ; kw end=66
  69 66 00 00 00 00 00 00 00 00 00 00 00 00 00 00 43 00 00 00 00 00 00 00  ; kw if=67
  65 6c 73 65 00 00 00 00 00 00 00 00 00 00 00 00 44 00 00 00 00 00 00 00  ; kw else=68
  77 68 69 6c 65 00 00 00 00 00 00 00 00 00 00 00 45 00 00 00 00 00 00 00  ; kw while=69
  62 6f 75 6e 64 00 00 00 00 00 00 00 00 00 00 00 46 00 00 00 00 00 00 00  ; kw bound=70
  66 6f 72 00 00 00 00 00 00 00 00 00 00 00 00 00 47 00 00 00 00 00 00 00  ; kw for=71
  72 65 74 00 00 00 00 00 00 00 00 00 00 00 00 00 48 00 00 00 00 00 00 00  ; kw ret=72
  67 6c 6f 62 61 6c 00 00 00 00 00 00 00 00 00 00 4e 00 00 00 00 00 00 00  ; kw global=78
  74 65 78 74 00 00 00 00 00 00 00 00 00 00 00 00 4f 00 00 00 00 00 00 00  ; kw text=79
  70 75 74 00 00 00 00 00 00 00 00 00 00 00 00 00 50 00 00 00 00 00 00 00  ; kw put=80
  65 78 69 74 00 00 00 00 00 00 00 00 00 00 00 00 52 00 00 00 00 00 00 00  ; kw exit=82
  6e 6f 74 65 00 00 00 00 00 00 00 00 00 00 00 00 53 00 00 00 00 00 00 00  ; kw note=83
  6e 65 77 00 00 00 00 00 00 00 00 00 00 00 00 00 54 00 00 00 00 00 00 00  ; kw new=84
  65 6e 6c 61 72 67 65 00 00 00 00 00 00 00 00 00 55 00 00 00 00 00 00 00  ; kw enlarge=85
  65 6e 76 63 6e 74 00 00 00 00 00 00 00 00 00 00 56 00 00 00 00 00 00 00  ; kw envcnt=86
  65 6e 76 72 65 61 64 00 00 00 00 00 00 00 00 00 57 00 00 00 00 00 00 00  ; kw envread=87
  74 61 72 67 65 74 00 00 00 00 00 00 00 00 00 00 58 00 00 00 00 00 00 00  ; kw target=88
  00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00  ; end of KWTAB
