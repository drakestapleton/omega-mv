<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Linux x86-64 Host Verification & Seed-Chain Gates Report

- **Date (UTC):** `2026-12-21`
- **Host:** `Linux devbox 6.18.65 #1-DevBox SMP PREEMPT_DYNAMIC @1795419406 x86_64 GNU/Linux`
- **CPU:** `Intel(R) Xeon(R) CPU @ 2.30GHz`
- **Repository HEAD:** `2c51b2a44e31d41e3c457988eabd048268cd6fe0` (shallow clone; `origin/main == HEAD`)
- **Native Host Compiler:** `seed/out/omc-x86_64` (`5,535,533` bytes, static ELF64 x86-64) and symlink `seed/out/omgc-x86_64 -> omc-x86_64`
- **Execution Policy:** Every native x86-64 verdict below ran `ELF 64-bit LSB executable, x86-64` binaries directly on the host CPU with zero QEMU emulation (verified via `file`). Although `/usr/bin/qemu-aarch64-static` and `binfmt_misc/qemu-aarch64` exist on this VM, emulator runs are **never** reported as native x86-64 or AArch64 hardware qualification, and the single sub-case whose inner stage-1 binary emitted AArch64 ELFs (`contracts/mutant.cases`) is flagged explicitly. No NVIDIA GB10, AMD MI300X, or Intel Xe GPU is attached; no sibling checkouts (`../physics`, `../aienos`, `../omega-bridge`, `../aien-train`) are present.

## Shipped Compiler Pin Verification

| File | Target Format | Bytes | Expected SHA-256 (`*.sha256`) | Computed SHA-256 | Verdict |
| --- | --- | ---: | --- | --- | --- |
| `seed/out/omc-x86_64` | Linux x86-64 ELF64 (Unified Rung-6) | 5,535,533 | `bba1237726646b8fc24dc585f96c01578eec8f638a109077b0a3bcd197a481b7` | `bba1237726646b8fc24dc585f96c01578eec8f638a109077b0a3bcd197a481b7` | `PASS` |
| `seed/out/omgc-x86_64` | Symlink to `omc-x86_64` | 5,535,533 | `bba1237726646b8fc24dc585f96c01578eec8f638a109077b0a3bcd197a481b7` | `bba1237726646b8fc24dc585f96c01578eec8f638a109077b0a3bcd197a481b7` | `PASS` |
| `seed/out/omc` | Linux AArch64 ELF64 | 2,663,500 | `7a1069718f5cefff5affae888a74d5b0514619864b59a9bec27673bedf931b19` | `7a1069718f5cefff5affae888a74d5b0514619864b59a9bec27673bedf931b19` | `PASS` |
| `seed/out/omc-macos` | Apple Silicon arm64 Mach-O | 2,790,688 | `23bb81013c1fa05381725ca55f76a94d8054e66049c0da97571cd2f8d93cc144` | `23bb81013c1fa05381725ca55f76a94d8054e66049c0da97571cd2f8d93cc144` | `PASS` |

---

## Executive Summary Table

| # | Gate / Check | Mode | Exit | Verdict | Key Evidence / Notes |
| --- | --- | --- | ---: | --- | --- |
| 1a | Cold x86-64 seed-chain bootstrap (`seed/challenge/run.sh --tree "$PWD"`) | Native x86-64 | `0` | `PASS` | 328 B `seed0` -> 5,535,533 B `omc_uni` in 4,074 ms; all 9 inputs & 7 rungs match `expected-x86_64.txt`; `stage2==stage3`, `uni_stage1==uni_stage2==seed/out/omc-x86_64`; probe `r5b_fwd.om` exits `7` |
| 1b | `seed/challenge/run.sh` (without `--tree`) | Native x86-64 | `3` | `NOT_RUN` | Pin `fdec00b34d770c99a54a8385e59d6b0561130b03` absent in shallow clone |
| 1c | `seed/challenge/run.sh --expect seed/challenge/expected.txt` (cross-arch refusal) | Native x86-64 | `3` | `NOT_RUN` | Correctly refuses AArch64 table on `Linux/x86_64` |
| 1d | `si/seed-challenge/challenge.om` on `expected-x86_64.txt` + `challenge.log` | Native x86-64 | `0` | `PASS` | `RESULT ACCEPTED pin=fdec00b3... omc=d3a63229...` |
| 1e | `si/seed-challenge/test.om` | Native x86-64 | `0` | `PASS` | `SEED-CHALLENGE TEST SUITE PASS (20/20)` |
| 2 | UXL native x86-64 gate (`./uxl-run.sh`) | Native x86-64 | `1` | `FAIL` | 5 steps `PASS` (`host`, `spirv`, `spirv-rmsnorm`, `intel-opencl`, `evidence`), 2 `FAIL` (`level1` `README.md` hash drift; `level2` `launch-x86` hash drift vs Dec-9 `card.tsv`, 18+1 AMD `.hsaco` kernels MATCH), 1 `NOT_RUN`/`SKIP` (`arm64-only`) |
| 3a | `seed/omc/verify-compiler.sh` (unmodified end-to-end) | Linux script | — | `NOT_RUN` | Assumes `a64linux` default target on Linux, runs AArch64-only `gate-fma.sh` and `gate-uni-m1..m6.sh` (`exit 3`), and writes `.git/omc-gate-stamp` |
| 3b | Stage 1: Corpus build (`gpucoord-x86` + GPU builds + `seed/build/*.om` + `apps/om-mod`) | Native x86-64 | `0` | `PASS` | `15/15` targets compile cleanly with `seed/out/omc-x86_64` (zero QEMU) |
| 3c | Stage 2: `seed/omc/gate_diff.om` (`--target x86linux`, seed `20261218`) | Native x86-64 | `0` | `PASS` | `32/32` differential regression cases pass natively |
| 3d | Stage 3: `seed/omc/gate_enc.om` (`source` + offline AArch64 probes) | Native x86-64 | `0` | `PASS` | `source` (`tags=5`), `probe-vf` (`fmov_d0=3`), `probe-vtconv`, `probe-enhelp` all `PASS` |
| 3e | Stage 4a: `seed/omc/contracts/contracts.cases` via `--target x86linux` wrapper | Native x86-64 | `1` | `FAIL` | `46/50 PASS`, `4/50 FAIL` (`diag-*` emit line numbers shifted `+1` by `--target x86linux` synthetic header); same 4 `diag-*` emit cases `PASS` (`4/4`, exit `0`) under unmodified default target `seed/out/omc-x86_64` |
| 3f | Stage 4b: `gate-contracts-v2` (Milestone A9 `@pure`/`@exact`/etc.) | Native x86-64 | `0` | `PASS` | Unmodified `x86linux` mode requires absent `qemu-x86_64` (`NOT_RUN`); native x86-64 run (`RUN_PFX=""`) passes `5` positive + `17` negative controls |
| 3g | Stage 4c: `gate-simd` (Milestone A6 128-bit x86-64 SSE2 SIMD) | Native x86-64 | `0` | `PASS` | Unmodified `x86linux` mode requires absent `qemu-x86_64` (`NOT_RUN`); native x86-64 run (`RUN_PFX=""`) passes `18/18` checks |
| 3h | Stage 4d: `seed/omc/gate-recursion.sh` (unmodified script, `OMC=omc-x86linux`) | Native x86-64 | `0` | `PASS` | `RECURSION PASS cases=25 mutants=8/8` |
| 3i | Stage 4e: `gate-params8`, `gate-global-view`, `gate-regalloc` (`TARGET_HDR="target x86linux"`) | Native x86-64 | `0` | `PASS` | All 3 suites pass natively (`GATE-PARAMS8 PASS`, `GATE-GLOBAL-VIEW PASS`, `GATE-REGALLOC PASS`) |
| 3j | Stage 4f: `gate-range` (`x86linux` cases) | Native x86-64 | `0` | `PASS` | `89/89` x86linux cases pass; `pos_f2_tco_deep` (AArch64-only 2M TCO) is `NOT_RUN` (exits `106` stack-guard trap 6 on `x86linux`) |
| 3k | Stage 4g: `gate-fma.sh` / `gate-macos-lib.sh` | AArch64 / Darwin | — | `NOT_RUN` | `ffma` is AArch64-only (`error 9` on `x86linux`); `gate-macos-lib.sh` is Darwin-only |
| 3l | Stage 5a: AIEN Crucible 64 MiB timing (`bench/aien_crucible/run.sh --size 262144 --rounds 3 --only omega`) | Native x86-64 | `0` | `PASS` | `EXACT` root `341a1c14...2aea416`, `wall=1695.27 ms` (min `1642.32 ms`, `37.8 MiB/s`, build `17.21 ms`, bin `16.0 KB`) |
| 3m | Stage 5b: AIEN Crucible C1 gate (3 golden + 7 mutants, `target x86linux`) | Native x86-64 | `0` | `PASS` | `golden=3/3` (`4096`, `65536`, `262144`) + `mutants=7/7` caught |
| 3n | Stages 6–11: Unmodified `seed/omc/gate-uni-m{1..6}.sh seed/out/omc-x86_64` | Linux script | `3` | `NOT_RUN` | All 6 exit `3`: `unsupported host Linux-x86_64 (requires Darwin arm64 or Linux aarch64)` |
| 3o | Stages 6–11: Unified Rung-6 M1–M6 (`HOST_TGT=x86linux` native runs in `build/verified/gates/uni/`) | Native x86-64 | `0` | `PASS` | `106/106` checks (`M1=25, M2=23, M3=15, M4=13, M5=12, M6=18`), bit-exact self-host fixpoint `bba12377...`, RV64IM trap parity, `mixed_gb10_m6 --host-only` `PASS` |
| 4a | 5 Starter Lessons (`si/harness/examples/{hello,arrays,contracts_ok,contract_requires,err03_unknown_name}.om`) | Native x86-64 | `0` | `PASS` | `hello` (`0`), `arrays` (`0`, `204/8/64`), `contracts_ok` (`0`), `contract_requires` (`109`), `err03_unknown_name` (compile `3`) |
| 4b | `seed/out/omgc-x86_64 gpu/tile/nvfp4-gemm.omg.hex` (SM121 SASS + `--hxp`) | Native x86-64 (CPU emit) | `0` | `PASS` | `5,120` B `sha256=aba576c8146501ec3948ddb1d1be3986a023ff7ddc947158f5cf1d41738ab71b` (exact match); `--hxp` `1,352` B; physical GB10 execution `BLOCKED_HARDWARE` / `NOT_RUN` |
| 4c | `gpu/tile/tilec.om` (`tilec selftest`, `target x86linux`) | Native x86-64 | `0` | `PASS` | `positive=57 controls=23/23 zero_spill=PROVED superopt_4368=PROVED tamper_kill=8/8 sm121_sass=4/4 sm90_sass=7/7` |
| 5a | `tests/gates/run.sh zero-disk-secrets` | Portable | `0` | `PASS` | `windows-paths: 0 findings (35181 paths)`, `env_files_found false` |
| 5b | `tests/gates/run.sh evidence-immutable` | Portable | `0` | `PASS` | `base_ref 2c51b2a4...`, `evidence_rewrites 0` |
| 5c | Pure OM-2 host suites: `test-gpu-stage2-host`, `test-language`, `test-algebra`, `test-realize`, `test-path`, `test-crumbline`, `test-tensor-no-hooks`, `c2_profile.om` | Native x86-64 | `0` | `PASS` | `gpu-stage2` (`125` checks), `language` (`437/437`), `algebra` (`10,186,831` checks), `realize` (`93,696` checks), `path` (`13,462` + `24/24` mutants), `crumbline` (`127+171`), `c2_profile` bit-exact (`732d4687...`) |
| 5d | Pure OM-2 `test-numeric-om`, `test-tensor`, Time Portal `ngrun.om` on `x86linux` | Native x86-64 | `9`/`25` | `FAIL` | AArch64-only primitives: `ffma` (`error 9`) in `omega_numeric.om` & `ngrun.om`; `emit` (`error 25`) in `src/tensor/*.om` |
| 5e | Pure OM-2 `test-turing` on `x86linux` | Native x86-64 | `124` | `NOT_RUN` | Compiled cleanly to x86-64 ELF (`turing-field --spec-ids` exited `0`); `test_turing` exceeded timeout (>57 s repeating `ma3_bench_run{1,2}.json` reads) |
| 5f | GB10 / bare-metal / operator / sibling-repo / AArch64-only `tests/gates/*.gate` (93 of 95 manifests) | Various | — | `BLOCKED_HARDWARE` / `BLOCKED_OPERATOR` / `NOT_RUN` | See §5 manifest inventory |

---

## 1. Native x86-64 Cold Seed-Chain Bootstrap Verification

### 1.1 Read-only audit of `seed/challenge/run.sh`
Inspected lines 1–275 of `seed/challenge/run.sh` (`sha256=e47a0f16300297369bfe2a2fce12e95cce70912d9ca8595194e6c8461798f650`). In `--tree` mode on `Linux/x86_64` (lines 84–86, 179–270), every build output and log is written strictly under `$OUT/b` and `$OUT/challenge.log`; `$TREE` is read-only.

### 1.2 Full ladder run (`328 B seed0 -> 5,535,533 B omc_uni`)
Command:
```sh
sh seed/challenge/run.sh --tree "$PWD" --out build/verified/gates/challenge
```
- **Exit code:** `0` (`CHALLENGE PASS pin=fdec00b34d770c99a54a8385e59d6b0561130b03 omc=d3a63229f3e4c8d28df663004d7c23cdeab068cab6098922f0f763a0bc3c0709`, `chain_ms 4074`)
- **Log digest:** `build/verified/gates/challenge/challenge.log` -> `1146e37a029b66722d5fa1f4eeedb4121009eeaf625a45d5878c10bcbba0f3a1`
- **Expected table:** `seed/challenge/expected-x86_64.txt` -> `d32cfd3d312ead3d1192a3fb85651f8ceba542430a897b3e1de8b5886cd4bf0c`
- **Inputs:** All `9/9` tracked input files in HEAD `2c51b2a44e31d41e3c457988eabd048268cd6fe0` matched `expected-x86_64.txt` byte-for-byte.
- **Rung-by-rung SHA-256 verification:**

| Rung | Artifact (`build/verified/gates/challenge/b/`) | Bytes | SHA-256 (Computed == Expected) | Time | Self-Rebuild / Fixpoint | Verdict |
| --- | --- | ---: | --- | ---: | --- | --- |
| Rung 0 | `seed0` | 328 | `8b288c766cdcf5383af109364d7712c5d173fd79925eb7eaa350a9ce4d667d15` | 545 ms | `seed0 == seed0.self` (`cmp` 0) | `PASS` |
| Rung 1 | `hex1` | 888 | `5afcf55cb4c097ab5c70352d751e65e9613d17199f5718a9fc7cc823136e82e9` | 19 ms | `hex1 == hex1.self` (`cmp` 0) | `PASS` |
| Rung 2 | `asm2` | 2,134 | `709b9daf5bd1d8ccc93cbba38b6c009e97862547ee42b38118eb18f653a1edd3` | 7 ms | — | `PASS` |
| Rung 4 | `om4` | 15,950 | `45c2542787dea12c6e21a5678c4c8448030ba59cf1ff1154f065d6be7e1d91c3` | 38 ms | `p_filesz == p_memsz == 15950` | `PASS` |
| Rung 5 s1 | `stage1` (`omc_s1`) | 1,390,071 | `d01c4350a28d8ae14cfc3b33f89e9c3a3528d97a2d7832c01dd52299c0b11c76` | 88 ms | Built by `om4` | `PASS` |
| Rung 5 s2/s3 | `stage2` == `stage3` (`omc`) | 2,361,685 | `d3a63229f3e4c8d28df663004d7c23cdeab068cab6098922f0f763a0bc3c0709` | 524 / 235 ms | `cmp stage2 stage3` exit `0` | `PASS` |
| Rung 6 | `uni_stage1` == `uni_stage2` (`omc_uni`) | 5,535,533 | `bba1237726646b8fc24dc585f96c01578eec8f638a109077b0a3bcd197a481b7` | 2,342 ms | `cmp uni_stage1 uni_stage2` exit `0`; `cmp uni_stage2 seed/out/omc-x86_64` exit `0` | `PASS` |

- **Probe:** `stage3` compiled `si/directives/target-x86linux.om + seed/rung4/tests/r5b_fwd.om`; native execution exited `7` (`PASS`).

### 1.3 Seed-challenge negative controls & Pure-Omega verifiers
- **Shallow-clone check:**
  `sh seed/challenge/run.sh --out build/verified/gates/challenge-notree` -> exit `3`, `NOT_RUN` (`pin fdec00b34d770c99a54a8385e59d6b0561130b03 is not in this clone (shallow?)`).
- **Cross-arch refusal check:**
  `sh seed/challenge/run.sh --expect seed/challenge/expected.txt --out build/verified/gates/challenge-crossarch` -> exit `3`, `NOT_RUN` (refuses `Linux/aarch64` table on `Linux/x86_64`).
- **`si/seed-challenge/challenge.om`:**
  ```sh
  { cat si/directives/target-x86linux.om; cat si/seed-challenge/challenge.om; } | seed/out/omc-x86_64 > build/verified/gates/seed-challenge/challenge
  chmod +x build/verified/gates/seed-challenge/challenge
  build/verified/gates/seed-challenge/challenge seed/challenge/expected-x86_64.txt build/verified/gates/challenge/challenge.log
  ```
  - Binary SHA-256: `92b9be3d6600ce3ed99fff199da2e7925ea6c68eae72b8bc55f095d0976c9423`
  - Exit code: `0`, Output: `RESULT ACCEPTED pin=fdec00b34d770c99a54a8385e59d6b0561130b03 omc=d3a63229f3e4c8d28df663004d7c23cdeab068cab6098922f0f763a0bc3c0709`, Verdict: `PASS`.
- **`si/seed-challenge/test.om`:**
  ```sh
  { cat si/directives/target-x86linux.om; cat si/seed-challenge/test.om; } | seed/out/omc-x86_64 > build/verified/gates/seed-challenge/test
  chmod +x build/verified/gates/seed-challenge/test
  build/verified/gates/seed-challenge/test
  ```
  - Binary SHA-256: `664eb837f3959103f01369c3dd302562be93121528d7d19bb14a77a7220b472f`
  - Exit code: `0`, Output: `SEED-CHALLENGE TEST SUITE PASS (20/20)`, Verdict: `PASS`.

---

## 2. UXL Native x86-64 Gate (`./uxl-run.sh`)

Inspected `uxl-run.sh` and `tools/uxl/run_all.py` (writes only a gitignored `uxl-run-*.log`, which was moved to `build/verified/gates/uxl-run.log`; `/tmp/uxl-level2-*` created by `tests/amd-kfd-launch/check.py` was cleaned up afterward).

- **Command:** `./uxl-run.sh`
- **Exit code:** `1`, **Overall Verdict:** `FAIL` (`steps pass=5 fail=2 skip=1 not_run=0 missing=0`)
- **Log SHA-256:** `build/verified/gates/uxl-run.log` -> `7c059686da47da96510f1f7a20b092a62661db89a39ac112ce686cfc6eaa36aa`

| UXL Step | Result | Details |
| --- | --- | --- |
| `1. host` | `PASS` | `os=Linux arch=x86_64 autocrlf=unset`; all 3 `seed/out/omc*` pins MATCH; `windows-paths: 0 findings`; `intel gpu not present`, `opencl runtime not present` |
| `2. level1` | `FAIL` | `64/65` files match `tools/uxl/level1/SHA256.json`; `tools/uxl/level1/README.md` mismatches (expected `e103d3082647816df57958f97daff5f98c5f6df676617c16355f775e71459884`, computed `9fbe8dd616f3a366562073b1ddbb9b2f7a418c1b357afa6f45050c622f94a387`), causing `verify.py` exit `1` |
| `3. level2` | `FAIL` | `LEVEL2_COUNTS pass=19 fail=1 skip=2 kernels=18`: all 18 AMD gfx942 kernels + Zenodo `vadd` (`10eb12e019ff2117ddc0190650899d4254589375c62e5ebb970b1bbb7e67e55f`) MATCH `gpu/amd/card.tsv`; `launch-x86` MISMATCHES `card.tsv` (expected `4e5aeb0a3d6d5563351c69070f68af04722bb527c5e40514b605eed4e7181f7c`, pinned to older 2026-12-09 `omc` `6ac2b1e7...`; computed `7024b7b6f4794a336814434a757be74639b8b3d8a8120bfb5114166487d3ff82` under current `omc-x86_64` `bba12377...`) |
| `4. arm64-only` | `NOT_RUN` (`SKIP`) | `tests/amd-kfd-launch/trace.c` and `tests/kfd/trace.c` are AArch64 ptrace-only; not compiled or run on `x86_64` |
| `5. spirv` | `PASS` | `gpu/spirv/check.sh` exit `0`: 7 kernels (`vadd`, `vmul`, `vsub`, `vmax`, `fsum16`, `rmsnorm`, `gemm16`) × `{cl, vk}` = `14/14` native x86-64 emit/val/run/conform `PASS` + `3/3` negative controls (`bad-magic`, `gemm16-mutant`, `rmsnorm-mutant`) rejected |
| `6. spirv-rmsnorm` | `PASS` | `2/2` rows (`rmsnorm-cl`, `rmsnorm-vk`) matched `00d33a4048f4f0a477fa9ed80d9bed024f7cea01b6cb818c3d081be37263cb45` via native Omega SPIR-V runner (`gpu/spirv/run.om`) |
| `7. intel-opencl` | `PASS` | `6/6` rows (`vadd`, `fsum16`, `gemm16` × `{cl, vk}`) matched reference SHA-256s via native Omega SPIR-V runner; physical Intel GPU execution is `NOT_RUN` / `BLOCKED_HARDWARE` |
| `8. evidence` | `PASS` | Zenodo record `24237047`: `uxl-brief.pdf` (`md5:ebde143c6ef1244e175cba4547720e4f`) and `uxl-brief.tex` (`md5:3e45f60621bb893647e9e9e822ebae2a`) matched API checksums |

---

## 3. Compiler Differential, Contracts & `verify-compiler.sh` Stage Audit on x86-64

`seed/omc/verify-compiler.sh` was inspected (lines 1–240) and **not** run unmodified end-to-end (`NOT_RUN`) because:
1. On Linux it leaves `TGT_PREFIX=""` (default `a64linux`), so compiled test harnesses emit AArch64 ELFs rather than native x86-64 ELFs;
2. Stage 4 invokes AArch64-only `seed/omc/gate-fma.sh` (`ffma` is rejected on `x86linux`);
3. Stages 6–11 (`seed/omc/gate-uni-m1.sh`..`gate-uni-m6.sh`) explicitly reject `Linux-x86_64` with exit `3` (`NOT_RUN`);
4. On success it writes `.git/omc-gate-stamp`.

Each runnable stage was executed individually in `build/verified/gates/` against native `seed/out/omc-x86_64`:

### Stage 1: Corpus Build (`gate-corpus.sh` equivalent, zero QEMU)
- Unmodified `gate-corpus.sh` invokes `om/gpu/{dsv41,inkling2,q36,spec}/build.sh`, which compile `seed/build/gpucoord.om` to default `a64linux` and execute it -> `NOT_RUN` unmodified for native x86-64.
- Compiling `gpucoord.om` natively with `target x86linux` (`build/verified/gates/corpus/gpucoord-x86`) and running all 15 discovered targets with `OMC=seed/out/omc-x86_64`:
  - `om/gpu/engine/build.sh`, `om/gpu/q38/build.sh`, `gpucoord-x86 build-{dsv41,inkling2,q36,spec}`, all 8 `seed/build/*.om` (`birth`, `gate`, `gpucoord`, `phase0`, `release`, `sparkefi`, `tlsbuild`, `units`), and `apps/om-mod`: **`15/15 PASS`** (exit `0`).

### Stage 2: Differential & Historical Regression Suite (`seed/omc/gate_diff.om`)
```sh
seed/out/omc-x86_64 --target x86linux < seed/omc/gate_diff.om > build/verified/gates/diff/gate_diff
chmod 755 build/verified/gates/diff/gate_diff
build/verified/gates/diff/gate_diff build/verified/gates/diff/cases linux 20261218
# then compile & execute every row of manifest.tsv with seed/out/omc-x86_64 --target x86linux
```
- **Exit code:** `0`, **Verdict:** `PASS` (`GATE_DIFF GENERATED cases=32`, `pass=32 fail=0` natively on x86-64).

### Stage 3: Encoding & `note enc:` Verifier (`seed/omc/gate_enc.om`)
```sh
seed/out/omc-x86_64 --target x86linux < seed/omc/gate_enc.om > build/verified/gates/enc/gate_enc
chmod 755 build/verified/gates/enc/gate_enc
build/verified/gates/enc/gate_enc source seed/omc/omc.om
# cross-compile diff_vf_probe, diff_vt_conv, diff_en_probe to default a64linux (not executed) and inspect bytes:
build/verified/gates/enc/gate_enc probe-vf     build/verified/gates/enc/diff_vf_probe.a64.bin
build/verified/gates/enc/gate_enc probe-vtconv build/verified/gates/enc/diff_vt_conv.a64.bin
build/verified/gates/enc/gate_enc probe-enhelp build/verified/gates/enc/diff_en_probe.a64.bin
```
- **Exit code:** `0`, **Verdict:** `PASS` (`source tags=5`, `probe-vf fmov_d0=3`, `probe-vtconv`, `probe-enhelp`).

### Stage 4: Compiler Feature & Contract Suites
1. **`seed/omc/contracts/contracts.cases` (via `seed/qualification/om2/gate.om` compiled for `x86linux`):**
   - Full 50-case run using wrapper `build/verified/gates/bin/omc-x86linux` (`exec seed/out/omc-x86_64 --target x86linux "$@"`):
     - Exit code: `1`, Verdict: `FAIL` (`OM2GATE FAIL cases=50 pass=46 fail=4 invalid=0 not_run=0`).
     - All `46/46` `run`, `refuse`, and `same` cases **PASS** natively on x86-64.
     - The `4` failures (`diag-line`, `diag-final-head`, `diag-proof`, `diag-release`) are strictly caused by `--target x86linux` prepending an internal `target x86linux\n` header line, shifting diagnostic line numbers by `+1` (`line=4` vs expected `line=3`, `line=5` vs expected `line=4`).
   - Re-running those `4` `diag-*` `emit` cases directly against unmodified `seed/out/omc-x86_64` (default target, no synthetic line prepend):
     - Exit code: `0`, Verdict: `PASS` (`OM2GATE PASS cases=4 pass=4 fail=0 invalid=0 not_run=0`).
   - `seed/omc/contracts/mutant.cases`: `cc seed/omc/omc.om` compiles a mutated stage-1 `omc` (`x86-64` ELF) whose default emitted target is `a64linux` (`4.elf`/`8.elf` verified as ARM aarch64 ELFs via `file`). Under this VM's `binfmt_misc/qemu-aarch64`, both compiler mutants (`mutant-requires`, `mutant-proof`) were caught (`exit=0 expected=109`, `OM2GATE FAIL cases=2 pass=0 fail=2`, exit `1`), recorded transparently as QEMU-emulated for inner target execution, **not** native x86-64.
2. **`gate-contracts-v2.sh` (Milestone A9):**
   - Unmodified `sh seed/omc/gate-contracts-v2.sh seed/out/omc-x86_64 x86linux`: `NOT_RUN` (hardcodes `RUN_PFX="qemu-x86_64"`, absent on host).
   - Native x86-64 copy (`RUN_PFX=""` in `build/verified/gates/stage4/gate-contracts-v2-native.sh`): exit `0`, Verdict: `PASS` (`5` positive + `17` negative controls; `semantic_id=9a784bfd253148a6c37f1096f1c476abcf5ad252574aadfc690cdd1b70d86ff5`).
3. **`gate-simd.sh` (Milestone A6 128-bit x86-64 SSE2 SIMD):**
   - Unmodified `x86linux` mode: `NOT_RUN` (hardcodes `RUN_PFX="qemu-x86_64"`).
   - Native x86-64 copy (`RUN_PFX=""` in `build/verified/gates/stage4/gate-simd-native.sh`): exit `0`, Verdict: `PASS` (`18/18` checks including `neg_a6_x86_float_vfma` compile error `9` and OOB trap `103`).
4. **`seed/omc/gate-recursion.sh` (UNMODIFIED script):**
   - Command: `OMC="$PWD/build/verified/gates/bin/omc-x86linux" sh seed/omc/gate-recursion.sh`
   - Exit code: `0`, Verdict: `PASS` (`RECURSION PASS cases=25 mutants=8/8`; `build/seed/recursion/nest` verified `ELF 64-bit LSB executable, x86-64`, `sha256=4a14bd1f77b16046265c95353661841725a2af10c71c03a6dff7fb0bb6218fed`).
5. **`gate-params8.sh`, `gate-global-view.sh`, `gate-regalloc.sh` (native x86-64 with `TARGET_HDR="target x86linux"`):**
   - `gate-params8-x86.sh`: exit `0`, Verdict: `PASS` (`GATE-PARAMS8 PASS`).
   - `gate-global-view-x86.sh`: exit `0`, Verdict: `PASS` (`GATE-GLOBAL-VIEW PASS`).
   - `gate-regalloc-x86.sh`: exit `0`, Verdict: `PASS` (`GATE-REGALLOC PASS`).
6. **`gate-range.sh` (native x86-64):**
   - All `89/89` `x86linux`-applicable checks (`diag_range` + 88 positive/negative `run_case` tests): exit `0`, Verdict: `PASS`.
   - The single AArch64-only test `pos_f2_tco_deep` (2,000,000 tail calls): `NOT_RUN` on x86-64 (when compiled for `x86linux`, safely hits stack-limit trap 6 `rc=106` because tail-call optimization is AArch64-only).
7. **`gate-fma.sh` / `gate-macos-lib.sh`:** `NOT_RUN` (AArch64 `ffma` / Darwin arm64 only).

### Stage 5: AIEN Crucible (Bit-Exact Gate + 64 MiB Timing)
- **Unmodified benchmark runner:**
  ```sh
  sh bench/aien_crucible/run.sh --size 262144 --rounds 3 --only omega
  ```
  - Exit code: `0`, Verdict: `PASS`
  - Expected/actual vector: `AIEN_CRUCIBLE v1 n=262144 valid=223575 ovf=15421 oob=12986 tag=10162 cyc=920 root=341a1c148e6d038fad44c70e11c2ca1d9e9c0a685ecaa52089e84d0202aea416`
  - Timing (Linux x86-64 native `seed/out/omc-x86_64`): `wall=1695.27 ms` (`min 1642.32 ms`, `cpu 1630.00 ms`, `37.8 MiB/s`, `build=17.21 ms`, `bin=16.0 KB`).
- **AIEN Crucible C1 self-verification gate (native x86-64, `target x86linux`):**
  - Unmodified `bench/aien_crucible/gate_crucible.sh` omits `target x86linux` on Linux (`NOT_RUN` unmodified for native x86-64).
  - Compiled `bench/aien_crucible/omega/crucible.om` with `target x86linux` (`sha256=d7970870688d24fee78f345d76030bbb0c89822634bdc0028876fe102b4522a8`):
    - Golden vectors `4096`, `65536`, `262144`: **`3/3 PASS (EXACT)`**
    - All 7 single-bit / overflow-bypass mutants (`neg_s1_bitflip`, `neg_s2_ovf_wrap`, `neg_s3_myers`, `neg_s4_mxfp4`, `neg_s5_graph`, `neg_s6_vm16`, `neg_s6_sha256`): **`7/7 PASS (caught)`**
    - Exit code: `0`, Verdict: `PASS`.

### Stages 6–11: Unified Rung-6 Gates (`gate-uni-m1.sh` .. `gate-uni-m6.sh`)
- **Unmodified scripts** (`sh seed/omc/gate-uni-m{1..6}.sh seed/out/omc-x86_64`):
  - All 6 exit `3`, Verdict: `NOT_RUN` (`GATE_UNI_M{1..6} NOT_RUN unsupported host Linux-x86_64 (requires Darwin arm64 or Linux aarch64)`).
- **Native x86-64 runs** (exact script copies in `build/verified/gates/uni/gate-uni-m{1..6}-x86.sh` adding `HOST_TGT=x86linux` for `Linux-x86_64`, zero QEMU):

| Milestone | Checks | Exit | Verdict | Highlights |
| --- | ---: | ---: | --- | --- |
| M1 (`uni-m1`) | 25 | `0` | `PASS` | OM-1/OM-2/diag/fmt, `.omi` infix, CLI `--target`/`--out`, `om-mod` OMMD01 seal/verify/tamper, Rung-6 self-host fixpoint `bba12377...` |
| M2 (`uni-m2`) | 23 | `0` | `PASS` | `chips.tsv`, OSC1IR v9/v10 `--opt`/`--egraph`, OXIR01 + physics bouncer, Tile IR + OM3C01, classic `ir\n`, Rung-6 self-host fixpoint `bba12377...` |
| M3 (`uni-m3`) | 15 | `0` | `PASS` | OM-3 + OM3C01, OM-4 + OM4C01, LANG-STRAND physical units + bounded FSM, StableHLO MLIR (`om3c01=0x83f1f70d01c52375`), Rung-6 self-host fixpoint `bba12377...` |
| M4 (`uni-m4`) | 13 | `0` | `PASS` | `wasm`, `stablehlo`, `nki`, `rv64` ELF64 `EM_RISCV=243` W^X + `rv64_sim` trap parity (`101/102/105/107`), negative controls, Rung-6 self-host fixpoint `bba12377...` |
| M5 (`uni-m5`) | 12 | `0` | `PASS` | `sm121`, `sm90`, `intel-xe`, Tile & scalar `spirv`, `wgsl`, `tile-a64`, OMGS01 round-trip/tamper (`rc=61`), `gfx942` HSA v5 (`EM_AMDGPU=0x00e0`), Rung-6 self-host fixpoint `bba12377...` |
| M6 (`uni-m6`) | 18 | `0` | `PASS` | Single-file mixed host+GPU across 7 targets, multi-kernel, fail-closed negative controls, `mixed_gb10_m6.om --host-only` (`len=9728 cert=96 hxp=2504 sha256=8bd8d3d8e1e98162e5ebe09703a6d9140026ac6baec0d8017b5df879bdbf73c5`), Rung-6 self-host fixpoint `bba12377...` |

---

## 4. Starter Lessons & `omgc-x86_64` SM121 SASS / `tilec` Verification

### 4.1 Five Starter Lessons (`si/harness/examples/`)
Compiled with `{ printf 'target x86linux\n'; cat si/harness/examples/<name>.om; } | seed/out/omc-x86_64`:

| Lesson | Compile RC | Run RC | Stdout / Stderr | Binary SHA-256 | Verdict |
| --- | ---: | ---: | --- | --- | --- |
| `hello.om` | `0` | `0` | `hello, world\n` | `d3c865d548bfbc5a62522ee3d9a30c2ed1348232045757bfabdfdb48c79b2cbd` | `PASS` |
| `arrays.om` | `0` | `0` | `204\n8\n64\n` | `9480f5fb10798164a74dc64a51d13be9611eba470cd686752d366691380fe6d4` | `PASS` |
| `contracts_ok.om` | `0` | `0` | *(empty)* | `5a715105bae8149893bf52e8c2bb828ea25ef41b94a6b0548a123a13c9669ba8` | `PASS` |
| `contract_requires.om` | `0` | `109` | `before\n` (trap 9 before body) | `6b827c26ad18458dcd4f4c6d6fe70374c820042534cd7933e752db6c22fd01ac` | `PASS` |
| `err03_unknown_name.om` | `3` | — | `omc: line 4: error 3` (`line 3` without prepended target line) | — | `PASS` |

### 4.2 `omgc-x86_64` SM121 SASS & HXP Check (`gpu/tile/nvfp4-gemm.omg.hex`)
- **Raw SM121 SASS:**
  ```sh
  seed/out/omgc-x86_64 gpu/tile/nvfp4-gemm.omg.hex > build/verified/gates/omgc/nvfp4-gemm.sass
  ```
  - Exit code: `0`, Bytes: `5,120`, SHA-256: `aba576c8146501ec3948ddb1d1be3986a023ff7ddc947158f5cf1d41738ab71b` (exact match to `README.md` / `docs/PROMPT-KIT.md`), Verdict: `PASS` (CPU emission only).
- **HXP launch record:**
  ```sh
  seed/out/omgc-x86_64 --hxp gpu/tile/nvfp4-gemm.omg.hex > build/verified/gates/omgc/nvfp4-gemm.hxp
  ```
  - Exit code: `0`, Bytes: `1,352`, SHA-256: `a2506ddf133e217cfee16e23d274512bbf53730b841c92ba05e27519e43a330e`, Verdict: `PASS` (CPU emission only).
- **Physical GB10 GPU Execution:** `BLOCKED_HARDWARE` / `NOT_RUN` (no GB10 device present on this x86-64 host).

### 4.3 Proof-Carrying Tile Compiler (`gpu/tile/tilec.om`)
```sh
{ printf 'target x86linux\nom2\n'; cat $(cat gpu/tile/compiler.units) gpu/tile/tilec.om; } | seed/out/omc-x86_64 > build/verified/gates/tilec/tilec
chmod 755 build/verified/gates/tilec/tilec
build/verified/gates/tilec/tilec selftest
```
- Binary SHA-256: `48f5be91cdfa3f337188c9422cd7de28dbf3c5aa20c88557911b7cf9e09fd073` (`ELF 64-bit LSB executable, x86-64`)
- Exit code: `0`, Verdict: `PASS` (`TILEC_SELFTEST PASS positive=57 controls=23/23 zero_spill=PROVED nocaps_256node=PROVED superopt_4368=PROVED om3c01=96B tamper_kill=8/8 future_chip_2030=OK spv_emit=8/8 xe_isa=8/8 swsb_kill=PASS verify_xe=PASS sm121_sass=4/4 sm90_sass=7/7 a64_neon=PASS`).

---

## 5. Repository Gates (`tests/gates/run.sh`) & Pure OM-2 Host Suites

### 5.1 `.aien/always` & Portable Repository Gates
- `tests/gates/run.sh zero-disk-secrets` -> exit `0`, Verdict: `PASS` (`windows-paths: 0 findings (35181 paths)`, `AIEN-OBS env_files_found false`).
- `tests/gates/run.sh evidence-immutable` -> exit `0`, Verdict: `PASS` (`AIEN-OBS base_ref "2c51b2a44e31d41e3c457988eabd048268cd6fe0"`, `AIEN-OBS evidence_rewrites 0`).

### 5.2 Pure OM-2 `Makefile` Host Suites Executed Natively on x86-64
Compiled with `seed/out/omc-x86_64 --target x86linux` (verified `ELF 64-bit LSB executable, x86-64` via `file`):

| Suite | Exit | Verdict | Result |
| --- | ---: | --- | --- |
| `test-gpu-stage2-host` (`tests/gpu_om/gate_gpu_stage2_host.om --audit tests/gpu_om/STAGE2-GPU-AUDIT.tsv`) | `0` | `PASS` | `suites=10 checks=125 controls=79 audit_rows=55 evidence=HOST_VERIFIED PHYSICAL_SILICON=NOT_RUN` |
| `test-language` (`make OUT_DIR=build/verified/gates/mk PHYSICS_DIR=/nonexistent PHYSICS_LOCK_CHECK=0 VISOR_OMC=.../omc-x86linux test-language`) | `0` | `PASS` | `PASS 437/437` |
| `test-algebra` (`test_oma` + `test_oma_native_failure`) | `0` | `PASS` | `10,186,709` checks + `122` failure-injection checks, `0` failures |
| `test-realize` (`src/algebra/realize.om` + `tests/algebra/test_realize.om`) | `0` | `PASS` | `MA2 test-realize PASS: 93696 checks, 0 failures, 10 realizations` |
| `test-path` (`check_path_boundary.sh` + `test_path_identity` + `tests/path/mutate.sh`) | `0` | `PASS` | `13,462` checks + `24/24` mutants killed, `0` survived |
| `test-crumbline` (`crumbline-learner` vectors + CRB1 conformance) | `0` | `PASS` | `CRUMBLINE_CONFORMANCE pass=127 fail=0`; `CRB1 171/171` |
| `test-tensor-no-hooks` | `0` | `PASS` | Pure OM-2 tensor sources clean; no C test hooks |
| `seed/qualification/om2/c2_profile.om` rebuild of `manifest-c2-1.0.0.txt` | `0` | `PASS` | Rebuilt 5,876-case C2 manifest matches `732d46879537e935929e9fca738bb275cea86a5fd6913d9de5b511cfe409d294` byte-for-byte (replaying the 5,876 AArch64 ELFs is `NOT_RUN` on x86-64) |
| `test-numeric-om` (`src/omega_numeric.om`) | `9` (make `2`) | `FAIL` | Compile error `9` at line 515 (`ffma` is AArch64-only: `xtarget != 0`) |
| `test-tensor` (`src/tensor/*.om`) | `25` (make `2`) | `FAIL` | Compile error `25` at line 156 (`emit` is AArch64-only: `tgt=x86linux`) |
| Time Portal `seed/ng/ngrun.om` + `gate_replay.om` | `9` / `104` | `FAIL` | `ngrun.om` fails compile (`error 9` at line 2937: `ffma` is AArch64-only); `gate_replay.om` Stages 1–4 pass on x86-64, Stage 5 fails (`rc=104`) without `ngrun` |
| `test-turing` (`tests/turing/test_turing.om`) | `124` (timeout) | `NOT_RUN` | Compiles cleanly to x86-64 ELF (`turing-field --spec-ids` passes in <1 s, exit `0`, 11 lines), but `test_turing` exceeded timeout (>57 s repeating reads of `ma3_bench_run{1,2}.json`) |

### 5.3 Full `tests/gates/*.gate` Manifest Classification (95 manifests total)
- **`PASS` (2):** `omega-zero-disk-secrets.gate`, `omega-evidence-immutable.gate`.
- **`BLOCKED_HARDWARE` (20):** 11 `gb10` + 2 `host, gb10` silicon gates (no NVIDIA GB10 GPU); 7 `aarch64, bare_metal` Spark gates (require bare-metal Cortex-X925 + A725 cores).
- **`BLOCKED_OPERATOR` (2):** 2 `host, operator` gates (e.g., `omega-gpu-prefill-modelshapes.gate`).
- **`NOT_RUN` (71):**
  - Missing sibling checkouts (`../physics`, `../aienos`, `../omega-bridge`, `../aien-train`, where `tests/gates/run.sh` exits `3`): `base`, `gpu-tgemm`, `gpu-tern`, `visor`, `runtime`, `argus`, `bw-hazard`, `atomf32-probe-host`, `gpu-decode-graph`, `gpu-prefill-host`, `gpu-attention`, `sm121dis`, `gpu-libm-free`, `m5`..`m19`, `rx-host-reference`, `faculty-arm`, `om-units`, `orig4-shadow`.
  - AArch64 Linux native `seed/out/omc` and/or missing external oracles (`lean`, `spirv-val`, `PoCL`, `bwrap`, `qemu-x86_64`): `seed`, `irwasm` (`uname -m == aarch64`), `irspirv` (`uname -m == aarch64` + `spirv-val` + PoCL), `trinary` (`lean` missing), `gpu-amd*`, `gpu-units`, `gpu-driver`, `gpu-runtime`, `gpu-checks`, `bridge-cuda`, `bridge-nvml`, `shlib`, `tilelab`, `trace`, `tracecli`, `security758`, `native`, `arboris`, and retired C-file gates (`numeric-transc*` where `tests/test_omega_transc.c` is retired).

---

## 6. Cleanliness Verification
- Zero tracked files modified, renamed, or deleted (`git diff --stat` is empty; `evidence/`, `.aien/`, `tests/gates/`, `.github/workflows/`, `seed/out/`, `seed/omc/` untouched).
- All build and log outputs reside under gitignored `build/verified/gates/`; all `/tmp` scratch directories created during this audit (`/tmp/uxl-level2-*`, `/tmp/omega_*`, `/tmp/turing_om_*`) have been removed.
