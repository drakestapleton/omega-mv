<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# How `protocol/synapse/board/` came from `synapse-board` (2026-11-18)

Source: `synapse-board` (`rad:z4GbvxiCiGHVJdjHjodUSBkjSYKxw`) main `7564cafa9ec1fbde1ed7af4e8eb5bac1a3270f6e`, from a fresh clone of `https://interplane.io/projects/synapse-board/repo.git`.

Tool: `git filter-repo` (`a40bce548d2c`), a host tool used once for this import. It is not part of any build or gate. One pass, `filter-repo-command.txt`, with the selections and renames in `paths.txt`.
The rewritten branch (5 commits, 7 pure `.om` files) was merged with `git merge --allow-unrelated-histories`. Every file in that history is pure Omega source (`.om`) outside `evidence/`.

- `commit-map`: "old new" for every `synapse-board` commit reachable from `7564cafa9ec1`; forty zeros for commits touching no kept `.om` path.
- `ref-map`: the rewritten branch.

Commit messages, authors and dates are kept (`--preserve-commit-hashes`). The upstream repository was not modified.
