<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# How `train/openaccel-lab/` came from `openaccel-lab` (2026-11-18)

Source: `openaccel-lab` (`rad:zv2LrXa7mmHpfSKbS6ZAYMNrm9QS`) main `6623508d7280d241ddce7538f3d5927285aa75ce`, from a fresh clone of `https://interplane.io/projects/openaccel-lab/repo.git`.

Tool: `git filter-repo` (`a40bce548d2c`), a host tool used once for this import. It is not part of any build or gate. One pass, `filter-repo-command.txt`, with the selections and renames in `paths.txt`.
The rewritten branch (1 commits, 32 pure `.om` files) was merged with `git merge --allow-unrelated-histories`. Every file in that history is pure Omega source (`.om`) outside `evidence/`.

- `commit-map`: "old new" for every `openaccel-lab` commit reachable from `6623508d7280`; forty zeros for commits touching no kept `.om` path.
- `ref-map`: the rewritten branch.

Commit messages, authors and dates are kept (`--preserve-commit-hashes`). The upstream repository was not modified.
