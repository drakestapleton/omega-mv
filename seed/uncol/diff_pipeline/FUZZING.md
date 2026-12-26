# UNCOL Differential Pipeline and Fuzzing Guide

All differential test generators and fuzz targets under `seed/uncol/diff_pipeline/` are written in Pure Seeded OM-2 and compiled by `omc`. The POSIX `sh` runner invokes `omc`, host reference compilers (`gcc`, `python3`, `node`, `go`, `rustc`, `lean`), emulators (`qemu-x86_64`, `qemu-aarch64`, `qemu-riscv64`), `spirv-tools`, and Evidentia (`evidentia_store`, `evidentia_kernel_v2`).

## 1. Local and Spark execution

Run the deterministic suite covering issues `#2` through `#19` plus `#24`:

```sh
OMC=/path/to/omc timeout 120 sh seed/uncol/diff_pipeline/run_diff_pipeline.sh \
  --suite all --report /tmp/diff-report --strict
```

To narrow a run, pass a comma-separated target list such as `--targets rv64,a64linux`.
For the `issue` and `all` suites, the raw IR and diagnostic parity checks
(#203 and #210) report the selected execution targets in canonical order.
The label `all4` means all four targets ran. A filter such as `--targets sem-id`
omits those two rows. Independent CLI checks still run. An unknown or empty
target name exits with status 2.

When checking this behavior, compare the two parity rows at full scope and
with `--targets rv64,a64linux`. Both selected targets must agree on raw IR
handling and report the unknown symbol on line 2. A crash or timeout fails
the check. Other failures remain visible in strict mode.

Enable the deterministic PRNG differential and malformed-input crash fuzzer (`diff_fuzz.om`):

```sh
OMC=/path/to/omc timeout 120 sh seed/uncol/diff_pipeline/run_diff_pipeline.sh \
  --suite all --fuzz-seed 20261226 --fuzz-count 40 --report /tmp/diff-fuzz-report --strict
```

Use `--fuzz-only` with a count from 1 to 2000 or a seed. A seed alone requests
24 cases. Strict fuzz runs require one distinct manifest ID per requested
case and a passing result for every case. A missing tool leaves a skip in
the scorecard and fails strict fuzz coverage.

To check the runner on a fully provisioned Spark, set `OMC` to the current
compiler build with RV64 floating-point support. The third run also compiles
a JavaScript case that needs this support. From the repository root, check
that the first run exits 2 before generation and the second reports four
passes and exits 0. The third run must pass all 24 cases. In its
`fuzz_results.tsv`, check that the reference and WebAssembly both return
22 for the recursive Nat function in `fz_d_11`.

```sh
timeout 30 sh seed/uncol/diff_pipeline/run_diff_pipeline.sh --fuzz-only --strict
timeout 30 sh seed/uncol/diff_pipeline/run_diff_pipeline.sh --fuzz-only --fuzz-count 4 --fuzz-seed 20261226 --strict
timeout 60 sh seed/uncol/diff_pipeline/run_diff_pipeline.sh --omc "$OMC" \
  --fuzz-only --fuzz-count 24 --fuzz-seed 26122691 --strict --report /tmp/diff-recursion
```

Generated reference programs must return their result silently. A nonzero
exit with runtime diagnostics counts as `REF_RUNTIME_ERR`. This prevents an
uncaught exception from matching a compiled program that returns 1.

Artifacts emitted to `--report`:
- `results.tsv`: per-case differential scorecard (`issue_id`, `case_id`, `lang`, `target`, `expected`, `actual`, `status`)
- `fuzz_results.tsv`: per-case fuzzing scorecard (`fuzz_id`, `lang`, `kind`, `mode`, `target`, `expected`, `actual`, `status`)
- `summary.tsv` and `summary.txt`: per-issue summary table and totals
- `results.sarif`: SARIF 2.1.0 report for GitHub Code Scanning uploads

## 2. Cloud CI wiring

- **GitLab CI (`.gitlab-ci.yml`):**
  - `uncol-diff-pipeline`: runs `--suite all --strict` on MRs, `main`, `feat/*`, `ci/submit-*`, and release tags.
  - `uncol-diff-fuzz`: runs BOTH `--suite all --strict` and seeded `diff_fuzz.om` on pushes, MRs, and scheduled nightly pipelines (nightly seed derives from UTC date; push seed defaults to `20261226`).
- **GitHub Actions (`seed/uncol/diff_pipeline/uncol-differential-gate.yml`):**
  - Portable workflow for `drakestapleton/omega-compiler` installing `gcc`, `python3`, `node`, `go`, `rustc`, `lean` (via `elan`), `qemu-user`, and `spirv-tools`.
  - Runs on `push`, `pull_request`, and nightly `schedule`, uploads `results.tsv` / `fuzz_results.tsv` / `summary.tsv` / `summary.txt`, and uploads `results.sarif` via `github/codeql-action/upload-sarif@v3`.
- **Compiler gate (`seed/omc/verify-compiler.sh`):**
  - Stage `[15/15]` runs when `DIFF_PIPELINE_GATE=1` (suite selected via `DIFF_PIPELINE_SUITE=quick|issue|matrix|all`) and records `diff_pipeline=` in `omc-gate-stamp`.

## 3. ClusterFuzzLite / OSS-Fuzz companion target (`cflite_uncol_target.om`)

The existing `om/tls` `.clusterfuzzlite/build.sh` remains untouched. To fuzz `uncol_front.om` alongside `om/tls` in a separate ClusterFuzzLite step:

```sh
(printf 'om2\n'; cat seed/uncol/uncol_front.om seed/uncol/diff_pipeline/cflite_uncol_target.om) \
  | seed/out/omc --target x86linux --out "$OUT/cflite_uncol.om.bin"
chmod 755 "$OUT/cflite_uncol.om.bin"
```

Wire `$OUT/cflite_uncol.om.bin` into the same `omexec_fuzzer.c` libFuzzer driver pattern used in `.clusterfuzzlite/build.sh`. Packet layout on stdin:
- byte `0`: mode selector (`0=c`, `1=python`, `2=rust`, `3=go`, `4=zig`, `5=js`, `6=cuda`, `7=lean`)
- byte `1`: flags (`0=default`, `1=cuda-wgsl`, `2=cuda-spirv`, `3=lean-evp`)
- bytes `2..N`: arbitrary source payload (up to `65536` bytes)

Seed corpus creation: pack minimal `mode+flags` prefixed examples from `examples/uncol/{mix,gcd}.*`, `vecadd.cu`, and `ident.lean` into `$OUT/cflite_uncol_seed_corpus.zip`. The target returns `0` on clean lower or clean `UF_RC_REFUSE` (`61`), returns `2` only on framing/I/O error, and returns `1` on unexpected internal failure.
