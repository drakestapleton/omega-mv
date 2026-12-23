# Review a Flow schedule in Omega Studio

Open the **Flow** tab to see the proposed worker assignments and the first eight counterexamples. A missing schedule means the graph cannot proceed. **Artisan** expands the first 32 rejected assignments. **Evidence** shows the request digest, proof root, journal commitment and declared limits. Evolution, Loom, Mind4D, Fleet and Code use the same frozen graph. The page has no dispatch control, scripts, network requests or telemetry.

## Reproduce the three examples

Use a sibling `omega-mv` checkout at `2ba6f8b01c13fa7cefa97e5577f5ca35839e8559`. Run these commands from this repository with the native seeded compiler for your host and Omega Inspector on PATH. The target inspects the combined reader before compiling it.

```sh
make -C ../omega-mv -f tests/flow/chamber/Makefile check OMC="$HOME/.local/bin/omc"
make -f om/studio_backend/chamber.mk check
```

Set `FLOW` for another checkout and `FLOW_OUT` for its built examples. Open `om/bin/flow-review/schedule-3.html` locally for the three-wave proposal. The other examples show exhausted search and fully checked infeasibility. The test compares all three documents with their frozen digests and requires no HTML for a crossed request or trailing data.

## Inspect another private result

Use a new, private output directory. Feed one complete OMTL01 request immediately followed by its outcome to `om/bin/flow-review/review` on standard input. Open the output only on a successful exit. The renderer independently reruns verification before emitting the first byte. It refuses missing external cancellation or watchdog evidence. It never accepts journal text as an authority. Keep the HTML private because it contains resource information and digests.

The offline target uses the Flow compiler profile. It leaves the released Studio backend, web root and Verdant compiler lock untouched. Production embedding, authenticated resource observations and owner activation remain separate gates.
