# Omega Studio local report review

The Mac adapter in `om/macos/report.om` is a separate entry to the AienOS host. Build
with `make -j2 build/studio.raw` in the sibling AienOS checkout. Set `STUDIO_ENTRY` to
the absolute path of this entry if the projects are elsewhere. The AienOS Makefile
assembles the actual host sources and verifies each part, then runs the same native
compiler, audio passes and signature verification as the Voice preview.

The companion accepts a single ASCII digit and end of input. Hop invokes it by absolute
path inside its app bundle. The input never contains a filename, objective, model text or
grant. The standard host fixes the folder and shows one review panel. The companion
exits after one operation and returns only a local status. No socket is required.

| Request | Meaning |
| --- | --- |
| 0 | Check readiness without opening a report or the model |
| 1 | Prepare and review the inbox report |
| 2 | Recall the first filename and review one append |

| Reply | Meaning |
| --- | --- |
| 0 | Readiness check completed |
| 1 | Committed and read back |
| 2 | Already recorded or reconciled |
| 3 | Cancelled |
| 4 | Paused |
| 5 | Required memory missing |
| 6 | Changed input, target or approval |

An unknown operation or trailing data exits 65 without a reply. Treat missing,
oversized and unexpected responses as failures. The development build uses ad-hoc code
signing for local execution. It gives no production identity, effect grant or signing
authority. The fixture approval flags live only in AienOS tests.
