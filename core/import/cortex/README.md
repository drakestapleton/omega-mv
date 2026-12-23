<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# How `core/cortex/` came from `cortex` (2026-11-18)

Source: `cortex` (`rad:zDrGjCcXxPwjWNYQj52Y9RYzBq1t`) main `2f5f763d79b2502cb97b9241014c7d3d46f9b16c`, from a fresh clone of `https://interplane.io/projects/cortex/repo.git`.

Tool: `git filter-repo` (`a40bce548d2c`), a host tool used once for this import. It is not part of any build or gate. One pass, `filter-repo-command.txt`, with the selections and renames in `paths.txt`.
The rewritten branch (10 commits, 45 pure `.om` files) was merged with `git merge --allow-unrelated-histories`. Every file in that history is pure Omega source (`.om`) outside `evidence/`.

- `commit-map`: "old new" for every `cortex` commit reachable from `2f5f763d79b2`; forty zeros for commits touching no kept `.om` path.
- `ref-map`: the rewritten branch.

Commit messages, authors and dates are kept (`--preserve-commit-hashes`). The upstream repository was not modified.

## v1.5 Delta Sync (`cc1881e7d0062e7b7aac246e25aab5f2876c23af`)

- Synced `cortex/om/` (`547` `.om` files including `artisan_sync_main.om`, `brain_atlas_main.om`, `brain_io.om`, `brain_sha.om`, `digest_main.om`, and `lattice/`).
- License updated to `LicenseRef-SRCL-1.3`.
- `enc.om` + `api2.om`: dynamic 384-d / 768-d embedding dimension handshake (`qemd`) matching live `:18081` `native-om2-bert` (`bge-small-en-v1.5`) with loud stderr mismatch alarms.
- `realizer/src/rz_cortex.om`: reject empty, self-referential, and cyclic `CX_OP_SUPERSEDE` edges loudly (`cx_counts[18]`).
