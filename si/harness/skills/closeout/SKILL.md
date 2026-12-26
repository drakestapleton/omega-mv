---
name: closeout
description: Run a complete milestone closeout gate before finishing a task: verify tests/linters, check git status, land Interplane-first then GitHub, confirm BOARD.md RELEASE and 127.0.0.1:18091 serving health, and report an honest Effect % with zero victory laps. Use when wrapping up a milestone or when the user invokes /closeout.
---

Close and bolt down the current milestone completely before pivoting or ending the session.

## Closeout Checklist
1. **Working tree & diff check:** Run `git branch --show-current` and `git status --short` in every repo touched. Confirm no stray temporary files, un-committed edits, or accidental Python/C scaffolding exist.
2. **Real verification, mutation self-check & negative controls:** Deliberately introduce plausible bugs one at a time, verify tests catch each one (strengthening tests for any survivor), restore the correct implementation, and confirm the build, tests, `omega-inspector scan --strict` (for `.om`), Lean 4 `0 sorry / 0 native_decide` (if proofs touched), and `receipt-lint-cli.js` (if receipts/READMEs touched) all ran and passed after the final edit. If `seed/omc/omc.om` was modified, confirm `omc-gate-stamp` matches the exact file hash with `corpus=PASS`, `diff=PASS`, `enc=PASS`, and `suites=PASS` (fixpoint alone is insufficient).
3. **GPU & serving restoration (if GB10 was used):** Check `tail -n 5 ~/handoffs/BOARD.md` to confirm `RELEASE` is posted, and verify `curl -sS --max-time 3 http://127.0.0.1:18090/v1/models` / `:18091` serving is healthy.
4. **Auto-submit to Spark AEGIS 5 (no Mac-only finish):** Load `interplane-git-landing`. For enrolled first-party Interplane repos, automatically submit the verified head as a flat `codex/submit-<slug>` branch in the Spark workspace repository (never push `main` directly) and check the receiver `pending/` or `verified/` record once for that exact SHA. Only sync an authorized GitHub mirror after signed Interplane landing confirms the default branch and HTTP 200 page. If Spark is unreachable or admission is blocked, report the exact blocker first.
5. **Honest CEO closeout report:** Lead with **what this unlocks for Drake**, state any remaining gaps or blockers FIRST (zero victory lap on unfinished work), give exact `Effect: N% (k of n)`, list verified SHAs/commands, and label any unrun check `NOT_RUN`.
