<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omegese profile OM-3: additions after the OM-2 freeze

Status: PROPOSED (draft omega-mv#1008, 2026-10-31). Not frozen, not reviewed by the #599
language-evolution coordinator. `spec/omegese-om2.md` is frozen and says "A change after freeze needs
`omegese-om3.md`"; this file is where such changes are written. It is additive to
`spec/omegese-om2.md`, its errata and `docs/one_layer/OMEGESE.md`, which stay normative for everything
not stated here.

## 0. Opt-in and compatibility

- Each addition below names the units it applies to. Section 1 applies to units whose first line that
  is not a `note` is `om2`; this draft adds no `om3` line. Whether later additions need their own
  opt-in line is open.
- **C1 and C2 of OM-2 still hold.** Every OM-1 unit keeps its meaning, error code and line, and the
  frozen C2 manifest compiles byte-identically. An addition may only turn an OM-2 refusal into an
  accepted unit; it never changes the output of a unit that compiles today.
- **C3 still holds.** The compiler source stays inside om4's language and om4's function limit.

## 1. Host words in function mode (#1008)

- An OM-2 function unit (first line `om2`, no `fn main`) may use the host words `fopen`, `fclose`,
  `fstat`, `stat`, `lstat`, `getuid`, `geteuid`, `getgid` and `getegid` (OMEGESE.md section 10) on
  AArch64, with their program-mode meaning and machine code.
- The same units may use the clocks `monons`, `realns` and `sleepns` and the device words `devctl`,
  `mapnew`, `mapdrop`, `mapread`, `mapwrite`, `devcall`, `uvmctl`, `mapaddr`, `mapget`,
  `mapset`, `maphold` and `mapbind` (`seed/host/MAPPING.md`). Function-mode entry31
  is a data pointer to a32-byte capacity/generation header followed by1..4098
  32-byte owned slots; handles have13 low slot bits. The bridge supplies an
  explicit context with disjoint generation ranges and serializes its calls.
  Fixed bind can replace only the whole owned PROT_NONE reservation; failure
  unmaps/retires the token if cleanup succeeds. Cleanup failure traps3 with a
  quarantined owner: bind/read/write refuse; mapaddr/drop remain available,
  and destroy stays busy until drop succeeds. Neither outcome promises to
  preserve a reservation. An absent table pointer may fault, not status34.
- **Context ABI revision is DRAFT and requires Drake approval before merge.**
  It supersedes the unmerged#1040 raw128-slot function-mode format, not an
  accepted frozen OM-2 feature. The bridge must reject incompatible mapping
  compiler/runtime fingerprints. Program-mode raw128 slots/eight slot bits,
  frozen C2 manifest, pure and file/identity units stay unchanged.
- Every other host word in function mode, any host word in an OM-1 function unit, and any host word for
  another target is error 9.
- These words do not form a sandbox: a caller that embeds such a unit grants it the file and identity
  view (and, for the device words, the ioctl and mapping view) of its own process, so the omega-bridge refuses a unit that names one unless the caller opts in.
- Gate: `seed/omc/om2/fnhost/fnhost.cases` with the mutants in `seed/omc/om2/fnhost/mutants.cases`,
  run by `seed/host/check.sh`.

## 2. Zero-Pointer Linear Silicon Capability & Hardware-Fence Profile (`om3`, Strand 5 Aegis)

Added 2026-11-26 in response to RCCA `evidence/RCCA-SPARK-DMA-UAF-20261126/` (unified-memory GB10
GPU DMA use-after-free in legacy C `aien_gpu.ko` that overwrote Linux VFS `inode_cache` slab memory
with raw IEEE-754 `f32` tensor data).

- **Opt-in header:** A unit whose first line is `om3` opts into the Zero-Pointer Linear Silicon
  Capability & Hardware-Fence profile. `seed/out/omc` (`om2`, SHA-256
  `85b84c6de85083e4d9d2368015c1ddcab3d863aada922be0e63d774dddf23134`) stays byte-for-bit frozen and
  untouched; Strand 5 (`seed/helix/strand5_aegis/om3_aegis.om`, built on `@ng` + `ΩIR v2` +
  `OMEGA-MEMO`) verifies every `om3` unit statically, memoizes the cryptographic proof certificate
  in `OMEGA-MEMO` (`OMEM` v1), and erases all capability directives into zero-runtime-overhead `om2`
  for `@ng front-ir -> @ng opt -> @ng a64` or `seed/out/omc` compilation.
- **Five Compile-Time Silicon Safety Laws (0 runtime instructions on hot paths):**
  1. `NO_RAW_PTR` (`OM3_ERR_RAW_PTR = 101`): Raw pointer casts, untyped address arithmetic, firmware
     accesses, device-mapping primitives, and kernel escape hatches (27 banned words: `fwld`, `fwst`,
     `fwadr`, `fwcall`, `fwsys`, `efi`, `rawptr`, `unsafe_ptr`, `ptr_cast`, `dma_addr`, `put_page`,
     `mapaddr`, `mapnew`, `mapdrop`, `mapread`, `mapwrite`, `mapget`, `mapset`, `maphold`, `mapbind`,
     `devctl`, `devcall`, `uvmctl`, `vm_insert_pages`, `kfree`, `execprog`, `execenv`, plus `target`)
     are statically refused.
  2. `DISJOINT_DOMAINS` (`OM3_ERR_VA_OVERLAP = 102`, `OM3_ERR_DOMAIN_ALIEN = 110`): Every `@region`
     belongs to a single exclusive hardware domain (`1=CPU_HOST`, `2=CPU_KERNEL_SLAB`,
     `3=GPU_DEVICE_DMA`, `4=GPU_PT_GMMU`, `5=MMIO_BAR0`, `6=SHARED_UNCACHED`). Physical ranges
     across distinct domains and GPU virtual-address mappings across ALL user and kernel buffers
     (`@map`) MUST be pairwise disjoint; `DOM_CPU_KERNEL_SLAB` can never be GPU-mapped or targeted
     by GPU DMA.
  3. `DMA_FENCE_LINEAR` (`OM3_ERR_MISSING_UNMAP = 104`, `OM3_ERR_MISSING_TLB = 105`,
     `OM3_ERR_UNFENCED_DMA = 106`, `OM3_ERR_VMA_LEAK = 107`, `OM3_ERR_USE_AFTER_RECLAIM = 108`,
     `OM3_ERR_DOUBLE_RECLAIM = 109`): Reclaiming a GPU-mapped region back to host memory (`@reclaim`)
     statically requires the complete linear hardware transition sequence:
     `@unmap` (PTEs cleared) -> `@tlbinval` (GMMU TLB invalidated) -> `@fence_drain EPOCH` (in-flight
     GPU compute/copy epoch drained) -> `@vma_revoke` (userspace VMA pins == 0) -> `@reclaim`.
     Skipping any step, or leaking a live mapped/TLB-flushed GPU VA at `ret`/`exit`/`trap`/EOF, is
     a compile-time refusal.
  4. `SPEED_LIMIT_ZERO_RT` (`OM3_ERR_OOB_STATIC = 103`): Every `@access NAME OFF LEN` proves
     `LEN > 0`, `OFF + LEN` non-wrapping, `OFF + LEN <= SIZE`, and (when GPU-mapped) `OFF + LEN <= VLEN`
     at compile time, then erases all metadata before codegen so the emitted AArch64 / SM121 machine
     code runs at 100% hardware speed with zero runtime capability tags, reference counts, or bounds
     branches.
  5. `CFG_LINEAR_SOUNDNESS` (`OM3_ERR_CFG_DIVERGE = 112`): Structured Omegese control flow (`fn`,
     `if`/`else`, `while`/`for`, `ret`/`exit`/`trap`, `break`/`continue`, `end`) is checked with
     exact linear-typestate block snapshots: conditional arms that fall through must converge to the
     identical capability state, early returns/exits must pass full leak & fence checks, and loop
     bodies/`break`/`continue` must preserve the loop-entry capability invariant.
- **Machine-checked soundness:** `seed/helix/proofs/Om3MemorySafety.lean` (Lean 4.36.0, 0 `sorry`,
  standard axioms only) proves global multi-step inductive invariant preservation
  (`step_preserves_wellFormed`, `runTrace_preserves_wellFormed`,
  `trace_guarantees_kernel_slab_isolation`), 4-step fence necessity, static physical + GPU VA bounds
  soundness, and 9 negative-control counterexamples reproducing the 2026-11-26 Spark `aien_gpu.ko`
  crash bugs.
- **Gate:** `sh seed/helix/strand5_aegis/strand5_verify.sh` and `sh seed/helix/hive_shield/hive_shield_gate.sh`.

## 3. Observation-Directed Compiler, Backward `ObserverMask` Propagation, and `OM3C01` Rewrite Certificates (M3)

Added 2026-12-13 (registered in `aien-architecture-mv/registry/MAGIC_REGISTRY.tsv` commit `bba051393dfceabea20ba5c35e6ade61aeab3f1d`). Strictly additive to Sections 0 through 2; frozen `seed/out/omc` C1/C2/C3 compatibility remains byte-identical.

### 3.1 Minimization Law
An OM-3 observation-directed compiler (`seed/ng/om3/om3c.om`) selects the least-cost verified realization that:
1. Preserves every bit declared in the backward-propagated 8-bit `ObserverMask` (`0:NET, 1:LIVE, 2:TOTAL, 3:TENSION, 4:REJECTION, 5:UNCERTAINTY, 6:HISTORY, 7:BOUNDS`).
2. Preserves all non-bypassable arithmetic safety invariants (packed 32-bit `(9/9/11/3)` overflow refusal `rc=75`, observer refusal `rc=76`, RNS/resource refusal `rc=77`, certificate tamper refusal `rc=61`).
3. Emits a verifiable `OM3C01` rewrite certificate whenever an algebraic transformation eliminates intermediate operations.

### 3.2 Backward 8-Bit `ObserverMask` Propagation (`seed/ng/om3/obs_mask.om`)
Given an acyclic computation graph $G = (V, E)$ with sink observer demands $M_{\text{sink}}(v) \subseteq \{0..7\}$:
- Every node inherits the bitwise OR of its consumers' required masks:
  $$M(u) = M_{\text{sink}}(u) \cup \bigcup_{(u, v) \in E} \mathrm{pull}(u, v, M(v))$$
- Any downstream sign certification consumer forces `OBS_NET | OBS_REJECTION | OBS_UNCERTAINTY | OBS_BOUNDS` (`0xb1`) onto all upstream producers.
- Signed-only algebraic cancellation or inverse-pair elimination is permitted **if and only if** `M(u) == OBS_NET` (`0x01`) AND static domain certification proves zero overflow across all 12 eliminated stages. If any bit in `0xfe` (`LIVE`, `TOTAL`, `TENSION`, `REJECTION`, `UNCERTAINTY`, `HISTORY`, `BOUNDS`) is set, signed-only elimination MUST fail closed with `rc=76`.

### 3.3 Lifted 6-Switch Mobius/Zeta 12-Stage Static Bounds (`seed/ng/om3/bounds.om`)
Over the $2^6 = 64$ subset lattice, the 12-stage lifted transform applies 6 stages of Witness Mobius subtraction ($W[m] \leftarrow W[m] \ominus W[m \setminus \{b\}]$) followed by 6 stages of Witness Zeta addition ($W[m] \leftarrow W[m] \oplus W[m \setminus \{b\}]$). For any input where every coordinate satisfies $P + N + R_{\text{alg}} \le U$ and $R_{\text{trunc}} = 0$:
- Worst-case intermediate and final bounds across all 12 stages are exact:
  $$P \le 365 U, \quad N \le 365 U, \quad R_{\text{alg}} \le 729 U, \quad R_{\text{trunc}} = 0$$
- **Certified unit domain ($U = 1, R_{\text{trunc}} = 0$):** `P <= 365 <= 511`, `N <= 365 <= 511`, `R_alg <= 729 <= 2047` fit inside packed 32-bit `(9/9/11/3)` registers with zero overflow. Because $\mathrm{Net}(\mathrm{zeta}_6(\mathrm{mobius}_6(x))) = \mathrm{Net}(x)$ for all 64-coordinate vectors, `om3c` eliminates the 12-stage inverse pair completely under `ObserverMask = 0x01` without running any runtime preflight.
- **Double-unit counterexample ($U = 2$):** On all-positive input `(2, 0, 0, 0)` per coordinate, full-mask $m = 63$ reaches `P = 730 > 511` and `N = 728 > 511`. Static certification refuses elimination (`rc=75`) and mandatory packed execution traps with `rc=75`.

### 3.4 `OM3C01` Binary Rewrite Certificate Layout (`OM3C01-REWRITE-V1`)
All multi-byte integers are little-endian. Canonical v1 size is **96 bytes** with trailing FNV-1a 64-bit checksum (`offset=0xcbf29ce484222325`, `prime=0x100000001b3`):

| Offset | Size | Type | Field | Normative Meaning |
|---:|---:|---|---|---|
| `0` | `6` | `[u8; 6]` | `magic` | Exact ASCII `"OM3C01"` |
| `6` | `1` | `u8` | `version` | Must be `1` |
| `7` | `1` | `u8` | `observer_mask` | Certified 8-bit `ObserverMask` (`0x01` for NET-only elimination) |
| `8` | `2` | `u16` | `rewrite_id` | `1=MOBIUS6_ZETA6_NET_ELIM`, `2=CHECKED_PACKED_FALLBACK` |
| `10` | `2` | `u16` | `domain_max_units` | Certified input unit cap $U$ (`1` for certified unit domain) |
| `12` | `4` | `u32` | `flags` | `bit0=ELIM_APPLIED`, `bit1=PREFLIGHT_FREE`, `bit2=PACK32_CERTIFIED`, `bit3=RTRUNC_ZERO_CERT`, `bits4..31=0` |
| `16` | `8` | `u64` | `bound_p` | Certified worst-case `P` (`365`) |
| `24` | `8` | `u64` | `bound_n` | Certified worst-case `N` (`365`) |
| `32` | `8` | `u64` | `bound_ralg` | Certified worst-case `R_alg` (`729`) |
| `40` | `8` | `u64` | `bound_rtrunc` | Certified worst-case `R_trunc` (`0`) |
| `48` | `8` | `u64` | `pack32_cap_p` | Packed 32-bit `P`/`N` cap (`511`) |
| `56` | `8` | `u64` | `pack32_cap_r` | Packed 32-bit `R_alg` cap (`2047`) |
| `64` | `8` | `u64` | `src_fnv64` | FNV-1a 64-bit digest of original checked `.om` program |
| `72` | `8` | `u64` | `dst_fnv64` | FNV-1a 64-bit digest of emitted target `.om` program |
| `80` | `8` | `u64` | `proof_ref` | FNV-1a 64-bit proof obligation tag (`MobiusZetaBounds.lean`) |
| `88` | `8` | `u64` | `cert_fnv64` | FNV-1a 64-bit checksum over bytes `[0 .. 88)` (`rc=61` on mismatch) |

Any malformed header, invalid bound (`bound_p > pack32_cap_p`, `bound_n > pack32_cap_p`, `bound_ralg > pack32_cap_r`, `bound_rtrunc != 0` when `ELIM_APPLIED` is set), forbidden observer bit (`observer_mask != 0x01` when `ELIM_APPLIED` is set), or 1-bit FNV-64 checksum mismatch MUST fail closed with exit code `61`.

- **Gate:** `sh tests/om3/gate_m3.sh` (machine-checked bounds in `proofs/om3_om4/MobiusZetaBounds.lean`).
