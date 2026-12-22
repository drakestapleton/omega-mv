<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# AIEN Crucible v2.0 Milestone 3: `cpp_gcc15` and `rust_forge` Verification

Both Tier-1 verification lanes pass **14/14 bit-exact parity** across `quick`, `standard`, and alternate seed `0x123456789abcdef0` in both `pure` and `stdlib` modes, with **0 FMA instructions** (`otool -tv`), **0 compiler ICEs/bugs**, and **0 edits** to `v2/cpp/` or `v2/rust/`.

- **Host:** `Darwin_arm64` (macOS 26.6.2, `25G83`, Darwin 25.6.0, ARM64_T8112)
- **Pinned inputs:**
  - `spec-v2`: `1028bbfa7d5235d34adc941be7335a2ed409fb86` (`bench/aien_crucible/SPEC_V2.md`)
  - `ref-cpp`: `ea53c69e4b0783ebe2f1ada6b06b4608c53e7b4b` (`bench/aien_crucible/v2/cpp/crucible_v2_{pure,stdlib}.cpp`)
  - `ref-rust`: `90356b99638735c6216c4f7ec807d10dd7b0e468` (`bench/aien_crucible/v2/rust/crucible_v2_{pure,stdlib}.rs`)
- **Worktree:** `/Users/drakestapleton/.gemini/antigravity/worktrees/de9300cb-9176-47bb-af0e-d7ed8798c4b8/swarm-m3-gcc-forge-2fde6cbe`
- **Branch:** `crucible-v2-m3-gcc-forge` (branched from `1028bbfa7`; sources extracted via `git show` into scratch directory so `v2/cpp/` and `v2/rust/` stay untouched here)

## Summary

| Lane | Mode | Compiler | Compile Time | Binary Size (raw / stripped) | `otool -tv` FMA Count | `quick` (`4149454e43525543`) median (3 runs) | `standard` (`4149454e43525543`) median (3 runs) | `quick` (`123456789abcdef0`) | Status |
|---|---|---|---:|---:|---:|---:|---:|---:|---|
| `cpp_gcc15` | `pure` | `g++-15` (Homebrew GCC 15.1.0) | `5.03 s` | `211,736 B` / `206,112 B` | `0` | `83.940 ms` (`83.730`..`84.495`) | `1143.161 ms` (`1132.122`..`1163.825`) | `85.737 ms` / `86.105 ms` | `EXACT` (14/14) |
| `cpp_gcc15` | `stdlib` | `g++-15` (Homebrew GCC 15.1.0) | `9.23 s` | `419,928 B` / `403,536 B` | `0` | `88.235 ms` (`88.166`..`88.238`) | `1192.290 ms` (`1177.840`..`1224.335`) | `88.549 ms` | `EXACT` (14/14) |
| `rust_forge` | `pure` | `rustc 1.100.1` + Forge `v0.2.3` | `1.23 s` | `715,704 B` / `552,800 B` | `0` | `255.036 ms` (`252.051`..`255.357`) | `2494.521 ms` (`2449.451`..`2591.328`) | `243.837 ms` | `EXACT` (14/14) |
| `rust_forge` | `stdlib` | `rustc 1.100.1` + Forge `v0.2.3` | `0.60 s` | `791,496 B` / `619,008 B` | `0` | `259.520 ms` (`241.852`..`303.596`) | `2499.621 ms` (`2452.179`..`2527.310`) | `242.864 ms` | `EXACT` (14/14) |
| `rust_llvm` (ref) | `pure` | `rustc 1.100.1` (LLVM 23.1.5) | `2.56 s` | `755,736 B` | `0` | `142.248 ms` (1 run) | `1626.245 ms` (1 run) | NOT_RUN | `EXACT` (14/14) |
| `rust_llvm` (ref) | `stdlib` | `rustc 1.100.1` (LLVM 23.1.5) | `2.18 s` | `816,040 B` | `0` | `137.222 ms` (1 run) | `1465.221 ms` (1 run) | NOT_RUN | `EXACT` (14/14) |

## Exact `ALL` Hashes (Golden Match)

All 6 `ALL` digests match `ref-rust` (`90356b996`), `ref-cpp` (`ea53c69e4`), and `ref-om` (`4cd986869`):

| Profile | Seed | Mode | `ALL` SHA-256 | `cpp_gcc15` | `rust_forge` |
|---|---|---|---|---|---|
| `quick` | `4149454e43525543` | `pure` | `74194a0ddcea865917918aa5f8becb8b4f33a2bf902bb405e05d5f1dd53df1c6` | `EXACT` (14/14) | `EXACT` (14/14) |
| `quick` | `4149454e43525543` | `stdlib` | `684db141ad104c3b1894eeb3eef66d559b300a42390bf78bba6bbc5b78ebf101` | `EXACT` (14/14) | `EXACT` (14/14) |
| `standard` | `4149454e43525543` | `pure` | `ac5954f1d3747b3dd73bd29253a151aef80622680aa9cccb3bc49ee0cb22dd66` | `EXACT` (14/14) | `EXACT` (14/14) |
| `standard` | `4149454e43525543` | `stdlib` | `677fa0207a5b17b1b88dc89d0ba9e4ea0ea6d8721d9ac14b2ef3b218f6137c73` | `EXACT` (14/14) | `EXACT` (14/14) |
| `quick` | `123456789abcdef0` | `pure` | `e7463d756dae543ae0fa112110b596d66508bb3f515cfede69fc7a239801d7ed` | `EXACT` (14/14) | `EXACT` (14/14) |
| `quick` | `123456789abcdef0` | `stdlib` | `8fbe2d34620b19834f4db036db7ed16a722507101dc03ac5c66cdf942885a5f2` | `EXACT` (14/14) | `EXACT` (14/14) |

## Per-Module Hashes (`4149454e43525543`, `pure == stdlib` for both lanes)

| Mod | `quick` SHA-256 | `standard` SHA-256 |
|---|---|---|
| M01 | `c9904fccd26ba485b2ebba96ec8adf2f5add1723693ebb230f971a6129ae9295` | `341a1c148e6d038fad44c70e11c2ca1d9e9c0a685ecaa52089e84d0202aea416` |
| M02 | `88752eb663e2a07b2e6dc52c51655dd85cb12be0c9285bccf408a2f90f514e53` | `058f14435d76ae44dc74696da30f2b943b53e24f1b0b162369bec30b07fa554d` |
| M03 | `8fcfb8ba4b233ed7dff2907b9b6847b4ca1447f6830eb05aed9970cc01416827` | `32a3ea173ecca283ea9bcee84100561aa19bbf625652b7e7ed298b7ba3beb1b0` |
| M04 | `0a4a7e72dc025ade34a8f0cecdb2d442c3c80c6fe5ef51c77ed1a9e831c076ee` | `a063237237cdcc429733711a25e6351ed1bd360aa584fc441b690862c28b9868` |
| M05 | `bc427c59287879630148710b578c881053dd4981a086220c3dc14ca9734e7e94` | `2d036bda81007cf41c41197f854c1051794bf8f17a14095d193a73a598403134` |
| M06 | `225dde3620066510fc36d02773827f84bfd89869785ed56db9d70c472bc2256b` | `96fc40c94428964d801b1fba8cfefd40cb8913b8fa844e8edf21bbf69aba8cd2` |
| M07 | `93bfc3923d2fa5eab3ea1645d8db790215b424ba48f9380b0a4e9054f5d46598` | `c95c268ad98f4334965ee4032f7c1247e14701b63465f00dfb6916794cf58084` |
| M08 | `35f7a0c6a41a2a0af5d129fb6288db45b3bd95a7b704a179bf46a6a4c3e65583` | `45ee597f6bd8a41d7147721dbf9931f007a54944a41d8f312ea838a89b62f481` |
| M09 | `82098699bd8f60c2109775d5e7e6366525655f1c82806ee73726a7b5b0d5d800` | `6959aae293185318748b9195b1bdc4d638935dabefd89ebf14eb96f168ab7f01` |
| M10 | `5b34e8d26d6facef75accbd06feb574e4af06164c1268999e9b023eee0537a03` | `c1c505eecd256eb26b020a3f878179cb27bfaf63c7ef8ba19800ef634cd292b0` |
| M11 | `8e1b8bf69985de47191a031b650e7f26f6e6f250e0e539aefe12e8ceedec3466` | `af6112e47f25de010a17ca8db58ac8cf5c4d65f9aa7216c88d8e513db19539e7` |
| M12 | `6a220c080e15c4a0f45e2f748294b3742cd77594ff77b0ec04d294c3013b8b6d` | `3c01b7f5618bfd6bc673d4c1e1cdfb5d99523027ce28931b7600b4e779cec993` |
| M13 | `b5b441a73d74c0c294377e48aad9610b8642804fbb23ba3330c3b0597fa6dda7` | `9783b14696b645bc3e4cbaef2abb97b01a58428d59b051fd04e7b49cfd1a7f67` |
| M14 | `cffba1e47627454c63d97cf3b1ea71cb7878186be65835d894fa90d4baa5a7ef` | `589ef9455cdd11dcf8f52888ac010c7a25c0cc59f26f88c93e700ca8acdb119c` |

## Feature & Flag Checks

| Check | `cpp_gcc15` pure | `cpp_gcc15` stdlib | `rust_forge` pure | `rust_forge` stdlib |
|---|---|---|---|---|
| M07 `quick` `--threads 1` | `EXACT` (`15.443 -> 15.314 ms`, `eff=1.000`) | `EXACT` (`15.268 -> 15.298 ms`, `eff=1.000`) | `EXACT` (`15.858 -> 15.835 ms`, `eff=1.001`) | `EXACT` (`15.800 -> 15.780 ms`, `eff=1.001`) |
| M07 `quick` `--threads 4` | `EXACT` (`15.300 -> 4.108 ms`, `eff=0.931`) | `EXACT` (`15.277 -> 4.104 ms`, `eff=0.931`) | `EXACT` (`15.780 -> 4.708 ms`, `eff=0.838`) | `EXACT` (`15.752 -> 4.514 ms`, `eff=0.873`) |
| M07 `standard` `--threads 1` | `EXACT` (`246.984 -> 244.879 ms`, `eff=1.000`) | `EXACT` (`245.013 -> 246.104 ms`, `eff=1.000`) | `EXACT` (`251.520 -> 260.249 ms`, `eff=0.966`) | `EXACT` (`257.938 -> 253.086 ms`, `eff=1.019`) |
| M07 `standard` `--threads 4` | `EXACT` (`244.978 -> 65.642 ms`, `eff=0.933`) | `EXACT` (`245.308 -> 67.037 ms`, `eff=0.915`) | `EXACT` (`255.494 -> 72.465 ms`, `eff=0.881`) | `EXACT` (`277.015 -> 72.547 ms`, `eff=0.955`) |
| M08 `quick` `--io tcp` | `EXACT` (`partial_reads=101`) | `EXACT` (`partial_reads=100`) | `EXACT` (`partial_reads=1905`) | `EXACT` (`partial_reads=3335`) |
| M08 `quick` `--io pipe` | `EXACT` (`partial_reads=4404`) | `EXACT` (`partial_reads=4720`) | `EXACT` (`partial_reads=4851`) | `EXACT` (`partial_reads=3912`) |
| M06 `quick` `--ct-check` | `CT_PASS` (`100/100`) | `CT_PASS` (`100/100`) | `CT_PASS` (`100/100`) | `CT_PASS` (`100/100`) |
| M06 `standard` `--ct-check` | `CT_PASS` (`100/100`) | `CT_PASS` (`100/100`) | `CT_PASS` (`100/100`) | `CT_PASS` (`100/100`) |

## Dynamic Dependencies (`otool -L`)

- `cpp_gcc15` (`pure` and `stdlib`):
  - `/opt/homebrew/opt/gcc/lib/gcc/current/libstdc++.6.dylib`
  - `/usr/lib/libSystem.B.dylib`
- `rust_forge` (`pure` and `stdlib`):
  - `/usr/lib/libSystem.B.dylib`

## Exact Build & Verification Commands

### 1. `cpp_gcc15`

Installed compilers checked via `which g++-15 g++`: `/opt/homebrew/bin/g++-15` (`g++-15 (Homebrew GCC 15.1.0) 15.1.0`) and `/usr/bin/g++` (Apple Clang wrapper).

```sh
SDK_GCC=/Library/Developer/CommandLineTools/SDKs/MacOSX14.4.sdk
/opt/homebrew/bin/g++-15 -std=c++20 -O3 -fwrapv -ffp-contract=off -fno-fast-math -fno-associative-math -pthread \
  -isysroot "$SDK_GCC" -Wl,-syslibroot,"$SDK_GCC" \
  crucible_v2_pure.cpp -o crucible_cpp_gcc15_pure
/opt/homebrew/bin/g++-15 -std=c++20 -O3 -fwrapv -ffp-contract=off -fno-fast-math -fno-associative-math -pthread \
  -isysroot "$SDK_GCC" -Wl,-syslibroot,"$SDK_GCC" \
  crucible_v2_stdlib.cpp -o crucible_cpp_gcc15_stdlib
```

### 2. `rust_forge`

Forge backend artifact:
- `FORGE_DYLIB=/Users/drakestapleton/.gemini/antigravity/brain/bcc064a5-b90e-4990-860b-4d845d07efbd/scratch/forge_v023/backend/librustc_codegen_forge.dylib`
- `version`: `v0.2.3` (`git_sha`: `1a743bd24ca2e8a974fd0e7007f985ef19d27873`, `rustc_toolchain`: `1.100.1`)
- `sha256`: `6bf185ef6f8e5bba8108e7fb00dc7e998050759f765179fe106d619344119e5e` (`18,027,568 B`)
- `rustc 1.100.1 (20ddd0171 2026-11-25)` (LLVM 23.1.5)

```sh
RUSTC_BOOTSTRAP=1 rustup run 1.100.1 rustc --edition 2021 -O -C panic=abort \
  -Z codegen-backend="$FORGE_DYLIB" \
  crucible_v2_pure.rs -o crucible_rust_forge_pure
RUSTC_BOOTSTRAP=1 rustup run 1.100.1 rustc --edition 2021 -O -C panic=abort \
  -Z codegen-backend="$FORGE_DYLIB" \
  crucible_v2_stdlib.rs -o crucible_rust_forge_stdlib
```

### 3. FMA Check

```sh
otool -tv <bin> | grep -cE '\b(fmadd|fmsub|fnmadd|fnmsub|fmla|fmls|fmlal|fmlsl)\b'
```

Returned `0` for all 6 built binaries (`cpp_gcc15` pure/stdlib, `rust_forge` pure/stdlib, `rust_llvm` 1.100.1 pure/stdlib).

### 4. Parity & Flag Runs

```sh
<bin> --profile quick
<bin> --profile standard
<bin> --profile quick --seed 0x123456789abcdef0
<bin> --profile quick --mod M07 --threads 1
<bin> --profile quick --mod M07 --threads 4
<bin> --profile standard --mod M07 --threads 1
<bin> --profile standard --mod M07 --threads 4
<bin> --profile quick --mod M08 --io tcp
<bin> --profile quick --mod M08 --io pipe
<bin> --profile quick --mod M06 --ct-check
<bin> --profile standard --mod M06 --ct-check
```

## Findings & Notes

1. **Homebrew GCC 15 macOS SDK flag:** Without `-isysroot "$SDK_GCC" -Wl,-syslibroot,"$SDK_GCC"`, `/opt/homebrew/bin/g++-15` fails with `fatal error: arpa/inet.h: No such file or directory` (`pure`) and `fatal error: stdlib.h: No such file or directory` (`stdlib`). With the SDK flags already used in `bench/aien_crucible/run.sh:59,269`, both compile with 0 errors and 0 source warnings (only `clang: warning: overriding deployment version from '16.0' to '26.0' [-Woverriding-deployment-version]`).
2. **Rust Forge v0.2.3 health:** Zero compiler bugs, ICEs, panics, or miscompilations across all 14 modules in both `pure` and `stdlib`. Compile time is `2.1x` faster (`pure`: `1.23 s` vs `2.56 s`) and `3.6x` faster (`stdlib`: `0.60 s` vs `2.18 s`) than `rustc 1.100.1` LLVM `-O -C panic=abort`. Runtime on `standard` is `1.53x` of LLVM 1.100.1 (`pure`: `2494.521 ms` vs `1626.245 ms`) and `1.71x` (`stdlib`: `2499.621 ms` vs `1465.221 ms`).
3. **`rustc 1.100.1` frontend warnings (not Forge-specific):** Both `crucible_v2_pure.rs:2786-2787` and `crucible_v2_stdlib.rs:2828-2829` emit 2 `suspicious_runtime_symbol_definitions` warnings on `extern "C" fn read/write` (`*mut u8` / `*const u8` vs libc `c_void` pointer signature). Identical under both LLVM 1.100.1 and Forge v0.2.3.
4. **M08 `partial_reads` variation (benign):** `rust_forge` observed higher `partial_reads` (`1426..1905` tcp / `4851` pipe quick, `36728` tcp standard) than `cpp_gcc15` (`72..101` tcp / `4404` pipe quick, `3316` tcp standard), reflecting write/loopback timing rather than any data difference; SHA-256 matches identically in every run.
5. **M04/M14 `n=` display difference (benign):** Rust prints element counts (`131072`/`4194304` and `4096`/`65536`) while C++ prints `m`/`mat` (`64`/`256`); hashes are bit-exact identical.
6. **Note on `FORGE_DYLIB` path:** `~/.forge/backend/` is not populated on this host; the pre-installed Forge v0.2.3 dylib referenced by `~/.forge/cache/native-wrappers/` resides in `/Users/drakestapleton/.gemini/antigravity/brain/bcc064a5-b90e-4990-860b-4d845d07efbd/scratch/forge_v023/backend/librustc_codegen_forge.dylib`.
