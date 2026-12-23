# Canonical Specification Format (`.espec`) for Native Verification

Version: 1
Owner: `src/evidentia_frontend.om` (`build/evidentia_frontend`)
Status: Normative

## 1. Purpose

The frontend translates a versioned mathematical specification into an
`OMEV01` proof. The `verify` command reconstructs both syntax trees and
compares their definitions, parameter types, assumptions, operators and
conclusions. It requires the native kernel to return success and the SHA-256
of that same proof. For the general `OMEV02` language, see the
[native proof guide](../docs/NATIVE.md).

An optional third output preserves the original text format. The legacy
`verify-dual` spelling requires `--no-lean` and compares the third syntax
tree offline. No mode invokes Lean or emits a dual verification verdict.

## 2. File Header

Every `.espec` file begins with three header directives (blank lines and `#` comment lines are ignored):

```text
espec_version 1
namespace <LeanNamespace>
axiom_optin <0..7>
```

`axiom_optin` defaults to `0` (zero axioms). Bits `0/1/2` correspond to `propext`, `Classical.choice`, and `Quot.sound`.

## 3. Supported Declarations

### 3.1 Definitions (`def`)

Pure helper functions can appear in theorem statements.

```text
def <name> (<p1>:<T1>) (<p2>:<T2>) : <RetType> := <expr>
```

- Supported types `<T>`: `Bool`, `Nat`, `Int`, `Prop`.
- Up to 6 parameters per `def`.
- Bodies use standard infix arithmetic/boolean expressions (`+`, `-`, `*`, `^`, `&&`, `||`, `!`, parentheses).

Example:
```text
def logicGatedAction (drugPresent:Bool) (tumorMarker:Bool) : Bool := drugPresent && tumorMarker
def attractorPotential (a:Int) (b:Int) (p:Int) (s:Int) : Int := a * p + b * s
```

### 3.2 Theorems (`theorem`)

```text
theorem <name>
  params (<p1>:<T1>) (<p2>:<T2>) ...
  assume <h1> : <prop_expr>
  assume <h2> : <prop_expr>
  conclude <prop_expr>
  proof <proof_directive>
end
```

- `params` is optional if the theorem has no universally quantified parameters.
- Zero or more `assume` lines specify hypotheses in exact order (`h0`, `h1`, ...).
- `conclude` specifies the exact proposition to prove.
- `proof` specifies the constructive elaboration strategy:

| Proof Directive | Supported Theorem Shape | OMEV01 Proof Term Emitted | Optional legacy text |
|---|---|---|---|
| `cic_id` | `forall (P:Prop), P -> P` | `Lam(Prop, Lam(BVar 0, BVar 0))` | `exact h` |
| `cic_const` | `forall (A:Prop) (B:Prop), A -> B -> A` | `Lam(Prop, Lam(Prop, Lam(..., BVar 1)))` | `exact ha` |
| `cic_comp` | `forall (A B C:Prop), (B->C)->(A->B)->A->C` | `Lam(..., App(BVar 2, App(BVar 1, BVar 0)))` | `exact f (g a)` |
| `refl` | Closed equality `lhs = rhs` (`Nat`, `Bool`, `Int`) | `Eq.refl ty rhs` (checked by iota WHNF) | `rfl` |
| `bool_cases <p1> [p2]` | `forall (p1:Bool)..., lhs = rhs` | Nested `EX_REC Bool` + `Eq.refl` on each branch | `cases <p1> <;> rfl` (or nested `cases`) |
| `farkas <c0> <m0> [m1 ...]` | Quantified linear `Int` inequality `H_0 -> ... -> C` | `Lam` binders + `EX_FARKAS(c0, pack(m), C)` | `by omega` |
| `farkas auto` | Quantified linear `Int` inequality (frontend synthesizes small non-neg multipliers, kernel checks exact identity) | `Lam` binders + `EX_FARKAS(c0, pack(m), C)` | `by omega` |
| `and_intro <h1_idx> <h2_idx>` | `... -> P /\ Q` where `P` is `assume h1_idx` and `Q` is `assume h2_idx` | `And.intro P Q h1 h2` | `⟨h1, h2⟩` |
| `neg_farkas <c0> <m0> ...` | Contradiction `assume H_bad ... conclude False` (broken-model negative control) | `Lam` binders + `EX_FARKAS(c0, pack(m), False)` | `by omega` |

## 4. Expression Grammar and Semantic Normalization

Supported operators (in increasing precedence):
1. `->` (implication, Prop)
2. `||` (boolean OR) / `\/` (Prop OR)
3. `&&` (boolean AND) / `/\` (Prop AND)
4. `=`, `<=`, `<`, `>=`, `>` (comparisons; strictly distinct operator tags `OP_EQ`, `OP_LE`, `OP_LT`, `OP_GE`, `OP_GT`)
5. `+`, `-` (addition, subtraction)
6. `*` (multiplication)
7. `^` (natural power)
8. `!` (boolean NOT), unary `-` (negative integer literal)

Both verification modes use the following normalization rules.
- ASCII and Unicode Lean operators normalize identically: `>=` == `≥`, `<=` == `≤`, `/\` == `∧`, `\/` == `∨`, `->` == `→`, `!` == `¬`.
- `OP_GE` (`>=`) and `OP_GT` (`>`) are STRICTLY DISTINCT AST nodes and NEVER normalize to one another.
- `OP_LE` (`<=`) and `OP_LT` (`<`) are STRICTLY DISTINCT AST nodes and NEVER normalize to one another.
- Parentheses affect parse tree grouping only; whitespace and comments are ignored.
- User `def` calls are checked both by definition-table equivalence and by structural correspondence inside theorem ASTs.
- All theorem parameter types, assumptions and conclusions must match across the supplied files.

## 5. CLI Contract for `build/evidentia_frontend`

```text
build/evidentia_frontend emit <spec.espec> <out.omev> [legacy-text]
build/evidentia_frontend verify <spec.espec> <in.omev> [--kernel <path>]
build/evidentia_frontend verify-dual <spec.espec> <in.omev> <legacy-text> --no-lean [--kernel <path>]
build/evidentia_frontend --neg-flip-ge-gt [spec.espec [in.omev]] [--kernel <path>]
```

Exit codes:
- `0` means emission succeeded or verification returned `EVIDENTIA_VERIFIED_ONLY`.
- `71..80`: Underlying `evidentia_kernel` rejection code propagated.
- `81` signals a semantic mismatch or an invalid kernel response. The flip test first verifies a good proof and then requires this rejection for changing a hypothesis from `>=` to `>`.
- `82` signals forbidden or malformed legacy proof text.
- `83` signals invalid arguments, input or I/O. This includes the retired `--lean` option.
