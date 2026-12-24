<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# RM11 `OM-1.0` Conformance Suite (`seed/conformance/`)

Pure seeded OM-2 conformance suite verifying the **`OM-1.0` 1.x compatibility promise** required by [`docs/ROADMAP-1.0.md`](../../docs/ROADMAP-1.0.md) §RM11 (*"a conformance suite that every 1.x compiler must pass"*).

Standalone Pure Omega, Python, Node, or shell runs on the verification path. The runner compiles cleanly with the pinned seeded compiler (`seed/out/omc`) and computes all FIPS 180-4 SHA-256 digests in pure Omega via [`seed/ng/sha256.om`](../ng/sha256.om).

## 1. Compatibility Contract Checked

| Pillar | Guarantee | Checks | What is verified |
|---|---|---:|---|
| **0. Pin Verification** | Fail-closed compiler identity | 1 | Reads `<REPO_ROOT>/seed/out/omc.sha256`, validates strict 64-char lowercase hex + delimiter, computes SHA-256 of `<OMC_BIN>`, refuses immediately on missing/corrupted/mismatched pin. |
| **1. C2 Golden Byte-Identity** | Machine-code byte identity where promised | 9 | 4 frozen OM-1 `manifest-c2.txt` slices from `seed/qualification/om2/c2/corpus.pack` (`c2-00001` `b3unit.om`, `c2-00002` `blake3.om`, `c2-00004` `args.om`, `c2-00012`), 3 frozen OM-2 ABI v2 units (`s4/x-two.om` `export fn`, `s4/o-out.om`, `s4/v-fm-entry.om`), and 2 RM2 erasure byte-identity pairs (`contracts/release.om == erased.om`, `contracts/proved.om == plain.om`). |
| **1b. 2x Determinism** | Bit-identical compilation | 5 | Compiles OM-1, OM-2 (`s4/v-ok.om`), RM2 (`contracts/ok.om`), RM4 (`pools/g8b.om`), and RM5 (`seed/text/text.om` + driver) twice independently and verifies identical SHA-256 and byte-for-byte equality. |
| **2. C1 Golden Corpus** | Behavioral stability (verdict, exit, stdout) | 14 | **OM-1** (1: `struct`, `global`, `new`, `for`, `text`, OM-1 non-reserved identifiers `rotr`/`fresh`/`at`), **OM-2** (5: `s4/v-ok.om`, `s4/p-ok.om`, `s2/u1.om` vs rolled twin `s2/u1r.om`, inline `view`/`edit`/`part`/`inline`/`unroll`/`0x`/`rotr`), **RM2 contracts** (4: `ok.om` pass, `requires.om` exit 109, `ensures.om` exit 110, `forvalfinal.om` exit 110), **RM4 runtime pools** (3: growth/preservation/no-shrink, `g2a.om` bounds trap 103, `g8b.om` 2^63 overflow `-22` & host refusal `-12`), **RM5 text primitives** (1: live `<REPO_ROOT>/seed/text/text.om` testing `tx_eq`, `tx_cmp`, `tx_find`, `tx_field`, `tx_pdec`/`tx_pdeci`/`tx_phex`, `tx_fdec`/`tx_fdeci`/`tx_fhex`, `tx_u8ok`/`tx_u8dec`/`tx_u8enc`, plus overlong, surrogate, and above-`U+10FFFF` rejections). |
| **3a. C1 Trap & Order Stability** | Exact trap exit codes `100 + N` & evaluation order | 7 | `101` signed overflow, `102` div0, `103` bounds, `107` rotate shift out of range, `109` contract `requires`, `110` contract `ensures`, and `102` trap evaluation order (`part a (div 1 0) 99` evaluates `o` before bounds check). |
| **3b. C1 Error Refusal Stability** | Exact `omc: line N: error E` & 0-byte stdout | 10 | Minimal invalid inputs verified for exact exit code, empty stdout, and exact `omc: line N: error E\n` stderr across error codes `3, 4, 5, 6, 7, 8, 9, 15, 20, 30`. |
| **4. Fail-Closed Negative Controls** | Real verifier refusal proof | 6 | **NC-A** (1-byte flip in compiled golden ELF -> C2 refuses), **NC-B1** (mutated exit code -> C1 refuses), **NC-B2** (mutated stdout -> C1 refuses), **NC-C1/C2/C3** (missing, non-hex corrupted, and 1-nibble mismatched compiler pin -> pin verifier refuses). |

Total verified assertions per clean run: **52 checks**.

## 2. Build & Run (AArch64 Linux Host)

Build twice with the pinned seeded compiler (`seed/out/omc`, pinned in `seed/out/omc.sha256`) and verify 2x bit-identical output:

Run these commands from the repository root in a shell with `set -e`.

```sh
work=$(mktemp -d)
sha256sum -c seed/out/omc.sha256
{ printf 'om2\n'; cat seed/ng/sha256.om seed/conformance/gate_om_1_0_conformance.om; } > "$work/check.om"
seed/out/omc < "$work/check.om" > "$work/gate_1"
seed/out/omc < "$work/check.om" > "$work/gate_2"
cmp "$work/gate_1" "$work/gate_2"
chmod +x "$work/gate_1"
"$work/gate_1" "$PWD/seed/out/omc" "$PWD" "$work/run"
```

### Selecting an exact compiler profile

The default `m1-c2` profile uses three byte expectations measured with the
unmodified compiler in `6984253cb`. They cover the optimized `x-two` entry,
the sized output in `o-out` and the matching release and erased contract
artifacts. A wrong digest fails immediately. The other byte checks and the
runtime, refusal, ordering and fault checks apply to both profiles.

To replay the original expectations, set `old` to a separate checkout of
`967c7d0e355337c6e5aeb3af50bda190115a0ab0` and run
`"$work/gate_1" "$old/seed/out/omc" "$old" "$work/previous" pre-m1-c2`.
Running either compiler with the other profile should fail at step 24.

### Full C2 manifest

The [Omega 1.0.0 manifest](../qualification/om2/manifest-c2-1.0.0.txt) contains all 5,876 compiler checks for AArch64 Linux. The 52 checks above include a sample. Run the full list directly from the repository root.

```sh
set -eu
q=seed/qualification/om2
work=$(mktemp -d)
manifest="$q/manifest-c2-1.0.0.txt"
sha256sum -c seed/out/omc.sha256
printf '%s  %s\n' 732d46879537e935929e9fca738bb275cea86a5fd6913d9de5b511cfe409d294 "$manifest" | sha256sum -c -
seed/out/omc < "$q/gate.om" > "$work/replay"
chmod +x "$work/replay"
"$work/replay" "$PWD/seed/out/omc" "$(cut -d' ' -f1 seed/out/omc.sha256)" "$manifest" "$work/cases"
```

A clean run ends with `OM2GATE PASS cases=5876 pass=5876 fail=0 invalid=0 not_run=0`. To check the historical baseline, run the last command with `"$q/manifest-c2.txt"` and a fresh output directory. That file still has its original bytes.

### Reproduce the 1.0.0 manifest

The compiler in `967c7d0e3` and the candidate both pass the complete 1.0.0 list. It retains every case ID, operation and input from the [original manifest](../qualification/om2/manifest-c2.txt). Six named amendments change the expected output for 74 distinct cases. The [unified amendment](../qualification/om2/manifest-c2-unified.txt) records results from `967c7d0e3` and requires [compatibility review](../../docs/OM-1.0-PROFILE.md) before release.

The profile builder checks the ordered input digest and the identity of every amended case. It never reads the candidate's answers. Continue in the same shell to rebuild the file and check every byte.

```sh
{ printf 'om2\n'; cat seed/ng/sha256.om "$q/c2_profile.om"; } > "$work/profile.om"
seed/out/omc < "$work/profile.om" > "$work/profile"
chmod +x "$work/profile"
cat "$q/manifest-c2.txt" "$q/manifest-c2-capacity.txt" "$q/manifest-c2-batch2.txt" \
    "$q/manifest-c2-fpvreg.txt" "$q/manifest-c2-closerange.txt" \
    "$q/manifest-c2-longnames.txt" "$q/manifest-c2-unified.txt" > "$work/input"
"$work/profile" < "$work/input" > "$work/rebuilt"
cmp "$manifest" "$work/rebuilt"
```

### Loop checks and compiler startup

Run `sh seed/omc/verify-compiler.sh` on AArch64 Linux to include the
contract suite. Invariants run before testing for exit, including zero
iterations, the final failed comparison and a return through `continue`.
Only the body may assume an index below the loop limit.

The first `omc-host` row of [the unified manifest](../omc/uni/omc-uni.units)
selects `om2 stack256 oom` for the host compiler. This reserves 256 MiB
of virtual stack for recursive parsing. Linux can report error 14 and
leave stdout empty if the reservation fails. Normal programs and
`omc-core` consumers keep the standard stack. A bare function cannot
request the host startup path.

### External Fail-Closed Negative Control Modes

In addition to the 6 in-suite negative controls executed on every normal run, the runner supports optional 4th-argument fault-injection modes that inject each failure directly into the live forward verification path (each MUST exit non-zero and print `OM10-CONFORMANCE FAIL step=<N>`):

```sh
# (a) 1-byte flip in golden compiled binary -> C2 refusal (step=20)
gate_1 <OMC_BIN> <REPO_ROOT> <SCRATCH_DIR>/nc_c2 neg-c2

# (b1) Mutated exit code in OM-1 golden -> C1 refusal (step=40)
gate_1 <OMC_BIN> <REPO_ROOT> <SCRATCH_DIR>/nc_exit neg-c1-exit

# (b2) Mutated stdout in OM-1 golden -> C1 refusal (step=40)
gate_1 <OMC_BIN> <REPO_ROOT> <SCRATCH_DIR>/nc_out neg-c1-stdout

# (c) Corrupted compiler pin -> Pin refusal (step=12)
gate_1 <OMC_BIN> <REPO_ROOT> <SCRATCH_DIR>/nc_pin neg-pin
```

You can also test missing/corrupted/mismatched `seed/out/omc.sha256` directly in standard 3-argument mode by pointing `<REPO_ROOT>` at a staging directory with a missing, corrupted, or altered pin file (steps `11`, `12`, `13` respectively).

## 3. Evidence Scope

Execution on DGX Spark Linux AArch64 (`HOST_VERIFIED`) qualifies the AArch64 Linux static-ELF host profile of `OM-1.0`. It does not claim physical bare-metal UEFI or GPU hardware qualification (which remain gated separately under RM9).
