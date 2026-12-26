# Omega Encoding: Executable Contracts & Composed Units (2026-10-26 to 2026-11-04)

## 11a. Executable contracts (merged #807 through #768)

Source: OMEGESE section 12 and `seed/omc/contracts/` at main
`91b3c9326919faf1491e29ae9276929e8349b8c7`, compiler `189ada82...3b54` (section 0).
The committed fixtures below were exercised by the batch host qualification:
`evidence/BATCH-189ada82/qualification.log` records all 44 contract cases and the two mutants.
Older compiler `befb8199` does not implement these contextual contract words.

- **Opt-in and policy.** Only OM-2 units. The first non-`note` line selects the build policy:
  `om2` or `om2 debug` checks contracts at run time; `om2 release` erases their evaluation after the
  same syntax, scope, type and purity checks; `om2 diag debug` / `om2 diag release` add diagnostic
  records; `om2 fmt` keeps its canonical output and still checks contracts. No environment variable
  selects the policy. The words are contextual: OM-1 units and the keyword table are unchanged.
  Warning: an OM-1 unit that contains a contract line still compiles, and the contract never runs.
  `fn step x long to long` / `requires ge x 0` / `ret add x 1` called with -5 compiles with no
  diagnostic and returns -4; adding `om2` as the first line makes the same call trap 9 (exit 109),
  and with `om2` a call with 5 passes the contract and returns 6. Observed with omc 734f0a39,
  2c824805, the guide pin 2aec185d (omega-mv `91c83438`) and omc e4d84bc3 (omega-mv main
  `d39450a2`). Every unit that relies on a contract must start with `om2`.
- **Where clauses go.** `requires BOOL` and `ensures BOOL` form a function's prefix, before its first
  executable statement (blank and `note` lines may separate them; at most 64). `invariant BOOL` forms
  the prefix of a `while` or `for` body (at most 64 per loop). Anywhere else is error 30.
- **When they run.** Preconditions in order on entry, inline calls included. Postconditions in order
  on every normal return (`ret`, void fallthrough, inline return), never on `exit` or a trap; the
  return value is computed once and `result` (value functions only) names it. A parameter in a
  postcondition is its value at return: there is no `old`. Invariants run at the loop head before
  the condition: on entry even for zero trips, on every backedge, after `continue` (a `for` increments
  first) and before the final false test; `break` skips the next check.
- **What a predicate may use.** Type `bool`; integer and bool literals and names, integer and bool
  operations, checked conversions, grouping, `len`, ordinary checked array, struct and layout reads.
  User calls (inline too), floats, abstract values, host and device words, allocation, writes and
  ownership words are error 30, recursively, in release as well. `and`/`or` stay eager, so they do
  not guard a bounds check.
- **Failure.** False `requires` is trap 9 (exit 109); false `ensures` or `invariant` is trap 10 (exit
  110); function-mode callers get the same codes through `OscRt.trap`. A trap raised while evaluating
  a predicate keeps its own code (the `arithmetictrap` fixture expects 102). Note that 10 is also the
  OM-2 `holds` check trap, so the trap site, not the code, identifies the failing clause.
- **Erasure.** Only a predicate that folds to true without trapping is proved and erased in debug.
  Release erases evaluation by policy, never uses a predicate as an optimizer assumption, and never
  removes the body's own arithmetic, bounds, initialization, stack or loop-fuel checks. The fixtures
  require byte-identical output for `release.om` against `erased.om` and for `proved.om` against
  `plain.om`, not just equal exit statuses.
- **Diagnostics.** With `om2 diag` (debug) or `om2 diag release`, every contract site gets a
  `omc-check 1 kept|erased line=N rule=RULE kind=KIND` record on stderr: rule `runtime` for a kept
  check, `constant-true` for a proved one, `release` for policy erasure; kind `requires`, `ensures` or
  `invariant`. Postconditions are reported at their return sites. Error 30 carries
  `obligation=contract` in the `omc-diag` record. Fixture expectations: `diagproof.om`
  (`requires eq add uint 1 2 3`) gives `omc-check 1 erased line=3 rule=constant-true kind=requires`;
  `diagrelease.om` (`om2 diag release`, `requires false`) gives
  `omc-check 1 erased line=3 rule=release kind=requires`.

`seed/omc/contracts/ok.om` (expected exit 0):

```
om2
fn step x uint to uint
requires lt x 10
ensures eq result add x 1
ret add x 1
end
fn main to int
i = uint 0
while lt i 3
invariant le i 3
i = step i
end
ret int sub i 3
end
```

`seed/omc/contracts/requires.om` (expected exit 109; the precondition fails on entry):

```
om2 debug
fn f x int to int
requires gt x 0
ret x
end
fn main to int
ret f 0
end
```

`seed/omc/contracts/release.om` (expected exit 0, and byte-identical to `erased.om`, which is the
same program without the three contract lines and with `om2` in place of `om2 release`):

```
om2 release
fn f x int to int
requires gt x 0
ensures eq result add x 1
ret x
end
fn main to int
while false
invariant false
end
ret f 0
end
```

Refusals pinned by `contracts.cases`: a user call, host word, float (also through a float constant
or float array), misplaced clause, late `invariant`, `result` in a `requires` or in a void function
are error 30; a non-bool predicate is 7; a name declared later in the body is 3; reading an
unwritten `fresh` element is 27. The cases run through the existing OM-2 conductor
`seed/qualification/om2/gate.om`. `mutant.cases` builds two broken compilers: one with enforcement
disabled (`requires.om` must still exit 109) and one whose prover treats any constant predicate as
proved (`false.om`, `requires false`, must exit 109). Both run to exit 0, so the suite must end
`OM2GATE FAIL cases=2 pass=0 fail=2 invalid=0 not_run=0` (conductor exit 1), which
`seed/host/check.sh` requires with the exact `VERDICT` lines. A passing mutant suite would mean the
check proves nothing.

## 11b. Composed units and traps that compile

Omega has no imports: a multi-file program is its units concatenated into one input
(`cat a.om b.om main.om | omc`). These rules bite there, and several compile without a word.
Observed 2026-11-04, Linux AArch64 host only, with the pinned omc `be8c5130…` (omega-mv
`9920aab1`); the first three are gated as `examples/pitfall_*.om` in this skill. Source citations
are `seed/omc/omc.om` at `9920aab1`.

- **There is no `elif`.** A statement `NAME VALUE` is an assignment; the `=` is optional
  (`s_assign`, [omc.om#L8197-L8207](https://github.com/aien-dev/omega-mv/blob/9920aab1413983c2867d02d75b2276341595adb8/seed/omc/omc.om#L8197-L8207)).
  So `elif eq k 1` (or `elsif`, `elseif`) silently makes a local bool and the line after it runs
  every time: `zz ulong 9` / `ret int zz` exits 9, and `examples/pitfall_elif.om` returns 20 where
  10 is meant (compile exit 0, no diagnostic; same with omega-mv main omc `b4f45121`). Write
  separate `if ... ret ... end` blocks or nest the test inside `else`; both forms of the same
  function return 10, 20 and 0 for k = 0, 1, 2. A refusal (error 16) is omega-mv
  [#858](https://github.com/aien-dev/omega-mv/pull/858), an open draft, not on main at `d3d1b1bc`.
- **One namespace for the whole input.** Globals, texts, consts, structs and functions of every unit
  are visible in every other one. A local named like another unit's global array is error 7, not
  error 10 (`examples/pitfall_shared_name.om`, `omc: line 8: error 7`; renamed, exit 7); a local
  named like another unit's value function, `const` or `text` is also error 7 (a function name
  parses as a call). Two units that each define `fn twice` give `omc: line 4: error 10`; a second
  `global sh`, `const` or `text` of the same name is error 10 on its line, a second `struct P`
  error 9.
  Prefix every global and helper with the unit's short name. Modules are roadmap RM6
  ([omega-mv#795](https://github.com/aien-dev/omega-mv/issues/795)), not built.
- **Line numbers count the composed input.** `omc: line N` and every `omc-check`/`omc-site` record
  give N in the concatenated stream: composed from a 4-line unit (`global sh` and `seta`), a 4-line
  unit with the clashing local, and `main`, the clash is `omc: line 6: error 7`, line 2 of the
  second unit. Keep the per-unit `wc -l` or run `grep -n . composed.om` to map back.
- **The `om2` line must be the first non-`note` line of the composed input.** It sets the mode of
  the whole input. `om2 diag debug` as a one-line first unit, then a 3-line OM-1 library, then a
  unit with `requires gt x 0` compiles, prints `omc-check 1 kept line=6 rule=runtime kind=requires`
  and exits 4 as written; with a `note` line in front it prints `line=7`; the same header placed
  after the library is `omc: line 4: error 16`.
- **Four global `get` terms in one `or` chain exhaust the registers.** `or or or ne get hdr 0 1 …`
  over a global is error 12 (`examples/pitfall_or_global.om`, `omc: line 5: error 12`; also with
  `k`-relative indices). Three terms, the same four on a local `new` array (exit 9), or
  `a = or …` / `b = or …` / `if or a b` (exit 9) compile.
- **A trap names its code and function, never its line.** Each trap site records only its branch
  and code; `finish` emits one stub per code used in the function and patches every site of that
  code to it ([#L2939-L2952](https://github.com/aien-dev/omega-mv/blob/9920aab1413983c2867d02d75b2276341595adb8/seed/omc/omc.om#L2939-L2952),
  [#L9852-L9898](https://github.com/aien-dev/omega-mv/blob/9920aab1413983c2867d02d75b2276341595adb8/seed/omc/omc.om#L9852-L9898)).
  A function with `get ga i` (4 bytes) and `get gb i` (8 bytes) on two paths exits 103 with empty
  stderr for index 9 on either path (indices 3 and 7 exit 0). When the site matters, test the range
  yourself and give each site its own exit below 100 (`if ge i len ga` / `exit 21`): the same
  inputs then exit 21 and 22. Bounds are per array, so an index from one buffer's offset space used
  on another traps 3 only once the data grows past the smaller array.
- **The output has no symbols.** `file` reports `statically linked, no section header`,
  `readelf -S` `There are no sections in this file.`, `nm` `no symbols`; the function name `pick`
  occurs 0 times in the binary while a `text` literal `pickmark` occurs once. perf and gdb cannot
  name functions; profile by timing separate programs or entry points. A perf map from omc would be
  a compiler change.
- **Rechecked at this pin:** `le` as a local or function name is error 16 (`lte` compiles, exit 4);
  `line` and `out` are *not* reserved (`line = ulong 3` / `ret int line` exits 3); `getppid` returns
  the real parent (`sh -c 'echo $$ | ./ppid'` exit 0, a wrong pid exit 1); `\r` in a `text` is
  `omc: line 1: error 22`; `global g uchar 16777217` is error 23 and 16777216 compiles; a global
  argument is error 19 (copy into a local: exit 6). Eager `and`/`or` is section 3, the 16-register
  pool section 6.
- **Mutation runners:** write each mutant to a path that is not the build's own output `.om`;
  otherwise the runner overwrites one with the other and tests the wrong file.
