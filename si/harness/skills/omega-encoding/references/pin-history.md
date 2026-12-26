# Omega Encoding: Pin History & Historical Audits (2026-10-25 to 2026-11-11)

omc `c52e986e…` (omega-mv `3537baad`, landed 2026-11-11) replaced those fixed tables of omc
`f4fa7951…` that grow with the unit (names, functions, calls, trap sites, blocks, input, output)
with one arena; the fixed tables OMEGESE 9.6 lists stayed (section 11 error 14); with it `examples/gate.sh` printed
`GATE PASS` for every program on 2026-11-11.

Merge status, 2026-10-29: compiler batch #904 merged at `e2662fffbce1c21ef09da71c0d8808133a6af8ab`;
x86 integration #923 merged at `bf54b19fa590e8ae925c0e80815516dbf41e7326`.
Earlier pending labels describe the recorded pre-merge tests. Native x86
execution remains NOT_RUN; merging is not hardware qualification.

The quantity and diagnostic audit is merged through omega-mv #914 at main
`d94a503f7aae57d09697046405da2e9a5895be6d`. The older candidate observations
below remain dated history, not claims about the newer integration.

### How omc `f4fa7951…` was established: omega-mv `c106bae0` (checked 2026-11-10T20:31Z)

| Item | Value |
|---|---|
| Commit | `c106bae04231f47912f4b90b49f426a44a1f4238` (Radicle omega-mv main, 2026-11-10T19:21:07Z) |
| Compiler source `seed/omc/omc.om` | 19,438 lines, 520 `^fn ` lines, sha256 `c86159627820cf5741be0a2a4c05df0efb78f5c91a652b986fec5d745baa62ed` |
| Compiler `seed/out/omc` | sha256 `f4fa7951816bbd09c5eaaae6692852a70c3c305164b365027c5b683dec7d63e9`, 674,212 bytes (equals `seed/out/omc.sha256`; last `seed/omc/size-history.tsv` row `pinned-globals-on-0ed21175`) |
| Seed loader `seed/rung0/seed0.hex` | sha256 `baaf081fe6055a768485c5d25d7435681ce00b04cfa80b26c48169f78944e14d` (unchanged) |

Long names (omc `564c5835…c999`) are on main since `12bdb787`. Three stacked omc heads then landed on main
(merge --no-ff, 2026-11-10T16:29:17Z), in this order; each reseeded omc:

| Head | Merge on main | Change | `seed/out/omc` sha256 | omc.om lines / `^fn ` |
|---|---|---|---|---|
| `d58b271dda8304ada7c7247b7dee07973e70e687` (`ham/omc-perf-loops-6`) | `281b7a3d` | OM-2 AArch64 `for` loops tested at the latch | `6844d173abc85ecbc04154cce85e4e5eeec8bf7b21f4ab1c10728c55efe7dd00`, 669,192 bytes | 19,257 / 515 |
| `f8c8c7dc7d387fd033e3106e173bf5a85a474e12` (`ham/om-threads-4`) | `9581eff5` | scheduler host words 236..240 (section 9) | `0ed21175a1709cb755c289383cd8fcbfaac8330c3967fe4656b9f82fc96a3c4f`, 672,960 bytes | 19,369 / 517 |
| `83b230bf2ed352f354f6f5f7e000578b57fe9a0a` (`ham/omc-perf-mem-4`) | `887311bb` | OM-2 AArch64 pinned global registers X18..X26 (section 6, `scrub`) | `f4fa7951816bbd09c5eaaae6692852a70c3c305164b365027c5b683dec7d63e9`, 674,212 bytes | 19,438 / 520 |

No commit after `887311bb` up to `c106bae0` changes `seed/out/omc` or `seed/out/omc.sha256` (`git log
887311bbc..c106bae0 -- seed/out/omc seed/out/omc.sha256` is empty); the later merges are NG front, NG IR
and NG host-word work.

Observed 2026-11-10T20:31Z on the Spark (Linux AArch64), in a fresh detached clone at `c106bae0`:
`sh seed/omega-from-seed.sh` printed `RC=0`, left the tree clean, and its `seed/out/omc` is byte-identical
to the committed `f4fa7951…63e9`. `examples/gate.sh` with that compiler: `GATE PASS examples=126 pass=126
fail=0` (exit 0), after `err13_long_name` moved to a 64-byte name. The same gate refuses main's previous
omc `564c5835…` (omega-mv `0158ce88`) with exit 2. Earlier the same day each of the three heads above
passed the gate in its own clean worktree (123 examples on omega-harness `af497dc`; ham lane OmcRebase).

On 2026-11-11 Radicle omega-mv main was `b2ad967e57146172c1bedf1eac98babb75baef65`, with the same
compiler: `git diff --stat c106bae0 b2ad967e -- seed/out/omc seed/out/omc.sha256 seed/omc/omc.om
seed/rung0/seed0.hex docs/one_layer/OMEGESE.md` prints nothing and `sha256sum seed/out/omc` prints
`f4fa7951…63e9`. On 2026-11-11 `examples/gate.sh` with that omc printed `GATE PASS examples=126 pass=126
fail=0` (exit 0), and omc `564c5835…` (omega-mv `0158ce88`) exited 2. The 22 commits after `c106bae0` are
ng work (`omega-harness` section 3, "ng additions"). They add no omc syntax:

- `target macos`, `libfn`, `libptr`, `libcall` and `libback` are words of ng's front end for its Mach-O
  target only. omc `f4fa7951…` refuses a unit whose first line is `target macos` with
  `omc: line 1: error 25` (observed 2026-11-11 on `seed/ng/a64/tests/macho/lib/libmath.om` and
  `libback.om`). In any other unit they are ordinary names (`seed/ng/IR.md` s7.11); observed for two of
  them: `libfn = int 3`, `libcall = int 4`, `ret add libfn libcall` compiles and exits 7.
- `vec f32 4` and `vec f64 2` are ΩIR types that ng-a64 lowers. `seed/ng/src/front.om` has no vector
  lowering at `b2ad967e`, so no Omega source form reaches them yet.

ng is a separate compiler: its 2026-11-11 no-caps arena change (omega-mv `229f77bc`) removes its old fixed table capacities; it does not change omc's language or this guide's pin. For ng's shared-arena costs, stack-derived nesting bound, reader verdicts and complete gate set, see `omega-harness` section 3, "ng arena and no-caps gate".

### Language-reference pin `f4df8239` (omega-mv main on 2026-11-05, checked then; no longer main's head; omega-mcp's source pin until `2e8e12a2`)

| Item | Value |
|---|---|
| Repository | `github.com/aien-dev/omega-mv`, branch `main` |
| Commit | `f4df82394e35893dcf1354dda69a2fe028d94bc1` (merge commit of [#1022](https://github.com/aien-dev/omega-mv/pull/1022), `efi 14` machine identity, head `81c5cb25`, merged 2026-11-05T23:48:11Z) |
| Compiler source `seed/omc/omc.om` | 18,224 lines, 511 `^fn ` lines, sha256 `0effe37afc4ddd0507151c9f2afa34b3e6774eae7006cbecd8c59f11bc386db7` |
| Compiler `seed/out/omc` | sha256 `3ad9f10f64309e7acf8a725082b28e23a2a4aeb07e98322fb4dc0fcd8fc93194`, 625,676 bytes (equals `seed/out/omc.sha256`; last `seed/omc/size-history.tsv` row `x86efi-ident-1022`) |
| Seed loader `seed/rung0/seed0.hex` | sha256 `baaf081fe6055a768485c5d25d7435681ce00b04cfa80b26c48169f78944e14d` (unchanged) |

#1022 is the only merge after `d3d1b1bc7` that changes `seed/out/omc.sha256` (`git log
d3d1b1bc..f4df8239 -- seed/out/omc.sha256`). It adds x86efi OP 14 (machine identity: CPUID brand,
firmware vendor/revision, SMBIOS copy). `omc.om` went from 510 to 511 `^fn ` lines, so the om4 cap
(section 8) has 1 free entry at this pin. Still current at main `2a1e6d29` (2026-11-05).

Observed 2026-11-05 on a Linux AArch64 host in a clean detached worktree at main `2a1e6d29`:
`sh seed/omega-from-seed.sh` printed `RC=0` and left `seed/out/omc` at exactly `3ad9f10f…3194`.
That rerun is history for the example gate, which now uses main `c106bae0` (top of this section).

### Previous example gate pin (omega-mv#1074 execenv reseed, history since 2026-11-10T20:31Z)

Until guides-current-4, `examples/gate.sh` pinned omega-mv `7d9ed10fd7b7fc33d8bfc39435f3eea80ee55dea`, `seed/out/omc` sha256
`cfd96b48b0460ab5557853d6856f9c741b96ac8d0d624e06198defb4cbfa0d8a`. That is the execenv reseed. The
same omc blob is at #1074 heads `5d288784` and `88282ecd`. #1074 merged on Radicle omega-mv main as
`6efc45728d5080b0fc5d74016a00ba8bbfcf9698` (2026-11-07); the GitHub mirror's main is still
`943d955531b9d4d9f70deb41756c0b46441dd5e0` (omc `5f90edea…`). Radicle main has since reseeded to omc
`0f2de85153b07656f4b992d101272987fe6ed1eee471ef70b132a37f5ba6b02f` at `0062602e` (2026-11-08), to `6d1b1cf5a44803389a831b67f750ea4cd1c9f53edfde9d6d9241d7352887f1f8` at `a0d12c25` (main `a59a425b`, 2026-11-10), to `b87c8b65…` at `ac7b7724` and to `564c5835f307a65c07908eb5bd236addb060a42f44cfb7ac496879195486c999` at `cd7c5132` (ham/omc-train, 2026-11-09; on Radicle main `0158ce88`, checked 2026-11-10T15:44Z), so
main's own compiler is not the gate pin. The language-reference omc `3ad9f10f` above refuses `examples/execenv.om` with
`omc: line 63: error 3`. Rechecked 2026-11-08, Linux AArch64: `GATE PASS examples=111 pass=111 fail=0`
at `cfd96b48`; the same gate on `5f90edea` or `3ad9f10f` exits 2, and on `0f2de851` (2026-11-09) also exits 2. Rerun 2026-11-10, Linux AArch64, on omega-harness branch `ham/guides-current` (121 programs in `examples/` plus 5 in `skills/*/examples/`): `GATE PASS examples=126 pass=126 fail=0` at `cfd96b48`; on `6d1b1cf5` it exits 2. Later on 2026-11-10 Radicle omega-mv main moved to `19ed248e`, `9255b45f` and then `0158ce88` (ng-bench, ng-ir `ng/ir-rand` and `ng/opt-licm`, ng-a64 float, ng-front, the omc train with omc `564c5835…`, crumb removal, docs and `seed/text` merges). Rerun 2026-11-10T15:44Z, Linux AArch64, at omega-harness `c9780bf5`: `GATE PASS examples=126 pass=126 fail=0` at `cfd96b48`; on main's `564c5835` it exits 2 (`GATE FAIL omc sha256 564c5835…, pinned cfd96b48…`). That was the state until 2026-11-10T20:31Z; now `f4df8239` stays the language-reference pin (an ancestor of main), the example-gate pin is main `c106bae0` (omc `f4fa7951…`), and the MCP compilers are stated in "The omega MCP tools" paragraph of this section.

### Previous pin `d3d1b1bc` (checked 2026-11-04, history)

Commit `d3d1b1bc7e3b970016a2176435f78c8f0251bad1` (merge commit of #1015, `target x86efi`, head
`19ee7e99`); `omc.om` 18,056 lines, 510 `^fn ` lines, sha256 `16b4ca40…c749`; `seed/out/omc`
sha256 `b4f45121f6c6d5d8a6ed0f5c4f3934b7cc4bec369bfa89523699bd33928f9b55`, 611,620 bytes.
#1015 was the only merge after `9920aab14` that changed `seed/out/omc`. It added the x86efi
backend; AArch64 and x86linux output of the 1305 tracked `.om` files was unchanged except the
4 x86efi test programs (#1015's corpus TSVs).

Observed 2026-11-04 on a Linux AArch64 host in a clean detached worktree at `d3d1b1bc7`:
`sh seed/omega-from-seed.sh` exited 0 and left `seed/out/omc` at exactly `b4f45121…9b55`.
`fnv1a32.om` and `trap_narrow.om` compiled to binaries byte-identical to the ones `be8c5130`
emits; `abc` gave `0b e9 47 1a`, exit 0; `trap_narrow` exited 105. The example gate result is in
the "Rerun at omega-mv `d3d1b1bc`" section.

### Previous pin `9920aab1` (checked 2026-10-31, history)

| Item | Value |
|---|---|
| Repository | `github.com/aien-dev/omega-mv`, branch `main` |
| Commit | `9920aab1413983c2867d02d75b2276341595adb8` (squash of [#994](https://github.com/aien-dev/omega-mv/pull/994), `scrub` keeps live float registers, merged 2026-10-31T10:48:56Z) |
| Compiler source `seed/omc/omc.om` | 16,432 lines, 495 `^fn ` lines, sha256 `d4b4b89d8a58cc90d30d15a525b417e4b31e5bfe5288d21d665f1c7958a330f6` |
| Compiler `seed/out/omc` | sha256 `be8c51301307555254fc59e351d281aae1aa096d91521777e33a41c8b446448a`, 517,856 bytes (equals `seed/out/omc.sha256`; last `seed/omc/size-history.tsv` row `scrub-flive`) |
| Seed loader `seed/rung0/seed0.hex` | sha256 `baaf081fe6055a768485c5d25d7435681ce00b04cfa80b26c48169f78944e14d` |

Merges after `91c83438d` (omc `2aec185d…d8d5`) that change the compiler, oldest first: #967
(`96ea448ad`, IR-mode `TYPE` casts read the operand at its own type, section 4), #948 (`dc0d06e95`,
B/BL imm26 displacements checked by the shared `bdisp`, section 4 error 24 entry), #875
(`236787439`, OM-2 words `dit` 225 / `scrub` 226, section 6), #918 (`2d848d939`, host word
`peername` 224, section 9), #853 (`4722cba58`, floats in V registers, codegen only; see the `scrub`
entry in section 6), #848 (`157bab57c`, `while ... bound N` up to 2^63-1, section 8), #857
(`3a163bc5e`, `for ... bound N`, IR loop ranges, section 8) and #994 (`9920aab14`, `scrub` no longer
zeroes the V16+j twin of a live float slot, section 6; the only merge after `3a163bc5e`). #990, #992
and #989 touch tests and docs only. `seed/rung0`, `seed/rung4/om4.s`, `seed/rung4/om4.bin` (sha256
`d0da40e4…19efab`), `seed/omega-from-seed.sh` and `seed/omc/gate12.sh` are unchanged between
`91c83438d` and `9920aab14`. `omc.om` went from 512 to 495 `^fn ` lines with #853 (#994 adds none),
so the om4 cap (section 8) has 17 free entries at this pin.

Observed 2026-10-31 on a Linux AArch64 host in a clean detached worktree at `9920aab14`:
`sh seed/omega-from-seed.sh` exited 0 (`RC=0`) and left `seed/out/omc` at exactly `be8c5130…448a`
with a clean `git status`. Both guide examples were rerun with that omc and gave the same results
as at the previous pin: `fnv1a32.om` and `trap_narrow.om` compiled with exit 0 to binaries
byte-identical to the ones `24caacf4` emits; `abc`, `a` and empty input gave `0b e9 47 1a`,
`2c 29 0c e4`, `c5 9d 1c 81`, exit 0; 65536 zero bytes gave no output, exit 2; `trap_narrow.om` ran
with exit 105. The same `fnv1a32.om` prefixed with `target x86linux` printed `0b e9 47 1a` for
`abc` with exit 0 under `qemu-x86_64` 8.2.2: EMULATED, not native x86.

The omega MCP tools (`compile`, `run`, `explain_error`, `lookup`) report the compiler they run as
`compiler_sha256`: read it from a trivial `compile` and compare it with this repository's `PIN` before
trusting any MCP result. omega-mcp records its own source pin in its `PIN` file
(`https://interplane.io/projects/omega-mcp/repo.git`); before its 2026-11-11 repin it pinned omega-mv `f4df8239`, omc
`3ad9f10f…3194` (omega-mcp [#6](https://github.com/aien-dev/omega-mcp/pull/6), frozen GitHub history).
On 2026-11-11 the server at the path agent configs named still reported omc `2c82480596bb…029f`
(omega-mv `e5b32567`). Whenever a server reports
`2c824805…`, that omc's limits apply: it predates #848, so `while ... bound 1000000` is `error 8`
(1..999999) and `for ... bound` is error 5; names over 8 bytes are error 13; `out` is reserved in `om2`
units (error 16); and it has the #775 empty-text defect (`len` of a `text e ""` passed as
`view uchar *` returned a stale register value, exit 36 in the program recorded under "Empty text"
below). The first four were observed through the MCP on 2026-11-11.
From omc `3ad9f10f` on, `execprog` closes every descriptor at or above 3 (omega-mv #970); omega-mcp #6
moved its bwrap control pipes to fds 0..2 for that reason.

### Previous pin `3a163bc5` (2026-10-31, history)

| Item | Value |
|---|---|
| Commit | `3a163bc5eafa5be4b9ca97b7f17046c33f0d9032` (squash of [#857](https://github.com/aien-dev/omega-mv/pull/857), `for ... bound N` and the IR loop ranges, 2026-10-31) |
| Compiler source `seed/omc/omc.om` | 16,422 lines, 495 `^fn ` lines, sha256 `0ed35c70437d498cbce3deb661bb24ba4753ec16a8890450a482aaea147bca2a` |
| Compiler `seed/out/omc` | sha256 `24caacf463cc29c5413d5b2565ef8f88c76e60a585bbad44d2388cb1ac29abb7`, 517,768 bytes (equals `seed/out/omc.sha256`; last `seed/omc/size-history.tsv` row `forbound-857-main`) |

This pin had #967, #948, #875, #918, #853, #848 and #857 but not #994, so its `scrub` zeroed live
float locals (section 6). #990, #992 and #989 touched tests and docs only, and the seed files listed
above were unchanged between `91c83438d` and `3a163bc5e`.

Observed 2026-10-31 on a Linux AArch64 host in a clean detached worktree at `3a163bc5e`:
`sh seed/omega-from-seed.sh` exited 0 (`RC=0`) and left `seed/out/omc` at exactly `24caacf4…abb7`
with a clean `git status`. Both guide examples were rerun with that omc: `fnv1a32.om` compiled with
exit 0 and empty stderr to a binary byte-identical to the one `2aec185d` emits; `abc`, `a` and empty
input gave `0b e9 47 1a`, `2c 29 0c e4`, `c5 9d 1c 81`, exit 0; 65536 zero bytes gave no output,
exit 2; the wrong-prime control (`16777617`) gave `55 be dc f5` for `abc`. `trap_narrow.om`
compiled with exit 0 and empty stderr and ran with exit 105; deleting only its unmasked store
(negative control) changed the run exit to 44. The same `fnv1a32.om` prefixed with
`target x86linux` printed `0b e9 47 1a` with exit 0 under `qemu-x86_64` 8.2.2: EMULATED, not
native x86.

### Previous pin `91c83438` (2026-10-31, history)

| Item | Value |
|---|---|
| Commit | `91c83438daec0bdb88bf5c077cae10f3d15d365d` (squash of [#965](https://github.com/aien-dev/omega-mv/pull/965), error-code registry and IR error 30, 2026-10-31) |
| Compiler source `seed/omc/omc.om` | 15,952 lines, 512 `^fn ` lines, sha256 `92eb49f35715147ccb6c6b00a96b9cb38d7f7383de14d4f6521d2e07eaad465c` |
| Compiler `seed/out/omc` | sha256 `2aec185d4ed6d7a6a5779ed656b4e56904742bde5551b02893fb5f73916ad8d5`, 495,668 bytes (last `seed/omc/size-history.tsv` row `error-registry-965`) |

Three merges after `4376c2112` (omc `62775d2a…712b`) changed the compiler: #946 (`d94617177`, host
words `cpufence` 199 / `cpurelax` 200), #970 (`1db941627`, `execpure` word 198 and `close_range`
before `exec`; omc `7a8b84fcc07808a52e6cbb65aa7450c754b3ad62eeddf9ec64cc0edd0938b2de`) and #965
(`91c83438d`: error-code registry and IR error 30, section 11; float literal scans and the untyped
long float literal miscompile, section 4). The `omc.om` line links in this file are permalinks to the
commit they name; on main the line numbers have moved.

Observed 2026-10-31 on a Linux AArch64 host in a fresh clone at `91c83438d`: the committed
`seed/out/omc` hashed to `2aec185d…d8d5`; `seed/rung4/om4.bin` alone compiled that `omc.om` with exit 0
to a 495,668-byte binary with the same sha256; `sh seed/omega-from-seed.sh` exited 0 (`RC=0`) and
left `seed/out/omc` at exactly `2aec185d…d8d5`. Both guide examples were rerun with that omc, with
the same results as with the previous main omc `7a8b84fc…` (both compilers emit byte-identical
`fnv1a32.om` binaries): `fnv1a32.om` compiled with exit 0 and empty stderr; `abc`, `a` and empty
input gave `0b e9 47 1a`, `2c 29 0c e4`, `c5 9d 1c 81`, exit 0; 65536 zero bytes gave no output,
exit 2; the wrong-prime control (`16777617`) gave `55 be dc f5` for `abc`. `trap_narrow.om`
compiled with exit 0 and ran with exit 105; deleting only its unmasked store (negative control)
changed the run exit to 44. The same `fnv1a32.om` prefixed with `target x86linux` compiled with
exit 0 to an x86-64 ELF that printed `0b e9 47 1a` with exit 0 under `qemu-x86_64` 8.2.2:
EMULATED, not native x86.

### x86 integration as tested before merge (observed 2026-10-28)

Then-draft [#923](https://github.com/aien-dev/omega-mv/pull/923), source
`7ab5fdd067884fd3044155084b39163da1be5c8a`, integrated main and batch 3
(#904). Its `seed/omc/omc.om` and `seed/out/omc` hashes equal the main pin `bf54b19fa`
(omc `62775d2a…712b`, main until #946). The seed gate passed, including GATE5. Both guide examples compiled with empty
stderr: `fnv1a32.om` on `abc` exited 0 with bytes `0b e9 47 1a`;
`trap_narrow.om` exited 105, while removing its unmasked store exited 44.

The exact first line `target x86linux` selects the x86 backend. Quantity
negation and complement refuse with error 7 on both targets. Empty text remains
sized with length zero and emits no literal bytes; bounds checks still apply.
Target-specific diagnostic contracts preserve the extra x86 stack-check records
and exact growth-refusal records. See the source's `docs/X86-LINUX.md` and
`seed/omc/x86-diagnostic-contracts.json`. Historical failed experiments and
frozen compatibility rows remain separate from current acceptance.
At main `bf54b19f`, `docs/X86-LINUX.md` is headed "Status: DRAFT; native x86
qualification NOT_RUN". Its last complete differential (section "Current acceptance
contracts", source `7ab5fdd0`, QEMU, EMULATED) reported 15179 PASS, 4 NOT_RUN,
222 EXCLUDED and no FAIL cases, aggregate verdict FAIL because NOT_RUN is not PASS;
`00ebdee8` then passed the two text-write cases (5 PASS), leaving two invalid-fd ioctl
cases unrun. Merged in source; not native x86 qualification.

**Error 25 on x86 at main `62d1d0d66` (observed 2026-10-30, compile only; rechecked 2026-10-31 at `4376c2112`).** `docs/X86-LINUX.md`
([#L201-L202](https://github.com/aien-dev/omega-mv/blob/62d1d0d668f897386a0e311374f8dbcc5c32dde8/docs/X86-LINUX.md#L201-L202))
defines error 25 as an unsupported target/emission path. In `seed/omc/omc.om` at that commit it is
raised by the target-line parser for any `target` word other than `x86linux`
([#L15549-L15550](https://github.com/aien-dev/omega-mv/blob/62d1d0d668f897386a0e311374f8dbcc5c32dde8/seed/omc/omc.om#L15549-L15550);
`target x86efi` gives `omc: line 1: error 25`), by `emit` when a nondefault target reaches the
AArch64 emitter ([#L571-L574](https://github.com/aien-dev/omega-mv/blob/62d1d0d668f897386a0e311374f8dbcc5c32dde8/seed/omc/omc.om#L571-L574)),
by `hostval`, `xhost` and `xio` on a target mismatch
([#L6807-L6809](https://github.com/aien-dev/omega-mv/blob/62d1d0d668f897386a0e311374f8dbcc5c32dde8/seed/omc/omc.om#L6807-L6809),
[#L14663-L14665](https://github.com/aien-dev/omega-mv/blob/62d1d0d668f897386a0e311374f8dbcc5c32dde8/seed/omc/omc.om#L14663-L14665),
[#L15398-L15400](https://github.com/aien-dev/omega-mv/blob/62d1d0d668f897386a0e311374f8dbcc5c32dde8/seed/omc/omc.om#L15398-L15400)),
and by the `xcc` condition-code fallthrough ([#L14841](https://github.com/aien-dev/omega-mv/blob/62d1d0d668f897386a0e311374f8dbcc5c32dde8/seed/omc/omc.om#L14841)).
The device and mapping words 166..177 are **not** refused on x86: `xhost` dispatches them to x86
helpers (`xhdev`, `xhmnew`, `xhmbind`, `xhmdrop`, `xhmcopy`, `xhmmio`;
[#L14679-L14707](https://github.com/aien-dev/omega-mv/blob/62d1d0d668f897386a0e311374f8dbcc5c32dde8/seed/omc/omc.om#L14679-L14707)).
`seed/host/tests/device.om`, `mapping.om` and `devcall.om`, each prefixed with `target x86linux`,
compiled with exit 0 to x86-64 ELF files with main's omc, at `62d1d0d66` and again at `4376c2112`
(where `target x86efi` still gave `omc: line 1: error 25`, exit 25). They were not run, so no x86
execution of device words is claimed. The VFIO words `vfioctl`/`vfiomap` are not on main (pending
draft [omega-mv#878](https://github.com/aien-dev/omega-mv/pull/878), open on 2026-10-31).
At main `91c83438d` (omc `2aec185d…`, 2026-10-31), at main `3a163bc5e` (omc `24caacf4…`,
2026-10-31) and again at main `9920aab14` (omc `be8c5130…`, 2026-10-31) `target x86efi` still gives
`omc: line 1: error 25`, exit 25 (observed); `vfioctl` is still absent from `omc.om` at `9920aab14`
and #878 is still an open draft. Since #970, `docs/X86-LINUX.md`
also lists `execpure` (word 198) among the `xhost` error-25 refusals on x86 (source text, not run
here). These are observations of the omc before #1015; since #1015 merged (`d3d1b1bc7`, omc
`b4f45121…`) error 25 on `target x86efi` covers only the refusals listed in the next section.

### `target x86efi`: omega-mv#1015 (merged `d3d1b1bc7`, the current pin; observed 2026-11-01 to 2026-11-04)

[omega-mv#1015](https://github.com/aien-dev/omega-mv/pull/1015), branch `feat/x86efi-main`,
head `19ee7e99fafaa6a509e0fd166126a16226e414f7`, merged 2026-11-04 with the merge commit
`d3d1b1bc7e3b970016a2176435f78c8f0251bad1`, so the commits cited below stay reachable. First observed at
`5ce9ecaa7b2034d5a7b4502403591d5c2489c06d` on main `ba5559d9b` (2026-11-01); the omc is the same
at both: sha256 `b4f45121f6c6d5d8a6ed0f5c4f3934b7cc4bec369bfa89523699bd33928f9b55` (committed
`seed/out/omc`, reproduced by `seed/omega-from-seed.sh`). An omc built before the merge, such as
the previous pin's `be8c5130…`, refuses every `target x86efi` unit with error 25 (section above).
Observed 2026-11-04 at `d3d1b1bc7`: `target x86efi` with `fn main to int` / `ret 0` / `end` compiles
with exit 0 to a file starting `MZ`; the same unit with `be8c5130` gives `omc: line 1: error 25`.

- The exact first line `target x86efi` emits a PE32+ EFI application for x86-64 UEFI firmware.
  Only whole programs (`fn main`) are accepted. Error 25 there means one of three refusals: a bare
  unit (`omc: line 1: error 25`), a Linux host word such as `read` or `write` (error 25 at its
  line), or an `efi` OP literal outside 0..13 (0..14 with omega-mv#1022, open on
  2026-11-04). An OP that is not a literal, such as a name, is error 16. `efi` under
  `target x86linux` is an ordinary unknown name, error 3 (`docs/one_layer/OMEGESE.md` lines
  441-451 at `19ee7e99`). Observed 2026-11-04 with omc `b4f45121`: `efi 13` compiles, `efi 14` and
  `efi 15` give `omc: line 4: error 25`, `k = ulong 13` then `efi k …` gives `omc: line 5: error
  16`, a unit without `fn main` gives `omc: line 1: error 25`, `write` gives `omc: line 4: error
  25`; under `target x86linux` `efi` gives `omc: line 4: error 3`. With the #1022 omc `3ad9f10f`
  `efi 14` compiles and `efi 15` is error 25.
- Keyword 178 `efi`: `st = efi OP ARG BUF OFF N`. `efi 12` is files: ARG bits 0-7 are the sub-op
  (0 OPEN-READ, 1 OPEN-WRITE, 2 READ, 3 WRITE, 4 CLOSE, 5 OPEN-UPDATE), bits 8-15 the volume
  (255 = the boot volume), bits 16-63 the position; one open file at a time; an error returns
  bit 63 | code. `efi 13` is the console: it accepts bytes 9, 10, 13 and 32..126 and writes LF as
  CR LF; with a NULL ConOut it returns error 43 without calling firmware (source; NOT_RUN, OVMF
  always installs ConOut). Ops 0..11 ship but are NOT_RUN (`docs/X86-EFI.md` ops table at `19ee7e99`).
- Exit closes the open file: on `return`, `exit` or any trap, a still-open file is flushed (if
  opened for writing) and closed with its volume root. Without this, a refusal path that exits
  between OPEN-WRITE and CLOSE loses the data: `tests/x86efi/run.sh` at `5ce9ecaa` gave
  `SUMMARY pass=11 fail=0` with `b4f45121` and `pass=9 fail=2` with the previous candidate
  `d0f756d9…` (both exit checks: `X.TXT` left at 0 bytes). The runner prints NOT_RUN for each
  check it cannot run (OVMF missing) and exits 77 when nothing ran; since review commit
  `e6d14505` it no longer reports a false `PASS exit e1`.
- At entry the program calibrates the TSC with a 100 ms `Stall(100000)` when CPUID reports an
  invariant TSC.
- `efi 14` machine identity: [omega-mv#1022](https://github.com/aien-dev/omega-mv/pull/1022)
  (branch `feat/x86efi-ident`, stacked on #1015, observed at `fbcf08826` and at head `9bf67eff`;
  omc sha256 `3ad9f10f64309e7acf8a725082b28e23a2a4aeb07e98322fb4dc0fcd8fc93194` at `9bf67eff`;
  open, not merged, on 2026-11-04 at head `d07974da`). ARG
  `L << 16` = CPUID leaf L (16 bytes EAX..EDX; N < 16 is error 5), 1 = FirmwareVendor UCS-2 units,
  2 = FirmwareRevision as the result (nothing written), `3 + (P << 16)` = SMBIOS structure table from
  byte P (SMBIOS 3 entry point first, else 2; none is error 44, NOT_RUN); anything else is error 32.
  Structures are left to the program: read only the fields you print (`tests/x86efi/ident/id.om`
  never reads type 1 serial or UUID). Gates at `fbcf08826`: `tests/x86efi/run.sh` pass=18 fail=0,
  AArch64/x86linux sweep 2594 same, 0 differ; all EMULATED (QEMU q35 + OVMF). `seed/omc/omc.om` has
  511 `fn` definitions with #1022 (510 with #1015 alone; the om4 cap is 512) and the seed bootstrap
  still builds it. aien-train [#55](https://github.com/aien-dev/aien-train/pull/55) uses it for the
  `M` line of `OUT.TXT`.
- Gates at `19ee7e99` (`docs/X86-EFI.md`, committed TSVs): the 1305 tracked `.om` files compiled
  by `b4f45121` against main's `be8c5130` with `tools/x86efi/corpus_diff.sh`: AArch64 663
  identical, 638 same-refusal, 4 differ (`evidence/x86efi/corpus_b4f45121_vs_be8c5130.tsv`, sha256
  `e07c912b…`); x86linux 647, 654, 4 (`…_x86linux.tsv`, sha256 `04604a9d…`). The 4 are the
  `target x86efi` test programs, which only `b4f45121` accepts. Both TSVs were reproduced natively
  on AArch64 on 2026-11-04. Since `e6d14505`, `corpus_diff.sh` prints NOT_RUN (exit 3) without
  file(1) and reports the verdict `signal` for an exit above 128. The compiler uses 510 of the om4
  cap of 512 functions (511 with #1022; #1013, the 4096 raise, is parked).
- Evidence class: QEMU q35 + OVMF results are EMULATED; #1015 itself is IMPLEMENTED and EXERCISED
  under emulation, not QUALIFIED. First physical run: EXERCISED on physical hardware (one
  machine), aien-train `ollm.efi` on Drake's iMac (2026-11-01; `evidence/OMEGALLM/imac/` on
  aien-train [#53](https://github.com/aien-dev/aien-train/pull/53) at `df1fd9a`, merged `19c952b6`).
  The run records no machine identity; iMac18,3 and Core i5-7500 come from earlier aienux
  evidence. The OUT.TXT body equals the AArch64 reference under `tests/omegallm/efi-check.sh` (next
  bullet), and the written files TR.BIN, HE.BIN and S.CK match their recorded sha256. Reading the
  stick back: macOS 26 refused to mount the partition the firmware wrote (fsck clean), so copy it
  with `sudo dd if=/dev/rdiskNs1` and extract with mtools.
- Pitfall met while porting: `le` is a keyword (comparison), so a local named `le` is error 16;
  rename it (`lend`).
- First application: aien-train's Omega LLM `ollm` (aien-train#52, #53 at `df1fd9a`) builds with
  `TARGET=x86efi sh tests/omegallm/build.sh` (platform unit `native/omegallm/eio.om`, which reads
  `\OLLM\JOB.TXT` and writes `\OLLM\OUT.TXT`). `tests/omegallm/efi-receipts.sh` boots it under OVMF
  and requires `EV=` to name a new or empty directory, so it never overwrites receipts.
  `tests/omegallm/efi-check.sh OUT.TXT REF JOBS BYTES` checks positions as well as content: the
  first line must be exactly `OLLM efi BYTES`, each reference job must be followed by exactly one
  `J <ms>` line (an extra one is refused), and the last line must be `OLLM DONE JOBS <ms>`.
  J-shaped and DONE-shaped lines inside a job's output stay in the comparison. A `> ` job line
  holding only spaces or tabs runs nothing, gets no J line and is not counted in JOBS. It prints
  `EQUAL` (exit 0) or `DIFFERENT` (exit 1); exit 2 is a usage error.

### `target a64efi`: an Arm program with no operating system (omega-mv `d7fbd565`, `50485583` and `5a260fc6`, observed 2026-11-12)

Observed on 2026-11-12 with the omc that omega-mv commit `5a260fc6907ba82565dd173b6369cd2bc158c6af`
carries. The target landed two commits earlier, at `d7fbd5658312e321b39edd992b27d8f3aefea882`, and was
corrected at `5048558380c6e0a1f72dd0c68e43ae846d2fd1db` and at `5a260fc6`; the compiler before
`d7fbd565` gives `omc: line 1: error 25` for the line. Every sentence below that is not true of all
three says from which commit it holds. Authority: that revision's `docs/A64-EFI.md`, `seed/a64efi/efirt.om` and `tests/a64efi/run.sh`.

- The exact first line `target a64efi` emits a PE32+ EFI application for 64-bit Arm UEFI firmware
  (`\EFI\BOOT\BOOTAA64.EFI`). Whole programs only: a unit without `fn main` is error 25 at line 1.
  Without `om2`, OM-2 forms such as an unsized array parameter (`edit uchar *`) are error 16.
- `om2` may be the line after the target line (`om2` first is error 16 at line 2). From `5a260fc6`
  the unit is then OM-2 in language with the OM-1 addressing: no global is pinned in a register. At
  `d7fbd565` and `50485583` the same two lines compiled but kept global bases in X18..X26, registers
  this target never sets, and the OM-2 word `scrub` cleared X18, the platform's register under UEFI: do
  not combine the lines with those compilers. From `5a260fc6` `scrub` clears X19..X26 here and leaves
  X18. `efirt.om` compiles under `om2` from `5a260fc6` (before, a local of it named `out` was
  error 16 there).
- Every Linux host word is error 25 at its line, `read` and `write` included, and so is a run-time
  pool (`global NAME T *`). (At `d7fbd565` `read` and `write` compiled, to a Linux system call that
  nothing answers; `50485583` refuses them.)
- `efi OP ARG A OFF N` has x86efi's contract (OP a literal 0..14, error 25 above 14, a non-literal OP
  error 16; `OFF + N` inside A or trap 3; bit 63 of the result marks an error). Here the operation is
  Omega code: the word is a call of the program's own
  `fn efirt op ulong arg ulong addr ulong n ulong to ulong`. Without one, the use is error 16. From
  `50485583`, one that is not four `ulong` parameters and a `ulong` result makes the use error 9; at
  `d7fbd565` any function of that name was called. It may be defined anywhere in the unit. Use
  `seed/a64efi/efirt.om` of the same omega-mv revision: it implements OP 1, 2, 10, 12, 13 and 14, and
  the others return `2^63 | 3`.
- Five words exist under this target only, all `ulong` in and out:
  - `fwcall F A0 A1 A2 A3 A4 A5` calls the address F with six arguments. 64 KiB of the Omega stack
    must be free, else trap 6.
  - `fwld ADDR W` and `fwst ADDR W V` load or store W bytes at a raw address. W is 1, 2, 4 or 8; any
    other W is treated as 1, not refused.
  - `fwsys K`: 0 ImageHandle, 1 SystemTable, 2 the counter, 3 its frequency, anything else MIDR_EL1.
  - `fwadr A OFF N`: the address of `A[OFF]`, with `OFF + N` inside A (trap 3).
  A wrong address is not caught: nothing is beneath the program.
- `efi` and the five words are reserved under this target. From `50485583`, defining a variable,
  parameter, global, constant, text or function with one of those names is error 16. At `d7fbd565`
  each of those definitions compiled, and where a value starts the word still won, so the name was
  silently ignored. Without the target line the five firmware
  words are ordinary names (a program may define `fwld` itself), and `efi` is ordinary with no target
  line but stays reserved under `target x86efi` (error 16).
- A sized array parameter (`edit uchar 8`, `view uchar 8`) cannot take a global (error 19): pass
  offsets and use the global by name, or take its address with `fwadr`.
- Error 12 is the register pool, as everywhere: a seven-argument `fwcall` in a function that already
  holds about a dozen live values runs out. Split the function; nesting calls inside the arguments
  is not what triggers it.
- Under `om2`, `dit 1` sets the processor's data-independent-timing bit and the return to the firmware
  does not put it back: write `dit 0` before returning.
- `sub` is a keyword: a variable named `sub` is error 16 (not specific to this target).
- A `fn efiexit to void`, when the program has one, runs once on every exit path (return, `exit`,
  trap) before the image returns to the firmware. From `50485583`, a function of that name with a
  parameter or a result is error 9, reported at the end of the unit; at `d7fbd565` it was called
  whatever its shape.
- Run evidence: `tests/a64efi/run.sh` (QEMU virt + EDK2; KVM on an AArch64 host) printed
  `SUMMARY pass=35 fail=0 not_run=1` at `5a260fc6`. One physical boot (at `d7fbd565`'s compiler; the
  image is byte-identical under the two later ones): a DGX Spark's firmware started aien-train's `ollm` built
  this way, and its 11 jobs equalled the Linux reference (`evidence/a64efi-dgx-spark-20261112/`). One
  machine is EXERCISED, not QUALIFIED.

### Historical quantity/check/next candidate (observed 2026-10-28)

| Item | Value |
|---|---|
| Repository | `github.com/aien-dev/omega-mv`, PR #911 head |
| Commit | `1fe5976d398646b17acabbf6d9dfae96b017e439` |
| Compiler source `seed/omc/omc.om` | 12,520 lines, sha256 `3f937160c823d3a90a6b4cc296f00f517f36ede7fd27a06505c998985ec62240` |
| Compiler `seed/out/omc` | sha256 `d6290c7663c2b4bafb59eb3fdf812476e977f4c144def71095c6248ef9b96b84` |
| Seed loader `seed/rung0/seed0.hex` | sha256 `baaf081fe6055a768485c5d25d7435681ce00b04cfa80b26c48169f78944e14d` |

Host-only observations below used a fresh clone checked out detached at this commit.
Hash and count commands: `sha256sum seed/omc/omc.om seed/out/omc seed/rung0/seed0.hex`
and `wc -l seed/omc/omc.om`; their observed values are in this table.
The fresh-clone `sh seed/omega-from-seed.sh` run exited 0 and printed:

```text
PASS seed0 408 bytes, rebuilds itself
PASS hex1 776 bytes, born from seed0
PASS asm2 2464 bytes, born from hex1
PASS om4 om4.bin 14224 bytes
PASS omc fixpoint d6290c7663c2b4bafb59eb3fdf812476e977f4c144def71095c6248ef9b96b84
PASS fwd exit 0
PASS fwd runs, exit 7
PASS mut exit 0
PASS mut runs, exit 0
PASS cycle exit 9
PASS assign exit 7
RC=0
```
This reproduces the independently recorded binary digest, not an independent
correctness proof or a full gate5/host qualification.


### Pending optional kernel-leaf experiment (2026-10-28; not an active pin)

Compiler [draft #925](https://github.com/aien-dev/omega-mv/pull/925) and bridge
[draft #38](https://github.com/aien-dev/omega-bridge/pull/38) describe an optional
restricted ABI experiment, not a prerequisite for Linux-hosted Omega policy.
Function-mode continuations/effect records can use the existing policy language;
kernel adapter, lifetime and non-leaf hardening requirements remain separate.

The host-tested compiler source is
`c4b4500d172690c8a72ae2df7124c1bf70c39173` (isolated base
`6999fa9e6dae4847c155ef4eacaece74f491d3ca`, distinct from FR9).
`seed/omc/omc.om` SHA256 is
`545e630349b45b826d49f8e75ed1fbc0e5d76c90410650f9945e0d89829441c8`;
experimental executable SHA256 is
`e7e95a8305fe0bf8331f579533b1fca69101eaf351fc5cea8208e3892a8733b8`.
The untouched seed remains
`d6290c7663c2b4bafb59eb3fdf812476e977f4c144def71095c6248ef9b96b84`.
Bridge source `9a4e5102a82c913699fb7c3dd99a2736cab2b3d6`,
`src/kernel_leaf.om`, has SHA256
`3f599cd22bc636084e81d4d3118a352da5ed1c42ce93624c88d7394ebed044cb`.
None replaces the current candidate/general-language/native-command pin.

The experimental `kleaf` directive permits one bounded unsigned scalar function,
normal x0 value/x1 status returns and allocated volatile-register clearing.
It rejects stack/calls/views/loops/host/OM-2 rather than claiming a general kernel
backend. Its `.om` bridge envelope matches only inspected
Linux `7.0.0-1019-nvidia` leaf tracing/PAC metadata; GNU binutils 2.42
performs assembly/object packaging. Native ET_REL generation is not added.
The compiler-side `seed/omc/kernel-leaf-experiment.py` requires clean compiler
and bridge commits and produced immutable host receipt SHA256
`254e2f3ea3acc3f9578e0854c6bd4664df234b3d8c9a9cf970a8c0c3ef8504d7`,
filed in #925. Self-rebuild, ABI/status/trap/register, refusal/mutant and explicit
single-kbuild-object comparisons passed. No module link/modpost/sign/load,
kernel execution, tracing exercise, DMA/IRQ or GPU qualification occurred.
The broader Linux effect contract is proposed only. Existing examples and
active pins are unchanged.

### Historical general-language pin (2026-10-25)

| Item | Value |
|---|---|
| Repository | `github.com/aien-dev/omega-mv`, branch `main` |
| Commit | `55f9b0af47de70a3d06357985cf99ae3e45c016f` (2026-10-25, merge of PR #766) |
| Compiler source `seed/omc/omc.om` | 7,838 lines, sha256 `2e35db7d6c2066fb4a20d19b8a9579c44caca9c9937b0594a89422010b673637` |
| Committed compiler `seed/out/omc` | sha256 `734f0a39319fbfa930bcc62cb30dbf06d47d78e126372b74f5baf478e6126b61` |
| Seed loader input `seed/rung0/seed0.hex` | sha256 `baaf081fe6055a768485c5d25d7435681ce00b04cfa80b26c48169f78944e14d` |
| Language document `docs/one_layer/OMEGESE.md` | blob `89a27d2e68519eb45c103abb23dfe05a68d8ad69` |

Every citation links to that commit: `https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/<path>#L<n>`.

### Rerun at omega-mv `f4df8239` (2026-11-05)

At this rerun the example gate pinned `f4df82394e35893dcf1354dda69a2fe028d94bc1` (#1022), `seed/out/omc` sha256
`3ad9f10f64309e7acf8a725082b28e23a2a4aeb07e98322fb4dc0fcd8fc93194`, built from seed at main
`2a1e6d29`. With only the pin moved and no expectation changed, `bash examples/gate.sh` against that
binary printed
`GATE PASS examples=110 pass=110 fail=0 omc=3ad9f10f64309e7acf8a725082b28e23a2a4aeb07e98322fb4dc0fcd8fc93194`
(exit 0) on 2026-11-05, Linux AArch64. Negative control: the gate pointed at the previous omc
`b4f45121…9b55` was refused with exit 2 (`GATE FAIL omc sha256 b4f45121…, pinned 3ad9f10f…
(omega-mv f4df8239…)`). On 2026-11-09 two examples were added (`examples/mistake_bound_input.om`,
`examples/bound_input_guard.om`, section 8) and the same gate against the same binary printed
`GATE PASS examples=123 pass=123 fail=0 omc=3ad9f10f…` (exit 0); with the three guard lines
(`if gt q 64` / `ret 0` / `end`) removed from `bound_input_guard.om` it printed
`FAIL examples/bound_input_guard: exit 104, expected 0` and `GATE FAIL examples=123 pass=122 fail=1`
(exit 1). Merged with `examples/trap1_divmin.om` (signed minimum `div` -1 is trap 1, exit 101; Hive NG
lane ng-ir), the same gate against the same binary printed `GATE PASS examples=124 pass=124 fail=0
omc=3ad9f10f…` (exit 0) on 2026-11-09; with that example's expected exit changed to 102 it printed
`FAIL examples/trap1_divmin: exit 101, expected 102` and `GATE FAIL examples=124 pass=123 fail=1`
(exit 1). The section below is the previous pin.

### Rerun at omega-mv `d3d1b1bc` (2026-11-04, previous pin)

The example gate pins main `d3d1b1bc7e3b970016a2176435f78c8f0251bad1` (#1015), `seed/out/omc`
sha256 `b4f45121f6c6d5d8a6ed0f5c4f3934b7cc4bec369bfa89523699bd33928f9b55`. #1015 adds the x86efi
target and leaves AArch64 output unchanged; with only the pin moved and no expectation changed,
`bash examples/gate.sh` against that binary printed
`GATE PASS examples=101 pass=101 fail=0 omc=b4f45121f6c6d5d8a6ed0f5c4f3934b7cc4bec369bfa89523699bd33928f9b55`
(exit 0) on 2026-11-04, Linux AArch64. Negative control: the gate pointed at the previous omc
`be8c5130…448a` was refused with exit 2 (`GATE FAIL omc sha256 be8c5130…, pinned b4f45121…
(omega-mv d3d1b1bc…)`). The section below is the previous pin.

### Rerun at omega-mv `9920aab1` (2026-10-31, previous pin)

The example gate pins main `9920aab1413983c2867d02d75b2276341595adb8` (#994), `seed/out/omc`
sha256 `be8c51301307555254fc59e351d281aae1aa096d91521777e33a41c8b446448a`. #994 changed only the
`scrub` emitter, and no example uses `scrub`; with only the pin moved and no expectation changed,
`bash examples/gate.sh` against that binary printed
`GATE PASS examples=101 pass=101 fail=0 omc=be8c51301307555254fc59e351d281aae1aa096d91521777e33a41c8b446448a`
(exit 0) on 2026-10-31, Linux AArch64. Negative controls: the gate pointed at the previous omc
`24caacf4…abb7` was refused with exit 2 (`GATE FAIL omc sha256 24caacf4…, pinned be8c5130…
(omega-mv 9920aab1…)`), and on a scratch copy `const N ulong 16` changed to 15 in
`examples/consts.om` ended `GATE FAIL examples=101 pass=100 fail=1` with exit 1 (`stdout differs
from consts.stdout`). The section below is the pin before.

### Rerun at omega-mv `3a163bc5` (2026-10-31)

The example gate then pinned main `3a163bc5eafa5be4b9ca97b7f17046c33f0d9032` (#857), `seed/out/omc`
sha256 `24caacf463cc29c5413d5b2565ef8f88c76e60a585bbad44d2388cb1ac29abb7`. With the previous tree
and only the pin moved, the gate against that binary ended `GATE FAIL examples=99 pass=97 fail=2`:
`mistake_bound_range.om` (`while ... bound 1000000`, valid since #848) and `mistake_for_bound.om`
(`for ... bound 10`, valid since #857) both compiled with exit 0 where error 8 and error 5 were
expected. `mistake_bound_range.om` now uses `bound 9223372036854775808` (error 8, line 4);
`mistake_for_bound.om` became `for_bound.om` (exit 10); `trap4_for_bound.om` (a value count 11 over
`bound 10`, exit 104) and `mistake_ir_bound.om` (`ir`, `while ... bound 1000001`, error 8, line 5)
are new. On 2026-10-31, Linux AArch64, `examples/gate.sh` against `24caacf4…abb7` printed
`GATE PASS examples=101 pass=101 fail=0` (exit 0). Negative controls on a scratch copy each ended
`GATE FAIL examples=101 pass=100 fail=1` with exit 1: `bound 9223372036854775807` in
`mistake_bound_range.om` (`compile exit 0, expected 8`) and `bound 4` in `for_bound.om`
(`exit 104, expected 10`). The gate pointed at the previous omc `2aec185d…d8d5` was refused with
exit 2. The section below is the previous pin.

### Rerun at omega-mv `91c83438` (2026-10-31)

The example gate then pinned main `91c83438daec0bdb88bf5c077cae10f3d15d365d` (#965), `seed/out/omc`
sha256 `2aec185d4ed6d7a6a5779ed656b4e56904742bde5551b02893fb5f73916ad8d5`. On 2026-10-31, Linux
AArch64, `examples/gate.sh` against that binary printed `GATE PASS examples=98 pass=98 fail=0`
(exit 0) with no expectation changed. The rerun also showed that code 25 is emitted (it has been
since the x86 integration `bf54b19f`): `target foo` as the first line is `omc: line 1: error 25`
under both `2aec185d` and the pre-#965 `7a8b84fc`. `examples/err25_target.om` now records it, and
the gate printed `GATE PASS examples=99 pass=99 fail=0` (exit 0); with its first line changed to
`target x86linux` (a known target) that example fails (`compile exit 0, expected 25`). Negative
controls on a scratch copy of the 99-program tree each ended `GATE FAIL examples=99 pass=98 fail=1`
with exit 1: `const N ulong 16` changed to 15 in `examples/consts.om` (stdout `15` instead of
`16`), and one byte appended to `consts.stdout`. The gate pointed at the pre-#965 omc `7a8b84fc…`
was refused with exit 2. The 2026-10-29 section below is the previous pin.

### Rerun at omega-mv `bf54b19f` (2026-10-29)

The example gate now pins this compiler. On 2026-10-29, Linux AArch64, `examples/gate.sh` against
`seed/out/omc` sha256 `62775d2a391cfef7cde64e387655caa9809a267093112910ec76bfa568f3712b` printed
`GATE PASS examples=98 pass=98 fail=0` after the keyword-prefix expectation was updated. The same
gate pinned to `2c824805…029f` had passed 98/98 with the old expectation. A copy of the new gate
pointed at `2c824805` was refused (exit 2).

| Item | Value |
|---|---|
| Commit | `bf54b19fa590e8ae925c0e80815516dbf41e7326` (2026-10-28, merge of PR #923) |
| `seed/omc/omc.om` | 15,624 lines, sha256 `96d51b63c8f451661ac715395078e04f39195e50c9e8fe37746cda121e4d7a1e` |
| `seed/out/omc` | sha256 `62775d2a391cfef7cde64e387655caa9809a267093112910ec76bfa568f3712b` |
| `seed/rung0/seed0.hex` | sha256 `baaf081fe6055a768485c5d25d7435681ce00b04cfa80b26c48169f78944e14d` (unchanged) |
| `docs/one_layer/OMEGESE.md` | blob `90fa5d0c32757da6e7c271e96406b75105ba8008` |

Two defects recorded at `e5b32567` are fixed in this compiler (the #904 integration, `e2662fff`):
`fn continue_x` compiles and the program exits 7 (`examples/defect_keyword_prefix.om`); `bitcast int`
of `uint 4294967295` compares equal to -1 and `add` 2 returns 1, and `bitcast uint` of `int -1`
compares equal to 4294967295. At `2c824805` those three programs were error 16, exit 2 and exit 2,
and `add` 2 trapped 1. `fn continue` is still error 16. The #775 empty-text defect was reproduced at
`2c824805` (see the bullet below); it is fixed at the guide pin and in omc `f4fa7951`, but not in the `2c824805` that the installed MCP server reported on 2026-11-11, so `part e 0 0` is
needed for an older vendored omc. Other "observed at e5b32567" lines below are dated history; the
example suite still matches them.

### Historical rerun at omega-mv `e5b32567` (2026-10-27)

Every example and rule in this file that a program can show was rerun on 2026-10-27 with the
compiler below, on a Linux AArch64 host only. The 2026-10-29 section above is current where it
disagrees with this list.

| Item | Value |
|---|---|
| Commit | `e5b32567a7aff3ce594e3254a622a846a6cd190b` (2026-10-26, merge of PR #868) |
| `seed/omc/omc.om` | 12,040 lines, sha256 `7703da00055fc0c7a91fcae43071df76a3f277dbe867cb284a3bdff3bedb7e1b` |
| `seed/out/omc` | sha256 `2c82480596bbdc50cda9626866209ef662d5834f278f839ff4ce0250c495029f` |
| `seed/rung0/seed0.hex` | sha256 `baaf081fe6055a768485c5d25d7435681ce00b04cfa80b26c48169f78944e14d` (unchanged) |
| `docs/one_layer/OMEGESE.md` | blob `119c559557e4f227dee348c0e0e1240c71a42df3` |

The executable record is [`examples/gate.sh`](../../examples/gate.sh): it refuses any other compiler
hash, then compiles and runs 98 programs (`examples/*.om` and this skill's `examples/*.om`) against
exact expected stdout bytes, exit statuses and compiler stderr lines. Observed:
`GATE PASS examples=98 pass=98 fail=0`. Negative controls on a copy each ended `GATE FAIL` with
exit 1: one changed digit in an expected stdout, an expected exit 105 changed to 104, an expected
stderr line number changed, a removed `.expect` file, and a changed program body; a compiler with one
appended byte was refused with exit 2. Arithmetic expectations were checked with Wolfram
(`examples/WOLFRAM.md`).

Changes and confirmations against the rules below, each observed with a program:

- **Hex literals are OM-2 only.** In an OM-1 unit `uint 0x10` is error 6. After an `om2` line it is
  16; `0X10` (uppercase prefix) is error 6, and the value must fit the type: `int 0xffffffff` is
  error 8 (`examples/om2_hex_rotr.om`, `mistake_om2_upper_hex.om`, `mistake_om2_int_hex.om`).
- **`+` is refused.** `y = x + 1` is error 5 and a value starting with `+` is error 3
  (`mistake_infix.om`). OMEGESE 9.9's "`+ - * /`" is still wrong at this pin.
- **Float to integer truncates toward zero and saturates; it never traps.** `long 1.0e30f64` is
  9223372036854775807, `long -1.0e30f64` is -9223372036854775808, `long -5.75f64` is -5,
  `uint -5.5f64` is 0, `uchar 300.0f64` is 255, and a NaN converts to 0 (`float_to_int.om`). Integer
  to integer conversion stays checked (trap 5).
- **The `=` of an assignment is optional** (OMEGESE line 24), so `return x` compiles as an assignment
  to a new name `return`. In a value function the missing `ret` then shows as error 18
  (`mistake_return.om`).
- **`for ... bound N` and the bound range** (since #848 and #857, in the pin since `3a163bc5`): `for i ulong
  n bound 10` compiles (`for_bound.om`, exit 10) and a count past the bound traps 4
  (`trap4_for_bound.om`); a bound is 1..9223372036854775807, so `bound 0` and `bound
  9223372036854775808` are error 8 (`mistake_bound_range.om`), and in IR mode it is 1..1000000
  (`mistake_ir_bound.om`). `trap` takes 1..14 (`trap 15` and `trap 0` are error 8; `trap 14` exits
  114).
- **Names (at `e5b32567`; since `12bdb787` the limit is 63 bytes, section 6):** an 8-character variable
  compiled and 9 was error 13; a 63-character function name
  compiled and 64 was error 13. `len` or `stat` as a variable is error 16, `free` is error 9, and
  `bits` is an ordinary name.
- **Placement:** a `struct` line after the first `fn` is error 9; `new` inside a block is error 9; a
  variable `new` length is error 16; `main` with a parameter is error 9. A `const` in function mode
  compiles.
- **Parameter slots, not parameter count.** Parameters fill x0..x5: an OM-2 unsized `view T *` /
  `edit T *` takes two slots (pointer, count), every other parameter one, a sized array included
  (OMEGESE 9.13 "Parameter slots"). Observed: 3 sized views plus 3 scalars compile and run; 2 unsized
  views plus 2 scalars compile; 2 unsized views plus 3 scalars, or 7 scalars, are error 9 on the `fn`
  line (`examples/om2_param_slots.om`, `mistake_om2_param_slots.om`, `mistake_seven_params.om`).
- **Function names of 9..63 bytes are not keywords by their first 8 bytes** (fixed in the #904
  integration, measured 2026-10-29 at omc `62775d2a`). `continue_x` compiles and returns 7
  (`examples/defect_keyword_prefix.om`). At omc `2c824805` the same file was error 16. An exact
  keyword name (`fn continue`) is still error 16.
- **OM-2 slices:** `part A off n` is only an argument to an unsized `view T *` parameter. As a value
  of its own it is error 9, to a sized parameter error 7, of a global error 19; `off + n` past the end
  traps 3 at run time (`om2_views.om`, `om2_part_trap.om`).
- **Errors 1 and 2 reproduce:** a directory as the compiler's stdin gives exit 1,
  `omc: line 0: error 1`; stdout on `/dev/full` gives exit 2 with the line after the last input line
  (`omc: line 5: error 2` for a 4-line unit). A 33rd `export fn` in an OM-2 unit is error 14; exports
  are function mode, so an `export` beside `fn main` is error 9.
- **The seeded C bridge accepts typed views at bridge main `29d9cff7`.** Rechecked 2026-11-06
  with `OMEGA_SEEDED_OMC=<e5b32567-omc> sh tools/bridge-seeded c unit.om`: a unit
  `fn first a view T 1 to T` / `ret get a 0` / `end` emits C with status 0 for each
  `T` in `uchar ushort uint ulong f32`; omega MCP compile also accepts all five.
  The earlier `uint`/`ushort`/`f32` error-24 refusal at bridge `bc11b30b` is obsolete
  after typed views [#73](https://github.com/aien-dev/omega-bridge/pull/73).
  The checked borrowed-view freestanding profile [#77](https://github.com/aien-dev/omega-bridge/pull/77)
  also covers these element kinds; see `omega-harness` for its separate ABI and limits.
- **A bool does not convert to a number at omc `e5b32567`.** Rechecked with MCP compile
  on 2026-11-06 (omc `2c824805…029f`, not the section 0 compiler):
  `x = ulong eq a 1` in a function is error 9 at that line; `ret ulong f u` when
  `f` returns bool is likewise error 9. `fn f a ulong to ulong` / `if eq a 1` /
  `ret 1` / `end` / `ret 0` / `end` compiles and emits seeded C successfully.
  Use the explicit branch rather than a numeric conversion of bool.
- **Error 24 needs more than 1 MiB of code inside one loop.** 40 functions of 4,000 checked `add`
  lines each compiled and ran, because each function's branches stay short. One `while` loop with
  270000 copies of `x = add x 1` was refused with `omc: line 270006: error 24` (the loop's `end`);
  with 140000 copies it compiled. The check is `disp19` (omc.om line 2465 at `e5b32567`, line 2956
  at `91c83438`): a conditional branch reaches at most 2^18 - 1 words forward. The recipe is in
  `writing-omega` section 11. Rerun 2026-10-31 with omc `2c824805` and with the then pin omc
  `2aec185d`: both give exit 24 and that line for 270000 copies, and exit 0 for 140000 copies (the
  program then exits 0). At `e5b32567`, codes 25 and 26 are not emitted by any `fail` call. Since
  #948 (`dc0d06e95`, in the pin since `3a163bc5`) every B.cond/CBZ/CBNZ imm19 and every B/BL imm26 site goes
  through one checked `bdisp` ([omc.om#L2982-L2992](https://github.com/aien-dev/omega-mv/blob/3a163bc5eafa5be4b9ca97b7f17046c33f0d9032/seed/omc/omc.om#L2982-L2992));
  the 8 MiB output ceiling of that omc (error 14) kept every B/BL inside its 128 MiB reach (since omc `c52e986e…`, 2026-11-11, output stops at the 134217728-byte reach itself, OMEGESE 9.6), so imm26 error 24
  is a defence no legal program reaches (`seed/qualification/security673/README.md`). Observed
  2026-10-31 at `3a163bc5e`: that directory's `gate669.om`, built with omc `24caacf4…`, ended
  `GATE669 PASS bounded Linux AArch64 execution and independent decoding only` (exit 0, host only);
  rerun 2026-10-31 at `9920aab14` with omc `be8c5130…`: compile exit 0, the same PASS line, exit 0
  (host only). `bdisp` is unchanged by #994.
- **Narrow `bitcast`:** at omc `2c824805`, `bitcast int` of `uint 4294967295` was not -1 and `add` 2
  trapped 1, and `bitcast uint` of `int -1` was not 4294967295. At omc `62775d2a` those two cases
  are correct (exit 1 and exit 1; `add` 2 returns 1). `ushort`/`short`, `uchar`/`byte` and `f32` to
  `int` were not retested on 2026-10-29. Do not assume they are fixed. Decode signed values
  arithmetically when you have not measured the pair (`examples/wire_le.om`).
- **`byte` is signed 8-bit** (`i8`, OMEGESE line 109); `char` is not a type (error 3).
- **Empty text through `view uchar *` (omega-mv #775).** The stale `len` depends on layout, so one
  passing two-text unit proves nothing (a 2026-10-29 two-text unit returned 0 on `2c824805` and
  `62775d2a`). Reproduced 2026-11-04 on the MCP omc `2c824805…` (`omega_run`), with
  `fn f t view uchar * to ulong` / `ret len t` under `om2`:
  - `text ta "abc"`, `text te ""`, `text tb "xy"`, `main` `ret int f te`: exit 36 (expected 0);
    `ret int f tb` exits 2 and `ret int f part tb 0 0` exits 0.
  - only `text e ""`, `ret int f e`: exit 28; adding `text f "0123456789abcdef0123456789abcdef"`
    makes it exit 60; `ret int f part e 0 0` exits 0.

  With the guide pin all three exit 0 (`be8c5130…` 2026-11-04, `b4f45121…` 2026-11-05; fixed by the
  #904 integration `e2662fff`). omega-mcp's source pin carries the fix; the installed server reported `2c824805…` on 2026-11-11, which does not. On an older
  vendored omc (anything built before `e2662fff`) pass `part e 0 0` instead
  (`examples/empty_text_part.om`). synapse-mcp hit it: every empty-text record arrived with len
  28-60 and positional arguments were refused as too long.
- **`and`/`or` are eager everywhere, not only in contracts.** `if and gt n 0 eq get a sub n 1 13`
  traps 3 (exit 103) when `n` is 0, because `get a sub n 1` still runs (`2c824805`, `omega_run`,
  2026-11-04). Guard an index with a nested `if`.
- **Skill examples rerun:** `fnv1a32.om` compile exit 0, empty stderr; `abc`, `a`, empty and 65535
  zero bytes gave `0be9471a`, `2c290ce4`, `c59d1c81`, `47dac371`, each exit 0; 65536 zero bytes gave
  exit 2 and no output; the prime changed to `16777617` gave `55bedcf5` for `abc`.
  `trap_narrow.om` compiled with exit 0 and ran with exit 105, and 44 without the unmasked store. The
  section 13 inline refusal gave exit 7, `omc: line 3: error 7`.
- **Section 11a contract fixtures rerun** from `seed/omc/contracts/`: `ok.om` exit 0, `requires.om`
  exit 109, `release.om` exit 0 and byte-identical to `erased.om`; `diagproof.om` stderr
  `omc-check 1 erased line=3 rule=constant-true kind=requires`, `diagrelease.om` stderr
  `omc-check 1 erased line=3 rule=release kind=requires`, each compile exit 0.

### Merged IR/wasm backend (2026-10-26)

Source: omega-mv main `3364a1dfd0ca50c1b82bf19ba34932d8bc10a7a9`,
[#787](https://github.com/aien-dev/omega-mv/pull/787), after the separate boolean IR
fix [#786](https://github.com/aien-dev/omega-mv/pull/786), merge
`87489da90a1a7a750fd4a7f9eeb005b1221721f6`. Source merge is not deployment.

| Backend item | Verified value |
|---|---|
| `seed/omc/omc.om` | sha256 `bd64bb6f20952818e155328f429ab6cd36bba213e3e00b60d796336f9d0c9343` |
| `seed/out/omc` | sha256 `befb8199db8c4bca188a494dfaac2a6f0ee5c36fcea11188c75666c55fce8a1d` |
| Prior main compiler at `ec07d25d5506d33567adbd4d9b518177b7933bad` | sha256 `499236398aabc652e2dae27fe4bdc4c5db3d3726314356e0dbef23e3345803ec` |
| `seed/wasm/irwasm.om` | sha256 `8dc7bf602eb882e26a18b9e2dc4cacdd3ad68827215e71874b14c4acb237ccf8` |

The compiler corrects IR-mode boolean AND/OR/XOR typing: all three previously
exited 7 and now compile to bytes identical to the C encoder, accepted by checker2.
Boolean arithmetic and shifts remain refused. The om4-built compiler and two
self-rebuilds are byte-identical; the full compiler referee/wrong-word-mutant gate
ended `GATE5 PASS`. Retained evidence:
`evidence/IR-BOOL-20261026/` from merged #786.

`seed/wasm/irwasm.om` is a seeded Omega backend for **scalar OSC IR v1**, not an
arbitrary foreign-source converter. It writes an import-free WebAssembly MVP module
and exports each function under its ASCII IR name. ABI tags bool/u8/u16/u32/i8/i16/i32
map to i32, u64/i64 to i64, void to no result. Internal canonical i64 locals preserve
width and signedness; signed overflow, invalid shifts/casts/division, explicit traps
and lowered loop guards become wasm runtime traps. Wasm does not expose Omega's
numeric trap code. Supported instructions: CONST/MOV/BIN/UN/CMP/CAST/CALL/TRAP/BR/CBR/RET.
Limits and exact mappings:
[`OMEGESE.md` section 11.1](https://github.com/aien-dev/omega-mv/blob/3364a1dfd0ca50c1b82bf19ba34932d8bc10a7a9/docs/one_layer/OMEGESE.md#L914).
Versions other than 1, memory/reference/arena/pool/slice tags and operations refuse.
The module is buffered so parse/type/capacity refusals have empty stdout.

Host command: `nice -n 19 sh seed/wasm/gate-irwasm.sh`.
Observed on Linux AArch64, Node v24.21.0 used **only as a read-only oracle**:
`PASS parity cases=129 units=13 traps=29; every export exercised`.
The parity checker rejected an add-to-sub IR-byte mutant with exit 1; two translations
of every unit were identical, and named refusal exits were pinned with empty stdout.
Source-bound full logs/artifacts: `evidence/IRWASM-20261026/` from merged #787.
Re-exercised at head `0e81d5a6f990000f1dca50f05f0c6050f7cdf9a5` before merge;
the backend gate did not run browser integration or GPU qualification.

Existing guide examples were rerun with this compiler: FNV `abc` emitted
`0b e9 47 1a`, compile/run exit 0; `trap_narrow.om` compiled with exit 0 and ran with
exit 105. Removing only the unmasked store (negative control) changed the run exit
to 44. The historical examples and their old measured evidence below remain intact.

Downstream browser integration is separately **merged**, not qualified as deployed here:
[aienos.com #109](https://github.com/aien-dev/aienos.com/pull/109), merge
`a6aec5e2628804abd27101ba184d7a319f95774e`; #108 closed as superseded.
Its existing OM-1 compiler pin `734f0a39319fbfa930bcc62cb30dbf06d47d78e126372b74f5baf478e6126b61`
compiled the same upstream `irwasm.om` to **identical** backend bytes
`2d235a70c39ac1461a09c41e10e058d962b767ae83893cdcfc693ef6c47182e6`.
No site compiler pin bump was necessary. `irwasm.provenance` records the source and build.
The site unit `om/hive-page/fresh.om` accepts clock/timestamps, the caller's stale
threshold and fetch status; `check.sh` uses an `ir` header and the pinned backend to
produce `public/wasm/hive-fresh.wasm`, sha256
`af9e1fb0d9e736949b2aa83c0bf978ac2d98f37428a8507176abaa1dd50b777b`.

`freshness-js.om` emits the loader and explicit JS load-failure fallback.
`data-fresh-engine="wasm|js"` discloses the engine; the four state codes are
0 fresh, 1 stale (strictly past the supplied threshold), 2 backwards timestamp,
3 interrupted fetch. Source-clock trust gating remains separate. Browser-supplied
fractional elapsed age is rounded upward only at the integer wasm boundary,
preserving a strict comparison against the validated integer threshold.
`sh om/hive-page/gate-fresh.sh` compared ten boundary cases with actual native
AArch64 execution and read-only Node wasm execution. Real Chromium poll fixtures
exercised all four wasm states, incorrect-MIME arrayBuffer loading, and one-byte
module corruption falling back to JS. Corrupting that byte on disk made the
x86_64-compatible asset hash test fail with exit 101; original bytes were restored.
Historical evidence/fixtures/results remain `om/hive-page/fresh-evidence.log` and sibling
`fresh-*` files on closed #108, not in the #109 main tree. These were synthetic acceptance
feeds, not production telemetry. The helper source and wasm artifact were carried over
byte-identically. Production browser verification, deployment and GPU qualification
remain NOT_RUN by this guide update.

### Current main, OM-2 contract and the 1.0 roadmap (2026-10-26)

omega-mv main `19f014f2178ca9cd3473728fe00a475a2398c409` (merge of
[#801](https://github.com/aien-dev/omega-mv/pull/801)) changed no compiler file after `3364a1dfd`:
`seed/out/omc` and its sidecar are still `befb8199...8a1d`, the backend pin above. Read only; not
rebuilt for this note.

- **OM-2 is merged.** The opt-in profile (first non-`note` line `om2`, `om2 diag` or `om2 fmt`)
  landed through [#750](https://github.com/aien-dev/omega-mv/pull/750),
  [#753](https://github.com/aien-dev/omega-mv/pull/753),
  [#754](https://github.com/aien-dev/omega-mv/pull/754),
  [#764](https://github.com/aien-dev/omega-mv/pull/764), the SHA-256 cutover
  [#776](https://github.com/aien-dev/omega-mv/pull/776) and the qualification harness
  [#752](https://github.com/aien-dev/omega-mv/pull/752). What `omc` implements is
  [OMEGESE section 9.13](https://github.com/aien-dev/omega-mv/blob/19f014f2178ca9cd3473728fe00a475a2398c409/docs/one_layer/OMEGESE.md#L624).
- **The normative OM-2 contract is on main since #801**, byte-identical to branch `om2/contract`
  @ `23fc7f5c9`: `spec/omegese-om2.md` sha256 `245bb74e940c811ab325e6fabb33f0599ad46aaf6b9064fd2750c43980040881`,
  `spec/omegese-om2-errata.md` (E1..E18) `7b8c1ea58738806cfc29a145a2d60ede5e1c399366a1665004859304bdd2d671`,
  `spec/omegese-om2-measure.md` `507702d0e69ccc76cefb3675e2b22f7279497d362b42ee3043f3a1057aa17bad`.
  Before #801 these files existed only on that branch; older notes that call the contract "missing"
  or "draft only" are stale.
- **OM-2 is frozen.** `spec/omegese-om2.md` says "A change after freeze needs `omegese-om3.md`", and its
  sha256 `245bb74e…` is pinned by `evidence/OM2-COMPILER/*/PINS.txt` and
  `seed/qualification/om2/oracle/s0s2/PROVENANCE.txt`. Never edit it to add a feature: write the
  addition in `spec/omegese-om3.md` (first proposed in draft omega-mv#1008, not on main 2026-11-04).
  The errata file only resolves conflicts inside the frozen text.
- **Omega 1.0 roadmap:** [`docs/ROADMAP-1.0.md`](https://github.com/aien-dev/omega-mv/blob/19f014f2178ca9cd3473728fe00a475a2398c409/docs/ROADMAP-1.0.md),
  milestones RM1..RM11 with acceptance gates, tracked in
  [#790](https://github.com/aien-dev/omega-mv/issues/790) (gate coverage),
  [#791](https://github.com/aien-dev/omega-mv/issues/791) (contracts),
  [#792](https://github.com/aien-dev/omega-mv/issues/792) (efficiency),
  [#793](https://github.com/aien-dev/omega-mv/issues/793) (memory model),
  [#794](https://github.com/aien-dev/omega-mv/issues/794) (strings),
  [#795](https://github.com/aien-dev/omega-mv/issues/795) (modules),
  [#796](https://github.com/aien-dev/omega-mv/issues/796) (bridge FFI),
  [#797](https://github.com/aien-dev/omega-mv/issues/797) (diagnostics),
  [#798](https://github.com/aien-dev/omega-mv/issues/798) (targets),
  [#799](https://github.com/aien-dev/omega-mv/issues/799) (compiler trust and C retirement),
  [#800](https://github.com/aien-dev/omega-mv/issues/800) (stability). It is a plan, not a readiness
  claim; a gap listed there is missing, not impossible.
- **Gate coverage at main:** `seed/wasm/gate-irwasm.sh` and `seed/qualification/om2/gate.om` are
  merged but no `tests/gates/*.gate` runs them (RM1, #790). `tests/gates/run.sh seed` passing says
  nothing about OM-2 fixtures or irwasm; run those yourself and report them separately.
- **OM-2 defect** [#775](https://github.com/aien-dev/omega-mv/issues/775), closed 2026-10-29: an
  empty `text` passed to a `view uchar *` parameter was reported to see the next text's bytes
  (`len` 32, not 0). Fixed by #897 inside the #904 merge `e2662fff`, an ancestor of main
  `bf54b19f`: an empty `text` is now a sized array of length 0. On 2026-10-29, with main
  `seed/out/omc` `62775d2a...712b` (AArch64 host), `seed/omc/om2/s4/v-text-empty.om` compiled
  and ran with exit 0, and `v-bad-text-empty.om` refused with `omc: line 5: error 21`. Compiler
  pins in this file older than the #904 batch predate the fix.
- **Semantic tools, merged:** `seed/semhash` ([#830](https://github.com/aien-dev/omega-mv/pull/830),
  train r4, main merge `f9a9a40b`, 2026-11-02) is a per-function meaning hash plus `diff` that ignores
  local/parameter renames, notes, layout and function order; its oracle requires `omc(canon(x))` to be
  byte-identical to `omc(x)` for every accepted unit. `seed/effects`
  ([#820](https://github.com/aien-dev/omega-mv/pull/820), train r1, main squash `f56a372a`, 2026-10-30)
  is described in section 9. Both build by concatenation and do not change the compiler. Observed
  2026-11-04 at main `d3d1b1bc`, omc `b4f45121…`: `sh seed/semhash/check.sh` printed
  `SEMHASH PASS cases=249 controls=13`, exit 0.

### Merged compiler batch: contracts, capacity and f32 returns

Omega main `91b3c9326919faf1491e29ae9276929e8349b8c7` merges #768, including executable
contracts #807 and f32 return repair #812. Status: MERGED and EXERCISED on arm64 Linux;
not GPU qualification. The batch receipt is `evidence/BATCH-189ada82/README.md` at that commit.
Host qualification with C oracles, gate5, contract checks and mutants, float and capacity
boundaries and IR-trap mutants passed. Frozen C2 retains three expected failures from the
intentional capacity expansion; `manifest-c2-capacity.txt` records those three newly accepted
units separately. Do not claim the frozen manifest itself passes or rewrite it.

| Item | Value |
|---|---|
| `seed/omc/omc.om` | 11,555 lines, sha256 `de7f5c8035608c244fb612ed5bf7691ae22d3b64735a5e7122fe9d0c67853d2b` |
| `seed/out/omc` | sha256 `189ada82e00bb440cb41351bd252cc68c54a1b1050051cc42a1df700081c3b54` |
| Language text | `docs/one_layer/OMEGESE.md` section 12, "Executable native contracts, version 1" |
| Fixtures | `seed/omc/contracts/contracts.cases` (44 rows), `mutant.cases` (2 mutants, both must FAIL) |
| Size ledger | `seed/omc/size-history.tsv`, row `RM2-capacity-f32` with that sha256 |

At that commit the capacity was 4096 functions, 8192 names and 524288 call sites per unit (since 2026-11-11 these three tables have no fixed capacity; the fixed tables OMEGESE 9.6 lists remain, section 11). Native `to f32`
returns now work: internal void return code 12 is distinct from f32 value type 10 and f64 11.
`gate8.sh` exercises f32 values and rejects void-as-value (7) and f32 fallthrough (18).
Consumers must explicitly migrate and qualify their own pins; a main merge does not deploy them.

### Compiler batch 3 (merged #904; superseded on main by #923)

[omega-mv#904](https://github.com/aien-dev/omega-mv/pull/904) merged at
`e2662fffbce1c21ef09da71c0d8808133a6af8ab`; that merge carries the same `omc.om` and
`seed/out/omc` hashes as the tested source below. Tested on 2026-10-28 at
`7bce2a4fddc43268ac2af09cddc4a5a67d78312d` over main `d94a503f7`, merges #896
(integer `bitcast` re-extension), #897 (empty `text` sized `nm_len 0`, view count 0; closes the
#775 defect above), #898 (function names that start with a keyword) and #903 (`pread`/`pwrite`
destination writable check) and reseeds `seed/out/omc` to sha256
`1811d4047f118440cc35e995261af6768b606148cb17e18c42158afd15fcad58` (12,577 source lines, 418
functions, size-history row `RM-batch3-current`). Compiler source SHA-256:
`d33ef5cab603f85a5cbcbdfdd55391f2ce0448bfcbc5fecbf0393599b636ef04`.
Status when recorded: HOST_TESTED before merge; merged in source, not deployed. The targeted regression cases, seed/GATE5,
OM-2 s1 through s4 and their mutants, current-language quantity cases, diagnostic experiment,
bindings/parity, JSON/HTTP, WebAssembly, CPU OpenCL, IR-trap checks and local TLS suites pass.
The frozen C2 corpus still fails its six historical assertions; its capacity and batch2
replacement manifests pass. TLS live-internet parity and GPU gates are NOT_RUN.
The earlier `397346de` receipt remains immutable history in `evidence/BATCH-397346de/`.
At this new pin, the guide's FNV example with `abc` outputs `0be9471a` (exit 0), the narrowing
example exits 105, and removing its unmasked store exits 44. All compile with empty stderr.
Main has since moved to the x86 integration compiler `62775d2a...712b` and then to `2aec185d…d8d5` (section 0); cite
`1811d404...ad58` only as the #904 merge pin, never as current main or as x86 qualification.


Re-check recipe (read only, in a fresh clone, never in a shared working tree another agent may be using):

```sh
git clone https://interplane.io/projects/omega-mv/repo.git omega-src
git -C omega-src checkout f4df82394e35893dcf1354dda69a2fe028d94bc1
git -C omega-src rev-parse HEAD
sha256sum omega-src/seed/omc/omc.om omega-src/seed/out/omc
```

If the hashes differ from the table, the rules below are unverified for that tree. Read the changed
parts of `OMEGESE.md` and `omc.om` first.

Status words used here: **implemented** (in `omc.om` at the pin), **gated** (a committed gate script
or fixture checks it), **author-verified** (the repository records a run; not re-run for this note),
**proposed** (described, not on `main`). Nothing here is hardware qualification, and nothing here is
deployed anywhere.
### `qty`: checked quantities, not modular words

At the current candidate pin, `qty` is distinct from `ulong`. Do not silently mix
quantity arithmetic with modular words. Save this as `qty-overflow.om`:

```text
fn main to int
a = qty 18446744073709551615
b = qty 1
c = add a b
ret int 0
end
```

Use the section 1a compile/run recipe with `prog.om` replaced by `qty-overflow.om`.
Observed: compile exit 0, empty stderr; run exit 101, empty stdout and stderr.
The boundary literal is copied from the pinned `tests/quantity/qty_add_overflow.om`.

Negative control: change only `a = qty 18446744073709551615` to `a = qty 0`
and `ret int 0` to `ret int c`. Observed: compile exit 0, run exit 1,
empty stdout/stderr. The trap is not an unconditional program exit.

For the modular contrast, replace both `qty` spellings with `ulong` and return
`int c`. Observed: compile exit 0, run exit 0, empty stdout/stderr: `ulong`
still wraps. Mixed operands are refused, not coerced:

```text
fn main to int
a = qty 1
b = ulong 1
c = add a b
ret int 0
end
```

Observed: compile exit 7, empty stdout, stderr:

```text
omc: line 4: error 7
```

### `check` and `next`: text diagnostics and prefix context

These are leading input lines to the seeded compiler, not command-line flags
and not the legacy C `omegese next` interface. At the current candidate pin:

```sh
printf 'check\nfn main to int\nret true\nend\n' | seed/out/omc
```

Observed stdout (exit 7):

```text
omega-diag v1
om1 TYPE span=19-23 FINAL REPAIRABLE code=7 line=2 expect=value found=true
```

Observed stderr:

```text
omc: line 3: error 7
```

Negative control: replace `ret true` with `ret 0`. Observed exit 0, empty stderr,
stdout exactly `omega-diag v1` followed by a newline. Check mode emits diagnostics,
not an executable. Its record line is relative to the program after the leading
mode line; the ordinary stderr line includes that mode line.

```sh
printf 'next\nfn main to int\na = ulong 3\nwhile lt a 9\n' | seed/out/omc
```

Observed exit 0, empty stderr, stdout:

```text
omega-query v1
scope: function
constructs: ret if while for trap exit put end note break continue
names:
a ulong local
functions:
fn main to int
```

This is prefix context (scope, constructs, visible names and signatures), not a
promise of an exact next-token mask. The unfinished loop above is intentional.
Negative control: compare the observed query with a copy whose name line is
`a ulong param`. Observed comparison: unequal (`REJECTED`), so a local/parameter
kind error is detectable.
