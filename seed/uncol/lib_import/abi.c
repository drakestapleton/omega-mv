// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Drake Stapleton
// seed/uncol/lib_import/abi.c: the foreign side of test_lib_import.sh. Each f<n> weighs its n arguments with
// distinct primes, so any swapped, lost or shifted argument changes the result, and faults on a misaligned stack.
// (This file is a C library on purpose: it is the other side of the calling convention under test.)
#include <stdint.h>
#include <stdbool.h>
#define A(k) uint64_t a##k
#ifdef __aarch64__
/* AArch64 faults by itself on a misaligned SP; the check keeps the same meaning */
#define CHK if(((uintptr_t)__builtin_frame_address(0)&15)!=0) return 0xdead;
#else
#define CHK if(((uintptr_t)__builtin_frame_address(0)&15)!=0) return 0xdead;\
  __asm__ volatile("movaps (%0),%%xmm0"::"r"(__builtin_frame_address(0)):"memory");
#endif
uint64_t f1(A(1)){CHK return a1*3;}
uint64_t f2(A(1),A(2)){CHK return a1*3+a2*5;}
uint64_t f3(A(1),A(2),A(3)){CHK return a1*3+a2*5+a3*7;}
uint64_t f4(A(1),A(2),A(3),A(4)){CHK return a1*3+a2*5+a3*7+a4*11;}
uint64_t f5(A(1),A(2),A(3),A(4),A(5)){CHK return a1*3+a2*5+a3*7+a4*11+a5*13;}
uint64_t f6(A(1),A(2),A(3),A(4),A(5),A(6)){CHK return a1*3+a2*5+a3*7+a4*11+a5*13+a6*17;}
uint64_t f7(A(1),A(2),A(3),A(4),A(5),A(6),A(7)){CHK return a1*3+a2*5+a3*7+a4*11+a5*13+a6*17+a7*19;}
uint64_t f8(A(1),A(2),A(3),A(4),A(5),A(6),A(7),A(8)){CHK return a1*3+a2*5+a3*7+a4*11+a5*13+a6*17+a7*19+a8*23;}
uint64_t f9(A(1),A(2),A(3),A(4),A(5),A(6),A(7),A(8),A(9)){CHK return a1*3+a2*5+a3*7+a4*11+a5*13+a6*17+a7*19+a8*23+a9*29;}
uint64_t f10(A(1),A(2),A(3),A(4),A(5),A(6),A(7),A(8),A(9),A(10)){CHK return a1*3+a2*5+a3*7+a4*11+a5*13+a6*17+a7*19+a8*23+a9*29+a10*31;}
uint64_t f16(A(1),A(2),A(3),A(4),A(5),A(6),A(7),A(8),A(9),A(10),A(11),A(12),A(13),A(14),A(15),A(16)){CHK return a1*3+a2*5+a3*7+a4*11+a5*13+a6*17+a7*19+a8*23+a9*29+a10*31+a11*37+a12*41+a13*43+a14*47+a15*53+a16*59;}
double mix(int32_t a,float b,uint64_t c,double d,int8_t e,float f){ return a*1000.0+b*100+c*10+d+e*0.5+f*0.25;}
/* every register the C rules let a function change is changed */
#ifdef __aarch64__
uint64_t scrub(uint64_t x){ __asm__ volatile("mov x1,#-1;mov x2,x1;mov x3,x1;mov x4,x1;mov x5,x1;mov x6,x1;mov x7,x1;mov x8,x1;mov x9,x1;mov x10,x1;mov x11,x1;mov x12,x1;mov x13,x1;mov x14,x1;mov x15,x1;mov x16,x1;mov x17,x1;mov x18,x1;"
 "movi v0.16b,#255;movi v1.16b,#255;movi v2.16b,#255;movi v3.16b,#255;movi v4.16b,#255;movi v5.16b,#255;movi v6.16b,#255;movi v7.16b,#255;"
 "mov v8.d[1],x1;mov v9.d[1],x1;mov v10.d[1],x1;mov v11.d[1],x1;mov v12.d[1],x1;mov v13.d[1],x1;mov v14.d[1],x1;mov v15.d[1],x1;"
 "movi v16.16b,#255;movi v17.16b,#255;movi v18.16b,#255;movi v19.16b,#255;movi v20.16b,#255;movi v21.16b,#255;movi v22.16b,#255;movi v23.16b,#255;"
 "movi v24.16b,#255;movi v25.16b,#255;movi v26.16b,#255;movi v27.16b,#255;movi v28.16b,#255;movi v29.16b,#255;movi v30.16b,#255;movi v31.16b,#255"
 :::"x1","x2","x3","x4","x5","x6","x7","x8","x9","x10","x11","x12","x13","x14","x15","x16","x17","x18","v0","v1","v2","v3","v4","v5","v6","v7","v16","v17","v18","v19","v20","v21","v22","v23","v24","v25","v26","v27","v28","v29","v30","v31"); return x^1;}
__asm__(".globl rawbool\n.type rawbool,%function\nrawbool: and w0,w0,#1\n movz w1,#0x7700\n movk w1,#0x5566,lsl #16\n orr w0,w0,w1\n ret\n");
#else
uint64_t scrub(uint64_t x){ __asm__ volatile("mov $-1,%%rax;mov %%rax,%%rcx;mov %%rax,%%rdx;mov %%rax,%%rsi;mov %%rax,%%rdi;mov %%rax,%%r8;mov %%rax,%%r9;mov %%rax,%%r10;mov %%rax,%%r11;"
 "pcmpeqd %%xmm0,%%xmm0;movaps %%xmm0,%%xmm1;movaps %%xmm0,%%xmm2;movaps %%xmm0,%%xmm3;movaps %%xmm0,%%xmm4;movaps %%xmm0,%%xmm5;movaps %%xmm0,%%xmm6;movaps %%xmm0,%%xmm7;movaps %%xmm0,%%xmm8;movaps %%xmm0,%%xmm9;movaps %%xmm0,%%xmm10;movaps %%xmm0,%%xmm11;movaps %%xmm0,%%xmm12;movaps %%xmm0,%%xmm13;movaps %%xmm0,%%xmm14;movaps %%xmm0,%%xmm15"
 :::"rax","rcx","rdx","rsi","rdi","r8","r9","r10","r11","xmm0","xmm1","xmm2","xmm3","xmm4","xmm5","xmm6","xmm7","xmm8","xmm9","xmm10","xmm11","xmm12","xmm13","xmm14","xmm15"); return x^1;}
__attribute__((naked)) bool rawbool(uint32_t x){ __asm__("mov %edi,%eax; and $1,%eax; or $0x55667700,%eax; ret"); }
#endif
int8_t sb(int8_t x){return x-1;} uint8_t ub(uint8_t x){return x+1;} int16_t ss(int16_t x){return x-1;} uint16_t us(uint16_t x){return x+1;}
int32_t si(int32_t x){return x-1;} uint32_t ui(uint32_t x){return x+1;} float ff(float x){return x*2;}
static int hits; void bump(void){hits++;} int nhits(void){return hits;}
uint64_t sumb(const uint8_t*p,uint64_t n){uint64_t s=0;for(uint64_t i=0;i<n;i++)s+=p[i];return s;}

/* cb6 calls back twice with six arguments. Before each call it fills every register the C rules say a function must
   give back, and it returns 0 when one of them has changed. */
typedef unsigned long (*cb6_fn)(unsigned long, unsigned long, unsigned long, unsigned long, unsigned long, unsigned long);
static unsigned long kept(cb6_fn fn, const unsigned long *arg, unsigned long *bad) {
  unsigned long in[20], out[20], i, r;
  for (i = 0; i < 20; i++) { in[i] = 0x4010203040506070UL + i * 0x0101010101010101UL; out[i] = 0; }
#if defined(__aarch64__)
  register unsigned long x0 __asm__("x0") = arg[0], x1 __asm__("x1") = arg[1], x2 __asm__("x2") = arg[2],
    x3 __asm__("x3") = arg[3], x4 __asm__("x4") = arg[4], x5 __asm__("x5") = arg[5];
  register const void *x6 __asm__("x6") = in, *x7 __asm__("x7") = out;
  register cb6_fn x8 __asm__("x8") = fn;
  __asm__ volatile(
    "stp x6, x7, [sp, #-16]!\n ldp x19, x20, [x6]\n ldp x21, x22, [x6, #16]\n ldp x23, x24, [x6, #32]\n"
    "ldp x25, x26, [x6, #48]\n ldp x27, x28, [x6, #64]\n ldp d8, d9, [x6, #80]\n ldp d10, d11, [x6, #96]\n"
    "ldp d12, d13, [x6, #112]\n ldp d14, d15, [x6, #128]\n blr x8\n ldp x6, x7, [sp], #16\n"
    "stp x19, x20, [x7]\n stp x21, x22, [x7, #16]\n stp x23, x24, [x7, #32]\n stp x25, x26, [x7, #48]\n"
    "stp x27, x28, [x7, #64]\n stp d8, d9, [x7, #80]\n stp d10, d11, [x7, #96]\n stp d12, d13, [x7, #112]\n"
    "stp d14, d15, [x7, #128]\n"
    : "+r"(x0), "+r"(x1), "+r"(x2), "+r"(x3), "+r"(x4), "+r"(x5), "+r"(x6), "+r"(x7), "+r"(x8) :
    : "x9", "x10", "x11", "x12", "x13", "x14", "x15", "x16", "x17", "x19", "x20", "x21", "x22", "x23", "x24", "x25", "x26",
      "x27", "x28", "x30", "v0", "v1", "v2", "v3", "v4", "v5", "v6", "v7", "v8", "v9", "v10", "v11", "v12", "v13", "v14",
      "v15", "v16", "v17", "v18", "v19", "v20", "v21", "v22", "v23", "v24", "v25", "v26", "v27", "v28", "v29", "v30", "v31",
      "cc", "memory");
  r = x0;
  for (i = 0; i < 18; i++) *bad += in[i] != out[i];
#else
  register unsigned long r8 __asm__("r8") = arg[4], r9 __asm__("r9") = arg[5];
  unsigned long a0 = arg[0], a1 = arg[1], a2 = arg[2], a3 = arg[3];
  register const void *r10 __asm__("r10") = in, *r11 __asm__("r11") = out;
  r = (unsigned long)fn;
  __asm__ volatile(
    "mov %%rsp, %%rbx\n sub $160, %%rsp\n and $-16, %%rsp\n mov %%rbx, (%%rsp)\n mov %%r11, 8(%%rsp)\n"
    "mov (%%r10), %%rbx\n mov 8(%%r10), %%r12\n mov 16(%%r10), %%r13\n mov 24(%%r10), %%r14\n mov 32(%%r10), %%r15\n"
    "call *%%rax\n mov 8(%%rsp), %%r11\n mov %%rbx, (%%r11)\n mov %%r12, 8(%%r11)\n mov %%r13, 16(%%r11)\n"
    "mov %%r14, 24(%%r11)\n mov %%r15, 32(%%r11)\n mov (%%rsp), %%rsp\n"
    : "+a"(r), "+D"(a0), "+S"(a1), "+d"(a2), "+c"(a3), "+r"(r8), "+r"(r9), "+r"(r10), "+r"(r11) :
    : "rbx", "r12", "r13", "r14", "r15", "xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7", "xmm8", "xmm9",
      "xmm10", "xmm11", "xmm12", "xmm13", "xmm14", "xmm15", "cc", "memory");
  for (i = 0; i < 5; i++) *bad += in[i] != out[i];
#endif
  return r;
}
unsigned long cb6(cb6_fn f, unsigned long s) {
  unsigned long one[6] = {1, 2, 3, 4, 5, 6}, two[6] = {~0UL, s, 0, 7, 8, 9}, bad = 0;
  unsigned long r = kept(f, one, &bad);
  r = r * 1000000 + kept(f, two, &bad);
  return bad ? 0 : r;
}
