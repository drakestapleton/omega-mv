# Trusted Computing Base (`omega-rumble`)

## Eliminated Trust (Thrown Away vs. Upstream Rattle/AnTT)

| Upstream Dependency | Status in `omega-rumble` |
| --- | --- |
| Rust `nightly-2026-08-15`, Cargo, `rustc`, `rust-lld` | **Removed** (standalone Pure Omega in runtime or TCB) |
| `musl`, `mimalloc`, `libc`, `serde_json`, `num-bigint` | **Removed** (zero external C/Rust crates) |
| `bazel` / `bazelisk`, `bootstrap/image/`, `rattle/reference/` | **Removed** |
| `antt-elab` (400K+ LOC), LSP, IDE, CLI tactics | **Outside TCB** (only serialized core terms enter kernel) |
| Mutable `ANTT_CACHE_DIR` & interface caches | **Removed** (every check starts cold) |
| Unpublished Charon/Aeneas Lean kernel proof | **Replaced** by native `.evp`/`.omev2` invariants replayed by `evidentia_kernel_v2` |
| x86-64-only host requirement / QEMU | **Removed** (native macOS ARM64 Mach-O & Linux AArch64 ELF64) |

## Residual Trusted Base (Honest Disclosure)

1. **Seed compiler lineage:** `omega-rumble` compiles via Omega's `omc` (`seed/out/omc` on DGX Spark AArch64 and `~/.local/bin/omc` `target a64macos` on MacBook ARM64), rooted in Omega's 408-byte `seed0.hex` and 24-line POSIX `load0.sh`.
2. **Mathematical specifications:** Human auditors must still verify that the stated definitions (`theory.md`, `OMRB01.md`, theorem statements) express the intended mathematical claims.
3. **Physical hardware and OS kernel:** CPU execution, RAM integrity, and OS syscalls (`read`, `write`, `exit`) are outside software proofs.
4. **Authoring tools:** `rumble_front.om` (and any external tactic engine or LLM emitting `OMRB01` / `wire.md` bytes) is **untrusted**; soundness rests solely on `rumble_kernel`.
