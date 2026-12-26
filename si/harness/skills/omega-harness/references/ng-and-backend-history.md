# Omega Harness: Seed Tools, NG Compiler & Backend History (2026-10-26 to 2026-11-11)

### Seed tools and target directories landed on omega-mv main (checked 2026-11-05)

All of the following are on omega-mv at the harness pin `9920aab1` (omc `be8c5130…`) and on main `d3d1b1bc` (omc `b4f45121…`), except DDC650, which is on main only. Each line names the gate and what was observed on the Spark host (Linux AArch64, `nice -n 19 taskset -c 0-9,15-19`) on 2026-11-05. Host and oracle results are not hardware qualification.

- **`seed/equiv/irequiv.om`** (#826, landed in train r2 #972 `f5c9bd89`): exhaustive equivalence of two OSC IR v1 scalar functions, the way to prove a small-domain refactor. Build `seed/out/omc < seed/equiv/irequiv.om > irequiv`, feed it the IR of a unit (`{ printf 'ir\n'; cat unit.om; } | seed/out/omc > unit.ir`), then `./irequiv check A B < unit.ir`: `EQUIV PASS … checked=N differing=0` or `EQUIV FAIL … first=…`. `check` needs identical signatures and at most 24 parameter bits. `sample A B N SEED` prints `NOT_A_PROOF` and exits 10 even on agreement; running out of fuel (16777216 instructions per evaluation) prints `EQUIV INCONCLUSIVE` and exits 6, never PASS. `sh seed/equiv/gate-irequiv.sh` at `9920aab1`: `CONFORM native rows=140 equal=140`, `GATE-IREQUIV PASS`. The result is about the IR, not the AArch64 words the native path emits. The IR-mode cast gotcha (`ret ulong sub c 48`, error 7) is fixed since #967; see `omega-encoding` section 1.
- **OMEGA-TRACE and OMEGA-TRACECLI** (#608/#610; `tests/gates/omega-trace.gate`, `tests/gates/omega-tracecli.gate`; `tests/gates/run.sh trace|tracecli`). `seed/trace/segment.om` is a library unit (no `main`; concatenate it in front of a program) for trace segment format v1: a 16-byte `AITR` header, 64-byte records with a 52-byte payload and a CRC-32/IEEE per record, at most 4096 records, torn-tail recovery that keeps the valid prefix and quarantines the damaged file as `<segment>.bad`. `seed/trace/tracecli.om` is the read-only inspector. Observed: `sh seed/trace/gate.sh` → `PASS trace 71 checks, 4/4 mutants caught`; `sh seed/trace/cli-gate.sh` → `PASS tracecli 28 cases, mode-0000 refused, 4 mutants caught`.
- **Packed-list runtime ingress** (#959, in `seed/qualification/security673/`): `packets.cases` and `packets-mutant.cases` are OM-2 case files and run under `seed/qualification/om2/gate.om`, not `gate669.om`. `sh seed/host/check.sh` runs both; the mutant file must give `OM2GATE FAIL cases=3 pass=0 fail=3 …`. Observed at `9920aab1`: `OM2GATE PASS cases=60 pass=60 fail=0 invalid=0 not_run=0` and `PASS packed-list ingress: hostile packets refused; size, count and exact-length mutants detected`. The whole `check.sh` exits 3 because `contract C parity` is NOT_RUN without its comparison oracles. The packed-list rules are in `omega-encoding` (formats the pin defines).
- **`seed/nki/irnki.om`** (#854): OSC IR v1 single-op u32 elementwise functions to AWS NKI kernels at the `nki.isa` level (the lowest level AWS documents publicly) for trn1/trn2/trn3. Refusals: 24 UNSUPPORTED_OP (div, rem, shl, shr), 25 UNSUPPORTED_TAG, 29 NOT_ELEMENTWISE, 20-28 as irwasm, 30 USAGE, all before the first stdout byte. `irnki f32` retypes u32 lanes to float32 (add, sub, mul only). `sh seed/nki/gate-irnki.sh` needs `NKI_ORACLE_DIR` from `seed/nki/setup-oracle.sh` (`nki.simulate` 0.7.0 under qemu-user 10.0.13; the host qemu 8.2.2 crashes); without it it prints `NOT_RUN NKI_ORACLE_DIR unset…` and exits 3 (observed). Status: IMPLEMENTED, EXERCISED on the simulator per its README, Trainium/Inferentia NOT_RUN. The NKI compiler is a private beta and `neuronx-cc` needs an AWS account.
- **`seed/stablehlo/irstablehlo.om`** (#852, Google TPU path): `irstablehlo N FUNCTION < unit.ir > module.mlir` lifts one one-block scalar function elementwise to a StableHLO `@main` over `tensor<NxT>`; refusals exit 20..30 with empty stdout. Oracles IREE 3.13 (llvm-cpu) and the XLA CPU PJRT client (jaxlib 0.12.0.1) are interop oracles; without them the gate prints `NOT_RUN requires iree-compile oracle` and exits 3 (observed). Omega's signed overflow trap has no StableHLO form (Omega exits 101, the oracles wrap). libtpu is closed, so StableHLO is the lowest level Omega writes; any TPU run is NOT_RUN.
- **`seed/tensix/`** (#851, Tenstorrent): the unchanged `seed/rung2/asm2.bin` with the table `rv32im.tbl` (registers written as numbers), and `irrv32.om`, which lowers the IR of a `(uint,uint)->uint` unit (CONST/MOV/BIN add,sub,mul,and,or,xor/RET) to an RV32IM elementwise kernel and refuses div/rem/shl/shr with exit 24. `sh seed/tensix/gate-tensix.sh` observed: irrv32 output byte-identical to the asm2 `vecadd.bin`, GNU/LLVM objdump and qemu-riscv32 checks PASS, mutants caught, `RESULT NOT_RUN (9 checks could not run; nothing failed)` because the pinned ttsim v1.15.0 libraries are absent; exit 3. No Tenstorrent card was touched.
- **om/tls fuzz harness** (#849, `om/tls/test/fuzz/`): `fz_*.om` targets plus `run.sh` stages `build replay plant fuzz cmin triage service`. A trap exits 100+code, so any input exiting ≥100 is a crash (AFL++ `AFL_CRASH_EXITCODE=101-114`); campaigns use AFL++ v4.40c `qemu_mode` (`-Q`) with CMPLOG (`-c 0`), and the planted-defect control `fz_plant` must trap natively (exit 103) and be found blind. `run.sh` refuses the X925 cores 5-9 and 15-19 and more than 2 workers. Observed at `9920aab1`: `OUT=… sh om/tls/test/fuzz/run.sh build replay` built 8 targets and printed `replayed 309 inputs`, `fails=0`; `fz_plant` exits 103 on `\0OMFZ` and 0 on `\0OMFY`. The fuzz and plant stages were not run here.
- **om/tls units since train r3 `4376c211`**: `om/tls/build.sh` concatenates `sha2 hkdf drbg x25519 sha3 mlkem chacha aesgcm ec ecdh rsa x509 rev fips tls`. `tls_init c hostname flags`: flag 1 offers ALPN http/1.1, flag 4 is approved-only mode (HMAC_DRBG, NIST-approved algorithms only), flag 8 checks stapled OCSP with must-staple (`om/tls/README.md`).
- **DDC650** (#650, `seed/qualification/ddc650/ddc.om`, merged `a48b6041` in #952): diverse double compilation of `seed/omc/omc.om`. Route S rebuilds from `seed/rung4/om4.bin`; route I interprets the source with `omega_ref` built by GCC from `tools/omega_ref/omega_ref.c` at `190130b7`. Status: PROPOSED gate, host EXERCISED, not in any manifest, not QUALIFIED, and not a trusting-trust cure: same host, kernel and CPU; the oracle is project-authored; other OS/architecture routes are NOT_RUN. Observed on main `d3d1b1bc` with GCC 13.3.0 (Ubuntu 13.3.0-6ubuntu2~24.04.1), using the README's run command: `VERDICT DDC650 PASS` (self-regeneration, `stage2 == BIN`, `ref == BIN`, `stage2 == ref` and the NOP sensitivity mutant all PASS), BIN `b4f45121…`.

### SPIR-V OpenCL Kernel backend

`seed/spirv/irspirv.om` in [omega-mv #804](https://github.com/aien-dev/omega-mv/pull/804)
is a handwritten Omega backend for the same OSC IR v1 scalar subset as irwasm.
Source exercised on 2026-10-26:
`4ad014ed3342e202e4fdb1d31b38b8e6f2e0a117`, compiler
`befb8199db8c4bca188a494dfaac2a6f0ee5c36fcea11188c75666c55fce8a1d`.
Merged as `3a10bd29fb7debdcf2c8f5cb58680cc74cb5b1f3`; compiler pin unchanged.

- Read `docs/SPIRV.md` before using the ABI. The output is SPIR-V 1.0, Kernel
  execution model, Physical64/OpenCL memory model, not Vulkan Shader SPIR-V.
  Each original function is a kernel with two global ulong pointers: input
  scalar slots and output `[canonical_result_bits, native_status]`.
  Launch one work item; success status is zero, traps retain `100 + trap`.
- Run `nice -n 19 ionice -c3 sh seed/spirv/gate-irspirv.sh` with
  `SPIRV_VAL` and `POCL_LIBRARY` (absolute trusted PoCL shared-library path).
  The library selection is compiled into the C host, which overwrites inherited
  vendor settings and disables layer discovery before any OpenCL call. It does
  not inspect and reopen an environment-selected ICD manifest.
  The C host is the explicitly requested verification/demo interface to OpenCL,
  never a translator dependency. LLVM is inside the PoCL oracle, not the Omega
  emission path. Validate before executing: the external reader can abort on
  malformed IL, and a nonzero host exit must remain an oracle failure.
- Source-bound CPU evidence: 129 original native/PoCL exact matches, including
  29 traps; 8 supplemental nested-call cases; 3 demo cases; reordered CFG
  regression; 16 byte-identical repeat translations; 17 spirv-val acceptances
  including the valid arithmetic mutant; 16 named refusals with empty stdout.
  The add-to-sub mutant completes successfully but the parity checker exits 1
  for exactly one mismatch. API/setup faults use exit 2 and cannot satisfy it.
  Full logs, per-case tables, raw artifacts and toolchain ledger are retained in
  `evidence/IRSPIRV/20261026-4ad014ed3/`. Host controls also prove inherited
  discovery is ignored and missing/unconfigured libraries fail closed. A separate
  file access trace of the demo host shows no GPU device or system OpenCL
  vendor/layer directory accessed; its public copy redacts home paths.
- Exercised oracle versions: PoCL 7.2 at
  `888c9774b94590fff1afef003154ca2c0ea66605`, LLVM/clang 18.1.3,
  SPIRV-LLVM-Translator 18.1.8, SPIRV-Tools v2025.1, ocl-icd 2.3.2.
  The gate uses `spirv-val --target-env opencl2.1`. Ubuntu PoCL 5.0 lacked IL;
  a user-space SPIR-V-enabled PoCL build was required.
- Non-v1 IR, floats, arrays/memory, vectors, atomics, barriers and host/device
  words are explicit refusals. Contract strings remain metadata, not runtime
  contract checks. No DPC++, Level Zero, GPU or Alpha qualification is implied.
  The standalone acceptance gate is not wired into protected gate manifests.
- Pending, not merged: the E1 open-math SPIR-V tier
  ([omega-mv #889](https://github.com/aien-dev/omega-mv/pull/889) plus the
  stacked [omega-mv #901](https://github.com/aien-dev/omega-mv/pull/901); rechecked
  2026-11-04: #889 open draft at `916a082a9`, conflicting with main; #901 open draft at
  `cec8601dc`, based on #889's branch) adds an NDRange ABI: work item `g` reads
  `inputs[g*P + j]` and writes `outputs[2g]`, `outputs[2g+1]`; `g = 0` is the
  single-call ABI above. `opencl-host --sweep MODULE.spv KERNEL START COUNT`
  launches a one-parameter kernel over `START..START+COUNT-1` and prints the low
  32 bits of each result; any nonzero status fails. Large IR-mode units need the
  #889 candidate compiler (sha256 `2cf38551…`, fixpoint stage1 = stage2 =
  stage3; not the pin): per function 480 registers (each distinct literal takes
  one), 512 blocks, 4096 instructions, 480 names, 64 open blocks, error 14 over
  them. The guide-pin compiler (omega-mv `9920aab1`, and unchanged at main `d3d1b1bc7`:
  `global ir_rty uchar 64`, `ir_cty 32`, `ir_bord 32`, `ir_ok 256` in `seed/omc/omc.om`,
  read 2026-11-04) stops at 64 registers, 32 literals, 32 blocks and 256 instructions.
- Checked conversions trap on the device exactly as on the host: `ulong` of a
  negative `long` returns status `105` (trap 5). Mask on the signed type first
  (`kq = and add k qoff 3`, then `q = ulong kq`); converting first and masking
  after traps for every negative `k`. Sampled PoCL parity found this in the E1
  trig quadrant. Host check with omc `2c824805…`, repeated 2026-11-04 with the guide-pin omc
  `be8c5130…`: `q = ulong add k 1` on `k = -5` exits 105; `kq = and add k 1 3` then `ulong kq`
  exits 0.

### Developer kernel template (frozen GitHub history, CPU only)

[aien-dev/omega-kernel-template](https://github.com/aien-dev/omega-kernel-template) was the
public on-ramp for this backend. It is frozen GitHub history since 2026-11-07 and has no Radicle copy in
the hive Radicle registry yet, so do not create repositories from it and do not cite it as available.
The record below describes it as it stood: a developer created a repo from it
(`gh repo create my-kernel --template aien-dev/omega-kernel-template --public --clone`), edited
`kernel.om` and `reference.py`, and pushed. A free `ubuntu-24.04-arm` Actions job then fetches the
pinned omega-mv `omc`, `irspirv.om`, `opencl-host.c` and `parity.py` (commit `369dbc96`, sha256 in
`toolchain.lock`), runs every case natively on AArch64 and as SPIR-V on a PoCL 7.2 CPU device built
by the repo's own `toolchain.yml`, compares with `reference.py`, and uploads an
`omega-kernel-receipt` artifact (`receipt.json`, `SHA256SUMS`).

- Evidence: `main` run 40426781699 PASS 138/138; negative control `demo/wrong-kernel` (overflowing
  average) run 40426783628 FAIL 20/138. Rerun 2026-10-31 by workflow_dispatch: `main` at `02050226`
  run 41196263282 PASS 138/138, `demo/wrong-kernel` at `d26761f0` run 41196264947 FAIL 20/138.
  This is CPU-EXERCISED evidence only: no GPU, sm_121 SASS or CUDA++ path runs, and the receipt
  says so in `not_run`. The template still pins omega-mv `369dbc96` (omc `2c824805`), not the
  general compiler pin above.
- When omega-mv changes `omc` or `seed/spirv/`, a template pin bump needs a passing template run
  first; the PoCL asset changes only through `toolchain.yml`, whose self-test must pass.
- Its `tools/check.sh`, `tools/fetch.sh` and `tools/cases.py` are INTERIM host glue whose successor
  is an Omega conductor unit.

### Aienux SMMU probe event qualification (path 1)

- Merged: [aienux#469](https://github.com/aien-dev/aienux/pull/469) landed on main
  2026-10-30 as `dfdd5a72bbc30c05aa32da79f63f460e763d18b9` (exercised source
  `7d555ade734bd56787d4bfd477caa0e79d0a1134`, 2026-10-28). It adds
  `CK_B7B_PROBE=1 CK_B7B_EVENT_READOUT=1`. It prints all SIDs/raw event words,
  every accepted RMR identity exception, and a bounded final drain of each
  already-live SMMU queue before the final report; overflow/pending and
  inactive/failed instances are explicit. No event is not proof of no DMA.
- Exercised commands (on the source 2026-10-28, rerun 2026-10-31 at `dfdd5a72`):
  `make -C native/kernel test sanitize`,
  `make -C native/kernel iort-mutants smmu-l2-mutants`, and
  `bash scripts/qemu_ck_b7b_probe_test.sh` with `--self-test`, no flag,
  `--positive`, and `--events`, all exit 0. The new events mode observes actual
  emulated NVMe out-of-window DMA, matches decoded SID/address, intact canary
  and recovery read. DROP_EVENT is killed; missing/wrong-SID/wrong-address
  event, overflow and pending controls fail as required.
- A fixture-provisioned full hardware-staging-format artifact is **NOT
  boot-admissible**. Prerequisite 0 is the owner's actual public-key/machine
  identity ceremony; never generate substitute material. The non-staging
  core-only probe requires no Store identity, retains probe/readout code, and
  excludes device/security/Store stages; it is not the combined input/witness
  physical candidate. No staging gate was relaxed.
- Physical GB10/HDA0 faults and GPU DMA/cache visibility/recovery are NOT_RUN.
  The designed GPU test requires a native capability-bound map/submit,
  system-visibility fence, uncached completion and verified-quiesce endpoint;
  a Linux/VFIO protocol simulator does not supply it. Follow aienux
  `docs/campaigns/B7B-PHYSICAL-BOOT-PREP.md` at `dfdd5a72` or later and fresh operator
  authorization. This guide is not permission to stage, stop a service or boot.

### Path 3: bounded seeded Omega NVMe read protocol

Merged: [aienux #472](https://github.com/aien-dev/aienux/pull/472) landed on main
2026-10-30 as `aab6de6d4df4b4d99e764e91303a13d10684f5fe`; its confinement-retention
[fix #470](https://github.com/aien-dev/aienux/pull/470) landed as
`2b77170de9693a3204b65dff059e24c2cdecc197`. `native/disk` at the merge commit is
byte-identical to the exercised source `62393fb2ab03766c4be0273a1388af6d2f7247f8`.
This is HOST/QEMU EXERCISED, not physical qualification, a bootable storage stack
or a TRUST-1 Gate 7 pass.

- Use the existing driver compiler pin: omega-mv
  `397e67040fb74853c6814097fe02ae4e1ebd6f66`, omc SHA256
  `bcfa582892afca8f65e551fe56867d918d86e84540c7381be8fa9ef18d0cf0f6`.
  This compatibility pin does not replace the general compiler pin above.
- From aienux at `aab6de6d`, run `sh native/disk/tests/omega_nvme_test.sh`,
  with `AIEN_OMC` set to the absolute pinned compiler and
  `OMEGA_NVME_EVIDENCE` set to a new absolute evidence directory.
  Observed exit 0 (2026-10-28 on the source, rerun 2026-10-31 at `aab6de6d` with an omc
  rebuilt from seed at that pin): 37 host cases, seven killed guard-removal mutants and ten
  disposable-QEMU cases. The C driver is the independently compiled data oracle;
  the hosted C/QTest relay performs raw memory/register accesses, not the NVMe
  protocol. QEMU 8.2.2 and GCC 13.3.0 are verification-only dependencies. Any other
  compiler is refused before a case runs (`compiler pin mismatch`, exit 2).
- The Omega code owns Identify/manifest parsing, bounded queues and PRPs,
  head/tail/phase wrap, CID/SQID/SQ-head correlation, successful copy-out and
  fail-stop DMA retention. The central opcode guard refuses writes and other
  IO commands; removing it makes a hostile Write reach the model and fails
  the negative control. Identity, extent, format, completion and timeout
  refusals remain separately exercised.
- See `native/disk/tests/omega_nvme_receipt.txt` and
  `native/disk/OMEGA_NVME_READ.md` for hashes, manifest layout, reuse search,
  native adapter contract and the exact measurement-first physical procedure.
  The volatile/MMIO, DMA coherence/lifetime, timer and ownership adapter is an
  explicit integration prerequisite, not an excuse to call the C kernel binder.
  The existing binder reaches a write/flush/restore probe and is not read-only.
- Physical execution stays NOT_RUN until that adapter is exercised and the
  operator approves the exact device/namespace/extent, recovery/evidence media
  and service downtime. Do not open the live root block device or transfer its
  controller while Linux owns it. Capture latency/throughput before any tuning;
  host/QEMU results are not SSD measurements or hardware safety evidence.

### CUDApp portable backend (CUDApp#138, merged `0c782c44af`)

Paths below are on CUDApp main (present at `cc0908bdc0`).

- Target status lives in one place: `backend/targets.om` (`targets doctor`, printed by
  `make doctor OMC=/abs/omc`). Only the GB10 (sm_121) is SUPPORTED. Every other GPU row (other NVIDIA
  generations, AMD gfx9-12, Intel Xe, Apple, Qualcomm, Arm, Imagination, Broadcom, Vortex) is PLANNED,
  hardware NOT_RUN. PoCL and lavapipe rows are HOST-ONLY CPUs, never GPU evidence.
- `targets load FORMAT FILE [ENTRY|gfx]` is the `ob_code_load` admission check (SPIRV_CL, SPIRV_VK,
  AMDGPU_HSACO, SM121_RAW; MSL_SOURCE/AARCH64 refused as PLANNED, CUBIN reserved).
- FP32 SPIR-V comes from `backend/spirv/emit.om` (hand-built words; omc IR mode has no floats until E3,
  omega-mv#883), unlike the scalar-ulong irspirv above. Its CPU launcher is migration-pending C until
  E2 (checked shared-library calls, omega-mv#888).
- The gfx1151 HSACO on CUDApp main is an LLVM ORACLE fixture for the loader, not an AMD encoder.
- Gate: `make test-multitarget OMC=…` with negative controls; receipts
  `evidence/MULTITARGET-20261027T0638Z/` (host EXERCISED, 63 checks, CUDApp `0ec44766`). Never say a
  vendor is "supported" or "runs" from these host runs.
### Omegese GPU kernels (sm_121), PENDING omega-mv #885

This section stays pending until [omega-mv #885](https://github.com/aien-dev/omega-mv/pull/885) merges. It was exercised on its branch `c1/chip-fix` at
`e83c740c75ec3b534eef97ce3118c13f0fa65338` plus the evidence commit `8c66c1853`, and again at
`67d228d265439be346c85aca28bf753f0bc05241` (evidence and docs in `a9835368f`). Rechecked 2026-11-04:
#885 is open, draft and conflicting with main at head `c996a235a` (main merged in 2026-10-30, CodeQL
fixes in the `osc_gpu` tests, `.om` ports pinned to omc `62775d2a`); the results below were not
rerun at that head.

- Read `docs/omegese/GPU.md` before writing a kernel. It covers the kernel form, words, float rules,
  MUFU, shared memory and `sync`, the checker2 rules, and the launch checks in s11. The one encoder is
  `src/omega_blackwell_codegen.h`, and the launcher is `src/omega_osc_launch.c`.
- MUFU (`exp`, `inv`, `inv root`, `root`) is deterministic, but its results are not correctly rounded.
  A denormal input counts as zero. A result that should be denormal becomes a zero of the same sign,
  measured on the GB10 on 2026-10-22. A host reference has to state its tolerance before the run.
- Host: `make test-osc-gpu`. checker2 accepts 13 kernels and refuses 15 broken ones, each for its
  expected reason. The run has 1308 checks, and all 8 backend mutants are caught.
- Chip: `make test-osc-gpu-chip`, under the GB10 lock and the operator's GPU procedure. The green
  run at 2026-10-27T02:55:39Z was 645 checks with 0 failed, `om_vadd`/`om_gate`/`om_gemm`/`om_attn`
  included. The red control, `OSC_GPU_MUTANT=1`, fails 8 checks. Logs are in
  `evidence/omegese-gpu/chip-20261027/`.
- Wire format: GPU kernel units are OSC IR version 8, with kernel opcodes 40..46 (GPU..MAD). 30..39 are
  refused and ATOM is 47 (Determinism lane). #525 keeps v6, and v7 is the memory profile. Tags 13/14/15
  (F32/GVIEW/GEDIT) depend on the version: tag 14 is GVIEW in v8 and f64 in v7.
- Seeded `.om` ports in `seed/oscgpu/` (`oscir.om`, `gpu*.om`, `c2*.om`, built with the pinned
  `seed/out/omc`) stop at BlackwellIR. Register allocation and encoding stay in C, and the C stays the
  production path and oracle. Host: `make test-om-ports`. Run it once per tree, because two makes clobber
  `build/osc_gpu/om`. At 67d228d26: oscir n=6054 diff=0, checker2 21627 cases differ=0, lowering
  n=26556 diff=0, OMBYTES 119/0. `OSC_GPU_OM_DIR=<dir>` (from `tests/osc_gpu/om_build_all.sh`) makes
  the chip test launch the `.om` bytes. The GB10 run on 2026-10-27T16:30:40Z had 645 checks, 0 failed,
  OMBYTES 13/0, and the red control failed 8 (`evidence/omegese-gpu/chip-20261027T1630Z-om/`).
- The 35B gate swap (omega-mv #886, `AIEN_OMEGA_Q36_OMEGESE_GATE=1`) was EXERCISED on the GB10 in an
  authorized exclusive window on 2026-10-27T16:34Z (`evidence/omegese-gate-lever/golden-20261027T1634Z/`).
  Green: 8/8 cells PASS with `omegese gate on (code sha256 fabdfc55)`. Red, with the gate mutated to
  a*sigmoid(-g): 6/6 RED-OK. It is a draft, not merged. q36-extra loads only when the owner-only marker
  `~/.local/state/aien-coordinator/q36-live-down-for-tests` (mode 600) exists. That marker is the
  coordinator's to create, and a refused load is NOT_RUN, not FAIL.
- `make test-checker2-owner-receipt` fails with UNTRUSTED_CHECKER on #885 because checker2's identity
  changed. Drake's YubiKey re-sign is needed (BLOCKED_OPERATOR).

### ΩIR, Omega NG's intermediate form (`ng/ir-rand` and `ng/opt-licm` MERGED on omega-mv main)

`ng/ir-m0` (`ee070853`) and `ng/ir-ngrun` (`f73dc66d`) are merged on omega-mv's Radicle main
(`99a40bb3`, `3c2ebe4d`). `ng/ir-rand` (`f9761347`) followed as `56b317ac` (2026-11-10). `ng/opt-licm` (`ea8914fd`, stacked on `ng/ir-rand`)
followed through factory bay 2's trial merge `0dcf3bd3` and `ham/ng-opt-phi-2` `4aa88148` (plus the PHI pass `a0003fd7` and bay 14's fix `f67a37e4`), merged into main `f71942bb` as `2239dccd` (bay 1 VERDICT MERGE) (Hive NG lane ng-ir; Radicle, GitHub writes suspended since 2026-11-07).
Exercised at local heads `f9761347c` (`ng/ir-rand`: `39f04efc` with factory bay 8's review fix and
main merged in) and `ea8914fdb` (`ng/opt-licm`: `854d8152` with factory bay 4's fix, `ng/ir-rand`
merged, the convergent-op fix, and the workflow file back to main's; the CI timeout for its long
gate is the separate workflow branch `ng/ir-ci`), both on Radicle main `408c76b7`, omc `0f2de851…`. On 2026-11-10 at `9255b45f` (omc `6d1b1cf5…`) `gate-ir` printed `NGIRGATE PASS cases=188`. Radicle main was then `0158ce88` (omc `564c5835…`, checked 2026-11-10T15:44Z; main is `c106bae0`, omc `f4fa7951…`, since 2026-11-10T19:21Z, and `gate-ir` is NOT_RUN there): `f9761347`, `ea8914fd`, `0dcf3bd3`, `a0003fd7` and `f67a37e4` are all on it, and `gate-ir` at `0158ce88`, built and run with main's own omc, printed `NGIRGATE PASS cases=226` (exit 0, 2759 s on one Spark core, Linux AArch64, 2026-11-10T16:30Z).

- Spec: `seed/ng/IR.md`. One binary form (`OSC1IR` v9, tag `omega.ng.ir.v1`) for CPU and GPU
  kernels; SSA values with block parameters; an ordering token that every check, effect and exit
  consumes; checks (`chk.*`) are the only ops that trap; every memory access is covered by a
  dominating `chk.bounds`/`chk.slice` or a fact. A unit is a program with exactly one export of no
  parameters and result i32 (D11, refusal ENTRY exit 30).
- `seed/ng/ngcheck.om` is the validator: `ACCEPT <sha256> fns= blocks= ops=` or
  `ngcheck: CLASS at OFFSET`, exit 10..30 (IR.md s11). `ngas`/`ngdis` (`ngtxt.om` + `ngas.om`/
  `ngdis.om`) convert the one canonical text form (IR.md s10) and binary. Every reader refuses input
  over 16777216 bytes as LIMIT at 16777216 (they read one byte past the buffer); the text tools hold
  65536 of each table (types, globals, functions, blocks, parameters) and refuse more with LIMIT
  (`ngas: limit at line N`). STRUCT elements are storage-only: reach per-record data as a STRUCT of
  ARRAY fields (IR.md s7.5).
- `ng` reads its mode line (`@ng ir-copy`) apart from the payload; the payload starts at `i_in`
  offset 0, and refusals print `ng: refused class C at OFFSET` (offset in the payload).
- `seed/ng/ngrun.om` (branch `ng/ir-ngrun`) is the reference interpreter of IR.md s7:
  `cat seed/ng/src/ir.om seed/ng/ngrun.om | seed/out/omc > ngrun`, then `ngrun FILE.ir [STEPS]`. Exit status
  = the entry's result, a failing check exits 100 + code, unsupported ops (vectors, tiles, kernels,
  fma, fmath, f16/bf16/fp8) exit 125 with one stderr line. On `ng/ir-rand` its own limits never use
  100..114: STEPS executed ops (default 2^36) end with `ngrun: step limit at OFF` and exit 124, an
  element outside its REF/SLICE object with `ngrun: access outside storage at OFF` and exit 126. Its
  exit status means something only for a unit ngcheck accepts. Diff a back end's output against it (D9).
  It reads through `src/ir.om`, as `ng` does, so a fault in that shared reader shows only in the gate's
  run pairs (ngrun against omc on the same program in Omega), not in a back-end diff against ngrun.
- `seed/ng/ngrand.om` (branch `ng/ir-rand`) writes random units ngcheck accepts by construction (the
  D9 differential source): `cat seed/ng/src/ir.om seed/ng/ngrand.om | seed/out/omc > ngrand`, then
  `ngrand SEED > u.ir`. Every choice is a tape byte and byte 0 is the smallest choice, so
  `ngrand shrink SEED STATUS OUT CMD [ARG...]` minimizes a unit while `CMD ARG... OUT` exits STATUS
  (OUT.tape replays it with `ngrand tape FILE`; the predicate runs at most 20001 times). No floats in v1. On random units ngrun has no second
  oracle (several ops ngrand emits have no run pair), so a back end's mismatch judges both sides.
- `seed/ng/src/opt.om` (from `ng/opt-licm`; on omega-mv main it is the third row of `ng.units`: ir, front, opt, a64, main) is the
  optimizer: `@ng opt` rewrites a unit (preheaders, bounds-check elimination to `fact.inbounds`
  origin 1, LICM of class P ops, loop rotation; IR.md s15.1) and `@ng opt-count` prints
  `opt fns= loops= inloop=A->B bce= hoisted= merged= rotated= preheaders=`. LICM never moves the
  convergent ops `sync`, `shfl`, `mmald`, `mmast`, `mma` (IR.md s7.12), and adds a preheader only
  within the IR.md s12 limits. No speed claim: the gate checks ngcheck ACCEPT after opt, ngrun before
  == after, a fixed point, and the opt-count row pinned on each `O NAME ROW` / `L NAME ROW` case line.
  On omega-mv main opt also removes redundant block parameters (PHI pass, `a0003fd7`, fixture o-phi) and repeats PHI, BCE
  and LICM to a fixed point (`ba072f52`, fixture o-phi2); both commits are ancestors of `0158ce88`.
- Gate: `cat seed/ng/sha256.om seed/ng/gate-ir.om | seed/out/omc > gate-ir`, then
  `gate-ir seed/out/omc SCRATCH` from the repository root: `NGIRGATE PASS cases=135` on `ng/ir-m0`,
  `cases=164` on `ng/ir-ngrun`, `cases=188` on `ng/ir-rand`, `cases=217` on `ng/opt-licm`, `cases=226` on omega-mv main `0158ce88` (about 40 to 46 min on one Spark core, most of it the L kernels) (R cases: `x-NAME.oir` under ngrun
  against `x-NAME.om` compiled by omc, exit/stdout/stderr equal at exact trap boundaries; N cases:
  `n-NAME.oir` under ngrun alone with STEPS 1000000, for semantics Omega cannot state). It
  compares whole output lines (the
  ACCEPT witness with counts from the fixture text; each tool's exact refusal line, empty stdout),
  runs `ng ir-copy` on every unit, generates inputs at the capacities, checks that ngbuild refuses a
  wrong pin, and counts a mutant kill only when its named check fails and its pattern occurs exactly
  once: ngcheck typing, witness prefix, class name, ten ngrun mutants (fuel, rem MIN/-1, u64
  chk.add/chk.mul, chk.shl low side, conv low bound, chk.bounds e = 0, narrow neg, depth cap, step
  limit one op late), ngrand token edge, and on `ng/opt-licm` five opt mutants (load hoisted, check
  hoisted, merge ignoring imm, BCE one past its proof, `shfl` hoisted). From `ng/ir-rand` it also runs ngrand seeds 1..1000 (whole
  ACCEPT line, `ngas(ngdis(b)) == b`, ngrun ends cleanly) and one shrink; `ng/opt-licm` adds O/L
  fixtures (L: long kernels, tens of minutes). HOST_TESTED on fresh clones: m0, ngrun and the
  first ir-rand head on core 1, ir-rand `39f04efc` on core 10, opt-licm `854d8152` on core 11
  (2026-11-07); ir-rand `f9761347` and opt-licm `30790c85` (the code of `ea8914fd`) on core 19 (2026-11-09); CI NOT_RUN.
- The `ng` units are om2 (`at` is reserved; error 16) and are built only by
  `seed/ng/ngbuild.om` from the sha256-pinned list `seed/ng/ng.units`.
- MERGED (omega-mv branch `ham/ngbuild-self-4` `c9516b87`: `55c4b360` plus factory bay 2's review fixes and Radicle
  main `82e536e1` merged in; VERDICT MERGE by factory bay 5, 2026-11-10T04:27Z; on Radicle main as `80437313`, 2026-11-10T15:40:51Z, an ancestor of the example-gate pin `c106bae0`): ngbuild builds itself and
  every ng tool without `cat`. From the repository root:
  `seed/out/omc < seed/ng/tests/ngbuild/gate.om > GATE && chmod +x GATE && ./GATE seed/out/omc SCRATCH`
  (one omc input, no helper units; it first-births ngbuild, then ngbuild rebuilds itself from
  `seed/ng/ngbuild.units`), then `SCRATCH/ngbuild build seed/out/omc seed/ng/TOOL.units OUT` for
  TOOL in gate-ir, ng, ngas, ngbench (three units: `ngbench.om`, `sha256.om`, `bench/ngbench-sha.om`),
  ngbuild, ngcheck, ngdis, ngrand, ngrun. Rerun 2026-11-10 at `55c4b360`, omc `6d1b1cf5…`, Linux
  AArch64: 19 `PASS case` lines, `NGBUILDGATE PASS` (exit 0), and all nine builds `ngbuild: OK`
  (exit 0). Negative control: `ngrand.units` with one pin altered exits 3, `ngbuild: sha256 mismatch
  …`, and writes no output. Rerun 2026-11-10T20:33Z at main `c106bae0`, omc `f4fa7951…`, Linux AArch64:
  19 `PASS case` lines, `NGBUILDGATE PASS` (exit 0), tree clean after.

### ng arena and no-caps gate (source checked 2026-11-11)

At omega-mv `229f77bc`, ng has no fixed table capacities of its own. Input, names, functions,
calls, blocks, nesting cells, the ΩIR payload, output and globals, and a64's input-sized per-function
tables (including fixups) are regions of one 128 MiB arena, as in omc's arena implementation. Regions grow
and the arena compacts; a full arena is a defined refusal with an `ng-use` record, never truncation
or a table overrun (`seed/ng/src/ir.om` `ar_*`, `seed/ng/src/a64.om`'s per-function tables).
The record names the arena groups and what each held. Value nesting is still bounded by ng's own
stack at 32768 (`front.om` `fe_rdval`, error 14 on the value's line). a64 still needs ten arena
words per wire per function, plus liveness bitsets sized by blocks times wires divided by 64 (rounded up per bitset row); those costs can fill
the shared arena even when the front end accepts the source. ΩIR's own format limits remain
(`seed/ng/IR.md` sections 12 and 14); `ngcheck`'s separate reader is not ng's arena reader.

The earlier ng input/name/function/block/nesting/call/fixup table sizes are history, not refusal
thresholds for this implementation. In particular, a historical `ngcap` result does not establish a
current cap. The source's front gate now compares the formerly capped call cases normally.
The no-caps gate generates units far past the old tables, re-imposes each old limit as a mutant and
checks the usage alarm; the alarm measures growth rather than refusing a user's program.

Run the full ng acceptance set from the omega-mv root: ngbuild's gate and two byte-identical ng
builds; front-check, lower-scope, contract-scope and front-ir (`seed/ng/front/README.md`);
no-caps; gate-ir built through `seed/ng/gate-ir.units`; a64's gate and rgate; and the Mach-O bundle
(the commands in the surrounding sections). The additional no-caps command is:

```sh
cat seed/ng/sha256.om seed/ng/tests/nocaps/gate.om | seed/out/omc > nocaps-gate && chmod +x nocaps-gate
./nocaps-gate seed/out/omc OMC_SHA256 SCRATCH [NG]
```

`OMC_SHA256` is the actual oracle binary's sha256, `SCRATCH` must be new, and `[NG]` means an
optional ng binary, not literal brackets. Without it the gate builds ng through `ng.units` and runs
the mutants; with it the gate judges that binary and omits mutant builds (the old-ng negative
control). An incorrect oracle hash or existing scratch directory is INVALID, not PASS.
Observed 2026-11-11 on the Spark (Linux AArch64), fresh clone of omega-mv `e42a452a` with its committed
`seed/out/omc`, no NG argument: last line
`NOCAPSGATE PASS cases=31 fail=0 mutants=32 killed=32 controls=2 tripped=2 notrun=0`, exit 0. In the
same run, front-check printed `ngcap=0`.

Gate-ir's `G over n/x` rows now expect TRAILING (14) at byte 16777216, not the old capacity refusal:
the arena reader reads the whole unit and sees the extra byte. The `M a-fib 31` row keeps ngcheck's
LIMIT `23@28`, while ng lifts the globals-count cap and reads past it to NONCANONICAL `13@42`
(the third global's class is 5); the optional
NGEXIT/NGOFF fields pin that distinct verdict. These are reader contracts, not weakened checks
(`seed/ng/tests/ir/cases`, `IR.md` section 14).

### ng AArch64 back end (`ng/a64-m2`, `ng/slice-m1` and `ng/a64-rand` MERGED on omega-mv main)

Hive NG lane ng-a64. Heads to use (gated with the committed `seed/out/omc` of each head: `5f90edea…6df`
up to `2d2ce8f9` on base `943d955531b9`; `0f2de851…` once main `408c76b7` is merged in; Radicle main `a59a425b` carries omc `6d1b1cf5…`, 2026-11-10; Radicle main `0158ce88` carries omc `564c5835…`, checked 2026-11-10T15:44Z):
- `ng/a64-m2` `2d2ce8f98349` is merged on omega-mv main (Radicle `408c76b76f6c`, desk merge). It
  contains `ng/a64-m1-fix` `5720a78a` (the review fixes of `ng/a64-m1`, verdict MERGE). Do not pin
  `ng/a64-m1` `8a3680b0`: its verdict is MERGE_AFTER_FIX (tsum's expected value was not Omega's
  result, reserved encodings were accepted) and `5720a78a` replaces it. `ng/a64-m2` is the m1 work
  replayed on ng-ir's `ng/ir-ngrun` (`f73dc66d`, the reference interpreter ngrun) plus stack
  arguments, SLICE values, the ngrun differential and the step diagnostics.
- `ng/slice-m1` `b594fee3` (MERGED: an ancestor of Radicle main `0158ce88`, through `ng/a64-rand` below) is the Hive NG M1 integration branch: `ng/a64-m2` merged
  with ng-front's front end (`ng/front-m3` `536bbc83` first, then `ng/front-m5-main` `881bd22b`), so `ng.units` lists
  ir, front, a64, main and one `ng` binary carries the front end and the back end. Its
  `.github/workflows` equals omega-mv main's (gates run on the Spark; Actions do not run for us).
  ng-front's `881bd22b` is merged on omega-mv main (`1b128ae2`). `f59641f6` and `02742a8c` are
  superseded.
- `ng/a64-rand` `40883917` (MERGED) is `ng/slice-m1` plus ng-ir's `ng/ir-rand` (the random
  generator ngrand and the current ngrun) and rgate's random phase. It reached Radicle main through
  `ham/ng-a64-float` (`c901f8b5` merges the reviewed `40883917` onto main `a59a425b`; `ham/ng-a64-float-2`
  became main `f71942bb`, 2026-11-09); `b594fee3`, `40883917` and `6964c527` are all ancestors of main
  `0158ce88` (`git merge-base --is-ancestor`, 2026-11-10T15:44Z). `7e91cce0`, `d2b4d3db` and `d6a8306a` are superseded.

- Unit `seed/ng/src/a64.om` (second row of `seed/ng/ng.units` on `ng/a64-m2`: ir, a64, main; third row on `ng/slice-m1` and `ng/a64-rand`
  (ir, front, a64, main); fourth row on omega-mv main `0158ce88` (ir, front, opt, a64, main)); design `seed/ng/a64/DESIGN.md`. Every unit of `ng.units` belongs in an `ng` build:
  `main.om` calls `a6_mode`, so ir + front + main alone is omc error 3. Gates therefore build ng from
  the list (`ngbuild build`, or ng-front's `units:seed/ng/ng.units` source segment), never from a
  hand-written set of units. A file under another lane's directory is that lane's to change, even on
  an integration branch.
  `ng` reads a first line naming the mode: `@ng a64` compiles ΩIR to an AArch64 Linux ELF in omc's
  memory map (save pairs, D13 default), `@ng a64 split` the same with single saves, `@ng a64-enc`
  encodes an instruction case list. `main.om` asks `a6_mode` about the mode line (read through
  `ng_mlb`: an earlier unit cannot name a later unit's global, error 3) before its unknown-mode exit,
  reads the payload from offset 0, then calls `a6_run`. Refusals: the ΩIR reader's class (10..30);
  exit 5 with `a64: unsupported`, `immediate out of range`, `branch out of range` or `reserved
  operand value N`.
- Slice: integer ops, compares, select, conversions, control flow, calls with up to 64 arguments
  (IR.md s12; past the eighth machine argument they go to the caller's outgoing slots
  `[sp, 8j]`, read by the callee at `[sp + frame + 8j]`), checks 70..82 with their exact trap codes;
  memory on a REF to an ARRAY or a SLICE of bool or integers (load, store, alloca zero-filled per
  invocation, gaddr, len, slice, fill; globals at omc's addresses; frames below 16 MiB); a SLICE value
  is two allocated wires, address and count, moved together through block arguments and passed as
  two machine arguments; host words read, write, monons and realns (omc's clock_gettime sequence and traps),
  cpufence (DSB SY) and cpurelax (YIELD); liveness, linear scan over x0..x14 / x19..x27 with spills,
  frame with the x28 stack-floor check (trap 6), 64-byte aligned function entries, and the E loop
  shape (a self call whose result is added and returned becomes an accumulator loop). Not yet:
  STRUCT and VEC access, atomics, SLICE results of calls and select, `retv` of a SLICE (exit 5),
  other host words, floats,
  kernels. Stack depth is not semantic: trap 6 is compared only when both compilers trap.
- Front to back (rgate step 6, committed on `ng/slice-m1`): for 23 Omega sources (ng-ir's 14
  integer `x-*` run pairs and ng-front's nine integer bench kernels arith, branch, leafcall, fib38,
  fib40, isort, sieve, sort, matmul at full size) `ng` mode `@ng front-ir` must exit 0, ngcheck must
  accept its ΩIR, and `@ng a64` and `@ng a64 split` must both give omc's exit status, stdout byte for
  byte and stderr byte for byte, except that a one-line decimal stderr from omc (OMC-EFF-2: the
  kernel's elapsed nanoseconds, new every run) needs a one-line decimal stderr from ng. Float programs
  (x-float, linear: f64, Hive NG M4) must pass front-ir and ngcheck and be refused by a64 (exit 5);
  they are counted as refused, never as compared. Negative control: fib40's ng path against omc's
  build of `seed/ng/a64/tests/front/fib39.om` must be sound and differ in stdout, or the gate fails.
  Also by hand: bcopy and sort match omc and Wolfram at full size in the mkir set; fib,
  bcopy, sort and ChaCha20 (SLICE parameters, scaled) match ngrun as ΩIR text, ChaCha20 also omc on
  `om/tls/chacha.om`. ΩIR call arguments must equal the parameter types (IR.md row 64), so passing an
  `edit` array or slice to a `view` parameter has no ΩIR form yet.
- ΩIR text (ngas) for fixtures: `slice` is a reader (`%s = slice TYPE tok r off n`); `alloca`
  returns a token and the REF (`%t %r = alloca TYPE tok`); blocks appear in label order; `cbr` passes
  no block arguments (an exit block reads the loop header's parameters); a load or store must be
  covered by a `chk.bounds` or `fact.inbounds` on the same object, index and element count (IR.md
  s8); class-1 (data) globals are read-only.
- Omega in fixture references: a global array cannot be passed as an argument (error 19; a scalar
  global given to a scalar parameter is error 7), a comparison
  cannot be a conversion's operand (`long eq a b` is error 9: use `if`), `gt` is a keyword (error 16
  as a global name). A narrow conversion re-extends from its source type, so a test of load
  extension must compare the loaded value at its own type.
- Gates, from the repository root, each with a line naming an existing scratch directory:
  `seed/out/omc < seed/ng/a64/gate.om > gate && chmod +x gate && echo SCRATCH | ./gate`
  (encoder vs GNU objdump, `cases 213 match 213`, wrong-bit mutant; then the refusal list, below) and
  `seed/out/omc < seed/ng/a64/rgate.om > rgate && chmod +x rgate && echo SCRATCH | ./rgate` (`&&`:
  a failed compile must not run an old binary). rgate: 14 mkir fixtures including bcopy, sort and lv
  (ngcheck accepts; both save forms give the Wolfram-computed status or trap code and the same
  stdout; omc agrees on all but tsum, where omc traps 6 a million calls deep, exit 106, and ng's
  accumulator loop returns 32), then 75 ΩIR text fixtures (ng-ir's `x-*` run pairs but
  x-float, and `seed/ng/a64/tests/oir/`: every check op with its trap code on narrow and 64-bit types,
  stack arguments, globals, loads and stores, block-parameter loops, the E loop, slices, fill, monons,
  realns, the bench kernels) assembled by ngas, accepted by ngcheck, where both save forms must give ngrun's
  exit status, stdout and stderr; 25 mutants caught, among them a wrong trap code, one stack-parameter
  (17: stack parameters all read the first incoming slot) and one stack-argument (18: stack
  arguments one slot low), three slice, two clock, a fill and the x15 mutant. Counts are those of
  `ng/a64-m2` `2d2ce8f9`, HOST_TESTED on a fresh clone, core 1, 2026-11-07, with negative controls:
  a wrong expectation, a no-op mutant, tsum without its mask, the refusal check disabled; the earlier
  head `a5f1a82f` also failed a wrong omc stdout, ngrun exiting 99 + code and ngrun writing shifted
  bytes; CI NOT_RUN. A mutant's replacement text must be
  exactly as long as the text it replaces (rgate patches the source in place; otherwise
  `cannot run step 8`). From `2d2ce8f9` an omc build that fails prints `cannot run step 9
  status R source PATH build.err LINE`: R 127 with `(empty)` means omc never ran (exec or descriptor
  failure); R above 256 is 256 + the signal that ended omc, and 265 (signal 9) is rgate's kill after
  30 s; any other R is omc's exit status, with its first message line. A file that cannot be opened
  is `cannot run step 1` or `2` with its path. On
  `ng/slice-m1` rgate adds the front phase: front cases ok 23/23, front
  refused ok 2/2, front control differs 1 (HOST_TESTED on fresh clones of `02742a8c`, `f59641f6`
  (review fixes and step diagnostics merged) and `b594fee3` (ng-front's front-m5-main merged:
  front 23/23, 2/2, differs 1; FRONTGATE PASS fail=0 killed 5/5; FRONTIRGATE PASS cases=62), core 1, 2026-11-07 and 2026-11-09; CI NOT_RUN). Its
  controls each fail the gate: the fib39 control made fib40 (control
  differs 0), no timing-line exception (16/23: the seven kernels that print elapsed time) and
  ng-front's for-latch mutant in `front.om` with `ng.units` re-pinned (16/23: same exit status,
  different checksum stdout). The front phase catches front-end miscompiles too, not only a64 ones.
- Random differential (D9, rgate step 7, on `ng/a64-rand`): ng-ir's `ngrand SEED` writes a ΩIR unit
  valid by construction; for seeds 1..1000 ngcheck must accept it and both a64 forms must give ngrun's
  exit status, stdout and stderr. A refusal by a64 fails the seed, because a refused unit is never
  compared. Count wrong results and refusals separately when hunting: before the fix the 1000 seeds
  gave 0 wrong and 147 refused, all `rotl`/`rotr` on u8 (ngrand's value types are i64, i32, u64,
  u32, i8 and u8; u16 rotates are covered by fixture `r-rot`; IR.md rows 22/23 allow every unsigned
  width). a64 now rotates u8 and u16 on a copy repeated across 32 bits (ORR with itself shifted by the
  width, RORV W). `ngrand shrink SEED STATUS OUT CMD` reduces a failing seed to its smallest unit;
  the shrunk seed 12 (`rotr u8`) is kept as fixture `r-s12`. At `40883917` (with ng-ir's
  `6964c527` ngrun), fresh clone, core 1, 2026-11-09: ngrun fixtures 77/77, random seeds 1000/1000, random control differs 1, mutants 27/27, NGIRGATE PASS cases=188; refusing u8 rotates again
  drops the random phase to 853/1000; a hunt outside the gate (ngrand, ngcheck, ngrun and ng
  built with omc, seeds 1..1000) gives 0 wrong and 0 refused, and the same hunt with rgate's mutant 1 (a spill
  reload reads the next slot) gives 29 wrong of 200 (HOST_TESTED; CI NOT_RUN).
- Review fixes of `ng/a64-m1` (verdict MERGE_AFTER_FIX on `8a3680b0`; branch `ng/a64-m1-fix`
  `5720a78a`, verdict MERGE, merged into `ng/a64-m2`, `ng/slice-m1` and `ng/a64-rand`, not rebased). The encoder
  refuses in-field values that DDI 0487 reserves (exit 5, `a64: reserved operand value N`): shift
  amounts, UBFM/SBFM immr/imms and EXTR lsb of 32 or more and MOVZ/MOVN hw 2..3 on 32-bit forms, ROR
  on ADD/SUB shifted register, any shift on multiply, two-source and float forms. A field that is too
  small is never masked (`immediate out of range`). `gate.om` runs each line of
  `seed/ng/a64/tests/enc-refuse.cases` alone (exit 5, no word, exact stderr: 23/23) and a masking
  mutant must fail some of them. mkir lowers main's `int` with `chk.conv` (trap 5) as IR.md s13 does,
  so a fixture whose result does not fit i32 must reduce it first (tsum: `& 255`, 32). Fixture `lv`
  keeps 20 values live across checked ops with no call, so an allocator handing out x15 (the checked
  ops' scratch) fails (89, not 165); that mutant is rgate's 16th on `ng/a64-m1-fix`, 25th on
  `ng/a64-m2` and `ng/slice-m1`, 27th on `ng/a64-rand`. Widening the spill scan to x15 is an equivalent
  mutant (identical ELFs), documented, not gated. HOST_TESTED on a fresh clone of `5720a78a` with
  seven negative controls, core 1, 2026-11-07; CI NOT_RUN.

### ng additions on omega-mv main `c106bae0..b2ad967e` (checked 2026-11-11)

Radicle omega-mv main is `b2ad967e57146172c1bedf1eac98babb75baef65` with omc `f4fa7951…` unchanged (no
commit in the range touches `seed/out/omc`, `seed/omc/omc.om`, `seed/rung0/seed0.hex` or
`docs/one_layer/OMEGESE.md`). Everything below is in `seed/ng/` and every commit is an ancestor of
`b2ad967e`: MERGED. The gates ran on 2026-11-11 on the Spark (Linux AArch64) in a fresh clone at
`b2ad967e`, from the omega-mv root, one core each, with omc `f4fa7951…`. The tree was clean after each run.
ng itself came from `seed/out/omc < seed/ng/tests/ngbuild/gate.om > G && chmod +x G && G seed/out/omc BIRTH`
(`NGBUILDGATE PASS`, 19 cases) and `BIRTH/ngbuild build seed/out/omc seed/ng/ng.units NG`
(`ngbuild: OK units=5 bytes=393568 sha256=5ed20188ba85…170c`).

| Change (commit) | What it is | Gate and observed result | Status |
|---|---|---|---|
| Mach-O mode (`3f71977099c5`) | `@ng a64 macho` writes a dynamic arm64 Mach-O from the same code generator; `@ng a64` output is unchanged (`seed/ng/a64/DESIGN.md` s11) | `sh seed/ng/a64/tests/macho/run.sh bundle NG DIR`: `NG-A64-MACHO-BUNDLE OK 23 (21 refused by both targets; 8 library fixtures)`, exit 0. `file` reads `DIR/m/badfd` as `Mach-O 64-bit arm64 executable`, and the six mutant compilers were built. The bundle step only compiles and checks the ELF side; `run.sh run DIR` must run on a Mac | MERGED; bundle EXERCISED on host; Mach-O execution NOT_RUN on a Mac (the commit records a MacBook run by its author, not repeated here) |
| Mac system library calls (`737a72f31583`) | In a unit whose first line is `target macos`, the ng front end reads `libfn k` (dlopen/dlsym address), `libptr A off n` and `libcall F A off n` (C call with a 128-byte register-file slice), ids 241..243 (`seed/ng/IR.md` s7.11, DESIGN.md s13). `@ng a64` refuses them (`a64: unsupported 24x`, exit 5) and ngrun refuses them as class 117. omc refuses `target macos` (error 25); in other units the three are ordinary names (IR.md s7.11; observed with omc for `libfn` and `libcall`) | The same bundle run: each library fixture is refused by the ELF target with exit 5 and the expected stderr, and its Mach-O is written | MERGED; refusals EXERCISED on host; library calls NOT_RUN on a Mac |
| libback callbacks (`3fc1d9a1ffb9`) | In a `target macos` unit, a function `libback` (six `ulong` parameters, `ulong` result) makes `libfn 2`..`libfn 17` callback entries that library code (for example `qsort`) can call (DESIGN.md s14) | The same bundle run includes `libback` and `libbackobjc` (8 library fixtures) | MERGED; bundle EXERCISED on host; callbacks NOT_RUN on a Mac |
| 128-bit packed vectors (`05d7df814713`) | ng-a64 lowers the ΩIR types `vec f32 4` and `vec f64 2` to Advanced SIMD (Q registers, FADD/FSUB/FMUL/FMLA, DUP, 128-bit spills), and ngrun interprets them (DESIGN.md s12). ng-front has no vector lowering, so no `.om` source reaches them | `seed/out/omc < seed/ng/a64/gate.om > gate && chmod +x gate && echo SCRATCH \| ./gate`: `cases 263 / match 263 / words 263`, `mutant mismatches 3`, `refusal cases 37 / refused as written 37`, `mutant M-A refusal failures 19`, `PASS`. `seed/out/omc < seed/ng/a64/rgate.om > rgate && chmod +x rgate && echo SCRATCH \| ./rgate`: `ngrun fixtures ok 90/90` (the `v-*` fixtures among them), `refusal fixtures ok 8/8`, vector mutants 80..85 caught 1, 3, 1, 3, 5, 1 times, `PASS`, exit 0 | MERGED; EXERCISED on host |
| Scalar float and fill in ng-a64 (`7838633fb30a`, `a86e35682b2d`; merges `c4f9fdef1c30`, `713c9c079c2d`) | Scalar f32/f64 in V registers (AAPCS64 float bank, FCSEL, FPCR), and `fill` (op 51) as 16-byte DUP/STR Q blocks | The same rgate run: `float edges ok 66/66`, `float seeds ok 1000/1000`, `float control differs 1`, `fixtures ok 14/14`, `random seeds ok 1000/1000`, `mutants caught 85/85`. The same `gate.om` run covers the DUP and STR Q encodings | MERGED; EXERCISED on host |
| fmin/fmax lowering (`1a32ee308d72`) | ng-front lowers fmin/fmax to ΩIR min 24 / max 25 (FMINNM/FMAXNM meaning) | `cat seed/ng/sha256.om seed/ng/front/gate-front-ir.om \| seed/out/omc > gfi && chmod +x gfi && ./gfi seed/out/omc f4fa7951…63e9 SCRATCH seed/ng/front/cases-front-ir.txt`: `ok fmm_mix exit=0`, `ok lsc_fmin exit=1`, `ok lsc_fmax exit=2`, `mutant 8: killed by fmm_mix` (min and max swapped) | MERGED; EXERCISED on host |
| front-ir names of 9..63 bytes (`b2ad967e5714`) | `@ng front-ir` lowers variables, arrays, texts and constants with names over 8 bytes; before this commit it exited 64 (`not lowered`) | The same front-ir run: `ok longnames exit=57`, `ok p-longtext exit=8`; whole run `FRONTIRGATE PASS cases=339 run=206 refuse=39 host=94 classed=55 fail=0 mutants=8 killed=8 controls=2 tripped=2 notrun=0`, exit 0. Control: ng built the same way at the parent `3fc1d9a1` gives `ng: front-ir: line 8: not lowered` (exit 64) on `seed/ng/front/runs/longnames.om` and `line 7` on `p-longtext.om`, while `b2ad967e` exits 0 on both. omc runs `longnames.om` to exit 57 | MERGED; EXERCISED on host |

Negative control for the front-ir gate: the same command with an all-zero omc sha256 prints
`FRONTIRGATE INVALID: oracle sha256 differs from OMC_SHA256` and exits 2. The macOS words are ng-only:
writing `target macos` for omc is error 25, so keep them out of units that omc compiles
(`omega-encoding` section 0).
