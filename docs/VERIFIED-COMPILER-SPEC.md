<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Verified Compiler Specification (`omc_v0`: Phase 0 Vertical Slice + Phase 1 Seam Closure)

```text
Document:   docs/VERIFIED-COMPILER-SPEC.md
Status:     FROZEN Phase 0 + Phase 1 Seam-Closed Specification (CoreTok -> CoreOM-0 -> ΩIR-0 -> RV64IM-0 -> Word32 -> W^X ELF64)
Language:   Pure Seeded OM-2 (zero C, zero Python, zero Rust)
Prover:     Dual-ISA Evidentia OMEV02 (evidentia_kernel_v2_dual: unmodified a64linux + native zero-QEMU x86linux in lockstep; --no-axioms, zero axioms, zero Lean)
Target:     RV64IM-0 (strict W^X Linux ELF64 EM_RISCV=243, p_flags=5, 120-byte header aligned byte-for-byte with seed/rv64/rv64_{lib,sim}.om)
MasterGate: sh seed/verified/verify_all.sh (cold 328-byte seed0_x86_64.hex -> omc_uni -> dual-ISA prover -> 7 slabs -> sealed ELFs)
```

---

## 1. Purpose, Design Principles, and Honest TCB Disclosure

This specification freezes the **Phase 0 vertical slice + Phase 1 seam closure (`omc_v0`)** of a CompCert/CakeML-style formally verified, proof-carrying Omega compiler:

```text
Canonical CoreTok Stream (unambiguous prefix tokens)
   │  Front.parseProg       [proved: Front.parseProg_printStmt, Front.printStmt_injective]
   ▼
CoreOM-0 (deterministic u64 integer language + WfStmtFull)
   │  Lower.lowerStmt       [proved: Lower.lower_sound]
   ▼
ΩIR-0 (total-ALU stack IR + explicit CHK_DIVZ / CHK_FUEL traps)
   │  Codegen.codegenProg   [proved: Codegen.codegen_sound]
   ▼
RV64IM-0 (16-insn RISC-V 64IM subset, exact 32-bit codec)
   │  Bytes.compileToWords  [proved: RvCodec.enc_dec_roundtrip, Bytes.compile_words_end_to_end]
   ▼
Raw 32-Bit Machine Words (fetched + decoded via RvCodec.decode on every step)
   │  Elf64.emit            [proved: Elf64.emit_is_wx, Elf64.compile_elf_end_to_end]
   ▼
Static 120-Byte W^X Linux ELF64 (EM_RISCV=243, p_flags=5, RWX p_flags=7 rejected)
   │  omc_v0 cert + seal_v0.sh [per-binary OMEV02 cert checked by evidentia_kernel_v2_dual --no-axioms -> chmod 0500]
   ▼
Sealed Proof-Carrying RV64IM ELF64 Binary executed on unmodified seed/rv64/rv64_sim.om
```

Every architectural choice aligns directly with Omega's normative contracts:
- **Language semantics & traps:** `docs/one_layer/OMEGESE.md` (§3, §4, §9.1, §9.3): deterministic evaluation, wrapping unsigned `ulong` arithmetic, explicit trap codes `1..7` (`div` by zero -> trap `2`; `while ... bound N` overrun -> trap `4`; exit status `100 + code`).
- **IR principles:** `seed/ng/IR.md` (§1, §7.9): arithmetic ops are total and never trap; traps originate exclusively from explicit check operations (`IR_CHK_DIVZ`, `IR_CHK_FUEL`, `IR_TRAP`).
- **RV64IM ISA & simulator:** `seed/rv64/rv64_lib.om` and `seed/rv64/rv64_sim.om`: identical 32-bit bitfields, register conventions, strict W^X ELF64 header (`p_flags = 5`), stack window `[0x7ff00000, 0x7ff10000)`, and `ecall a7=93` halt protocol.
- **Proof discipline (`AGENTS.md`):** 100% pure **Evidentia `OMEV02`** (`.evp` -> `.omev2` checked by `evidentia_kernel_v2_dual --verify-v2 --no-axioms`, empty initial environment, **zero axioms**, **zero `sorry`**, **zero `opaque`**, **zero new Lean kernels**), with mandatory broken negative controls (`*-broken.evp`, rejected `rc=76`) for every proof module plus 1-byte certificate tamper detection (`rc=74`).

### 1.1 Honest Scope & Trusted Computing Base (TCB) Boundary

Per Omega's verification discipline, we state explicitly what is **mechanically proved** versus what **remains honestly in the TCB**:

| Layer | Verification Status | Mechanism & Honest Boundary |
|---|---|---|
| Core semantics, `lower`, `codegen`, `encode`/`decode`, and `compile` (`01`..`05.evp`) | **PROVED (zero-axiom `OMEV02`)** | Universal structural induction over all `CoreOM-0` ASTs, `ΩIR-0` IRs, environments, loop bounds, and all 16 RV64IM-0 instructions/bitfields (`axiom_mask=0`, concrete `Word64` witness). |
| Concrete `RvInsn -> Word32 -> W^X ELF64` byte semantics & ELF-level DDC (`06_isa_bytes_elf.evp`) | **PROVED (zero-axiom `OMEV02`)** | Closes Seam 1: `Bytes.stepWord` genuinely fetches raw `Word32` and calls `RvCodec.decode`; general 6-bit `shamt6` `SLLI` + exact `ECALL` `a0 = 100 + code` trap check; byte-for-byte 120-byte strict W^X ELF64 header (`p_flags=5`, `EM_RISCV=243`, `entry=0x400078`, RWX `p_flags=7` rejected); universal `Bytes.compile_words_end_to_end`, `Elf64.compile_elf_end_to_end`, and `CakeML.cakeml_elf_ddc_closure`. |
| Canonical token parser/printer round-trip & full pipeline (`07_parser_roundtrip.evp`) | **PROVED (zero-axiom `OMEV02`)** | Closes Seam 2: universal `Front.parseExpr_printExpr`, `Front.parseStmt_printStmt`, `Front.parseProg_printStmt`, `Front.printStmt_injective`, `Front.full_pipeline_end_to_end`, and per-binary certificate wrappers `Cert.certify_elf*`. |
| Per-binary executable-to-formal bridge (`omc_v0 cert` + `seal_v0.sh`) | **PROVED PER-BINARY (zero-axiom `OMEV02`)** | Closes Seam 3 via proof-carrying translation validation: for every sealed binary, `omc_v0 cert` emits a standalone zero-axiom `.evp` proving `Cert.wf`, `Bytes.compileToWords Cert.prog = Some Cert.words`, `Elf64.emit Cert.words = Cert.elfBytes`, `Elf64.isWX Cert.elfBytes = true`, and `forall env, Elf64.execElf ... Cert.elfBytes env = Some (Core.evalProg ... Cert.prog env)`. `seal_v0.sh` checks exact byte equality between `Cert.elfBytes` and the staged ELF (`verify-elf-bytes`) and requires `evidentia_kernel_v2_dual --no-axioms` PASS before `chmod 0500` sealing. **Removes `omc_v0`'s lowering/codegen/encoder/ELF emitter from the TCB of every sealed binary.** Full compiler-source extraction discharging `H_src_correct` once-and-for-all for *all* future inputs without per-binary checking remains Phase 3 (`omc_v3`). Auditing that `Cert.prog` matches the human-authored `.core` text file remains inspectable in `cert.evp` (backed by `parse(print(ast)) == ast` across `1,236/1,236` differential programs + `Front.*`). |
| Proof checker (`evidentia_kernel_v2_dual`) | **IN TCB (Dual-ISA Redundant)** | Closes Seam 4: `evidentia_kernel_v2_dual` executes **both** unmodified upstream `a64linux` Oracle A (`b3f97317...`) and native zero-QEMU `x86linux` Oracle B (`c084dad8...`, strictly minimal 8-site mechanical ANF/guard split, zero logic change) in lockstep, eliminating silent QEMU bugs AND silent x86 backend bugs as single points of failure (documented in `seed/verified/PROVER.md`). The CIC/DTT kernel logic itself remains in the TCB. |
| Bootstrap compiler (`omc_uni`) | **IN TCB (Cold-Seeded, Zero Prebuilt Trust)** | Closes Seam 5: `seed/verified/verify_all.sh` rebuilds `omc_uni` cold from the 328-byte hand-written `seed0_x86_64.hex` (or 408-byte `seed0.hex` on AArch64), verifies byte-identity to `seed/out/omc*`, and uses that freshly cold-bootstrapped compiler to rebuild the dual-ISA prover, `omc_v0`, `test_v0`, and `rv64_sim`. |
| Formal specification faithfulness, `seed/rv64/rv64_sim.om`, host OS & silicon | **IN TCB (Unavoidable Physical/Spec Boundary)** | Mathematical proofs establish equivalence to the formalized `Core.evalProg` and `Elf64.execElf` models, not physical RISC-V silicon. Host x86-64 / `qemu-aarch64-static` / `rv64_sim.om` runs are reported strictly as host/emulated `PASS`, never physical AArch64, RISC-V, or GB10 hardware qualification. |

---

## 2. Source Language: `CoreOM-0`

### 2.1 Value Domain & Word Algebra

`CoreOM-0` operates on **64-bit unsigned integers (`Val` = `u64` / Omega `ulong`, range $0 \dots 2^{64}-1$)** with wrapping modulo-$2^{64}$ arithmetic (`OMEGESE.md` §9.3):

| Operation | Mathematical Meaning on `u64` | Traps? |
|---|---|---|
| `wadd a b` | $(a + b) \bmod 2^{64}$ | Never |
| `wsub a b` | $(a - b) \bmod 2^{64}$ | Never |
| `wmul a b` | $(a \cdot b) \bmod 2^{64}$ | Never |
| `wdivu a b` | $\lfloor a / b \rfloor$ for $b \neq 0$; `2^64 - 1` (all ones) when $b = 0$ (total RV64IM `DIVU`) | Never (caller guards `b == 0`) |
| `wltu a b` | `1` if $a < b$ (unsigned), else `0` | Never |
| `weq a b` | `1` if $a = b$, else `0` | Never |
| `wxor a b` | Bitwise XOR $a \oplus b$ | Never |
| `wor a b` | Bitwise OR $a \mid b$ | Never |
| `wslli8 a` | $(a \ll 8) \bmod 2^{64}$ | Never |
| `wisZero a` | `Bool.true` iff $a = 0$, else `Bool.false` | Never |

**Formalization in Evidentia `OMEV02` (`WordOps V`):**
To keep `02_lower_sound.evp` and `03_codegen_sound.evp` concise while preserving 100% fidelity to wrapping 64-bit `u64` (never substituting saturating Peano subtraction!), the formal development parameterizes over an explicit algebraic bundle `WordOps (V : Type)` carrying the operations above plus 5 exact RV64IM laws:
1. `w_add_zero_l`: $\forall x,\ \mathrm{wadd}\ 0\ x = x$.
2. `w_eq_via_xor_sltiu`: $\forall a\ b,\ \mathrm{wltu}\ (\mathrm{wxor}\ a\ b)\ 1 = \mathrm{weq}\ a\ b$.
3. `w_li_reconstruct`: $\forall v,\ \mathrm{recombine8}\ (\mathrm{byte7}\ v)\ \dots\ (\mathrm{byte0}\ v) = v$ (where `recombine8` applies `ADDI b7` followed by 7 steps of `SLLI 8; ORI b_i`).
4. `w_loop_fuel`: `wisZero (ofNat 0) = true`, and for every `n` with `BoundOk (succ n)`:
   - `wisZero (ofNat (succ n)) = false`
   - `wadd (ofNat (succ n)) wneg1 = ofNat n`
   - `BoundOk n`
5. `w_frame_addr`: `s0` frame base (`0x7ff0ff00`) and stack push/pop (`±8`) satisfy:
   - `wadd (stkAddr d) wneg8 = stkAddr (succ d)` and `wadd (stkAddr (succ d)) w8 = stkAddr d`
   - Variable slots `varAddr v = wadd s0 (8*v)` (`v : VarId`, `0..15`) are mutually distinct, stack slots `stkAddr d` (`1 <= d <= STACK_CAP`) are mutually distinct, and every `varAddr v` is disjoint from every `stkAddr d`.

To guarantee **zero vacuity**, `01_core_semantics.evp` constructs a **concrete zero-axiom bit-vector witness** proving `WordOps` is inhabited by exact two's-complement bit-vector arithmetic (proved by structural induction over bits, zero axioms).

### 2.2 Variables, Environments, and Trap Codes

- **Variables (`VarId`):** Exactly **16** local variables `v0 .. v15`, represented formally as a 4-bit type `VarId = B4` (0..15) so out-of-range variable indices are unrepresentable by construction. In `omc_v0.om`, any variable index $\ge 16$ is refused fail-closed.
- **Environment (`Env`):** Total function `VarId -> Val`. Initial environment `env0` maps every `v : VarId` to `0` (matching `rv64_sim.om`'s zero-initialized `sim_stack`).
- **Trap Codes (`TrapCode`):** Exact 7-constructor inductive matching `docs/one_layer/OMEGESE.md` §9.3:

| Tag | Constructor | Numeric Code | Exit Status (`100 + code`) | Raised in `CoreOM-0` by |
|---:|---|---:|---:|---|
| 0 | `TrapCode.overflow` | `1` | `101` | Explicit `STrap` (reserved for Phase 1 signed arith) |
| 1 | `TrapCode.divZero` | `2` | `102` | `EDiv` with divisor `0`, or explicit `STrap` |
| 2 | `TrapCode.bounds` | `3` | `103` | Explicit `STrap` (reserved for Phase 2 arrays) |
| 3 | `TrapCode.loopBound` | `4` | `104` | `SWhile` condition still true after `bound` passes, or explicit `STrap` |
| 4 | `TrapCode.conv` | `5` | `105` | Explicit `STrap` (reserved for Phase 1 casts) |
| 5 | `TrapCode.stack` | `6` | `106` | Explicit `STrap` / IR stack underflow guard |
| 6 | `TrapCode.shift` | `7` | `107` | Explicit `STrap` (reserved for Phase 1 shifts) |

### 2.3 Stratified Abstract Syntax (No Mutual Inductive Blocks)

Because Evidentia `OMEV02` `.evp` declares one inductive family at a time (no mutual blocks; see `seed/verified/PROVER.md` §4.3), `CoreOM-0` stratifies strictly into `CoreExpr` followed by `CoreStmt`:

```text
recursive CoreExpr:
  | EConst (v : Val)
  | EVar   (x : VarId)
  | EAdd   (a : CoreExpr) (b : CoreExpr)
  | ESub   (a : CoreExpr) (b : CoreExpr)
  | EMul   (a : CoreExpr) (b : CoreExpr)
  | EDiv   (a : CoreExpr) (b : CoreExpr)
  | ELt    (a : CoreExpr) (b : CoreExpr)
  | EEq    (a : CoreExpr) (b : CoreExpr)

recursive CoreStmt:
  | SSkip
  | SSet   (x : VarId) (e : CoreExpr)
  | SSeq   (s1 : CoreStmt) (s2 : CoreStmt)
  | SIf    (c : CoreExpr) (st : CoreStmt) (sf : CoreStmt)
  | SWhile (c : CoreExpr) (bound : Nat) (body : CoreStmt)
  | SRet   (e : CoreExpr)
  | STrap  (code : TrapCode)
```

### 2.4 Operational Semantics (`eval_core`)

Result types:
- `ExprRes = EOk (v : Val) | ETrap (code : TrapCode)`
- `StmtRes = SCont (env : Env) | SRetVal (v : Val) (env : Env) | STrapped (code : TrapCode)`
- `Res     = ROk (v : Val) (env : Env) | RTrap (code : TrapCode)`

**Expression evaluation `Core.evalExpr (e : CoreExpr) (env : Env) : ExprRes`** (strict left-to-right operand evaluation):
- `EConst v` $\mapsto$ `EOk v`
- `EVar x` $\mapsto$ `EOk (env x)`
- `EAdd a b`, `ESub a b`, `EMul a b`, `ELt a b`, `EEq a b`:
  1. Evaluate `Core.evalExpr a env`: if `ETrap k` return `ETrap k`; else `EOk va`.
  2. Evaluate `Core.evalExpr b env`: if `ETrap k` return `ETrap k`; else `EOk vb`.
  3. Return `EOk (op va vb)`.
- `EDiv a b`:
  1. Evaluate `Core.evalExpr a env`: if `ETrap k` return `ETrap k`; else `EOk va`.
  2. Evaluate `Core.evalExpr b env`: if `ETrap k` return `ETrap k`; else `EOk vb`.
  3. If `wisZero vb = true`, return `ETrap TrapCode.divZero` (trap `2`).
  4. Else return `EOk (wdivu va vb)`.

**Statement evaluation `Core.evalStmt (s : CoreStmt) (env : Env) : StmtRes`**:
- `SSkip` $\mapsto$ `SCont env`
- `SSet x e`:
  - `Core.evalExpr e env`: `ETrap k` $\mapsto$ `STrapped k`; `EOk v` $\mapsto$ `SCont (env_set env x v)`.
- `SSeq s1 s2`:
  - `Core.evalStmt s1 env`:
    - `SCont env1` $\mapsto$ `Core.evalStmt s2 env1`
    - `SRetVal v env1` $\mapsto$ `SRetVal v env1` (early return skips `s2`)
    - `STrapped k` $\mapsto$ `STrapped k` (trap skips `s2`)
- `SIf c st sf`:
  - `Core.evalExpr c env`:
    - `ETrap k` $\mapsto$ `STrapped k`
    - `EOk v` $\mapsto$ if `wisZero v = false` then `Core.evalStmt st env` else `Core.evalStmt sf env`
- `SWhile c bound body`:
  Exact Omega `chk.fuel` order (`docs/one_layer/OMEGESE.md` §4, `seed/ng/IR.md` §7.9) defined structurally by `Nat.rec` on `rem` (initialized to `bound`):
  - **At `rem = 0`:**
    - Evaluate `Core.evalExpr c env`:
      - `ETrap k` $\mapsto$ `STrapped k`
      - `EOk v` $\mapsto$ if `wisZero v = true` then `SCont env` (clean exit, zero fuel check!) else `STrapped TrapCode.loopBound` (trap `4`!).
  - **At `rem = succ r` (with IH `loop_r : Env -> StmtRes`):**
    - Evaluate `Core.evalExpr c env`:
      - `ETrap k` $\mapsto$ `STrapped k`
      - `EOk v` $\mapsto$ if `wisZero v = true` then `SCont env` else run `Core.evalStmt body env`:
        - `SCont env'` $\mapsto$ `loop_r env'`
        - `SRetVal rv env'` $\mapsto$ `SRetVal rv env'`
        - `STrapped k` $\mapsto$ `STrapped k`
- `SRet e`:
  - `Core.evalExpr e env`: `ETrap k` $\mapsto$ `STrapped k`; `EOk v` $\mapsto$ `SRetVal v env`.
- `STrap k` $\mapsto$ `STrapped k`.

**Top-level program evaluation `Core.evalProg (p : CoreStmt) (env : Env) : Res`**:
- `Core.evalStmt p env`:
  - `SCont env'` $\mapsto$ `ROk 0 env'` (default fallthrough exit value `0`)
  - `SRetVal v env'` $\mapsto$ `ROk v env'`
  - `STrapped k` $\mapsto$ `RTrap k`

### 2.5 Textual Surface Syntax (Omegese Subset for `omc_v0.om`)

`omc_v0.om` accepts both direct in-memory AST construction (for randomized fuzzing in `test_v0.om`) and a line-oriented prefix grammar identical to Omegese (`docs/one_layer/OMEGESE.md` §3):

```text
<expr> ::= <decimal u64 0..18446744073709551615>
         | v0 | v1 | ... | v15
         | add <expr> <expr>
         | sub <expr> <expr>
         | mul <expr> <expr>
         | div <expr> <expr>
         | lt  <expr> <expr>
         | eq  <expr> <expr>

<stmt> ::= skip
         | v<i> = <expr>
         | if <expr> \n <block> [else \n <block>] end
         | while <expr> bound <N 0..1000000> \n <block> end
         | ret <expr>
         | trap <1..7>
         | note <ignored to end of line>
```

Empty blocks parse as `SSkip`; multi-line blocks fold right-nested into `SSeq`. Any out-of-range literal, unknown variable (`>= 16`), missing/oversized `bound` (`> 1000000`), invalid trap code (`not in 1..7`), or malformed syntax is refused fail-closed with a nonzero exit code and empty output.

### 2.6 Hardware Well-Formedness Bounds (`WfStmt`)

Matching Omega's fail-closed capacity discipline (`OMEGESE.md` §3, §9.6; `rv64_lib.om` line 989) and CompCert's stack/code size bounds:
1. Every `SWhile c bound body` satisfies `BoundOk bound` (`0 <= bound <= 1,000,000`).
2. Static stack requirement `stack_need p <= STACK_CAP` (`4096` 64-bit slots = 32 KiB, fitting comfortably within `rv64_sim.om`'s 64 KiB `sim_stack` below `s0 = 0x7ff0ff00`).
3. Emitted code length `len (compile p) <= MAX_JMP_WORDS` (`262143` words = `1,048,572` bytes, ensuring every signed 21-bit `JAL` byte offset lies in `[-1,048,576, +1,048,574]`).

---

## 3. Intermediate Representation: `ΩIR-0`

`ΩIR-0` embodies the two core invariants of `seed/ng/IR.md`:
1. **Arithmetic ops are total** (`IR_ADD`, `IR_SUB`, `IR_MUL`, `IR_DIVU`, `IR_LT`, `IR_EQ` never trap on valid stacks).
2. **Traps come strictly from explicit checks** (`IR_CHK_DIVZ`, `IS_LOOP`'s explicit `CHK_FUEL`, and `IS_TRAP`).

### 3.1 `ΩIR-0` Instruction & Statement Definitions

```text
inductive IrOp:
  | IR_PUSH     (v : Val)      ; opcode 1: push constant v
  | IR_LOAD     (x : VarId)    ; opcode 2: push env(x)
  | IR_ADD                     ; opcode 3: pop b, pop a, push wadd a b
  | IR_SUB                     ; opcode 4: pop b, pop a, push wsub a b
  | IR_MUL                     ; opcode 5: pop b, pop a, push wmul a b
  | IR_CHK_DIVZ                ; opcode 6: peek top b; if wisZero b -> Trap 2; stack unchanged
  | IR_DIVU                    ; opcode 7: pop b, pop a, push wdivu a b (total!)
  | IR_LT                      ; opcode 8: pop b, pop a, push wltu a b
  | IR_EQ                      ; opcode 9: pop b, pop a, push weq a b

recursive IrStmt:
  | IS_NOP
  | IS_STORE (x : VarId) (ops : List IrOp)
  | IS_SEQ   (s1 : IrStmt) (s2 : IrStmt)
  | IS_IF    (cond : List IrOp) (st : IrStmt) (sf : IrStmt)
  | IS_LOOP  (cond : List IrOp) (bound : Nat) (body : IrStmt)
  | IS_RET   (ops : List IrOp)
  | IS_TRAP  (code : TrapCode)
```

### 3.2 `ΩIR-0` Semantics (`eval_ir`)

- **Stack-op evaluator `IR.evalOps (ops : List IrOp) (env : Env) (stk : List Val) : StackRes`** (where `StackRes = StkOk (stk' : List Val) | StkTrap (code : TrapCode)`):
  - `[]` $\mapsto$ `StkOk stk`
  - `IR_PUSH v :: rest` $\mapsto$ `IR.evalOps rest env (v :: stk)`
  - `IR_LOAD x :: rest` $\mapsto$ `IR.evalOps rest env (env x :: stk)`
  - `IR_ADD :: rest` on `b :: a :: s` $\mapsto$ `IR.evalOps rest env (wadd a b :: s)` (on `< 2` elements: `StkTrap TrapCode.stack`)
  - `IR_SUB :: rest` on `b :: a :: s` $\mapsto$ `IR.evalOps rest env (wsub a b :: s)`
  - `IR_MUL :: rest` on `b :: a :: s` $\mapsto$ `IR.evalOps rest env (wmul a b :: s)`
  - `IR_CHK_DIVZ :: rest` on `b :: s` $\mapsto$ if `wisZero b = true` then `StkTrap TrapCode.divZero` else `IR.evalOps rest env (b :: s)` (on empty stack: `StkTrap TrapCode.stack`)
  - `IR_DIVU :: rest` on `b :: a :: s` $\mapsto$ `IR.evalOps rest env (wdivu a b :: s)`
  - `IR_LT :: rest` on `b :: a :: s` $\mapsto$ `IR.evalOps rest env (wltu a b :: s)`
  - `IR_EQ :: rest` on `b :: a :: s` $\mapsto$ `IR.evalOps rest env (weq a b :: s)`
- **Statement evaluator `IR.evalStmt (s : IrStmt) (env : Env) : StmtRes`**:
  - Runs expression op lists on the empty stack `[]`; expects singleton `StkOk (v :: [])` (else `STrapped TrapCode.stack`); `IS_LOOP` checks condition first, then `rem == 0 -> STrapped TrapCode.loopBound`, then decrements `rem` and runs `body`, structurally mirroring `Core.evalStmt`.
- **Program evaluator `IR.evalProg (s : IrStmt) (env : Env) : Res`**: maps `SCont env'` -> `ROk 0 env'`, `SRetVal v env'` -> `ROk v env'`, `STrapped k` -> `RTrap k`.

### 3.3 Lowering Pass (`Lower.lowerExpr`, `Lower.lowerStmt`)

```text
lowerExpr (EConst v)   = [IR_PUSH v]
lowerExpr (EVar x)     = [IR_LOAD x]
lowerExpr (EAdd a b)   = lowerExpr a ++ lowerExpr b ++ [IR_ADD]
lowerExpr (ESub a b)   = lowerExpr a ++ lowerExpr b ++ [IR_SUB]
lowerExpr (EMul a b)   = lowerExpr a ++ lowerExpr b ++ [IR_MUL]
lowerExpr (EDiv a b)   = lowerExpr a ++ lowerExpr b ++ [IR_CHK_DIVZ, IR_DIVU]
lowerExpr (ELt a b)    = lowerExpr a ++ lowerExpr b ++ [IR_LT]
lowerExpr (EEq a b)    = lowerExpr a ++ lowerExpr b ++ [IR_EQ]

lowerStmt SSkip            = IS_NOP
lowerStmt (SSet x e)       = IS_STORE x (lowerExpr e)
lowerStmt (SSeq s1 s2)     = IS_SEQ (lowerStmt s1) (lowerStmt s2)
lowerStmt (SIf c st sf)    = IS_IF (lowerExpr c) (lowerStmt st) (lowerStmt sf)
lowerStmt (SWhile c n b)   = IS_LOOP (lowerExpr c) n (lowerStmt b)
lowerStmt (SRet e)         = IS_RET (lowerExpr e)
lowerStmt (STrap k)        = IS_TRAP k
```

---

## 4. Target Architecture: `RV64IM-0` & Code Generation

### 4.1 Register ABI & Stack Frame Layout (Aligned with `seed/rv64/rv64_{lib,sim}.om`)

| Reg | ABI | Role in `omc_v0` |
|---:|---|---|
| `x0` | `zero` | Hardwired zero (all writes discarded) |
| `x2` | `sp` | Operand & loop-fuel stack pointer (grows downward from `0x7ff0ff00`) |
| `x5` | `t0` | Scratch operand 0 / LHS / condition / fuel counter |
| `x6` | `t1` | Scratch operand 1 / RHS / divisor |
| `x7` | `t2` | Scratch ALU output |
| `x8` | `s0` | Fixed local variable frame base (`0x7ff0ff00`; `v0..v15` at `[s0 + 8*v]`) |
| `x10` | `a0` | `ECALL` value / Linux exit status (`v` on `Ret`, `100 + code` on `Trap`) |
| `x11` | `a1` | `ECALL` halt tag (`0` = normal `ROk`, `code in 1..7` = `RTrap code`) |
| `x17` | `a7` | Linux RISC-V syscall number (`93` = `SYS_exit`) |

**Memory & Stack Disjointness Layout (Exact `rv64_sim.om` Invariant):**
- `rv64_sim.om` maps strict W^X code (`p_flags = 5`) at `RV_VADDR_BASE = 0x400000` (`RV_ELF_HDR_BYTES = 120`, entry PC `0x400078`) and zero-initialized RW stack at `[0x7ff00000, 0x7ff10000)` with initial `sp = 0x7ff0fff0`.
- Prologue executes `ADDI sp, sp, -240` (`0x7ff0fff0 - 0xf0 = 0x7ff0ff00`) and `ADDI s0, sp, 0`.
- **Variable frame:** `[0x7ff0ff00 .. 0x7ff0ff78]` (`s0 + 8*v`, `v in 0..15`). **Byte 1 is always `0xff`**.
- **Operand & loop-fuel stack:** `[0x7ff07f00 .. 0x7ff0fef8]` (`s0 - 8*d`, `d in 1..4096`). **Byte 1 is always in `0x7f .. 0xfe` (never `0xff`)**, guaranteeing structural disjointness from all variable slots.

**`ECALL` Halt Convention:**
- On `ECALL` with `x17 == 93`:
  - Full RV64IM-0 machine semantics (`Rv.execProg`): halts immediately with `ROk x10` if `x11 == 0`, else `RTrap (code_of x11)`.
  - Standalone `seed/rv64/rv64_sim.om` (and Linux kernel `SYS_exit`): ignores `x11` and exits with `x10 & 255` (`v mod 256` on `Ret`, `100 + code` on `Trap`).

### 4.2 Exact RV64IM-0 16-Instruction Subset & 32-Bit Encodings

Every encoding below matches `seed/rv64/rv64_lib.om` (`rv_enc_r/i/s/b/j`, lines 937–982) and `seed/rv64/rv64_sim.om` (lines 312–756) bit-for-bit:

| # | Mnemonic | Fmt | `opcode` `[6:0]` | `funct3` `[14:12]` | `funct7` / Upper Fields | Exact Bit Layout `[31..0]` | Semantics |
|---:|---|---|---|---|---|---|---|
| 1 | `ADD rd, rs1, rs2` | R | `0x33` (`0110011`) | `0` (`000`) | `0x00` (`0000000`) | `f7[6:0]\|rs2[4:0]\|rs1[4:0]\|f3[2:0]\|rd[4:0]\|op[6:0]` | `x[rd] := wadd x[rs1] x[rs2]` |
| 2 | `SUB rd, rs1, rs2` | R | `0x33` (`0110011`) | `0` (`000`) | `0x20` (`0100000`) | R-type | `x[rd] := wsub x[rs1] x[rs2]` |
| 3 | `MUL rd, rs1, rs2` | R | `0x33` (`0110011`) | `0` (`000`) | `0x01` (`0000001`) | R-type | `x[rd] := wmul x[rs1] x[rs2]` |
| 4 | `DIVU rd, rs1, rs2` | R | `0x33` (`0110011`) | `5` (`101`) | `0x01` (`0000001`) | R-type | `x[rd] := wdivu x[rs1] x[rs2]` |
| 5 | `SLTU rd, rs1, rs2` | R | `0x33` (`0110011`) | `3` (`011`) | `0x00` (`0000000`) | R-type | `x[rd] := wltu x[rs1] x[rs2]` |
| 6 | `XOR rd, rs1, rs2` | R | `0x33` (`0110011`) | `4` (`100`) | `0x00` (`0000000`) | R-type | `x[rd] := wxor x[rs1] x[rs2]` |
| 7 | `ADDI rd, rs1, imm12` | I | `0x13` (`0010011`) | `0` (`000`) | `imm[11:0]` in `[31:20]` | `imm[11:0]\|rs1[4:0]\|f3\|rd[4:0]\|op` | `x[rd] := wadd x[rs1] (sext12 imm12)` |
| 8 | `SLTIU rd, rs1, imm12` | I | `0x13` (`0010011`) | `3` (`011`) | `imm[11:0]` in `[31:20]` | I-type | `x[rd] := wltu x[rs1] (sext12 imm12)` |
| 9 | `ORI rd, rs1, imm12` | I | `0x13` (`0010011`) | `6` (`110`) | `imm[11:0]` in `[31:20]` | I-type | `x[rd] := wor x[rs1] (sext12 imm12)` |
| 10 | `SLLI rd, rs1, shamt6` | I-sh | `0x13` (`0010011`) | `1` (`001`) | `000000` in `[31:26]`, `shamt[5:0]` in `[25:20]` | `000000\|shamt[5:0]\|rs1\|001\|rd\|0010011` | `x[rd] := wslli x[rs1] shamt6` |
| 11 | `LD rd, imm12(rs1)` | I | `0x03` (`0000011`) | `3` (`011`) | `imm[11:0]` in `[31:20]` | I-type | `x[rd] := mem64[wadd x[rs1] (sext12 imm12)]` |
| 12 | `SD rs2, imm12(rs1)` | S | `0x23` (`0100011`) | `3` (`011`) | `imm[11:5]` in `[31:25]`, `imm[4:0]` in `[11:7]` | `imm[11:5]\|rs2\|rs1\|011\|imm[4:0]\|0100011` | `mem64[wadd x[rs1] (sext12 imm12)] := x[rs2]` |
| 13 | `BEQ rs1, rs2, off13` | B | `0x63` (`1100011`) | `0` (`000`) | `off[12\|10:5]` in `[31:25]`, `off[4:1\|11]` in `[11:7]` | `off[12]\|off[10:5]\|rs2\|rs1\|000\|off[4:1]\|off[11]\|1100011` | `if x[rs1]==x[rs2] then pc := pc + sext13(off13)` |
| 14 | `BNE rs1, rs2, off13` | B | `0x63` (`1100011`) | `1` (`001`) | `off[12\|10:5]` in `[31:25]`, `off[4:1\|11]` in `[11:7]` | B-type (`funct3=001`) | `if x[rs1]!=x[rs2] then pc := pc + sext13(off13)` |
| 15 | `JAL rd, off21` | J | `0x6f` (`1101111`) | — | `off[20\|10:1\|11\|19:12]` in `[31:12]` | `off[20]\|off[10:1]\|off[11]\|off[19:12]\|rd\|1101111` | `x[rd] := pc + 4; pc := pc + sext21(off21)` |
| 16 | `ECALL` | Sys | `0x73` (`1110011`) | `0` (`000`) | all upper bits `0` | exact word `0x00000073` | halt if `x[17]==93` (else fault) |

Note on `x0`: after every instruction step, `x[0]` remains `0` (matching `rv64_sim.om` line 754 `put sim_x 0 0`).
Note on signed 12-bit encodings used in codegen: `-1` = `0xfff`, `-8` = `0xff8`, `-240` = `0xf10`.
Note on PC stepping: every RV64IM-0 instruction is 4 bytes (`1` word); byte offset `imm_bytes = 4 * word_offset`.

### 4.3 Exact Code Generation Rules (`Codegen.codegenProg`, Word-for-Word Frozen)

Both `seed/verified/omc_v0.om` and `seed/verified/proofs/03_codegen_sound.evp` MUST emit these exact instruction sequences:

#### 4.3.1 Fixed-Length 64-Bit Immediate Materializer (`emit_li rd v` — 15 words)

Let `b7 = (v >> 56) & 0xff`, ..., `b0 = v & 0xff`. Every `b_i in [0, 255]` is non-negative as a signed 12-bit immediate (zero sign-extension carry hazards):

```asm
ADDI rd, x0, b7
SLLI rd, rd, 8   ; ORI rd, rd, b6
SLLI rd, rd, 8   ; ORI rd, rd, b5
SLLI rd, rd, 8   ; ORI rd, rd, b4
SLLI rd, rd, 8   ; ORI rd, rd, b3
SLLI rd, rd, 8   ; ORI rd, rd, b2
SLLI rd, rd, 8   ; ORI rd, rd, b1
SLLI rd, rd, 8   ; ORI rd, rd, b0
```

#### 4.3.2 Inline Trap Stub (`emit_trap code` — 4 words, `code in 1..7`)

```asm
ADDI a0, x0, 100 + code
ADDI a1, x0, code
ADDI a7, x0, 93
ECALL
```

#### 4.3.3 Expression Ops (`codegen_op : IrOp -> List RvInsn`)

| `IrOp` | Words | Exact RV64IM-0 Instruction Sequence |
|---|---:|---|
| `IR_PUSH v` | `17` | `emit_li t0, v` ; `ADDI sp, sp, -8` ; `SD t0, 0(sp)` |
| `IR_LOAD x` | `3` | `LD t0, (8*x)(s0)` ; `ADDI sp, sp, -8` ; `SD t0, 0(sp)` |
| `IR_ADD` | `5` | `LD t1, 0(sp)` ; `LD t0, 8(sp)` ; `ADD t2, t0, t1` ; `ADDI sp, sp, 8` ; `SD t2, 0(sp)` |
| `IR_SUB` | `5` | `LD t1, 0(sp)` ; `LD t0, 8(sp)` ; `SUB t2, t0, t1` ; `ADDI sp, sp, 8` ; `SD t2, 0(sp)` |
| `IR_MUL` | `5` | `LD t1, 0(sp)` ; `LD t0, 8(sp)` ; `MUL t2, t0, t1` ; `ADDI sp, sp, 8` ; `SD t2, 0(sp)` |
| `IR_CHK_DIVZ` | `6` | `LD t1, 0(sp)` ; `BNE t1, x0, +20` ; `emit_trap 2` |
| `IR_DIVU` | `5` | `LD t1, 0(sp)` ; `LD t0, 8(sp)` ; `DIVU t2, t0, t1` ; `ADDI sp, sp, 8` ; `SD t2, 0(sp)` |
| `IR_LT` | `5` | `LD t1, 0(sp)` ; `LD t0, 8(sp)` ; `SLTU t2, t0, t1` ; `ADDI sp, sp, 8` ; `SD t2, 0(sp)` |
| `IR_EQ` | `6` | `LD t1, 0(sp)` ; `LD t0, 8(sp)` ; `XOR t2, t0, t1` ; `SLTIU t2, t2, 1` ; `ADDI sp, sp, 8` ; `SD t2, 0(sp)` |

#### 4.3.4 Statements (`codegen_stmt : IrStmt -> List RvInsn`)

- `IS_NOP` (`0` words): `[]`
- `IS_STORE x ops` (`len(cc) + 3` words): `cc` ; `LD t0, 0(sp)` ; `ADDI sp, sp, 8` ; `SD t0, (8*x)(s0)`
- `IS_SEQ s1 s2` (`len(c1) + len(c2)` words): `codegen_stmt s1 ++ codegen_stmt s2`
- `IS_RET ops` (`len(cc) + 5` words): `cc` ; `LD a0, 0(sp)` ; `ADDI sp, sp, 8` ; `ADDI a1, x0, 0` ; `ADDI a7, x0, 93` ; `ECALL`
- `IS_TRAP code` (`4` words): `emit_trap code`
- `IS_IF cond st sf` (`nc + 5 + nt + nf` words, where `cc = codegen_ops cond`, `tc = codegen_stmt st`, `fc = codegen_stmt sf`, `nt = len tc`, `nf = len fc`):
  ```asm
  cc
  LD   t0, 0(sp)
  ADDI sp, sp, 8
  BNE  t0, x0, +8               ; if cond != 0 -> tc[0] (+2 words)
  JAL  x0, +4 * (nt + 2)        ; else -> fc[0] (skips tc + trailing JAL)
  tc
  JAL  x0, +4 * (nf + 1)        ; join (skips fc)
  fc
  ```
- `IS_LOOP cond bound body` (`31 + nc + nb` words, where `cc = codegen_ops cond`, `bc = codegen_stmt body`, `nc = len cc`, `nb = len bc`):
  ```asm
  emit_li t0, bound             ; words 0..14: load initial fuel rem = bound
  ADDI sp, sp, -8               ; word 15
  SD   t0, 0(sp)                ; word 16: fuel slot at 0(sp)
  ; --- L_head = word 17 ---
  cc                            ; words 17 .. 16+nc
  LD   t0, 0(sp)                ; word 17+nc: pop cond result
  ADDI sp, sp, 8                ; word 18+nc: 0(sp) is fuel slot again
  BNE  t0, x0, +8               ; word 19+nc: if cond != 0 -> word 21+nc (CHK_FUEL)
  JAL  x0, +4 * (nb + 10)       ; word 20+nc: if cond == 0 -> L_exit = word 30+nc+nb
  ; --- CHK_FUEL = word 21+nc ---
  LD   t0, 0(sp)                ; word 21+nc: load remaining fuel rem
  BNE  t0, x0, +20              ; word 22+nc: if rem != 0 -> word 27+nc (skip 4-word trap 4)
  emit_trap 4                   ; words 23+nc .. 26+nc
  ADDI t0, t0, -1               ; word 27+nc: rem := rem - 1
  SD   t0, 0(sp)                ; word 28+nc: save decremented rem
  bc                            ; words 29+nc .. 28+nc+nb: loop body
  JAL  x0, -4 * (nc + nb + 12)  ; word 29+nc+nb: backward jump to L_head = word 17
  ; --- L_exit = word 30+nc+nb ---
  ADDI sp, sp, 8                ; word 30+nc+nb: pop fuel slot
  ```

#### 4.3.5 Complete Program Image (`Codegen.codegenProg ir` / `Compiler.compile p`)

```asm
; Prologue (2 words)
ADDI sp, sp, -240               ; sp := 0x7ff0ff00
ADDI s0, sp, 0                  ; s0 := 0x7ff0ff00
; Body
codegen_stmt ir
; Epilogue (4 words, default fallthrough return 0)
ADDI a0, x0, 0
ADDI a1, x0, 0
ADDI a7, x0, 93
ECALL
```

Wrapped in the exact 120-byte static Linux ELF64 header (`e_machine = 243`, `PT_LOAD` `p_flags = 5`, `p_vaddr = 0x400000`, `e_entry = 0x400078`) identical to `seed/rv64/rv64_lib.om` (`rv_build_elf`, lines 1503–1538).

---

## 5. Formal Verification Contract (Pure Evidentia `OMEV02`, Zero Axioms)

All proof sources live under `seed/verified/proofs/` (pure text only; zero binary `.omev2` files are tracked in git) and form a 7-module linear Merkle-DAG slab chain (`1,368` declarations, `515` proved theorems, `42/42` headline theorems) pinned by `seed/verified/proofs/SLABS.tsv`, built deterministically into `build/verified/proofs/` by `evidentia_store author <src.evp> <out.omev2> [base.omev2]`, and machine-checked in dual-ISA lockstep by `evidentia_kernel_v2_dual --verify-v2 <out.omev2> --no-axioms --require-root <root>` (see `seed/verified/PROVER.md`).

### 5.1 Frozen 7-Module Proof Chain & Required Theorems

| # | Module (`seed/verified/proofs/`) | Base Slab | Decls / Pinned `slab_merkle_root` | Frozen Theorem Contract | Mandatory Negative Control (`rc=76`) |
|---:|---|---|---|---|---|
| 1 | `01_core_semantics.evp` | *(empty)* | `535` / `97ee1a82...` | `WordOps.inhabited` (concrete zero-axiom 64-bit `Word64` bit-vector model); **`Core.core_deterministic`** (`forall p e1 e2, e1 = e2 -> evalProg p e1 = evalProg p e2`); `Core.divZero_traps`; `Core.whileBoundZero_traps`; `Core.whileFalse_noTrap` | `01_core_semantics-broken.evp`: falsely claims `EDiv x 0` returns `EOk 0` instead of `ETrap divZero` |
| 2 | `02_lower_sound.evp` | `01_core_semantics.omev2` | `574` / `17087f16...` | `Lower.lowerExpr_sound` (structural induction over `CoreExpr` with arbitrary continuation `ops` & stack `stk`); `Lower.lowerStmt_sound` (structural induction over `CoreStmt` + `Nat.rec` on loop `bound`); **`Lower.lower_sound`** (`forall p env, IR.evalProg (Lower.lowerStmt p) env = Core.evalProg p env`) | `02_lower_sound-broken.evp`: broken lowering omitting `IR_CHK_DIVZ` attempting to prove `lower_sound` |
| 3 | `03_codegen_sound.evp` | `02_lower_sound.omev2` | `777` / `d42545a8...` | `Codegen.fetch_append`, `Codegen.run_compose`, `Codegen.emitLi_sound`, `Codegen.codegenOps_sound`, `Codegen.codegenStmt_sound`, **`Codegen.codegen_sound`** (`forall ir wf env, Rv.execProg (Codegen.codegenProg ir) env = IR.evalProg ir env`, preserving `s0`/`sp` frame & stack invariants and exact `ROk`/`RTrap` outcomes) | `03_codegen_sound-broken.evp`: broken codegen attempting to prove `codegen_sound` |
| 4 | `04_enc_roundtrip.evp` | `03_codegen_sound.omev2` | `835` / `236a1f4c...` | Exact 32-bit bit-level `Word32` (`32` bits), `Reg5`, `Imm12`, `Shamt6`, `BOff12`, `JOff20`, `RvEncInsn` (all 16 RV64IM-0 instructions); **`RvCodec.enc_dec_roundtrip`** (`forall ins : RvEncInsn, RvCodec.decode (RvCodec.encode ins) = Option.some ins`); `RvCodec.illegal_zero_none`; `RvCodec.bad_slli_hi6_none` | `04_enc_roundtrip-broken.evp`: broken B-type encoder corrupting immediate bitfields attempting to prove `enc_dec_roundtrip` |
| 5 | `05_end_to_end_cakeml.evp` | `04_enc_roundtrip.omev2` | `856` / `9837e087...` | **`Compiler.compile_end_to_end`** (`forall p wf env, Rv.execProg (Compiler.compile p) env = Core.evalProg p env`); **`CakeML.cakeml_ddc_closure`** (Wheeler 2-strand DDC + CakeML binary correspondence); **`CakeML.thompson_fixpoint_insufficient`** (formal counterexample proving single-strand fixpoint alone admits a Ken Thompson trojan) | `05_end_to_end_cakeml-broken.evp`: falsely claims single-strand self-reproducing trojan satisfies compiler soundness without DDC |
| 6 | `06_isa_bytes_elf.evp` | `05_end_to_end_cakeml.omev2` | `1287` / `fc98d189...` | **Seam 1 closure:** `Nibble.xc`/`xe`; `Bytes.FitsCodeLen` (`n <= 262143` = `2^18 - 1`), `Bytes.WfStmtFull`, decidable `Bytes.wfStmtFullB` + `Bytes.wfStmtFullB_sound`; `Bytes.lowerReg`/`lowerInsn`/`encodeInsns`/`compileToWords`/`compileToWords_ok`; general 6-bit `shamt6` `SLLI` (`Bytes.shl64`) & exact `a7==93 /\ a1==trapTag(c) /\ a0==100+c` `ECALL` in `RvEnc.stepEncInsn`; `Bytes.stepWord` genuinely fetching `Word32` + calling `RvCodec.decode`; `Bytes.stepWord_refines_stepInsn`, **`Bytes.compile_words_end_to_end`**; little-endian `Elf64.word32_bytes_roundtrip`, exact 120-byte strict W^X ELF64 header (`EM_RISCV=243`, `e_entry=0x400078`, `p_flags=5`), `Elf64.emit_parse_roundtrip`, `Elf64.emit_is_wx`, `Elf64.rwx_rejected` (`p_flags=7` refused), **`Elf64.compileToElf_fromWords`**, **`Elf64.compile_elf_end_to_end`**, **`CakeML.cakeml_elf_ddc_closure`** | `06_isa_bytes_elf-broken.evp` (`Elf64Broken.rwxPassesWX`): falsely claims an RWX (`p_flags=7`) ELF64 binary passes `Elf64.isWX = Bool.true` |
| 7 | `07_parser_roundtrip.evp` | `06_isa_bytes_elf.omev2` | `1368` / `c201dc54...` | **Seam 2 closure:** canonical 18-constructor `CoreTok` stream (`TK_CONST`, `TK_VAR`, `TK_ADD`..`TK_EQ`, `TK_SKIP`, `TK_SET`, `TK_SEQ`, `TK_IF`, `TK_ELSE`, `TK_WHILE`, `TK_BOUND`, `TK_END`, `TK_RET`, `TK_TRAP`); `Front.{printExpr,printStmt,parseExpr,parseStmt,parseProg,compileFromToks}`; universal `Front.parseExpr_printExpr`, `Front.printExpr_injective`, `Front.parseStmt_printStmt`, `Front.parseProg_printStmt`, **`Front.printStmt_injective`**, `Front.printStmt_prefix_free`, `Front.parseProg_rejects_trailing`; **`Front.full_pipeline_parse_sound`**, **`Front.full_pipeline_end_to_end`**; per-binary certification helpers `Cert.{certify_elf_wx,certify_elf,certify_elf_sound,certify_elf_from_bool,certify_elf_sound_from_bool,certify_front_elf}` | `07_parser_roundtrip-broken.evp` (`FrontBroken.roundtrip_without_else`): broken printer omitting `TK_ELSE` delimiter attempting to prove round-trip/injectivity |

Full pinned canonical `slab_merkle_root` digests (also pinned alongside exact `.omev2` SHA-256s in `seed/verified/proofs/SLABS.tsv`; all verified `axiom_mask=0 declared_axioms=NONE` in dual-ISA lockstep):
- `01_core_semantics`: `97ee1a827de3c6a130a03e1aed4ee13deaddfd7da958d8a93b503c8d26e048aa`
- `02_lower_sound`: `17087f1661e757b90b63530c59209e067a78dabdac30c60aaabaa673595ebe44`
- `03_codegen_sound`: `d42545a8e6e7b8ad61e3c321d20eeb4adb27cdf7b848a788ddd8e79878bfb3ec`
- `04_enc_roundtrip`: `236a1f4cf48abb0acdc736fa3fc83541bbeb07bcead9f31664ce3de7499bb29b`
- `05_end_to_end_cakeml`: `9837e087b0549feee98d6499cc880e6fc72e49cfc78c46c1c8743f530e5dd80b`
- `06_isa_bytes_elf`: `fc98d189a161c654c7289b30ab1c11208c70f87563590cf68d543266d67c8689`
- `07_parser_roundtrip`: `c201dc545c1d87d708bef3c4a73d13f7903e7ad80895c486f1cfa9f0566328ed`

### 5.2 Exact Statements of `CakeML.cakeml_elf_ddc_closure` & `Front.full_pipeline_end_to_end`

Let `Prog = CoreStmt Word64`, `Bin` be the type of compiler/target binaries, `Src` be compiler source text, `s_C : Src` be the audited compiler source, and `run_on_src : Bin -> Src -> Bin`, `run_on_prog : Bin -> Prog -> Core.Option@1 (Core.List@1 Byte)` model executing a compiler binary on compiler source or user programs. Define a predicate `Accurate : Bin -> Prop` ("binary `X` accurately compiles `s_C`").

Given:
1. **`H_src_correct` (source refinement):** For any binary `X` with `Accurate X`, the compiled binary `Y := run_on_src X s_C` satisfies both `Accurate Y` and `forall p : Prog, run_on_prog Y p = Elf64.compileToElf p`.
2. **`H_T_accurate` (diverse trusted compiler):** `Accurate T` for an independent compiler `T` (e.g., Strand A vs Strand B / `ng` in `seed/ddc/INDEPENDENCE.md`).
3. **`H_ddc_eq` (Wheeler 2-stage DDC witness):** Letting `c1 := run_on_src T s_C` and `c2 := run_on_src c1 s_C`, the candidate binary `c_cand` equals `c2` (`Eq Bin c_cand c2`).

Then Module 06 upgrades `CakeML.cakeml_ddc_closure` (instruction-level in Module 05) all the way to **raw W^X ELF64 bytes** via `Elf64.compile_elf_end_to_end`:

```text
theorem CakeML.cakeml_elf_ddc_closure:
  forall (p : CoreStmt Word64),
    Bytes.WfStmtFull p Nat.zero ->
    exists (bytes : Core.List@1 Byte),
      run_on_prog c_cand p = Some bytes /\
      Elf64.isWX bytes = Bool.true /\
      forall (env : Env Word64),
        Elf64.execElf (Compiler.maxSteps Word64 p) bytes env
          = Some (Core.evalProg Word64 Word64Ops p env)
```

And Module 07 composes `Front.parseProg_printStmt` with `Elf64.compile_elf_end_to_end` to prove the complete **Canonical Token Stream -> W^X ELF64 Bytes -> Execution Equivalence** theorem:

```text
theorem Front.full_pipeline_end_to_end:
  forall (s : CoreStmt Word64),
    Bytes.WfStmtFull s Nat.zero ->
    exists (bytes : Core.List@1 Byte),
      Front.compileFromToks (Front.printStmt s) = Some bytes /\
      Elf64.isWX bytes = Bool.true /\
      forall (env : Env Word64),
        Elf64.execElf (Compiler.maxSteps Word64 s) bytes env
          = Some (Core.evalProg Word64 Word64Ops s env)
```

Companion negative meta-theorem **`CakeML.thompson_fixpoint_insufficient`** (Module 05): constructs an explicit concrete model with a trojan binary `c_trojan` satisfying `run_on_src c_trojan s_C = c_trojan` (passing single-strand self-rebuild!) yet violating `Rv.execProg (run_on_prog c_trojan p_victim) env = Core.evalProg p_victim env`, proving `Void` from the claim that self-reproduction alone entails compiler soundness.

### 5.3 Reserved Primitive Guard (`seed/verified/PROVER.md` §4.5)

No `.evp` module may redefine reserved kernel-pinned names (`Nat.add`, `Nat.sub`, `Nat.mul`, `Nat.pow`, `Nat.div`, `Nat.mod`, `Nat.beq`, `Nat.ble`, `Nat.gcd`). Only canonical `Nat`, `Bool`, and `Eq` declarations may use those exact names; all compiler and arithmetic definitions reside in dedicated namespaces (`Count.*`, `Core.*`, `IR.*`, `Lower.*`, `Rv.*`, `Codegen.*`, `RvCodec.*`, `Compiler.*`, `CakeML.*`, `Bytes.*`, `RvEnc.*`, `Elf64.*`, `Front.*`, `Cert.*`).

### 5.4 Per-Binary Proof-Carrying Sealing (`omc_v0 cert` + `seed/verified/seal_v0.sh`)

To close Seam 3 without waiting for Phase 3 full-compiler extraction, `omc_v0` operates as a **self-certifying Proof-Carrying Compiler** (translation validation per compilation):

1. **`omc_v0 cert <in.core> <out.elf> <out.evp>`** parses `<in.core>`, verifies canonical pretty-print round-trip (`parse(print(ast)) == ast`) and `WfStmtFull` (`code_words <= 262,143`, `stack_need <= 4096`, `bound <= 1,000,000`), compiles `<out.elf>`, and writes a standalone zero-axiom Evidentia `.evp` certificate extending `build/verified/proofs/07_parser_roundtrip.omev2` containing:
   - `Cert.prog : CoreStmt Word64` (exact parsed AST),
   - `Cert.words : Core.List@1 Word32` (exact emitted 32-bit machine words),
   - `Cert.elfBytes : Core.List@1 Byte` (exact emitted W^X ELF64 bytes matching `<out.elf>` byte-for-byte),
   - Five machine-checked zero-axiom theorems:
     1. `Cert.wf`: `Bytes.WfStmtFull Cert.prog Nat.zero` (via `Bytes.wfStmtFullB_sound` + `rfl`),
     2. `Cert.words_exact`: `Bytes.compileToWords Cert.prog = Some Cert.words`,
     3. `Cert.elf_exact`: `Elf64.emit Cert.words = Cert.elfBytes`,
     4. `Cert.is_wx`: `Elf64.isWX Cert.elfBytes = Bool.true`,
     5. `Cert.soundness`: `forall env, Elf64.execElf (Compiler.maxSteps Word64 Cert.prog) Cert.elfBytes env = Some (Core.evalProg Word64 Word64Ops Cert.prog env)` (instantiating `Cert.certify_elf_sound`).
2. **`seed/verified/seal_v0.sh <in.core> <out.elf> [work_dir]`** (and `--seal-staged <in.elf> <in.evp> <out.elf> [work_dir]`) enforces fail-closed admission:
   - Pins `BASE_SLAB` SHA-256 to `build/verified/proofs/07_parser_roundtrip.omev2` (`42248978c9a6b2816aac94763cc5f5878d368b8658d8289dae49a7613f88c5a6`; refuses spoofed base slabs with `rc=20`).
   - Stages unexecutable (`chmod 0600`) `<out.elf>.staging.$$` and `cert.evp`.
   - Runs pure-OM `omc_v0 verify-elf-bytes cert.evp <staging>` asserting `Cert.elfBytes` equals the exact staged ELF64 bytes on disk (`rc=16` on any 1-byte mismatch).
   - Forbids `axiom`/`quot`/`sorry`/`admit` declarations in `cert.evp`.
   - Encodes `cert.omev2` via untrusted `evidentia_store author` extending `build/verified/proofs/07_parser_roundtrip.omev2` (`goals=0`), and verifies via `evidentia_store goals` that all **6** canonical `goal <name> <64-hex-type-digest>` lines (`Cert.certify_front_elf`, `Cert.wf`, `Cert.words_exact`, `Cert.elf_exact`, `Cert.is_wx`, `Cert.soundness`) match their exact pinned type SHA-256s (`rc=18` on any forged or weakened theorem statement).
   - Machine-checks `cert.omev2` via **`evidentia_kernel_v2_dual --verify-v2 --no-axioms`** (`axiom_mask=0 declared_axioms=NONE`).
   - **ONLY** on dual-ISA zero-axiom PASS does it `chmod 0500` and atomically `mv` staging -> `<out.elf>`. On ANY rejection (1-byte flip in `Cert.elfBytes` `rc=76`, 1-word flip in `Cert.words` `rc=76`, mismatched `Cert.prog` `rc=76`, staging-only byte flip `rc=16`, forged trivial theorem types `rc=18`, or spoofed base slab `rc=20`), staging is removed and `<out.elf>` is never created.

### 5.5 Dual-ISA Prover Lockstep & TCB Reduction (`seed/verified/PROVER.md`)

On x86-64 hosts, running only unmodified `a64linux` `evidentia_kernel_v2` under `qemu-aarch64-static` leaves QEMU as a single point of failure; running only a patched `x86linux` binary would leave the x86 backend and patch as a single point of failure. `evidentia_kernel_v2_dual` runs **both** oracles in parallel and fails closed (`rc=90..94`) on any exit-code, stderr, `/proc/self/exe` `kernel_sha256`, or normalized-stdout divergence:
- **Oracle A (`a64/evidentia_kernel_v2`, `b3f97317...`):** 100% unmodified upstream `omega-evidentia@69181258` compiled to `a64linux`.
- **Oracle B (`bin/evidentia_kernel_v2_x86`, `c084dad8...`):** Native zero-QEMU `x86linux` binary built via the strictly minimal, ablation-verified 8-site ANF/guard split `minimal_x86_split.patch` (`55c253ec...`, zero logic/control-flow changes).
- Both binaries (plus `evidentia_store`) are deterministically rebuilt 2x bit-exact from the cold-bootstrapped `omc_uni` via `sh build/verified/prover/rebuild_prover.sh "$OMC_BIN"`.

---

## 6. Executable Prototype & Master Verification Gate (`seed/verified/`)

Implemented in **100% pure seeded OM-2** (zero C, zero Python, zero Rust, zero Lean) compiled via the freshly cold-bootstrapped `omc_uni` (`seed/out/omc-x86_64` on `x86_64`, `seed/out/omc` on `aarch64`):

1. **`seed/verified/omc_v0.om`** (4,512 lines):
   - `CoreOM-0` parser, canonical pretty-printer (`print` / `v0_print_stmt` + structural `v0_stmt_eq` verifying `parse(print(ast)) == ast`), and `eval_core` reference evaluator.
   - `WfStmtFull` static capacity & jump-offset verifier (`code_words <= 262,143`, `stack_need <= 4096`, `bound <= 1,000,000`), `lower` + `eval_ir`, `codegen` emitting the exact §4.3 word sequences, bit-exact 32-bit `enc_rv64`/`dec_rv64` asserting `dec(enc(w)) == w`, and 120-byte strict W^X ELF64 emitter.
   - Standalone zero-axiom Evidentia `OMEV02` certificate emitter (`cert <in.core> <out.elf> <out.evp>`), pure-OM `verify-elf-bytes` checker, in-process RV64IM-0 verifier, and `14/14` fail-closed `selftest` controls.
2. **`seed/verified/test_v0.om`**:
   - Hand-crafted edge cases (`36` programs: wrapping `u64`, `div` + trap `2`, `lt`/`eq`, nested `if`/`else`, nested `while`, exact `bound` boundaries, early `ret`, explicit `trap 1..7`, `v0..v15`, 64-bit constants) + **`1,200` deterministic pseudo-random `CoreOM-0` programs** (`1,236/1,236` total) asserting 3-way exact agreement (`eval_core == eval_ir == exec_rv64`), `parse(print(ast)) == ast` structural equality on all `1,236/1,236` programs, `2,953` codec checks, `626,501/626,501` `dec(enc(w)) == w` round-trips, `36/36` edge cert-byte checks, and `100` ELF64 binaries for `rv64_sim.om` cross-execution.
3. **`seed/verified/seal_v0.sh`** & **`seed/verified/run_v0.sh`**:
   - `run_v0.sh` honors `OMC`, `EVIDENTIA_STORE`, `EVIDENTIA_KERNEL`, and `CERT_BASE_SLAB`, verifies 2x bit-exact builds of `omc_v0`, `test_v0`, and unmodified `seed/rv64/rv64_sim.om`, runs `selftest` (`14/14`), `test_v0` (`1,236/1,236`), `100/100` `rv64_sim` cross-execs + W^X `p_flags=7` refusal (`rc=91`), seals `5` real `CoreOM-0` programs (`gcd=21`, `arith_branch=42`, `wrap64=99`, `divz=102`, `loop_overrun=104`) via `seal_v0.sh` + executes them on `rv64_sim`, and verifies `6/6` tampered/forged-cert rejections (`rc=76`×3, `rc=16`, `rc=18`, `rc=20`; `0` binaries sealed).
4. **`seed/verified/verify_all.sh`** (One-Command Cold-Seeded Master Gate, pure POSIX `sh`, fail-closed `set -eu`):
   - **Stage 1 (Cold Seed Bootstrap):** Runs `seed/challenge/run.sh --tree "$PWD" --out build/verified/all/challenge` on `x86_64` (328 B `seed0_x86_64.hex` -> 5,535,533 B `omc_uni`, `cmp` byte-identical to `seed/out/omc-x86_64`), or `seed/omega-from-seed.sh --verify` on `aarch64` (408 B `seed0.hex` -> `uni_stage3` == `seed/out/omc`). Uses the freshly cold-bootstrapped `OMC_BIN` for every subsequent stage.
   - **Stage 2 (Dual-ISA Prover Rebuild & Selftest):** Runs `sh build/verified/prover/rebuild_prover.sh "$OMC_BIN"` (2x bit-exact builds of Oracle A `a64`, Oracle B native `x86`, and `evidentia_store`, checks all pinned SHA-256s + `minimal_x86_split.patch`, runs `evidentia_store selftest` `11/11` + `evidentia_kernel_v2_dual --selftest` `36/36`).
   - **Stage 3 (7-Slab Zero-Axiom Evidentia Proof Suite):** Runs `verify_proofs.sh` in dual-ISA lockstep, pinning all 7 `slab_merkle_root`s (`01`..`07`), `axiom_mask=0`, `42/42` headline theorems, `7/7` `*-broken.evp` rejections (`rc=76`), and `1/1` 1-byte tamper (`rc=74`).
   - **Stage 4 (Cold-Bootstrapped `omc_v0`, Differential, Parser & Proof-Carrying Sealing):** Runs `OMC="$OMC_BIN" sh seed/verified/run_v0.sh` verifying cold-built 2x reproducibility, `1,236/1,236` 3-way + `parse(print(ast))==ast`, `626,501/626,501` codec checks, `100/100` `rv64_sim` cross-execs, `5/5` proof-carrying sealed ELFs, and `6/6` tampered/forged-cert rejections.
   - **Stage 5 (Repo Policy & Hygiene):** Runs `tests/gates/run.sh zero-disk-secrets` and `tests/gates/run.sh evidence-immutable`, asserts zero `.lean`/`.c`/`.h`/`.py`/`.rs` files under `seed/verified/` and zero `axiom`/`quot`/`opaque`/`sorry`/`admit` in `01..07*.evp`, and emits the machine-readable `VERIFY_ALL_PASS` banner with every SHA-256 and Merkle root.

---

## 7. Multi-Phase Roadmap: From `omc_v0` to Verified Self-Hosting OM-2 (`omc_v1 .. omc_v4`)

| Phase | Milestone | Language & IR Additions | Target & Proof Milestones (Pure Evidentia `OMEV02`) |
|---|---|---|---|
| **Phase 0 + Seam Closure** *(complete, this spec)* | `omc_v0` Proof-Carrying Vertical Slice | `CoreTok` -> `CoreOM-0` (`u64`, 16 vars, `if`, bounded `while` -> trap `4`, `div` -> trap `2`, `ret`, `trap 1..7`) -> `ΩIR-0` -> `RV64IM-0` -> `Word32` -> 120 B W^X `ELF64` | 7 chained zero-axiom `OMEV02` slabs (`01..07.evp`, `1,368` decls / `515` theorems / `7/7` `rc=76` controls / `1/1` `rc=74` tamper), per-binary `omc_v0 cert` + `seal_v0.sh` (5 sealed ELFs + `6/6` tampered/forged-cert kills), dual-ISA `evidentia_kernel_v2_dual` (native zero-QEMU `x86linux` + unmodified `a64linux`), and one-command cold 328 B seed gate `verify_all.sh` |
| **Phase 1 (Lang)** | `omc_v1` Full Scalar OM-1 + Calls | All 9 scalar types (`bool`, `u8..u64`, `i8..i64`), signed overflow (trap `1`), shift check (trap `7`), checked casts (trap `5`), multi-function units & calls (`JAL`/`JALR`, stack limit trap `6`) | Signed/narrow bit-vector arithmetic theorems in `OMEV02`; calling-convention frame preservation proof; OSC1IR v1 binary parity with `seed/rv64/rv64_lib.om` |
| **Phase 2** | `omc_v2` Memory Safety + SSA `ΩIR` | Local `new` arrays, `global`/`text`, `view`/`edit` non-aliasing, bounds checks (trap `3`), `layout` structs, full SSA `ΩIR` with ordering token (`tok`, `seed/ng/IR.md` §6.4) & checked facts (`chk.bounds` -> `fact.inbounds`) | CompCert-style block/offset memory-safety & bounds-check preservation proofs in `OMEV02`; port `NgcheckCoreTheorems` obligations to pure `OMEV02` |
| **Phase 3** | `omc_v3` Verified Optimizations + Multi-ISA + Proof-Producing Extraction | Verified `ΩIR` passes (const-fold, DCE, CSE, fact-guarded check erasure, register allocation with spilling); certified `a64linux`/`a64macos`/`x86linux` backends alongside RV64IM | Translation-validation / simulation proofs per pass in `OMEV02`; bit-exact AArch64/x86-64 encoder proofs; **CakeML-style proof-producing translator** extracting `omc_v3.om` directly from the verified specification, mechanically discharging `H_src_correct` once-and-for-all across all inputs |
| **Phase 4** | `omc_v4` Self-Hosting Bootstrap + 4-Strand Helix DDC Closure | Compiler written strictly inside the verified OM-2 subset (`omc_v4.om`) compiles itself and `evidentia_kernel_v2.om` | Full CakeML/Wheeler DDC bootstrap across independent seed strands (`seed0.hex`, `seedB0.b0`, `seed0_x86_64.hex`, `ng`), closing `CakeML.cakeml_elf_ddc_closure` end-to-end with content-addressed `OMEV02` + Ed25519 receipts under `evidence/` |
