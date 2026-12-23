# Native proof authoring and verification

Start in this checkout with a sibling `omega-mv`. On Linux AArch64 use
`make check-native`. Override `OMC` to point to another copy of the compiler
identified in [TOOLCHAIN_PIN.sha256](../TOOLCHAIN_PIN.sha256). On Apple
Silicon use `make check-native-macos` with the local `MAC_OMC` compiler.
The Mac build selects the portable read path and ad hoc signs the executables.

## Write a proof

Save this example as `identity.evp` and run `make prove SOURCE=identity.evp`
or `make prove-macos SOURCE=identity.evp`. A successful check prints the
artifact path. Omit `BASE` to start empty and require zero axioms.

```text
theorem Example.identity
  (forall P Prop (forall h P P))
  by intro P intro h exact h
```

Change the final `h` to `P`. Encoding can still succeed. The kernel rejects
the term because a proposition alone cannot prove itself.

For a longer example, build both tools with `make native`, then run the
following commands. On Mac use `make native-macos` and set `bin=build/macos`.

```sh
set -e
bin=build
d=$(mktemp -d build/demo.XXXXXXXX)
"$bin/evidentia_store" author specs/native/induction.evp "$d/types"
"$bin/evidentia_store" author specs/native/arithmetic.evp "$d/count" "$d/types"
"$bin/evidentia_kernel_v2" --verify-v2 "$d/count" --no-axioms \
  --require-root f9ff1ecb3b92405fda2d007c30fc7575058b252acd03589dc7110a8549db23b6
```

The first unit defines natural numbers, equality and an inductive proof.
The second proves arithmetic laws used by the OM-3 witness library.

## Read the language

- Write `def`, `opaque` or `theorem` followed by a dotted name, type and
  term. Comments start with a semicolon. Application is `(f x y)`. Use
  `(fun x T body)` and `(forall x T body)` for binders.
- Supply universes explicitly, as in `Core.id@u`, `Sort@u`, `Eq@1` and
  `Eq.rec@u,v`. `Prop` and `Type` denote levels zero and one.
- Declare one family with `inductive Name parameters indices constructors T`
  or `recursive`. Follow it with each `ctor Name fields T` in tag order
  and a typed `rec` or `recK`. See [induction.evp](../specs/native/induction.evp).
  The kernel checks positivity and derives the expected recursor type.
- Give a term directly or use `by`, zero or more `intro name` steps and a
  closing command. `exact term`, `rfl` and `split_rfl` construct terms for
  explicit proofs, definitional equality and conjunctions of equalities.
  `cases` builds dependent recursor trees over finite nullary constructors
  with up to eight arguments and 256 combinations. `poly` uses checked
  `Count.plus` and `Count.times` lemmas for distribution, association and
  reordering. Neither tactic grants the kernel a new computation rule.

## Reuse a library

`evidentia_store goals FILE` prints the theorem names and type digests.
Put a selected `goal Name digest` in the new source before
`reprove Name by ...`. The target must exist in the base. Each replacement
retains the target type. Run `make prove SOURCE=file.evp BASE=path` to
check the combined file. Use `disassemble FILE > file.dag` and
`assemble file.dag NEW` for lossless text transport of a proof graph.

## Decide what to trust

Only the separate kernel's successful exit and matching verdict establish
acceptance. An encoder message of `OMEV02_ENCODED_UNCHECKED`, a digest or a
successful round trip establishes no theorem. The kernel rechecks the base
as well as additions. Use a reviewed root to fix the exact library and
`--no-axioms` to reject any axiom permissions. The reported axiom mask
describes the whole library. It is an upper bound for individual proofs.

Reserved reductions require the expected primitive definitions and their
dependencies. The tests reject a counterfeit `Nat`, circular evidence, and
a well-formed proof of the wrong proposition. Changing the underlying
foundation requires a separate review. A fixed proof graph cannot show
that a mathematical model matches a device or a dataset.

For the smaller `OMEV01` language use [the specification guide](../specs/CANONICAL_SPEC_FORMAT.md).
Historical imports remain data. The native checker needs no external prover or solver.
