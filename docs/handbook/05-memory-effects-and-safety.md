<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Chapter 5: Memory Model, Effects, Capabilities, and Runtime Semantics

## 5.1 Memory Safety Without a Garbage Collector or Borrow Checker

Most systems languages pick one of three memory models: manual heap management (`malloc`/`free`, prone to use-after-free and double-free), garbage collection (unpredictable pauses and runtime overhead), or complex lifetime-polymorphic borrow checking.

Omega takes a fourth path tailored to deterministic systems and AI workloads: **structured, bounded, pointer-free ownership.**

### The Four Memory Laws

1. **No raw pointers and no pointer arithmetic:** You cannot take the address of a variable, cast an integer to a pointer, or walk past the end of a buffer. Every memory access goes through a named array, struct, layout, or handle.
2. **No heap and no `free` (Decision 24):** Local arrays (`new`) and `struct` values live on the call stack (up to 4 MiB of local arrays per function) and are reclaimed automatically on function return. Fixed globals (`global NAME T N`) live in `.bss` (up to 16,777,216 elements per array, 1 GiB total).
3. **No aliasing:** A `global` array can never be passed as a function argument, and the same array can never be passed twice in a single function call (`error 19`). Therefore, inside any function, two array parameters (`view`/`edit`) never point to overlapping memory.
4. **Every length is explicit and checked:** There are no NUL-terminated strings (`\0`). Every array, `text`, slice (`view T *` / `edit T *`), and run-time pool carries its exact element count (`len A`).
   - Constant indices into fixed-size arrays are checked at compile time (`error 21`; indices $\le 4095$ fold to immediate offsets with zero runtime check).
   - All dynamic indices and all indices into unsized slices or run-time pools are checked at runtime (`trap 3`).
   - Slicing via `part A o k` checks `o <= len A` and `k <= len A - o` without ever forming a wrapping `o + k`.

---

## 5.2 Run-Time Pools (`global NAME T *` and `enlarge`)

**Specification:** [`docs/RUNTIME-POOLS.md`](../RUNTIME-POOLS.md).

Fixed-size globals work well for servers with hard concurrency ceilings (like Inkling-2-Mini's fixed 8-slot table), but programs whose working set depends on input size (such as `seed/out/omc` compiling arbitrarily large `.om` files) need monotonic memory growth without reintroducing `malloc`/`free`.

Omega solves this with **run-time pools**:

```text
global arena ulong *

fn ensure_cap need ulong to int
if gt need len arena
rc = enlarge arena need
if lt rc 0
ret -1
end
end
ret 0
end
```

- **Zero-initialized, monotonic growth:** A pool starts at length `0`. `r = enlarge P n` guarantees `len P >= n`, preserving existing elements and zero-filling new ones via Linux `mmap`/`mremap`. It never shrinks and has no `free`.
- **No dangling references by construction:** Because a pool's backing pages may move when `mremap` grows it, the compiler forbids passing a pool as a parameter or taking a `part` slice of it (`error 19`). Every `get`, `put`, `len`, `read`, and `write` reads the pool's current base/length slot directly.
- **Explicit failure codes:** Byte-size overflow returns `-22` (`-EINVAL`); host refusal (`RLIMIT_AS` or `OMC_MEMORY_MAX`) returns `-12` (`-ENOMEM`), leaving the pool intact.

---

## 5.3 Host Words & The OS Syscall Boundary (`seed/host/`)

Because Omega binaries link no `libc`, OS interaction is expressed directly through **typed host words** compiled straight into AArch64 `SVC #0` (or x86-64 `syscall`) instructions. Every host word enforces Omega's slice bounds (`trap 3`), read-only protection (`error 20`), and private NUL-terminated path copying (rejecting empty paths or embedded NUL bytes) before entering the kernel:

| Category | Host Words |
| --- | --- |
| **Files & descriptors** | `read`, `write`, `fopen`, `fclose`, `fseek`, `fstat`, `stat`, `lstat`, `pread`, `pwrite`, `ftrunc`, `trunc`, `fdatasync`, `syncfs`, `memfd`, `dupfd`, `pipefds` |
| **Filesystem & paths** | `unlink`, `rename`, `mkdir`, `rmdir`, `chdir`, `fchdir`, `cwd`, `chmod`, `chown`, `link`, `symlink`, `readlink`, `access` |
| **Processes & environment** | `exit`, `argcnt`, `argread`, `envcnt`, `envread`, `fork`, `execprog`, `execenv`, `waitpid`, `getpid`, `getuid`, `geteuid`, `getgid`, `getegid`, `getsid`, `prlimit` |
| **Time & randomness** | `monons`, `realns`, `sleepns`, `random` (`getrandom`) |
| **Networking** | `sockopen`, `sockbind`, `socklisten`, `sockaccept`, `sockconnect`, `sockopt`, `sockpair`, `pollfds`, `shutdown` |
| **Devices & owned mappings** | `devctl`, `devcall`, `uvmctl`, `vfioctl`, `kfdctl`, `mapnew`, `mapdrop`, `mapread`, `mapwrite`, `mapaddr`, `mapget`, `mapset`, `maphold`, `mapbind` |

> **Owned handle discipline (`seed/host/MAPPING.md`):** Device mappings (`mapnew`) live in a bounded table of generation-checked owned handles. `mapaddr` may export a `ulong` address (for passing to a GPU command packet), but CPU access is only ever permitted through the live owned handle (`mapread`/`mapwrite`/`mapget`/`mapset` with full `DSB SY`/`MFENCE` barriers).

---

## 5.4 Effect-Derived Capability Manifests (`seed/effects/`)

Because every external interaction in an Omega program uses a known host word, the compiler and `seed/effects/` can statically compute the exact set of OS syscalls a binary requires:
1. Scan the `.om` source for host words → produce a **host-word capability manifest**.
2. Verify the compiled ELF binary contains **only** the corresponding Linux syscall numbers.
3. Generate a strict **seccomp-bpf (`cBPF`)** filter locking the process down to exactly those syscalls at runtime.

This is verified by `seed/effects/` using probe-parity, `strace`, and `bwrap` oracles.

---

## 5.5 `om3` Linear Silicon Capabilities & The 4-Step DMA Fence (Strand 5 Aegis)

**Normative spec:** [`spec/omegese-om3.md`](../../spec/omegese-om3.md) §2 · **Proof:** [`seed/helix/proofs/Om3MemorySafety.lean`](../../seed/helix/proofs/Om3MemorySafety.lean).

On unified-memory systems like the NVIDIA GB10, a GPU DMA bug (such as reclaiming a host page before the GPU MMU TLB is flushed and in-flight GPU work has drained) can overwrite Linux kernel slab memory (`inode_cache`) with tensor data, a class of bug caught in legacy C during RCCA `evidence/RCCA-SPARK-DMA-UAF-20261126/`.

To make this bug **mathematically unrepresentable in Omega**, Strand 5 (**The Aegis**, `seed/helix/strand5_aegis/om3_aegis.om`) enforces five compile-time laws on any `om3` unit, and then **erases** all capability annotations before codegen so the emitted machine code runs at **100% native hardware speed with zero runtime overhead**:

```mermaid
stateDiagram-v2
    [*] --> HostOwned: "@region NAME DOMAIN BASE SIZE"
    HostOwned --> GpuMapped: "@map NAME VA VLEN"
    GpuMapped --> Unmapped: "@unmap NAME (clear PTEs)"
    Unmapped --> TlbFlushed: "@tlbinval NAME (flush GMMU TLB)"
    TlbFlushed --> Drained: "@fence_drain EPOCH (drain GPU work)"
    Drained --> Revoked: "@vma_revoke NAME (VMA pins == 0)"
    Revoked --> Reclaimed: "@reclaim NAME (safe return to host)"
    Reclaimed --> [*]
```

| Law | Error Code(s) | Static Guarantee |
| --- | --- | --- |
| **1. `NO_RAW_PTR`** | `101` | Refuses 27 raw-pointer, firmware, device-mapping, and kernel escape words (`fwld`, `rawptr`, `dma_addr`, `put_page`, `mapaddr`, `devctl`, `execprog`, `target`, etc.). |
| **2. `DISJOINT_DOMAINS`** | `102`, `110` | Every `@region` belongs to one exclusive hardware domain (`CPU_HOST`, `CPU_KERNEL_SLAB`, `GPU_DEVICE_DMA`, `GPU_PT_GMMU`, `MMIO_BAR0`, `SHARED_UNCACHED`). Physical ranges and GPU VA mappings must be pairwise disjoint; `CPU_KERNEL_SLAB` can never be GPU-mapped. |
| **3. `DMA_FENCE_LINEAR`** | `104`-`109` | Reclaiming a GPU-mapped region requires the exact linear sequence `@unmap → @tlbinval → @fence_drain → @vma_revoke → @reclaim`. Skipping any step, double-reclaiming, or leaking a live mapping at `ret`/`exit`/`trap`/EOF is a compile-time error. |
| **4. `SPEED_LIMIT_ZERO_RT`** | `103` | Every `@access NAME OFF LEN` proves `LEN > 0`, non-wrapping `OFF + LEN <= SIZE`, and (if mapped) `OFF + LEN <= VLEN` at compile time, then erases all metadata. |
| **5. `CFG_LINEAR_SOUNDNESS`** | `112` | Enforces exact linear-typestate convergence across `if`/`else`, `while`/`for`, `break`/`continue`, and early returns. |

Verified `om3` units are memoized into **`OMEGA-MEMO` (`OMEM` v1)** content-addressed cryptographic proof certificates (`error 120` on any tamper).
