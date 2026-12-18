# M1 Compiler + ATEMPORAL_LOOP (OMTL01) Chamber Landing Receipt

Date: 2026-12-18
Hosts: Apple Silicon macOS (host) and DGX Spark AArch64 Linux (`spark`)
Scope: Host CPU only (`shadow=1 dispatch=0`, no GPU opened)

## Commits Verified (Rebased onto `868f9b1ef`)
- `3b29338b8`: `omc(M1): fix rg_dbl leak & swp_try shrink-wrap; add O-1..O-4, O-6 opts and regression gates`
- `b9f147480`: `flow(chamber): port ATEMPORAL_LOOP (OMTL01) fixed-point chamber onto M1`
- `4a2f8f69b`: `flow(chamber)+omc: fix 5 audit bugs, tighten gate_diff, and repair CHAMBER.md refs`

## Commands & Observed Results
1. **DGX Spark AArch64 Linux `qualify` (`check`, `native`, `pure`, `linked`):**
   - `make -f tests/flow/chamber/Makefile OMC=$PWD/seed/out/omc EV=$HOME/.local/bin NG=$HOME/workspace/p2126/bin/ng NGCHECK=$HOME/workspace/p2126/bin/ngcheck ROUTE=... TRACE=... qualify`
   - `check`: PASS (`scalar`, `demo`, `lineage`, `resources`, `negative`, `oracle` 674 graphs / 80,457 grid points, `limits` 2^60 domain / 4,096 exclusions / 479,248B journal, `bind`, `supervision`, `CHAMBER_CONTROL_STREAM_PASS`, `fixtures.sha256` 12/12 OK, `OMEGA_FLOW_M0_GATE PASS` + `trusted_boundary.tsv` OK).
   - `native`: PASS (`8/8` OMEV02 proofs byte-exact with `axiom_mask=0`, `kernel_sha256=a660e71cdff2f96a90afdcac826ab643e9eb45d270e970b9facb5808020f60dc`, `chamber` root `0c588fbfd905f4f915ea566158eb2e755c94a006639bad1f7525cdd3ac73a9c6`; `8/8` `-broken.evp` rejected `rc=76`; wrong-root rejected `rc=74`).
   - `pure`: PASS (`ngcheck` `ACCEPT aea7da6062a963712d2664485f10563e5af45d2e8ac498ae28e3e26f88c71479 fns=151 blocks=1980 ops=8810`; global-write mutant rejected `ngcheck: EFFECT at 875`, `rc=22`).
   - `linked`: PASS (`FLOW_SPLITTER_PASS`, `OMEGA-TRACE SELF-TEST PASS (8/8)`, `FLOW_TRACE_PASS`).
2. **DGX Spark AArch64 Linux & Apple Silicon macOS `gate_diff.om`:**
   - `32/32` generated differential cases PASS on both macOS ARM64 (`seed/out/omc-macos`) and Spark AArch64 Linux (`seed/out/omc`), including `diff_swp_hasfp` (`ret` verified before `sub sp`) and O-6 signed overflow traps (`rc=101`).
3. **x86-64 `O-2` `xdivc` boundary check on Spark `qemu-x86_64`:**
   - 10 boundary divisors (`3` to `2^63-1`) x 19 dividends (`0` to `2^64-1`): PASS (`rc=0`).
4. **Compiler Checksums & Static Inspector:**
   - `shasum -a 256 -c seed/out/omc.sha256 seed/out/omc-macos.sha256 seed/out/omc-x86_64.sha256`: 3/3 OK.
   - `omega-inspector scan --strict`: all assembled chamber units `CLEAN` (`rc=0`), misplaced declaration mutant rejected (`rc=5`, `decl_after_fn=1`).
