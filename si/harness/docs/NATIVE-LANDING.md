# Routine Interplane landing

Keep verified work in isolated `codex/*` or `droid/*` branches. Retain required human and project review. Do not open or push a routine PR, send a staging ref, copy refs to the owner store or run paid agent polling. AEGIS 5 performs read-only Tier 0 preflight on supported Spark inputs. It reads unmerged candidate branches in local workspace repositories, open Forge patches and projected candidate branches. A Mac-only branch or detached commit is invisible. Confirm the exact head in the corresponding patrol snapshot before claiming pickup. No preflight result authorizes publication.

## Spark submission

Submit finished work as codex/submit-* or droid/submit-* in the enrolled Spark workspace repository. AEGIS 5 checks the exact head locally. Keep drafts on other branches. Preserve all required verification and review. Confirm pickup in the receiver pending or verified record for that head. Mac-only commits are invisible. The omega-fleet codex/land-* and droid/land-* lane is restricted to eligible documentation.

A submission authorizes processing only. The existing local patrol invokes the installed receiver each minute. A preflight snapshot, an unverified branch, candidate-provided check output or a passing diff cannot authorize landing. The target is the signed project’s enrolled default branch. Keep branches in the Spark workspace repository or one of its linked worktrees. Use a flat submission name with no additional slash. Never launch a paid agent to wait.

The protected receiver records missing gates or review against the exact head. An authorized verifier can supply a native OMIN01 and signed OMRC01 bound to the reviewed gate and review digests, project, ref, base and tip. A configured local verifier can instead run its pinned checks against the reviewed tip in isolation. Preserve required human review and all holds. A missing verifier, unresolved review, changed base, absent grant or replay failure blocks publication. Do not make your own approval file. Only report a blocker again when inputs change.

## Fleet documentation

For omega-fleet only, submit finished plain Markdown directly in docs/ or LANDING.md as one local commit on Spark in codex/land-* or droid/land-*. Follow omega-droids. Keep drafts elsewhere and source edits in review. Only simple file stems containing letters, digits, hyphens or underscores qualify. Never submit secrets, policy changes, binary files, source, nested evidence, deletions or mode changes through this lane. The existing patrol submits the exact observed head to a separate, scoped native receiver. A missing or expired grant blocks admission. A public page or a snapshot alone proves no publication.

## Verification

These checks apply per project. A grant in another project gives no authority here. Preserve the enrolled branch name, including master, dev, develop or wip. Never create main to force a match.

1. Read the exact project ID and signed default branch from `ipl-v2 verify ROOT NAME`. Check the protected repository’s matching branch, the pinned Bazinga genesis and `zinga verify LEDGER`. Require an active engine grant covering that exact branch and a configured native receiver. Hold on disagreement, missing capsules, pending repair or missing enrollment. Keep an isolated candidate and immutable evidence. A staging push to a legacy remote can also trigger catalog sync.
2. Work from that base. When it moves, merge disjoint paths in a fresh checkout. For competing declarations run `zinga merge BASE OURS THEIRS` into a new file. Inspect exit 0 for retained edits and run the compiler or proof checker. Exit 10 is a semantic conflict. Preserve all inputs and diagnostics on any failure. Never publish the diagnostic output as source.
3. Run every required repository check and review on the resulting exact head. Have the enrolled verifier prepare the immutable gate manifest and issue the parent-bound OMIN01 and signed OMRC01. Rerun after any change. Hold if the proof adapter requires retired tools or the evidence cannot be measured.
4. Submit the verified candidate to the enrolled receiver. Require signed Bazinga admission, scoped engine LAND and SIG, both archived capsules and successful native replay before the Git projection advances. Never substitute an owner verdict, request a routine owner signature, create a grant or repair the store on this path.
5. Replay both stores. Compare the signed head with the projected default branch, the project page at HTTP 200 and the commit fetched from the public origin. Record the command, outputs, manifest digest and any unresolved mismatch. Mirror only where authorized.

An installed Zinga executable, a post-update sync script or a public clone alone proves no enrollment. An isolated receiver trial cannot qualify production. Keep the full history until a signed landing, offsite restoration and independent reproduction are demonstrated.

## How AEGIS 5 works (end-to-end reference)

AEGIS 5 is the local native admission patrol for enrolled Spark repositories. It replaces routine pull requests, staging-ref pushes, and direct pushes to `main`.

### AEGIS 5 CLI, bounce-back, and recovery boundary

- **Inspect health:** run `aegis verify && aegis status` (and `aegis triage` for observation counts by failure profile) on Spark.
- **Recovery boundary:** local recovery repairs verified installation faults and records local routing advice, while the receiver owns all retries, protected reviews, and approvals. Unchanged conflicts and review holds stay held. The gate contract wire header remains `AEGIS4/1`.
- **Submitter bounce-back trailer:** include `Agent-Conversation: <uuid>` (or `Submitter-Agent: droid:<name>` for droids) in the candidate commit trailer so rejection findings route back to the submitting session without polling.

### 1. Branch submission and visibility

- Submit finished, verified work on a flat `codex/submit-*` or `droid/submit-*` branch (no extra slash) in the enrolled Spark workspace repository or one of its linked worktrees.
- Keep drafts on other branch names. Mac-only commits and detached HEADs are invisible to patrol.
- For `omega-fleet` only, `codex/land-*` and `droid/land-*` admit single-parent plain Markdown edits directly under `docs/` or `LANDING.md` using simple file stems (no code, secrets, binary files, nested evidence, deletions, or mode changes).

### 2. Route layout

Each enrolled repository has a private route directory holding:

- `source.git`: bare patrol snapshot observed from the enrolled Spark workspace each minute.
- `inbox/<tip>/gates` and `inbox/<tip>/review`: exact-head gate output and review summary staged atomically for `<tip>`.
- `pending/`: candidates awaiting acceptance or projection.
- `acceptance`: signed `interplane-acceptance 1` verdict naming project ID digest, ref, base SHA, tip SHA, `gates` SHA-256, `review` SHA-256, and verdict (`PASS MERGE` or hold).
- `verified/<tip>/`: archived evidence, `intent.omin`, `proof.omrc`, `SHA256SUMS.txt`, and `status`.
- `blocked/`: held candidates (unchanged failures stay held without requeuing).
- `runs/<tip>/<base>/`: private autogate checkout logs, patch, and `OMRV01` static review output.

### 3. Isolated autogate and required capsules

Where autogate is enabled, it verifies signed project identity, Bazinga ledger, ancestry, diff, `git fsck`, protected paths, `OMRV01` static review, and strict `omega-inspector` scans inside a restricted mount namespace with zero network, zero GPU access, and bounded host resources.

Admission requires parent-bound `OMIN01` and signed `OMRC01` bound to the exact project ID, enrolled default branch, base SHA, and tip SHA. Direct pushes to `main`, owner-key forwarding, invented verdicts, and fallback store repairs are refused.

### 4. Exact admission and projection state machine

1. `pending`: patrol discovers `<tip>` in `source.git` and checks exact-head `inbox/<tip>/{gates,review}`.
2. `PASS MERGE`: receiver writes `interplane-acceptance 1` bound to `<base>` -> `<tip>`.
3. `ATTESTED` (`NATIVE`): scoped engine key runs `attest <proj_sha> <base> <tip> <gates_sha> <review_sha> "PASS MERGE"`, writing signed `interplane-land 2` to the owner store.
4. `TRANSFERRED`: `network` projects the signed commit to bare and public Git refs. If a push or edge sync was interrupted at `NATIVE`, rerunning `network` resumes projection cleanly without re-signing.
5. `PUBLISHED`: `network catalog` records final publication and updates route status.

### 5. Read-back verification and downstream mirrors

After `status` reads `PUBLISHED`, confirm:

1. `ipl-v2 verify <store-root> <repo>` reports the exact signed head and project ID.
2. Store, bare, public Git, and fetched `origin` default branch all equal `<tip>`.
3. The public forge page returns HTTP 200.
4. Only then run the authorized downstream mirror sync and verify mirror refs match `<tip>`.

### 6. Canonical license

First-party projects use the [MIT license](../../../LICENSE). Run `sh si/harness/scripts/check-license.sh .` in Omega and `omega-law-gate check-license .` with the matching build. Check the complete license bytes against the [pinned digest](CANONICAL_LICENSE.sha256) and include a single `License identifier: MIT` project line in `NOTICE`. Keep component notices, earlier revisions and [excluded projects](../LICENSE_EXCLUSIONS.tsv) intact.
