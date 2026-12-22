<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# How `protocol/aien-protocols/` came from `aien-protocols-mv` (2026-11-18)

Source: `aien-protocols-mv` (`rad:zzxgxYRc5tw6VwYXkQNLC2hqKkfb`) main `6d71e81b5c840ac477baa94550af5890f0b4e25b`, from a fresh clone of `https://interplane.io/projects/aien-protocols-mv/repo.git`.

Tool: `git filter-repo` (`a40bce548d2c`), a host tool used once for this import. It is not part of any build or gate. One pass, `filter-repo-command.txt`, with the selections and renames in `paths.txt`.
The rewritten branch (2 commits, 3 pure `.om` files) was merged with `git merge --allow-unrelated-histories`. Every file in that history is pure Omega source (`.om`) outside `evidence/`.

- `commit-map`: "old new" for every `aien-protocols-mv` commit reachable from `6d71e81b5c84`; forty zeros for commits touching no kept `.om` path.
- `ref-map`: the rewritten branch.

Commit messages, authors and dates are kept (`--preserve-commit-hashes`). The upstream repository was not modified.
