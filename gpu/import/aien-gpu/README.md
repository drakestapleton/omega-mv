<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# How `gpu/driver/aien-gpu/` came from `aien-gpu` (2026-12-21)

Source: `aien-gpu` (`https://github.com/drakestapleton/aien-gpu`) main `e2dce03ad44c91ee0640bc562d1bb0fdccb830ec`, from a fresh clone.

Tool: `git filter-repo` (`a40bce548d2c`), a host tool used once for this import. It is not part of any build or gate. One pass, `filter-repo-command.txt`, with the selections and renames in `paths.txt`.
The rewritten branch (13 commits, 16 pure `.om` files: 15 GB20B decision units under `gpu/driver/aien-gpu/units/` plus `gpu/driver/aien-gpu/kcheck.om`) was merged with `git merge --allow-unrelated-histories`. Every file in that history is pure Omega source (`.om`) outside `evidence/`.

Conflicts on 4 files already consolidated from `aienux/gpu/` (`c470a27a1`) were resolved with `--ours` to retain `omega-mv` improvements:
- `mqput.om`, `rmchan.om`, `rmctl.om`: multi-unit helper prefixes (`txrd32`, `ch_*`, `ctl_*`) required for linking with `l554_rpc_peer` and combined tests.
- `kcheck.om`: input-bounds hardening (rejecting oversized >1 MiB input with exit 3) and explicit byte widening.

The other 12 `.om` units are byte-identical to upstream `e2dce03ad`.

- `commit-map`: "old new" for every `aien-gpu` commit reachable from `e2dce03ad`; forty zeros for commits touching no kept `.om` path.
- `ref-map`: the rewritten refs.

Commit messages, authors and dates are kept (`--preserve-commit-hashes`). The upstream repository was not modified.
The legacy C kernel module `kmod/aien_gpu.ko` remains strictly excluded and quarantined upstream per `RCCA-SPARK-DMA-UAF-20261126`.
