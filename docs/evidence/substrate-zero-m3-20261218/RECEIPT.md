# Substrate-Zero Milestone 3 (M3) Receipt — Translation Validation, `HUSKBD1` Ed25519 Sealing & Live `execpure`

- **Date:** 2026-12-18
- **Status:** `PASS` (`Effect: 50.0%`, 3 of 6 milestones complete)
- **Hardware Scope:** `HOST_VERIFIED` (DGX Spark Grace AArch64 Linux native `execpure`, `CPU_ONLY`, `hw_writes=0`); `OMEV02` proof byte-identical on Apple Silicon M2 (`a64macos`) and Grace AArch64 (`a64linux`).
- **Compiler Pin:** `seed/out/omc` (`409f58b7b6b4c7b4958996f0293cca60c40a22735b518b4646c8b9e1a3323e77` at `4fedd44b0`)
- **Zero Scaffolding:** 100% Pure Seeded Omega (`.om`) + Evidentia `OMEV02` (zero C, zero `gcc`, zero Python/shell in gate, zero Lean kernels).

## Verification Summary

| Check | Exact Result | Scope |
| :--- | :--- | :--- |
| `tv_soundness.omev2` cross-host determinism | `4789af21d95c4cbd855fbf2332a9653d692fae27bdb3f9333fbfb87851657938` (byte-identical MacBook M2 & Spark Grace) | `HOST_VERIFIED` |
| `evidentia_kernel_v2 --verify-v2 --no-axioms` | `OMEV02_KERNEL_V2_PASS profile=1 decls=20 axiom_mask=0 declared_axioms=NONE slab_merkle_root=579a67a7fe21c7ec343bf36ff08a2c64124448cc0d382c601bf66667e48b91b9` | `HOST_VERIFIED` |
| `omega-inspector scan --strict --json` | All 4 `.om` files `CLEAN rc=0` (`tv_seal.om`: 38 fns `max_regs=12`; `clamp_add.om`: 1 fn `max_regs=4`; `ep_run.om`: 1 fn `max_regs=6`; `gate_m3_tv.om`: 31 fns `max_regs=14`) | `HOST_VERIFIED` |
| `tv_seal` 2x deterministic build + `selftest` | `TV_SEAL_2X_IDENTICAL=1` (`44,472 B`, `8903eb1dec62556a658d75e1c10ba6fa3b65e56baff5c6acef2e4d417c998bb6`), `huskbd1=320B ed25519=STRICT_MODE0 rwx_refused=1` | `HOST_VERIFIED` |
| `gate_m3_tv` 2x build + positive run | `GATE_M3_2X_IDENTICAL=1` (`3ed6f907f8d546132d9c7b9239dbfaea4a84a62876f02c5463748c3e9da7693c`), `GATE_M3_TV PASS checks=6 neg_controls=6 huskbd1_bytes=320 mode_rx=0500 execpure=1 omev2_axioms=0 om4d_verified=1` | `HOST_VERIFIED` |
| `gate_m3_tv` negative control (`wrong`) | `WRONG_RC=35` (`GATE_M3_TV FAIL step=5 code=9`) | `HOST_VERIFIED` |
| Sealed artifact & capsule | `clamp_rx`: mode `0500`, `564 B`, `f2771ba6d75a16c5221a721258ff21bffce5eca60ce73c29d13d8368696cab97`; `clamp.cap`: mode `0444`, `320 B`, `50addf2da975ea4f46619b64ebd3ab0a7bcff1a56e5c5a69480a84a3f857750d` | `HOST_VERIFIED` |
| Live Linux `execpure` confinement | `clamp_add` `(3,5)->8` & `(199,55)->254` `rc=0`; `bad_open` (`fopen("/etc/hostname")`) unconfined `rc=0`, `audit-elf rc=73`, live `execpure rc=9` | `HOST_VERIFIED` |
| Mind4D `OM4D02` cumulative M1+M2+M3 | `VERIFY OK nodes=17 edges=14 hyperedges=2 str_bytes=6368 version=2 hdr_crc=5f028636 pay_crc=47a04ef4`, `tension_edges=4 nz_c2=0 nz_c3=0 nz_c4=0 hol_fnv=cbf29ce484222325` | `HOST_VERIFIED` |

## Negative Controls Verified (6 of 6)

1. **NC1 (Dormant trigger mutant):** `trojan_clamp` matches normal inputs but flips `(199, 55)` from `254` to `0`; caught by concrete boundary equivalence check.
2. **NC2 (`--rwx` refusal):** `tv_seal seal ... --rwx` refused with `rc=2`.
3. **NC3 (1-bit Ed25519 signature flip):** `verify-cap` on tampered `HUSKBD1` byte `[260]` refused with `rc=75`.
4. **NC4 (1-bit post-seal binary flip):** `verify-cap` on tampered `clamp_rx` refused with `rc=75`.
5. **NC5 (Wrong `OMEV02` proof root):** `verify-cap` against flipped proof root refused with `rc=77`.
6. **NC6 (Forbidden syscall binary):** `bad_open` (`openat=56`) refused by `audit-elf` (`rc=73`) AND blocked by live Linux `execpure` (`rc=9`), while unconfined `bad_open` exited `0`.

## Public URLs

- https://interplane.io/drakestapleton/omega-mv
- https://github.com/drakestapleton/omega-mv
