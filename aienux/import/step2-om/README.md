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
For the full Linux SI2 source, concatenate `si2_runtime.om`, the three
dependencies above in order, `omrc01_verify.om` and `omrc01_wx_gate.om`.
The pinned compiler rejects the first `wxseal` with error 3. The separate
`si2_receipt` test never executes the guarded payload. Keep that distinction
when reporting results.

M16 retains AGPL-3.0-only and stays a separate compile-only program.
No hardware action is part of the import.
