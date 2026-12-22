<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Second Aienux source import

The two source tips in [ref-map](ref-map) are Aienux main and
`github/research/gsp-replacement-L554` (local ref `l554`). In a disposable
bare clone with those two branches, run the following from omega-mv.

```sh
git -C "$CLONE" filter-repo --paths-from-file "$PWD/aienux/import/step2-om/paths.txt"
```

Fetch the filtered tips locally and merge each with
`git merge --no-ff --allow-unrelated-histories --no-commit <new-tip>`.
The second parents preserve the original source bytes and filtered history.
The maps describe this import only. Step 1 and upstream evidence stay intact.

Main added 26 first-party Omega sources since 1f12818d outside vendor and
evidence. The GPU, Helix and SI2 directories contribute 23 files. Three
`native/si2/crypto/` files already had identical Git blobs here.

* `sha256.om` uses `seed/ng/sha256.om`.
* `sha512.om` uses `protocol/omnet/om/sha512/sha512.om`.
* `ed25519.om` uses `protocol/omnet/om/ed25519/ed25519.om`.

Local edits bound Helix loops, handle read failures and oversized kcheck
input, and separate receipt checks from executable-memory operations.
At import time the pinned compiler rejected `wxseal` with error 3.
The separate `si2_receipt` test still verifies only the historical receipt.
The [current SI2 build](../../si2/README.md) uses omgc for the runtime
and a second signed record for executable-page authorization.

M16 is licensed under LicenseRef-SRCL-1.3 and stays a separate compile-only program.
No hardware action is part of the import.
