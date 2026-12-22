<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# How `train/kernel-template/` came from `omega-kernel-template` (2026-11-18)

Source: `omega-kernel-template` (`rad:z22odFP9kDcxcbzmc2vapZy72ztjT`) main `02050226cf240c9b6fbcd77c7fc4bf12319f1402`, from a fresh clone of `https://interplane.io/projects/omega-kernel-template/repo.git`.

Tool: `git filter-repo` (`a40bce548d2c`), a host tool used once for this import. It is not part of any build or gate. One pass, `filter-repo-command.txt`, with the selections and renames in `paths.txt`.
The rewritten branch (1 commits, 1 pure `.om` files) was merged with `git merge --allow-unrelated-histories`. Every file in that history is pure Omega source (`.om`) outside `evidence/`.

- `commit-map`: "old new" for every `omega-kernel-template` commit reachable from `02050226cf24`; forty zeros for commits touching no kept `.om` path.
- `ref-map`: the rewritten branch.

Commit messages, authors and dates are kept (`--preserve-commit-hashes`). The upstream repository was not modified.
