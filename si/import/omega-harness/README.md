<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# How `si/harness/` came from `omega-harness` (2026-11-18)

Source: `omega-harness` (`rad:z39gvwWsnkRZsAConQLjaKiNVLHfW`) main `041ba4d59f7471d0adcc082091dda6825b9c1402`, from a fresh clone of `https://interplane.io/projects/omega-harness/repo.git`.

Tool: `git filter-repo` (`a40bce548d2c`), a host tool used once for this import. It is not part of any build or gate. One pass, `filter-repo-command.txt`, with the selections and renames in `paths.txt`.
The rewritten branch (32 commits, 150 pure `.om` files) was merged with `git merge --allow-unrelated-histories`. Every file in that history is pure Omega source (`.om`) outside `evidence/`.

- `commit-map`: "old new" for every `omega-harness` commit reachable from `041ba4d59f74`; forty zeros for commits touching no kept `.om` path.
- `ref-map`: the rewritten branch.

Commit messages, authors and dates are kept (`--preserve-commit-hashes`). The upstream repository was not modified.

## v1.5 Sync
- Source: omega-harness codex/submit-v15-harness-srcl13 @ 1eac4b41f5b6cfd9cc2241b9b179217048d5a926 (SRCL-1.3 + dynamic live_pulse + receipt_lint.om + unified execution_guard.om)
