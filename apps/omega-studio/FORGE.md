# Forge in Omega Studio

Open **Forge** in Studio to prepare a contribution. Pick **Pollination** to try
one droid's skill on another strand. Both views run in the local Studio server.

## Open the workspace

On an Apple silicon Mac, open **Omega Studio Forge.app** and choose **Open Forge**
or **Pollination**. Leave the launcher open while you work. Quit closes the
server that this copy started. If the port is busy, close your earlier copy
or use its existing window. The local build has an ad hoc signature.

For a source build, set `OMC` to the compiler matching [the lock](om/omc.lock).
On macOS you can also set `NG_BIN` to an already verified Omega NG build.
Run the following from the checkout root.

```sh
sh scripts/gate-all.sh
./om/bin/omega-verdant-serve
```

Visit [Forge on this workstation](http://127.0.0.1:18770/studio/forge/).
The full engine listener built by `sh om/studio_backend/build-studio-backend.sh`
exposes the same view on port 3080 by default. Both listeners support
`OMEGA_PORT` and the headless check `OMEGA_SERVE_TEST=1`.

To assemble the Finder app on Apple silicon, run
`sh om/macos/build-forge-app.sh`. It writes `om/bin/Omega Studio Forge.app`.
You can pass a different, unused destination as the first argument.

If the engine editor is unavailable, the full listener still opens a local
Studio page with links to Forge and Pollination. Other missing files remain
unavailable. For the standalone editor start `omega-verdant-serve`. If a
port is in use, set `OMEGA_PORT` to a free port when starting the listener.

## Send a patch from your workstation

1. Install Git and the Interplane CLI. Check `interplane --version`.
2. Choose a project. Use the clone and branch commands in the **Patch** view.
   If you already have a checkout, check its remote and use a clean branch there.
3. Edit, test and commit your work. Run the displayed inspection commands
   and check that the commits and file changes are the ones you want to send.
4. Run the final `interplane patch` command in that checkout with your own
   contributor identity. Signing and submission happen in the CLI. Keep keys
   and credentials out of browser fields.

Open Intelligence has its own local service. Its link opens that service
separately if you have started it. Studio does not pass it credentials.

## How a hive pollinates a strand

Droids are modeled on bees and organized into hives. Each droid carries a
specialty. A strand is the pack that holds that skill. Pollination tests how
much the receiving strand benefits from a particular contribution.

| Hive | Droids | Shared base identifier |
| --- | --- | --- |
| OM-2 | Arithmetic, Fold, Rewrite, Repair | `0e513f7522e2689a` |
| Helix | Code, Agentic | `570bc02768a56fbe` |

Start with **OM-2 → Rewrite → Repair**. Studio selects two distinct, compatible
packs from a pinned catalog. Download the files into an empty directory, check
the displayed SHA-256 values and use the matching `BASE.ck` and `merges.bin`.
Use a Helix `ollm` build with `spclip` support. A different checkpoint can
have the same shape and still be incompatible. Only `OLLMSP01` packs from
one base work in this recipe.

The OM-2 hive uses a vocabulary of 4,096. Save a new test sample as
`holdout.txt` and follow the generated commands. You can reproduce the
worked example with a byte-for-byte copy of [the Studio launcher](om/macos/forge_app.om)
as the input text. Run each command only after the previous one succeeds.

```sh
ollm spclip create candidate.spclip BASE.ck --strand S4_repair.sp --strand S3_rewrite.sp --weights 700,300 --mode 0
ollm spclip verify candidate.spclip
ollm bpeenc merges.bin 4096 holdout.txt holdout.tok
ollm spclip eval candidate.spclip holdout.tok 4 merges.bin --weights 1000,0
ollm spclip eval candidate.spclip holdout.tok 4 merges.bin
```

For the Helix hive, provide `holdout.tok` from the selected base's tokenizer
and vocabulary. The evaluator reads little-endian 16-bit token IDs for these
BPE models. Keep the merge table identical between runs.

The candidate gives Repair 70% and Rewrite 30%. Compare Repair alone with
that mix on the same four windows. Enter the third field from each
`SPCLIP_EVAL` line as a whole number of micro-nats. Confirm that you used
the same recipe and evaluation data.

The [recorded example](POLLINATION.md) includes both runs, the input hashes
and the failure cases. Studio displays it only for Rewrite into Repair.

Lower loss means the mix did better on that test. An equal or higher result is
also useful. A comparison can stay pending if evidence is missing. Studio
neither rewrites the source packs nor promotes a candidate. The comparison
uses your reported numbers and makes no claim about other tasks.

## Local interface

Both servers build [one shared Omega module](om/forge/workspace.om) into their
executables. Edit the shared module and rebuild both listeners so the checked-in
assembled sources stay in sync. The HTML and JSON endpoints accept GET and
HEAD. Commands are shown for inspection and local execution.

```text
/studio/forge/
/studio/forge/?view=pollination&hive=om2&droid=rewrite&target=repair
/api/omega/forge?project=omega-verdant
/api/omega/forge?view=pollination&hive=om2&droid=rewrite&target=repair&baseline=200&candidate=198&same=yes
```

The last query uses example values. A comparison requires an explicit view,
hive, droid, receiving strand, both scores and confirmation that the inputs
match. The patch project is optional. Scores are unsigned integers
of up to 12 digits. These values appear in local URLs and may remain in
browser history. Use aggregate scores only. Invalid identifiers, duplicate
fields, incompatible pairs and write attempts are refused.
