---
name: omega-native-math
description: "Use native Omega for calculations and counterexamples. Replay OMEV02 proofs with Evidentia and check theorem scope, dependencies and negative controls."
---

# Native Omega mathematics

[Copy the agent conductor instructions](references/agent-conductor.md) or [just the math rules](references/instructions.md).

## Choose the computation

1. State the question, domain, units and assumptions. Read numbers from the original record. Preserve the revision and exact row or input. Quoted measurements and identifiers can be cited directly. Calculating a new value requires a reproducible calculation.
2. Use an applicable verified Omega unit or the native `omega-math` executable. Check its actual interface and domain. A passing self-test covers its fixtures only. For missing operations implement a bounded pure seeded `.om` unit, including for temporary work. If the operation remains unsupported, identify it and leave that claim open. Never substitute a hosted calculator, a guessed value or another first-party implementation language.
3. Prefer exact integers or rationals when possible. Write down the scale, rounding, overflow preconditions and error bounds. Preserve denominators and exclusions for statistics. Specify the expression, domain restrictions and assumptions for symbolic work. Distinguish enumeration over a finite set from a proof for all inputs.
4. Load [writing-omega](../writing-omega/SKILL.md) and [omega-encoding](../omega-encoding/SKILL.md). Compile the actual unit, assembled first if needed. Compare the compiler SHA-256 with the harness PIN. Record any target-specific compiler separately. A mismatched compiler cannot establish the pinned result. Use [omega-inspector](../omega-inspector/SKILL.md), run the intended input, check output and status, and challenge a false claim or invalid input. Keep the failing witness.
5. Record inputs, precision, exact commands, source and artifact hashes, target, observed output and exit status. Label measurements, derived quantities, predictions and proof results separately. Resolve disagreements from the inputs forward. Never turn an unrun check into a pass.

## Dispatch and verification

Carry the rules to every worker. Key each return by attempt, candidate, input and dependency digests. The conductor verifies the actual artifact independently and preserves per-case outcomes. Do not accept a proof from one candidate with a test from another. An aggregate score can hide a lost protected case.

Use the native Evidentia kernel on supported proofs and certificates. Verify the exact proof bytes and inspect the theorem list, assumptions, dependencies and axiom use. State unsupported obligations explicitly. Replay OMEV02 with `evidentia_kernel_v2 --verify-v2`. Require rejection of a deliberately broken claim. Do not generate a Lean proof or kernel. Describe the correspondence between code and theorem, including gaps in that correspondence.

## Quick installation check

With `MATH` set to the local native executable, run these separately and check each status.

```sh
"$MATH" selftest
"$MATH" fib 100 --raw
"$MATH" test-bad-interval
```

On 2026-12-13 the Mac ARM64 and Linux AArch64 builds returned `SELFTEST status=PASS` and the integer `354224848179261915075` with exit 0. Both refused an inverted interval with `ERR_INVALID_INTERVAL` and exit 3. Use the worked unit below when the CLI does not cover the operation.

## Worked example ∙ can we claim a strict improvement?

Suppose a smaller integer value is better. The baseline is `b`, the trial is `t`, and either reading can be wrong by at most `e` integer units. The worst case still improves exactly when `t + e < b - e`. Over integers the test is `b >= t + 2*e + 1`.

[margin.om](examples/margin.om) reads exactly three ASCII digits in that order with no newline. The greatest threshold is 28, so unsigned addition fits. The form avoids subtracting a larger unsigned value from a smaller one. From this skill directory on Linux AArch64, set `OMC` to the pinned compiler and use a fresh output directory.

```sh
mkdir -p build
sha256sum "$OMC" examples/margin.om
grep '^omc-sha256 ' ../../PIN
omega-inspector scan examples/margin.om --strict --json
timeout -k 10 120 "$OMC" < examples/margin.om > build/margin && chmod +x build/margin
sha256sum build/margin
printf 951 | build/margin
printf 952 | build/margin
printf 9x0 | build/margin
```

Compare the digests before compilation. In a standalone install read PIN from the matching harness checkout. Execute each probe separately. The last two are expected refusals.

| Input | Observation on 2026-12-13 | Meaning |
|---|---|---|
| `951` | `Y` and exit 0 | Even the highest trial is below the lowest baseline. |
| `952` | `N` and exit 73 | The two intervals touch at 7. A strict claim would be false. |
| `9x0`, `95`, `1234` | Empty stdout and exit 76 | Nondigit or invalid length. |

## Native proof authoring

Read `omega-evidentia/docs/NATIVE.md`. Write native `.evp` source. From that checkout, start with `make prove SOURCE=specs/native/core.evp` and `make check-native` on Linux AArch64 or the `prove-macos` and `check-native-macos` targets on Apple Silicon. Match the compiler pin. Substitute your own source for the fixture. Preserve source and emitted `proof.omev2`. The store encodes unchecked terms. Require kernel acceptance, zero axioms by default and an explicit audit of any required base.

## OM-3, OM-4, and Evidentia v2 Authoring Rules (Zero Lean 4)

Use **Evidentia v2** for formal proofs, **OM-3** (`seed/ng/om3/om3c.om`) for static observer/domain checks, and **OM-4** (`seed/ng/om4/cap_check.om`, `cap_exec.om`, `.om4cap`, `128 B` `OM4C01`, plus a pure-`OM-2` fail-closed SHA-256 binder) for capability scope and artifact integrity.

- **Verified binary paths (61ed15d, bit-exact `.omev2` across hosts):**
  - DGX Spark (`a64linux`): `~/.local/bin/evidentia_store` and `~/.local/bin/evidentia_kernel_v2` (do **not** use stale `~/workspace/omega-evidentia/build/evidentia_store`, which lacks `author`/`goals`).
  - Apple Silicon (`a64macos`): `~/workspace/omega-evidentia/build/macos/evidentia_store` and `evidentia_kernel_v2`.
- **Evidentia `.evp` authoring traps:**
  - Always `rm -f "$OUT"` before running `evidentia_store author SRC "$OUT" [BASE]`; writing onto an existing output file fails with `rc=86` (`ST_ERR_INTERNAL`).
  - Use dot-notation declaration names (`Mod.name`), never underscores (`_` is reserved for universe params like `u_1`).
  - Do not run unary Peano `by rfl` on large products (e.g. `94 * 4096` hits `rc=80` capacity); prove universally quantified laws via `Count.addTimes` / `Count.timesComm` or `poly` over abstract variables (`m`, `u`) rather than concrete `Nat.succ` + numerals, and use finite `Bit`/`Switch` inductives with `by cases` (`<= 32` ctors, depth `<= 8`).
  - Expected kernel rejection exit codes for negative controls (`--no-axioms`): `rc=76` for false/ill-typed proofs, `rc=75` for circular `reprove` self-reference.
- **OM-3 & OM-4 contract checks and negative controls:**
  - `om3c --selftest`: expects `PASS 6/6` (`tamper_rc=61`, `obs_rc=76`, `dom_rc=75`).
  - `cap_check --check <file.om4cap>`: rejects epistemic promotion (`evidence_tier=1, claim_tier=2 -> rc=73`), domain overflow (`claimed_domain_hi > tested_domain_hi -> rc=74`), and self-certification (`self_cert=1 -> rc=76`). Note: a conservative downgrade (`evidence_tier=2, claim_tier=1`) passes `cap_check` (`rc=0`) and must be caught by the fail-closed SHA-256 binder (`rc=61`).
  - `cap_exec --emit-om4c` / `--verify-om4c`: seals `128 B` `OM4C01` (`rc=61` on 1-bit tamper).
  - Pure-`OM-2` fail-closed binder (`*_bind.om`, must pass `omega-inspector scan --strict --json`): pins SHA-256 + byte lengths of `.om4cap`, `.om4c`, `.omev2`, `.goals.txt`, and `.evp` (`rc=61` on tamper/claim change, `rc=60` on extra or missing bytes).

## Native replay

In a verified `omega-evidentia` checkout, set `EV` to the directory containing the verified kernel. Record both hashes and check the checker output and status.

```sh
sha256sum "$EV/evidentia_kernel_v2" data/pilots/nat_add_comm_v4331.omev2
timeout 60 "$EV/evidentia_kernel_v2" --verify-v2 data/pilots/nat_add_comm_v4331.omev2
```

Use the tampered-copy control in `scripts/gate_all.sh` (`m1c_neg_tampered_pilot`). Never alter the original. The pilot tests replay only. It does not prove the margin guard above. For a new claim, supply its own proof, inspect the root statement and dependencies, replay independently and challenge its assumptions.

## Historical margin evidence (2026-12-13)

The [older specification](examples/margin.espec) covers the implication from the guard to strict improvement. The earlier kernel refused the weaker premise without the final `+ 1` with exit 76. [The archived model](examples/margin.lean) covers integer endpoints and the threshold bound. Neither covers input framing, the compiler or machine behavior.

The independent Lean 4 check on 2026-12-13 passed all four statements with `sorry_count=0`, `native_decide_count=0` and union `axioms=[propext, Classical.choice, Quot.sound]`. The broken model asserting `5 + 2 < 9 - 2` over integers was rejected by `decide`.
